import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/hiring/domain/index.dart';
import 'package:employeeos/view/hiring/presentation/index.dart';

class HiringBloc extends Bloc<HiringEvent, HiringState> {
  HiringBloc({
    required GetHiringDashboard getHiringDashboard,
    required GetHiringJobOptions getHiringJobOptions,
    required GetHiringHrOptions getHiringHrOptions,
  })  : _getHiringDashboard = getHiringDashboard,
        _getHiringJobOptions = getHiringJobOptions,
        _getHiringHrOptions = getHiringHrOptions,
        super(HiringState.initial()) {
    on<HiringLoadRequested>(_onLoadRequested);
    on<HiringFiltersChanged>(_onFiltersChanged);
    on<HiringFiltersClearRequested>(_onFiltersClearRequested);
    on<HiringRefreshRequested>(_onRefreshRequested);
  }

  final GetHiringDashboard _getHiringDashboard;
  final GetHiringJobOptions _getHiringJobOptions;
  final GetHiringHrOptions _getHiringHrOptions;

  /// Bumped per dashboard request; responses from older requests are dropped
  /// so a slow previous filter can't overwrite the current one.
  int _dashboardRequest = 0;

  static String _messageFor(Object error) {
    if (error is RemoteDataException) return error.message;
    return error.toString();
  }

  Future<void> _onLoadRequested(
    HiringLoadRequested event,
    Emitter<HiringState> emit,
  ) async {
    emit(state.copyWith(status: HiringStatus.loading));
    final request = ++_dashboardRequest;
    try {
      final results = await Future.wait([
        _getHiringDashboard(state.filters),
        _getHiringDashboard(HiringFilterParams.empty),
        _getHiringJobOptions(),
        _getHiringHrOptions(),
      ]);
      if (request != _dashboardRequest) {
        // A filter change superseded this load; keep only the dropdown data.
        emit(state.copyWith(
          allJobPipelines: (results[1] as HiringDashboardModel).perJobPipelines,
          jobOptions: results[2] as List<JobOption>,
          hrOptions: results[3] as List<HrOption>,
        ));
        return;
      }
      emit(state.copyWith(
        status: HiringStatus.success,
        dashboard: results[0] as HiringDashboardModel,
        allJobPipelines: (results[1] as HiringDashboardModel).perJobPipelines,
        jobOptions: results[2] as List<JobOption>,
        hrOptions: results[3] as List<HrOption>,
        errorMessage: () => null,
        hasCompletedLoad: true,
      ));
    } catch (e) {
      if (request != _dashboardRequest) return;
      emit(state.copyWith(
        status: HiringStatus.failure,
        errorMessage: () => _messageFor(e),
        hasCompletedLoad: true,
      ));
    }
  }

  Future<void> _onFiltersChanged(
    HiringFiltersChanged event,
    Emitter<HiringState> emit,
  ) async {
    emit(state.copyWith(status: HiringStatus.loading, filters: event.filters));
    final request = ++_dashboardRequest;
    try {
      final dashboard = await _getHiringDashboard(event.filters);
      if (request != _dashboardRequest) return;
      emit(state.copyWith(
        status: HiringStatus.success,
        dashboard: dashboard,
        errorMessage: () => null,
        hasCompletedLoad: true,
      ));
    } catch (e) {
      if (request != _dashboardRequest) return;
      emit(state.copyWith(
        status: HiringStatus.failure,
        errorMessage: () => _messageFor(e),
        hasCompletedLoad: true,
      ));
    }
  }

  Future<void> _onFiltersClearRequested(
    HiringFiltersClearRequested event,
    Emitter<HiringState> emit,
  ) async {
    emit(state.copyWith(
      status: HiringStatus.loading,
      filters: HiringFilterParams.empty,
    ));
    final request = ++_dashboardRequest;
    try {
      final dashboard = await _getHiringDashboard(HiringFilterParams.empty);
      if (request != _dashboardRequest) return;
      emit(state.copyWith(
        status: HiringStatus.success,
        dashboard: dashboard,
        errorMessage: () => null,
        hasCompletedLoad: true,
      ));
    } catch (e) {
      if (request != _dashboardRequest) return;
      emit(state.copyWith(
        status: HiringStatus.failure,
        errorMessage: () => _messageFor(e),
        hasCompletedLoad: true,
      ));
    }
  }

  Future<void> _onRefreshRequested(
    HiringRefreshRequested event,
    Emitter<HiringState> emit,
  ) async {
    final request = ++_dashboardRequest;
    try {
      final results = await Future.wait<HiringDashboardModel>([
        _getHiringDashboard(state.filters),
        _getHiringDashboard(HiringFilterParams.empty),
      ]);
      if (request != _dashboardRequest) return;
      emit(state.copyWith(
        status: HiringStatus.success,
        dashboard: results[0],
        allJobPipelines: results[1].perJobPipelines,
        errorMessage: () => null,
        hasCompletedLoad: true,
      ));
    } catch (e) {
      if (request != _dashboardRequest) return;
      emit(state.copyWith(
        status: HiringStatus.failure,
        errorMessage: () => _messageFor(e),
        hasCompletedLoad: true,
      ));
    }
  }
}
