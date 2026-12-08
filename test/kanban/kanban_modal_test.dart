import 'package:employeeos/view/kanban/domain/modals/kanban_modal.dart';
import 'package:flutter_test/flutter_test.dart';

import 'kanban_fixtures.dart';

void main() {
  group('formatDueDateRange', () {
    String f(DateTime? a, DateTime? b) =>
        KanbanGroupItem.formatDueDateRange(a, b);

    test('same day',
        () => expect(f(DateTime(2026, 3, 5, 9), DateTime(2026, 3, 5, 18)),
            '5 Mar'));
    test('same month',
        () => expect(f(DateTime(2026, 3, 5), DateTime(2026, 3, 9)), '5-9 Mar'));
    test('different months',
        () => expect(
            f(DateTime(2026, 3, 30), DateTime(2026, 4, 2)), '30 Mar - 2 Apr'));
    test('different years include year',
        () => expect(f(DateTime(2025, 12, 30), DateTime(2026, 1, 2)),
            '30 Dec 2025 - 2 Jan 2026'));
    test('reversed range is normalised',
        () => expect(f(DateTime(2026, 3, 9), DateTime(2026, 3, 5)), '5-9 Mar'));
  });

  group('KanbanGroupItem.copyWith', () {
    test('can clear archivedAt', () {
      final archived = task('1', 'c', archivedAt: DateTime(2026, 1, 2));
      expect(archived.copyWith(archivedAt: null).archivedAt, isNull);
    });

  });

  test('isOverdue ignores archived tasks', () {
    final past = DateTime.now().subtract(const Duration(days: 1));
    expect(task('1', 'c').copyWith(dueEnd: past).isOverdue, isTrue);
    expect(
        task('1', 'c', archivedAt: DateTime.now())
            .copyWith(dueEnd: past)
            .isOverdue,
        isFalse);
  });

  test('KanbanColumn.fromJson parses board payload', () {
    final col = KanbanColumn.fromJson({
      'id': 'c1',
      'name': 'Archive',
      'position': 3,
      'created_by_me': [
        {
          'id': 't1',
          'name': 'Write tests',
          'created_at': '2026-01-01T00:00:00Z',
          'subtask_total': 4,
          'subtask_completed': 1,
          'assignees': [
            {'user_id': 'u1', 'name': 'A B'}
          ],
        }
      ],
    });
    expect(col.isArchive, isTrue);
    expect(col.totalCount, 1);
    final t = col.createdByMe.single;
    expect(t.columnId, 'c1');
    expect(t.priority, 'medium');
    expect(t.totalTasks, 4);
    expect(t.completedTasks, 1);
    expect(t.assignedToLabel, 'A B');
  });
}
