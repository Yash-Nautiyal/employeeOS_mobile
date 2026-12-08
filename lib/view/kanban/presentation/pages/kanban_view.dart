import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kanban_flow/kanban_flow.dart';
import 'package:toastification/toastification.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/kanban/data/index.dart';
import 'package:employeeos/view/kanban/domain/index.dart';
import 'package:employeeos/view/kanban/presentation/index.dart';

class KanbanView extends StatefulWidget {
  const KanbanView({super.key});

  @override
  State<KanbanView> createState() => _KanbanViewState();
}

class _KanbanViewState extends State<KanbanView> {
  late final KanbanRepositoryImpl _repository;
  late final GetTaskDetailUseCase _taskDetailUseCase;
  late final UploadTaskAttachmentsUseCase _uploadTaskAttachmentsUseCase;
  late final DeleteTaskAttachmentUseCase _deleteTaskAttachmentUseCase;
  late final KanbanBloc _bloc;
  late final TaskDetailCubit _taskDetailCubit;

  final ScrollController _boardScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _repository = KanbanRepositoryImpl();
    _taskDetailUseCase = GetTaskDetailUseCase(_repository);
    _uploadTaskAttachmentsUseCase = UploadTaskAttachmentsUseCase(_repository);
    _deleteTaskAttachmentUseCase = DeleteTaskAttachmentUseCase(_repository);
    _bloc = KanbanBloc(
      repository: _repository,
      getTaskDetailUseCase: _taskDetailUseCase,
    )..add(const KanbanLoadRequested());
    _taskDetailCubit = TaskDetailCubit(
      getTaskDetailUseCase: _taskDetailUseCase,
      uploadTaskAttachmentsUseCase: _uploadTaskAttachmentsUseCase,
      deleteTaskAttachmentUseCase: _deleteTaskAttachmentUseCase,
    );
  }

  @override
  void dispose() {
    _boardScrollController.dispose();
    _taskDetailCubit.close();
    _bloc.close();
    super.dispose();
  }

  /// Applies a finished drag. kanban_flow counts [KanbanMove.toIndex] after
  /// removing the card; moveTaskInState expects the index before removal
  /// when the list is unchanged.
  void _onBoardMove(KanbanMove<KanbanColumn, KanbanGroupItem> m) {
    final fromSection = m.fromGroup as KanbanSection;
    final toSection = m.toGroup as KanbanSection;
    final sameList =
        m.fromColumn.id == m.toColumn.id && fromSection == toSection;
    _bloc.add(KanbanTaskMoved(
      payload: DragPayload(
        task: m.item,
        fromColumn: m.fromColumn.id,
        fromSection: fromSection,
      ),
      toColumnId: m.toColumn.id,
      toSection: toSection,
      toIndex: sameList && m.toIndex >= m.fromIndex ? m.toIndex + 1 : m.toIndex,
    ));
  }

  Future<void> _addColumnDialog() async {
    final controller = TextEditingController();
    final theme = Theme.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Add column'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'Column name'),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancel', style: theme.textTheme.labelLarge),
            ),
            TextButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.isNotEmpty) {
                  Navigator.of(ctx).pop(text);
                }
              },
              child: Text('Add', style: theme.textTheme.labelLarge),
            ),
          ],
        );
      },
    );
    if (name == null || name.isEmpty) return;
    _bloc.add(KanbanColumnAdded(name));
  }

  Future<void> _renameColumn(KanbanColumn column) async {
    if (column.isArchive) return;
    final controller = TextEditingController(text: column.title);
    final theme = Theme.of(context);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Rename column'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'Column name'),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancel', style: theme.textTheme.labelLarge),
            ),
            TextButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.isNotEmpty) {
                  Navigator.of(ctx).pop(text);
                }
              },
              child: Text('Save', style: theme.textTheme.labelLarge),
            ),
          ],
        );
      },
    );
    if (newName == null || newName.isEmpty) return;
    _bloc.add(KanbanColumnRenamed(column.id, newName));
  }

  Future<void> _deleteColumn(KanbanColumn column) async {
    if (column.isArchive) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => CustomAlertDialog(
        style: CustomAlertDialogStyle.danger,
        title: 'Delete column?',
        content: Text(
          'This will permanently delete "${column.title}" and all tasks in it.',
        ),
        cancelLabel: 'Cancel',
        primaryLabel: 'Delete',
        onCancel: () => Navigator.of(ctx).pop(false),
        primaryOnTap: () => Navigator.of(ctx).pop(true),
      ),
    );
    if (confirm != true) return;
    _bloc.add(KanbanColumnDeleted(column.id));
  }

  void _clearColumn(String columnId) {
    _bloc.add(KanbanColumnCleared(columnId));
  }

  Future<void> _addTaskToColumn(String columnId) async {
    final theme = Theme.of(context);
    final controller = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Add task'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'Task title'),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancel', style: theme.textTheme.labelLarge),
            ),
            TextButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.isNotEmpty) {
                  Navigator.of(ctx).pop(text);
                }
              },
              child: Text('Add', style: theme.textTheme.labelLarge),
            ),
          ],
        );
      },
    );
    if (title == null || title.isEmpty) return;

    _bloc.add(KanbanTaskAdded(
      columnId: columnId,
      taskName: title,
    ));
  }

  void _moveTaskToColumn(
    KanbanGroupItem task,
    String fromColumnId,
    KanbanSection fromSection,
    String toColumnId,
  ) {
    if (fromColumnId == toColumnId) return;
    _bloc.add(KanbanTaskMovedToColumn(
      task: task,
      fromColumnId: fromColumnId,
      fromSection: fromSection,
      toColumnId: toColumnId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _bloc),
        BlocProvider.value(value: _taskDetailCubit),
      ],
      child: Padding(
        padding: const EdgeInsets.only(left: 16, bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text("Kanban", style: theme.textTheme.displaySmall),
                const Spacer(),
                // Text("Fixed column", style: theme.textTheme.bodySmall),
                // Transform.scale(
                //   scale: 0.65,
                //   child: Switch(
                //     activeTrackColor: theme.colorScheme.primary,
                //     activeColor: Colors.white,
                //     value: _fixedColumns,
                //     onChanged: (value) => setState(() => _fixedColumns = value),
                //   ),
                // ),
              ],
            ),
            const KanbanShareBanner(),
            Expanded(
              child: BlocConsumer<KanbanBloc, KanbanState>(
                bloc: _bloc,
                listenWhen: (previous, current) => current is KanbanActionState,
                buildWhen: (previous, current) => current is! KanbanActionState,
                listener: (context, state) {
                  if (state is KanbanErrorActionState) {
                    showCustomToast(
                      context: context,
                      type: ToastificationType.error,
                      title: 'Error',
                      description: state.message,
                    );
                  } else if (state is KanbanSuccessActionState) {
                    showCustomToast(
                      context: context,
                      type: ToastificationType.success,
                      title: state.message,
                    );
                  }
                },
                builder: (context, state) {
                  if (state is KanbanLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (state is KanbanError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const EmptyContent(
                            icon: 'assets/icons/empty/ic-folder-empty.svg',
                            title: 'Failed to load board',
                          ),
                          const SizedBox(height: 12),
                          CustomTextButton(
                            onClick: () =>
                                _bloc.add(const KanbanLoadRequested()),
                            backgroundColor: theme.colorScheme.tertiary,
                            padding: 1,
                            child: Text('Retry',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: theme.scaffoldBackgroundColor,
                                )),
                          ),
                        ],
                      ),
                    );
                  }
                  if (state is! KanbanLoaded) {
                    return const SizedBox.shrink();
                  }
                  final columns = state.columns;
                  return Stack(
                    children: [
                      Scrollbar(
                        controller: _boardScrollController,
                        thumbVisibility: false,
                        child: ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context)
                              .copyWith(scrollbars: false),
                          child: KanbanBoard<KanbanColumn, KanbanGroupItem>(
                            controller: _boardScrollController,
                            columns: columns,
                            columnKey: (c) => c.id,
                            itemKey: (t) => t.id,
                            // Assigned tasks never land in "Created by me"
                            // and vice versa: they fall back to their own
                            // section in the target column.
                            lockGroups: true,
                            // Mirrors the server rule so Archive refuses the
                            // drop up front; unknown counts defer to the
                            // server (which still rolls back).
                            canMove: (task, to, _) =>
                                !to.isArchive ||
                                task.subtaskTotal == null ||
                                (task.subtaskCompleted ?? 0) >=
                                    task.subtaskTotal!,
                            groupsOf: (c) => [
                              KanbanGroup(
                                  id: KanbanSection.createdByMe,
                                  items: c.createdByMe),
                              KanbanGroup(
                                  id: KanbanSection.assignedToMe,
                                  items: c.assignedToMe),
                            ],
                            columnWidth: KanbanDimensions.kColumnWidth,
                            columnGap: KanbanDimensions.kColumnGap,
                            itemGap: KanbanDimensions.kItemGap,
                            padding: const EdgeInsets.only(
                                right: KanbanDimensions.kColumnGap),
                            columnPadding: KanbanDimensions.kColumnPadding,
                            groupPadding: KanbanDimensions.kSectionListPadding,
                            itemBorderRadius: BorderRadius.circular(
                                KanbanDimensions.kItemRadius),
                            columnDecoration: BoxDecoration(
                              color: theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(
                                  KanbanDimensions.kColumnRadius),
                            ),
                            columnHeaderBuilder: (context, col) => KanbanHeader(
                              theme: theme,
                              title: col.title,
                              count: col.totalCount,
                              onAddTask: () => _addTaskToColumn(col.id),
                              onDelete: () => _deleteColumn(col),
                              onClear: () => _clearColumn(col.id),
                              onRename: () => _renameColumn(col),
                            ),
                            groupHeaderBuilder: (context, col, group) =>
                                _SectionHeader(
                              title: group.id == KanbanSection.createdByMe
                                  ? 'Created by me'
                                  : 'Assigned to me',
                              count: group.items.length,
                            ),
                            itemBuilder: (context, task) =>
                                _taskTile(theme, columns, task),
                            onMove: _onBoardMove,
                            trailing: _AddColumnCard(onTap: _addColumnDialog),
                          ),
                        ),
                      ),
                      if (state.isActionLoading)
                        const Positioned.fill(
                          child: IgnorePointer(
                            child: ColoredBox(
                              color: Colors.black12,
                              child: Center(
                                child: SizedBox(
                                  width: 32,
                                  height: 32,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tap target that opens the task's side menu. The board also builds this
  /// for the floating card and ghost, so it looks the card up by id.
  Widget _taskTile(
      ThemeData theme, List<KanbanColumn> columns, KanbanGroupItem task) {
    final found = KanbanStateHelper.findTaskByTaskId(columns, task.id);
    final column = found?.$3 ?? columns.first;
    final section = found?.$2 ?? KanbanSection.createdByMe;
    return KanbanTaskTile(
      bloc: _bloc,
      theme: theme,
      task: task,
      fromColumnId: column.id,
      fromSection: section,
      fromColumn: column,
      allColumns: columns,
      onMoveToColumn: _moveTaskToColumn,
      onPriorityChanged: (priority) => _bloc.add(KanbanTaskPriorityChanged(
          columnId: column.id,
          section: section,
          taskId: task.id,
          priority: priority)),
      onAssigneesChanged: (assignees) => _bloc.add(KanbanTaskAssigneesUpdated(
          columnId: column.id,
          section: section,
          taskId: task.id,
          assignees: assignees)),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: KanbanDimensions.kSectionHeaderPadding,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.dividerColor.withAlpha(100)),
        ),
      ),
      child: Row(children: [
        Text(
          '$title ($count)',
          style:
              theme.textTheme.bodySmall?.copyWith(color: theme.disabledColor),
        ),
      ]),
    );
  }
}

class _AddColumnCard extends StatelessWidget {
  const _AddColumnCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(KanbanDimensions.kColumnRadius),
      child: Container(
        width: KanbanDimensions.kColumnWidth,
        padding: KanbanDimensions.kColumnPadding,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(KanbanDimensions.kColumnRadius),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text('Add column', style: theme.textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}
