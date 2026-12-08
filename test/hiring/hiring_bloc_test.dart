import 'dart:async';

import 'package:employeeos/view/hiring/domain/entities/hiring_model.dart';
import 'package:employeeos/view/hiring/domain/repositories/hiring_repository.dart';
import 'package:employeeos/view/hiring/domain/usecases/get_hiring_dashboard.dart';
import 'package:employeeos/view/hiring/domain/usecases/get_hiring_hr_options.dart';
import 'package:employeeos/view/hiring/domain/usecases/get_hiring_job_options.dart';
import 'package:employeeos/view/hiring/presentation/bloc/hiring_bloc.dart';
import 'package:employeeos/view/hiring/presentation/bloc/hiring_event.dart';
import 'package:employeeos/view/hiring/presentation/bloc/hiring_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// Dashboard whose total applications encodes which job filter produced it.
HiringDashboardModel dash(int total) => HiringDashboardModel(
      summary: HiringSummary(
          totalApplications: total,
          totalShortlisted: 0,
          totalRejected: 0,
          totalPending: 0,
          totalJobs: 0,
          totalPositions: 0),
      positionsByJob: const [],
      pipelineOverview: PipelineOverview.empty(),
      perJobPipelines: const [],
    );

class _Repo implements HiringRepository {
  final gates = <String?, Completer<void>>{};
  final totals = <String?, int>{null: 100, 'j1': 10, 'j2': 20};
  bool fail = false;

  @override
  Future<HiringDashboardModel> getDashboard(HiringFilterParams f) async {
    final g = gates[f.jobId];
    if (g != null) await g.future;
    if (fail) throw Exception('timeout');
    return dash(totals[f.jobId]!);
  }

  @override
  Future<List<JobOption>> getJobDropdownOptions() async =>
      const [JobOption(id: 'j1', title: 'Dev')];
  @override
  Future<List<HrOption>> getHrDropdownOptions() async => const [];
}

void main() {
  late _Repo repo;
  late HiringBloc bloc;
  Future<void> settle() => pumpEventQueue();
  int shown() => bloc.state.dashboard.summary.totalApplications;

  setUp(() async {
    repo = _Repo();
    bloc = HiringBloc(
      getHiringDashboard: GetHiringDashboard(repo),
      getHiringJobOptions: GetHiringJobOptions(repo),
      getHiringHrOptions: GetHiringHrOptions(repo),
    )..add(const HiringLoadRequested());
    await settle();
  });

  tearDown(() => bloc.close());

  test('slow older filter response does not overwrite newer one', () async {
    repo.gates['j1'] = Completer();
    bloc.add(const HiringFiltersChanged(HiringFilterParams(jobId: 'j1')));
    await settle();
    bloc.add(const HiringFiltersChanged(HiringFilterParams(jobId: 'j2')));
    await settle();
    repo.gates.remove('j1')!.complete();
    await settle();
    expect(bloc.state.filters.jobId, 'j2');
    expect(shown(), 20);
    expect(bloc.state.status, HiringStatus.success);
  });

  test('clear during slow filter wins', () async {
    repo.gates['j1'] = Completer();
    bloc.add(const HiringFiltersChanged(HiringFilterParams(jobId: 'j1')));
    await settle();
    bloc.add(const HiringFiltersClearRequested());
    await settle();
    repo.gates.remove('j1')!.complete();
    await settle();
    expect(bloc.state.filters.jobId, isNull);
    expect(shown(), 100);
  });

  test('stale failure does not flip a newer success to error', () async {
    repo.gates['j1'] = Completer();
    bloc.add(const HiringFiltersChanged(HiringFilterParams(jobId: 'j1')));
    await settle();
    bloc.add(const HiringFiltersChanged(HiringFilterParams(jobId: 'j2')));
    await settle();
    repo.fail = true;
    repo.gates.remove('j1')!.complete();
    await settle();
    expect(bloc.state.status, HiringStatus.success);
    expect(shown(), 20);
  });

}
