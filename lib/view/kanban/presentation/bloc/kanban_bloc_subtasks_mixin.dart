part of 'kanban_bloc.dart';

extension KanbanSubtaskHandlers on KanbanBloc {
  Future<void> _onSubtaskAdded(
      KanbanSubtaskAdded event, Emitter<KanbanState> emit) async {
    if (state is! KanbanLoaded) return;
    final current = _loaded;
    emit(current.copyWith(isActionLoading: true));
    try {
      final st =
          await _addSubtaskUseCase(taskId: event.taskId, name: event.name);
      final latest = _latest(current);
      final loc =
          KanbanStateHelper.findTaskByTaskId(latest.columns, event.taskId);
      if (loc != null) {
        final newColumns = KanbanStateHelper.updateTaskInState(
          latest.columns,
          loc.$1,
          loc.$2,
          event.taskId,
          (t) => t.copyWith(subtasks: [...t.subtasks, st]),
        );
        final next =
            latest.copyWith(columns: newColumns, isActionLoading: false);
        _patchTaskCache(
          event.taskId,
          (t) => t.copyWith(subtasks: [...t.subtasks, st]),
        );
        emit(next);
      } else {
        emit(latest.copyWith(isActionLoading: false));
      }
    } catch (e) {
      emit(KanbanErrorActionState('Failed to add subtask'));
      emit(_latest(current).copyWith(isActionLoading: false));
    }
  }

  Future<void> _onSubtaskToggled(
      KanbanSubtaskToggled event, Emitter<KanbanState> emit) async {
    if (state is! KanbanLoaded) return;
    final current = _loaded;
    try {
      await _toggleSubtaskUseCase(
        subtaskId: event.subtaskId,
        completed: event.completed,
      );
      final latest = _latest(current);
      final loc =
          KanbanStateHelper.findTaskByTaskId(latest.columns, event.taskId);
      if (loc != null) {
        final newSubtasks = loc.$5.subtasks
            .map((s) => s.id == event.subtaskId
                ? s.copyWith(completed: event.completed)
                : s)
            .toList();
        final newColumns = KanbanStateHelper.updateTaskInState(
          latest.columns,
          loc.$1,
          loc.$2,
          event.taskId,
          (t) => t.copyWith(subtasks: newSubtasks),
        );
        final next = latest.copyWith(columns: newColumns);
        _patchTaskCache(
          event.taskId,
          (t) => t.copyWith(
            subtasks: t.subtasks
                .map((s) => s.id == event.subtaskId
                    ? s.copyWith(completed: event.completed)
                    : s)
                .toList(),
          ),
        );
        emit(next);
      }
    } catch (e) {
      emit(KanbanErrorActionState('Failed to toggle subtask'));
      emit(_latest(current));
    }
  }

  Future<void> _onSubtaskRenamed(
      KanbanSubtaskRenamed event, Emitter<KanbanState> emit) async {
    if (state is! KanbanLoaded) return;
    final current = _loaded;
    try {
      await _renameSubtaskUseCase(
        subtaskId: event.subtaskId,
        name: event.name,
      );
      final latest = _latest(current);
      final loc =
          KanbanStateHelper.findTaskByTaskId(latest.columns, event.taskId);
      if (loc != null) {
        final newSubtasks = loc.$5.subtasks
            .map((s) =>
                s.id == event.subtaskId ? s.copyWith(name: event.name) : s)
            .toList();
        final newColumns = KanbanStateHelper.updateTaskInState(
          latest.columns,
          loc.$1,
          loc.$2,
          event.taskId,
          (t) => t.copyWith(subtasks: newSubtasks),
        );
        final next = latest.copyWith(columns: newColumns);
        _patchTaskCache(
          event.taskId,
          (t) => t.copyWith(
            subtasks: t.subtasks
                .map((s) =>
                    s.id == event.subtaskId ? s.copyWith(name: event.name) : s)
                .toList(),
          ),
        );
        emit(next);
      }
    } catch (e) {
      emit(KanbanErrorActionState('Failed to rename subtask'));
      emit(_latest(current));
    }
  }

  Future<void> _onSubtaskDeleted(
      KanbanSubtaskDeleted event, Emitter<KanbanState> emit) async {
    if (state is! KanbanLoaded) return;
    final current = _loaded;
    try {
      await _deleteSubtaskUseCase(event.subtaskId);
      final latest = _latest(current);
      final loc =
          KanbanStateHelper.findTaskByTaskId(latest.columns, event.taskId);
      if (loc != null) {
        final newSubtasks =
            loc.$5.subtasks.where((s) => s.id != event.subtaskId).toList();
        final newColumns = KanbanStateHelper.updateTaskInState(
          latest.columns,
          loc.$1,
          loc.$2,
          event.taskId,
          (t) => t.copyWith(subtasks: newSubtasks),
        );
        final next = latest.copyWith(columns: newColumns);
        _patchTaskCache(
          event.taskId,
          (t) => t.copyWith(
            subtasks: t.subtasks.where((s) => s.id != event.subtaskId).toList(),
          ),
        );
        emit(next);
      }
    } catch (e) {
      emit(KanbanErrorActionState('Failed to delete subtask'));
      emit(_latest(current));
    }
  }
}
