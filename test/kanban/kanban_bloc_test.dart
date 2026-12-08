import 'dart:async';

import 'package:employeeos/view/kanban/domain/index.dart';
import 'package:employeeos/view/kanban/presentation/bloc/kanban_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'kanban_fixtures.dart';

class _FakeRepo implements KanbanRepository {
  List<KanbanColumn> board = [];
  Object? loadError;
  Completer<Map<String, dynamic>>? moveCompleter;
  Map<String, dynamic> moveResult = {'success': true};
  Map<String, dynamic> deleteResult = {'success': true};

  @override
  Future<List<KanbanColumn>> loadBoard() async {
    if (loadError != null) throw loadError!;
    return board;
  }

  @override
  Future<Map<String, dynamic>> moveTaskToColumn(
      {required String taskId, required String targetColumnId}) {
    return moveCompleter?.future ?? Future.value(moveResult);
  }

  @override
  Future<Map<String, dynamic>> createTask(String columnId, String name) async =>
      {'id': 'new', 'name': name, 'created_at': '2026-01-01T00:00:00Z'};

  @override
  Future<KanbanAssignee?> getCurrentUserAssignee() async => null;

  @override
  Future<Map<String, dynamic>> deleteTask(String taskId) async => deleteResult;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

Future<List<KanbanState>> _run(KanbanBloc bloc, KanbanEvent event) async {
  final states = <KanbanState>[];
  final sub = bloc.stream.listen(states.add);
  bloc.add(event);
  await pumpEventQueue();
  await sub.cancel();
  return states;
}

void main() {
  late _FakeRepo repo;
  late KanbanBloc bloc;

  setUp(() {
    repo = _FakeRepo()
      ..board = [
        column('todo', 'To do', created: [task('a', 'todo'), task('b', 'todo')]),
        column('done', 'Archive'),
      ];
    bloc = KanbanBloc(repository: repo);
  });

  tearDown(() => bloc.close());

  test('first load failure emits KanbanError', () async {
    repo.loadError = Exception('offline');
    final states = await _run(bloc, const KanbanLoadRequested());
    expect(states.last, const KanbanError('Failed to load board'));
  });

  test('reload failure keeps previous board', () async {
    await _run(bloc, const KanbanLoadRequested());
    repo.loadError = Exception('offline');
    final states = await _run(bloc, const KanbanLoadRequested());
    expect(states.whereType<KanbanErrorActionState>(), hasLength(1));
    expect(states.last, isA<KanbanLoaded>());
  });

  test('failed move rolls back to original position', () async {
    await _run(bloc, const KanbanLoadRequested());
    repo.moveResult = {'success': false, 'error': 'nope'};
    final payload = DragPayload(
        task: task('a', 'todo'),
        fromColumn: 'todo',
        fromSection: KanbanSection.createdByMe);
    final states = await _run(
        bloc,
        KanbanTaskMoved(
            payload: payload,
            toColumnId: 'done',
            toSection: KanbanSection.createdByMe,
            toIndex: 0));
    expect(states.whereType<KanbanErrorActionState>().single.message, 'nope');
    final last = states.last as KanbanLoaded;
    expect(ids(last.columns[0].createdByMe), ['a', 'b']);
    expect(last.columns[1].createdByMe, isEmpty);
    expect(last.columns[0].createdByMe.first.archivedAt, isNull);
  });

  test('add task inserts at top and ignores blank names', () async {
    await _run(bloc, const KanbanLoadRequested());
    final blank = await _run(
        bloc, const KanbanTaskAdded(columnId: 'todo', taskName: '   '));
    expect(blank, isEmpty);
    await _run(bloc, const KanbanTaskAdded(columnId: 'todo', taskName: 'New'));
    final s = bloc.state as KanbanLoaded;
    expect(ids(s.columns[0].createdByMe), ['new', 'a', 'b']);
    expect(s.isActionLoading, isFalse);
  });

  test('failed delete surfaces server error and keeps task', () async {
    await _run(bloc, const KanbanLoadRequested());
    repo.deleteResult = {'success': false, 'error': 'Only creator can delete'};
    final states = await _run(
        bloc,
        const KanbanTaskDeleted(
            columnId: 'todo', section: KanbanSection.createdByMe, taskId: 'a'));
    expect(states.whereType<KanbanErrorActionState>().single.message,
        'Only creator can delete');
    expect(ids((bloc.state as KanbanLoaded).columns[0].createdByMe), ['a', 'b']);
  });
}
