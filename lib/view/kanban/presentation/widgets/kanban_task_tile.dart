import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/kanban/domain/index.dart';
import 'package:employeeos/view/kanban/presentation/index.dart';

class KanbanTaskTile extends StatelessWidget {
  const KanbanTaskTile({
    super.key,
    required this.bloc,
    required this.theme,
    required this.task,
    required this.fromColumnId,
    required this.fromSection,
    required this.fromColumn,
    required this.allColumns,
    required this.onMoveToColumn,
    required this.onPriorityChanged,
    required this.onAssigneesChanged,
  });

  final KanbanBloc bloc;
  final ThemeData theme;
  final KanbanGroupItem task;
  final String fromColumnId;
  final KanbanSection fromSection;
  final KanbanColumn fromColumn;
  final List<KanbanColumn> allColumns;
  final void Function(
    KanbanGroupItem task,
    String fromColumnId,
    KanbanSection fromSection,
    String toColumnId,
  ) onMoveToColumn;
  final void Function(String priority) onPriorityChanged;
  final void Function(List<KanbanAssignee> assignees) onAssigneesChanged;

  @override
  Widget build(BuildContext context) {
    // Dragging is handled by KanbanBoard (kanban_flow); this is the tap target.
    return GestureDetector(
      onTap: () {
        final taskDetailCubit = context.read<TaskDetailCubit>();
        taskDetailCubit.openTask(task.id);
        var currentColumnId = fromColumnId;
        showRightSideTaskDetails(
          context,
          BlocBuilder<TaskDetailCubit, TaskDetailState>(
            bloc: taskDetailCubit,
            buildWhen: (prev, curr) =>
                prev.task != curr.task || prev.isLoading != curr.isLoading,
            builder: (context, state) {
              final selected = state.task;
              final hasRequestedTask = selected?.id == task.id;
              final displayTask = hasRequestedTask ? selected! : task;
              KanbanColumn group = fromColumn;
              for (final c in allColumns) {
                if (c.id == displayTask.columnId) {
                  group = c;
                  break;
                }
              }
              return BlocProvider.value(
                value: bloc,
                child: KanbanSideMenu(
                  task: displayTask,
                  group: group,
                  allColumns: allColumns,
                  onMoveColumn: (toColumnId) {
                    if (toColumnId == currentColumnId) return;
                    onMoveToColumn(
                        task, currentColumnId, fromSection, toColumnId);
                    currentColumnId = toColumnId;
                  },
                  onPriorityChanged: onPriorityChanged,
                  onDueDateChanged:
                      (dueStart, dueEnd, columnId, section, taskId) =>
                          bloc.add(KanbanTaskDueDateUpdated(
                    columnId: columnId,
                    section: section,
                    taskId: taskId,
                    dueStart: dueStart,
                    dueEnd: dueEnd,
                  )),
                  onAssigneesChanged: onAssigneesChanged,
                  onSubtaskAdded: (name) =>
                      bloc.add(KanbanSubtaskAdded(taskId: task.id, name: name)),
                  onSubtaskToggled: (subtaskId, completed) => bloc.add(
                      KanbanSubtaskToggled(
                          taskId: task.id,
                          subtaskId: subtaskId,
                          completed: completed)),
                  onSubtaskRenamed: (subtaskId, name) => bloc.add(
                      KanbanSubtaskRenamed(
                          taskId: task.id, subtaskId: subtaskId, name: name)),
                  onSubtaskDeleted: (subtaskId) => bloc.add(
                      KanbanSubtaskDeleted(
                          taskId: task.id, subtaskId: subtaskId)),
                  onSaveDescription: (description, columnId, section, taskId) =>
                      bloc.add(KanbanTaskDescriptionUpdated(
                          columnId: columnId,
                          section: section,
                          taskId: taskId,
                          description: description)),
                  onOpenAssigneePicker:
                      (pickerContext, currentAssignees, onDone) {
                    bloc.add(const KanbanUsersForAssigneesRequested());
                    showDialog<void>(
                      context: pickerContext,
                      builder: (ctx) => BlocProvider.value(
                        value: bloc,
                        child: BlocBuilder<KanbanBloc, KanbanState>(
                          bloc: bloc,
                          buildWhen: (p, c) =>
                              c is KanbanLoaded &&
                              (p is! KanbanLoaded ||
                                  (p).usersForAssignees !=
                                      (c).usersForAssignees ||
                                  (p).isLoadingUsersForAssignees !=
                                      (c).isLoadingUsersForAssignees),
                          builder: (ctx, s) {
                            if (s is! KanbanLoaded) {
                              return const Center(
                                  child: Padding(
                                padding: EdgeInsets.all(24.0),
                                child: CircularProgressIndicator(),
                              ));
                            }
                            if (s.isLoadingUsersForAssignees &&
                                s.usersForAssignees == null) {
                              return const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(24.0),
                                  child: CircularProgressIndicator(),
                                ),
                              );
                            }
                            final users = s.usersForAssignees ?? [];
                            return _AssigneePickerDialog(
                              users: users,
                              currentAssignees: currentAssignees,
                              onDone: onDone,
                              onClose: () => Navigator.of(ctx).pop(),
                            );
                          },
                        ),
                      ),
                    );
                  },
                  onAttachmentUpload: (taskId, files) {
                    return taskDetailCubit.uploadAttachments(
                      taskId: taskId,
                      files: files,
                    );
                  },
                  onAttachmentDelete: (taskId, attachmentId) {
                    return taskDetailCubit.deleteAttachment(
                      taskId: taskId,
                      attachmentId: attachmentId,
                    );
                  },
                  onDeleteTask: (columnId, section, taskId) async {
                    bloc.add(KanbanTaskDeleted(
                      columnId: columnId,
                      section: section,
                      taskId: taskId,
                    ));
                  },
                ),
              );
            },
          ),
        ).then((_) => taskDetailCubit.clear());
      },
      child: KanbanTaskCard(theme: theme, task: task),
    );
  }
}

/// Internal dialog used by parent to show assignee picker; keeps bloc usage in parent.
class _AssigneePickerDialog extends StatefulWidget {
  const _AssigneePickerDialog({
    required this.users,
    required this.currentAssignees,
    required this.onDone,
    required this.onClose,
  });

  final List<KanbanAssignee> users;
  final List<KanbanAssignee> currentAssignees;
  final void Function(List<KanbanAssignee>) onDone;
  final VoidCallback onClose;

  @override
  State<_AssigneePickerDialog> createState() => _AssigneePickerDialogState();
}

class _AssigneePickerDialogState extends State<_AssigneePickerDialog> {
  late Set<String> _selected;
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _selected = widget.currentAssignees.map((a) => a.userId).toSet();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _emitDone() {
    final chosen = widget.users
        .where((u) => _selected.contains(u.userId))
        .map((u) => u.copyWith())
        .toList();
    widget.onDone(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _controller.text.toLowerCase();
    final filtered = widget.users.where((a) {
      return a.name.toLowerCase().contains(query) ||
          a.email.toLowerCase().contains(query);
    }).toList();
    return ContactDialog(
      theme: theme,
      ctx: context,
      selected: _selected,
      filtered: filtered,
      kSampleAssignees: widget.users,
      controller: _controller,
      onSearch: () => setState(() {}),
      onAssign: (user) {
        setState(() => _selected.add(user.userId));
        _emitDone();
      },
      onTap: (isSelected, user) {
        setState(() {
          if (isSelected) {
            _selected.remove(user.userId);
          } else {
            _selected.add(user.userId);
          }
        });
        _emitDone();
      },
    );
  }
}
