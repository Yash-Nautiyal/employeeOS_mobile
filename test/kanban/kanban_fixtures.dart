import 'package:employeeos/view/kanban/domain/modals/kanban_modal.dart';

KanbanGroupItem task(String id, String columnId, {DateTime? archivedAt}) =>
    KanbanGroupItem(
      itemId: id,
      title: 'Task $id',
      columnId: columnId,
      assignees: const [],
      priority: 'medium',
      description: '',
      attachments: const [],
      subtasks: const [],
      archivedAt: archivedAt,
      createdAt: DateTime(2026, 1, 1),
    );

KanbanColumn column(
  String id,
  String title, {
  List<KanbanGroupItem> created = const [],
  List<KanbanGroupItem> assigned = const [],
}) =>
    KanbanColumn(
      id: id,
      title: title,
      position: 0,
      createdByMe: created,
      assignedToMe: assigned,
    );

List<String> ids(List<KanbanGroupItem> items) => items.map((t) => t.id).toList();
