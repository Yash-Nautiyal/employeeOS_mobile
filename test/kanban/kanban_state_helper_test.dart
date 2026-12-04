import 'package:employeeos/view/kanban/domain/modals/kanban_modal.dart';
import 'package:employeeos/view/kanban/domain/services/kanban_state_helper.dart';
import 'package:flutter_test/flutter_test.dart';

import 'kanban_fixtures.dart';

void main() {
  const created = KanbanSection.createdByMe;
  const assigned = KanbanSection.assignedToMe;

  List<KanbanColumn> board() => [
        column('todo', 'To do', created: [
          task('a', 'todo'),
          task('b', 'todo'),
          task('c', 'todo'),
        ], assigned: [
          task('x', 'todo'),
        ]),
        column('done', 'Archive'),
      ];

  group('moveTaskInState', () {
    test('reorders down within same list', () {
      final res = KanbanStateHelper.moveTaskInState(
          board(), 'a', 'todo', created, 'todo', created, 2);
      expect(ids(res[0].createdByMe), ['b', 'a', 'c']);
    });

    test('reorders up within same list', () {
      final res = KanbanStateHelper.moveTaskInState(
          board(), 'c', 'todo', created, 'todo', created, 0);
      expect(ids(res[0].createdByMe), ['c', 'a', 'b']);
    });

    test('moving into archive stamps archivedAt and columnId', () {
      final res = KanbanStateHelper.moveTaskInState(
          board(), 'b', 'todo', created, 'done', created, null);
      expect(ids(res[0].createdByMe), ['a', 'c']);
      final moved = res[1].createdByMe.single;
      expect(moved.columnId, 'done');
      expect(moved.archivedAt, isNotNull);
    });

    test('moving out of archive clears archivedAt', () {
      final start = KanbanStateHelper.moveTaskInState(
          board(), 'b', 'todo', created, 'done', created, null);
      final res = KanbanStateHelper.moveTaskInState(
          start, 'b', 'done', created, 'todo', created, 0);
      final moved = res[0].createdByMe.first;
      expect(moved.id, 'b');
      expect(moved.archivedAt, isNull);
    });

    test('clamps out-of-range index', () {
      final res = KanbanStateHelper.moveTaskInState(
          board(), 'x', 'todo', assigned, 'todo', created, 99);
      expect(ids(res[0].createdByMe), ['a', 'b', 'c', 'x']);
      expect(res[0].assignedToMe, isEmpty);
    });

    test('unknown task or column leaves state untouched', () {
      final b = board();
      expect(
          KanbanStateHelper.moveTaskInState(
              b, 'nope', 'todo', created, 'done', created, 0),
          same(b));
      expect(
          KanbanStateHelper.moveTaskInState(
              b, 'a', 'todo', created, 'nope', created, 0),
          same(b));
    });
  });

}
