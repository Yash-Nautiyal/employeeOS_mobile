import 'dart:async';

import 'package:employeeos/view/kanban/domain/index.dart';
import 'package:employeeos/view/kanban/presentation/bloc/kanban_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'kanban_fixtures.dart';

/// Repo whose calls can be held open to simulate slow network.
class _SlowRepo implements KanbanRepository {
  _SlowRepo(this.board);
  final List<KanbanColumn> board;
  final pending = <String, Completer<void>>{};
  final added = <String>[];
  final removed = <String>[];
  bool failNext = false;

  Future<void> _gate(String key) {
    if (failNext) {
      failNext = false;
      return Future.error(Exception('boom'));
    }
    final c = pending[key];
    return c == null ? Future.value() : c.future;
  }

  void hold(String key) => pending[key] = Completer<void>();
  void release(String key) => pending.remove(key)!.complete();

  @override
  Future<List<KanbanColumn>> loadBoard() async => board;
  @override
  Future<Map<String, dynamic>> moveTaskToColumn(
      {required String taskId, required String targetColumnId}) async {
    await _gate('move');
    return {'success': true};
  }

  @override
  Future<void> updateTask(String taskId, Map<String, dynamic> updates) =>
      _gate('update');
  @override
  Future<Map<String, dynamic>> addSubtask(String taskId, String name) async {
    await _gate('subtask');
    return {'id': 's-$name', 'name': name};
  }

  @override
  Future<void> updateSubtaskCompleted(String subtaskId, bool completed) =>
      _gate('subtask');
  @override
  Future<void> addAssignee(String taskId, String userId) async {
    await _gate('assignee');
    added.add(userId);
  }

  @override
  Future<void> removeAssignee(String taskId, String userId) async {
    await _gate('assignee');
    removed.add(userId);
  }

  @override
  Future<void> renameColumn(String columnId, String newTitle) =>
      _gate('column');
  @override
  Future<Map<String, dynamic>> createColumn(String name) async {
    await _gate('column');
    return {'id': 'new-col', 'position': 1};
  }

