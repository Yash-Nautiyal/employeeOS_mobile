part of 'kanban_bloc.dart';

extension KanbanCacheHelpers on KanbanBloc {
  bool _isLatestMoveRequest(String taskId, int requestId) =>
      _latestMoveRequestByTask[taskId] == requestId;

  /// State to build on after an await: events run concurrently, so `current`
  /// captured before the await may be stale. Ignores action states (toasts),
  /// so it still works right after emitting one.
  KanbanLoaded _latest(KanbanLoaded before) => _lastLoaded ?? before;

  void _patchTaskCache(
    String taskId,
    KanbanGroupItem Function(KanbanGroupItem current) updater,
  ) {
    _getTaskDetailUseCase.patchCached(taskId, updater);
  }
}