  @override
  Future<int> clearColumn(String columnId) async {
    await _gate('column');
    return 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

KanbanAssignee user(String id) =>
    KanbanAssignee(userId: id, name: 'User $id', email: '$id@x.com');

void main() {
  const created = KanbanSection.createdByMe;
  late _SlowRepo repo;
  late KanbanBloc bloc;

  Future<void> settle() => pumpEventQueue();
  KanbanLoaded s() => bloc.state as KanbanLoaded;

  setUp(() async {
    repo = _SlowRepo([
      column('empty', 'Backlog'),
      column('todo', 'To do', created: [
        task('a', 'todo').copyWith(subtasks: const [
          KanbanSubtask(id: 's1', name: 'one', completed: false)
        ]),
        task('b', 'todo'),
      ]),
      column('doing', 'Doing'),
      column('arch', 'Archive'),
    ]);
    bloc = KanbanBloc(repository: repo)..add(const KanbanLoadRequested());
    await settle();
  });

  tearDown(() => bloc.close());

  test('adding subtask works when first column has no own tasks', () async {
    final errors = <KanbanState>[];
    final sub = bloc.stream.listen((e) {
      if (e is KanbanErrorActionState) errors.add(e);
    });
    bloc.add(const KanbanSubtaskAdded(taskId: 'b', name: 'new'));
    await settle();
    await sub.cancel();
    expect(errors, isEmpty);
    final b = s().columns[1].createdByMe[1];
    expect(b.subtasks.map((x) => x.name), ['new']);
    expect(s().isActionLoading, isFalse);
  });

  test('slow priority update does not revert a move made meanwhile', () async {
    repo.hold('update');
    bloc.add(const KanbanTaskPriorityChanged(
        columnId: 'todo', section: created, taskId: 'b', priority: 'high'));
    await settle();
    bloc.add(KanbanTaskMoved(
        payload: DragPayload(
            task: task('a', 'todo'), fromColumn: 'todo', fromSection: created),
        toColumnId: 'doing',
        toSection: created,
        toIndex: 0));
    await settle();
    repo.release('update');
    await settle();

    expect(ids(s().columns[1].createdByMe), ['b']);
    expect(ids(s().columns[2].createdByMe), ['a']);
    expect(s().columns[1].createdByMe.single.priority, 'high');
  });

  test('slow subtask toggle still applies after task was moved', () async {
    repo.hold('subtask');
    bloc.add(const KanbanSubtaskToggled(
        taskId: 'a', subtaskId: 's1', completed: true));
    await settle();
    bloc.add(KanbanTaskMovedToColumn(
        task: task('a', 'todo'),
        fromColumnId: 'todo',
        fromSection: created,
        toColumnId: 'doing'));
    await settle();
    repo.release('subtask');
    await settle();

    final a = s().columns[2].createdByMe.single;
    expect(a.id, 'a');
    expect(a.subtasks.single.completed, isTrue);
  });

  test('slow column rename keeps tasks moved meanwhile', () async {
    repo.hold('column');
    bloc.add(const KanbanColumnRenamed('doing', 'In progress'));
    await settle();
    bloc.add(KanbanTaskMovedToColumn(
        task: task('b', 'todo'),
        fromColumnId: 'todo',
        fromSection: created,
        toColumnId: 'doing'));
    await settle();
    repo.release('column');
    await settle();
    expect(s().columns[2].title, 'In progress');
    expect(ids(s().columns[2].createdByMe), ['b']);
  });

  test('failed slow priority update keeps a move made meanwhile', () async {
    repo.hold('update');
    bloc.add(const KanbanTaskPriorityChanged(
        columnId: 'todo', section: created, taskId: 'b', priority: 'high'));
    await settle();
    bloc.add(KanbanTaskMovedToColumn(
        task: task('a', 'todo'),
        fromColumnId: 'todo',
        fromSection: created,
        toColumnId: 'doing'));
    await settle();
    repo.pending.remove('update')!.completeError(Exception('boom'));
    await settle();
    expect(ids(s().columns[2].createdByMe), ['a']);
    expect(s().columns[1].createdByMe.single.priority, 'medium');
    expect(s().isActionLoading, isFalse);
  });

  test('archive column cannot be renamed or deleted', () async {
    bloc.add(const KanbanColumnRenamed('arch', 'Nope'));
    bloc.add(const KanbanColumnDeleted('arch'));
    await settle();
    expect(s().columns.last.title, 'Archive');
    expect(s().columns, hasLength(4));
  });

  test('clear column keeps tasks assigned to me', () async {
    repo.board[1] = column('todo', 'To do',
        created: [task('a', 'todo')], assigned: [task('z', 'todo')]);
    bloc.add(const KanbanLoadRequested());
    await settle();
    bloc.add(const KanbanColumnCleared('todo'));
    await settle();
    expect(s().columns[1].createdByMe, isEmpty);
    expect(ids(s().columns[1].assignedToMe), ['z']);
  });

  test('assignee sync adds and removes only the diff', () async {
    repo.board[1] = column('todo', 'To do', created: [
      task('a', 'todo').copyWith(assignees: [user('1'), user('2')])
    ]);
    bloc.add(const KanbanLoadRequested());
    await settle();
    bloc.add(KanbanTaskAssigneesUpdated(
        columnId: 'todo',
        section: created,
        taskId: 'a',
        assignees: [user('2'), user('3')]));
    await settle();
    expect(repo.added, ['3']);
    expect(repo.removed, ['1']);
    expect(s().columns[1].createdByMe.single.assignees.map((u) => u.userId),
        ['2', '3']);
  });

  test('failed due date update rolls back to previous dates', () async {
    final before = DateTime(2026, 5, 1);
    repo.board[1] = column('todo', 'To do',
        created: [task('a', 'todo').copyWith(dueEnd: before)]);
    bloc.add(const KanbanLoadRequested());
    await settle();
    repo.failNext = true;
    bloc.add(KanbanTaskDueDateUpdated(
        columnId: 'todo',
        section: created,
        taskId: 'a',
        dueStart: DateTime(2026, 6, 1),
        dueEnd: DateTime(2026, 6, 2)));
    await settle();
    final a = s().columns[1].createdByMe.single;
    expect(a.dueEnd, before);
    expect(a.dueStart, isNull);
  });

  test('new column is inserted by server position', () async {
    bloc.add(const KanbanColumnAdded('  Review  '));
    await settle();
    expect(s().columns.last.title, 'Review');
  });
}
