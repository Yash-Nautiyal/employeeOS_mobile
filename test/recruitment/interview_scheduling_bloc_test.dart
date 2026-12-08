import 'dart:async';

import 'package:employeeos/view/recruitment/domain/interview_scheduling/entities/interview_batch_mutation_result.dart';
import 'package:employeeos/view/recruitment/domain/interview_scheduling/entities/interview_candidate.dart';
import 'package:employeeos/view/recruitment/domain/interview_scheduling/entities/interview_enums.dart';
import 'package:employeeos/view/recruitment/domain/interview_scheduling/entities/interview_schedule_details.dart';
import 'package:employeeos/view/recruitment/domain/interview_scheduling/repositories/interview_scheduling_repository.dart';
import 'package:employeeos/view/recruitment/domain/interview_scheduling/usecases/get_interview_candidates_usecase.dart';
import 'package:employeeos/view/recruitment/presentation/bloc/interview_scheduling/interview_scheduling_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

InterviewCandidate cand(
  String id, {
  InterviewRound round = InterviewRound.telephone,
  String status = 'pending',
  String job = 'j1',
  String interviewer = '',
  DateTime? on,
}) =>
    InterviewCandidate(
      id: id,
      name: 'Name $id',
      email: '',
      jobTitle: 'Job $job',
      applicationDate: DateTime(2026),
      interviewDate: on ?? DateTime(2026, 3, 1),
      jobId: job,
      interviewer: interviewer,
      status: status,
      pipelineRound: round,
    );

/// Fake backend that actually moves candidates between rounds.
class _Repo implements InterviewSchedulingRepository {
  List<InterviewCandidate> data = [];
  Completer<void>? gate;
  Object? throwOnMutation;
  Set<String> failIds = {};

  Future<InterviewBatchMutationResult> _mutate(Set<String> ids,
      InterviewCandidate Function(InterviewCandidate) change) async {
    if (gate != null) await gate!.future;
    if (throwOnMutation != null) throw throwOnMutation!;
    final ok = ids.difference(failIds).toList();
    data = [for (final c in data) ok.contains(c.id) ? change(c) : c];
    return InterviewBatchMutationResult(
      succeededApplicationIds: ok,
      failures: [
        for (final id in ids.intersection(failIds))
          InterviewBatchFailure(applicationId: id, message: 'No slot for $id')
      ],
    );
  }

  @override
  Future<List<InterviewCandidate>> fetchCandidates() async => data;

  @override
  Future<InterviewBatchMutationResult> scheduleInterviews(Set<String> ids,
          InterviewRound round, InterviewScheduleDetails details) =>
      _mutate(ids, (c) => cand(c.id, round: round, status: 'scheduled'));

  @override
  Future<InterviewBatchMutationResult> selectAfterInterview(
          Set<String> ids, InterviewRound round) =>
      _mutate(ids, (c) => cand(c.id, round: InterviewRound.technical));

  @override
  Future<InterviewBatchMutationResult> rejectInterviews(
          Set<String> ids, InterviewRound fromRound) =>
      _mutate(ids, (c) => cand(c.id, round: InterviewRound.rejected));

  @override
  Future<InterviewBatchMutationResult> onboardFromSelected(Set<String> ids) =>
      _mutate(ids, (c) => cand(c.id, round: InterviewRound.onboarding));

  @override
  Future<InterviewBatchMutationResult> flushOnboardingToEmployees(
          Set<String> ids) =>
      _mutate(ids, (c) => c);
}

final _details = InterviewScheduleDetails(
    scheduleStart: DateTime(2026, 4, 1, 10),
    interviewerLabel: 'I',
    assignedByLabel: 'A');

void main() {
  late _Repo repo;
  late InterviewSchedulingBloc bloc;
  late List<InterviewSchedulingState> emitted;

  Future<void> settle() => pumpEventQueue();
  InterviewSchedulingReady ready() => bloc.state as InterviewSchedulingReady;
  List<String> visible() => ready().filteredCandidates.map((c) => c.id).toList();
  List<String> toasts() => emitted
      .whereType<InterviewSchedulingError>()
      .map((e) => e.message)
      .toList();

  setUp(() async {
    repo = _Repo()
      ..data = [
        cand('c1'),
        cand('c2', job: 'j2'),
        cand('c3', status: 'scheduled', interviewer: 'Ravi'),
        cand('c4', round: InterviewRound.selected),
      ];
    bloc = InterviewSchedulingBloc(
      getInterviewCandidatesUseCase: GetInterviewCandidatesUseCase(repo),
      repository: repo,
    );
    emitted = [];
    bloc.stream.listen(emitted.add);
    bloc.add(InterviewSchedulingStarted());
    await settle();
  });

  tearDown(() => bloc.close());

  test('eligible tab hides scheduled candidates of the round', () {
    expect(visible(), ['c1', 'c2']);
  });

  test('scheduling moves to scheduled tab and clears selection', () async {
    bloc.add(const InterviewSelectionChanged({'c1'}));
    bloc.add(InterviewScheduleSubmitted(const {'c1'}, _details));
    await settle();
    expect(ready().activeTab, InterviewCandidateTab.scheduled);
    expect(visible(), ['c1', 'c3']);
    expect(ready().selectedIds, isEmpty);
  });

  test('partial batch failure shows count toast', () async {
    repo.failIds = {'c2'};
    bloc.add(InterviewScheduleSubmitted(const {'c1', 'c2'}, _details));
    await settle();
    expect(toasts().single, '1 succeeded, 1 could not be scheduled. No slot for c2');
  });

  test('total failure keeps tab and uses server message', () async {
    repo.failIds = {'c1'};
    bloc.add(InterviewScheduleSubmitted(const {'c1'}, _details));
    await settle();
    expect(ready().activeTab, InterviewCandidateTab.eligible);
    expect(toasts().single, 'No slot for c1');
  });

  test('network error during mutation shows toast and keeps the list',
      () async {
    repo.throwOnMutation = Exception('socket closed');
    bloc.add(const InterviewRejectSubmitted({'c1'}));
    await settle();
    expect(toasts(), hasLength(1));
    expect(toasts().single, contains('socket closed'));
    expect(visible(), ['c1', 'c2']);
  });

  test('search typed during a slow mutation is kept after refresh', () async {
    repo.gate = Completer();
    bloc.add(const InterviewRejectSubmitted({'c1'}));
    await settle();
    bloc.add(const InterviewSearchChanged('j2'));
    await settle();
    repo.gate!.complete();
    await settle();
    expect(ready().searchQuery, 'j2');
    expect(visible(), ['c2']);
  });

  test('select is only allowed from the scheduled tab', () async {
    bloc.add(const InterviewSelectSubmitted({'c1'}));
    await settle();
    expect(repo.data.first.pipelineRound, InterviewRound.telephone);
  });

  test('onboard only from the selected round', () async {
    bloc.add(const InterviewOnboardSubmitted({'c4'}));
    await settle();
    expect(repo.data.last.pipelineRound, InterviewRound.selected);
    bloc.add(const InterviewRoundChanged(InterviewRound.selected));
    bloc.add(const InterviewOnboardSubmitted({'c4'}));
    await settle();
    expect(repo.data.last.pipelineRound, InterviewRound.onboarding);
  });

  test('changing filters drops selections that are no longer visible',
      () async {
    bloc.add(const InterviewSelectionChanged({'c1', 'c2'}));
    bloc.add(const InterviewFiltersApplied(
        job: 'j2', interviewer: kAllInterviewers, status: kAllStatus, range: null));
    await settle();
    expect(visible(), ['c2']);
    expect(ready().selectedIds, {'c2'});
  });

  test('date range includes interviews later on the end day', () async {
    repo.data = [cand('late', on: DateTime(2026, 3, 10, 15))];
    bloc.add(InterviewSchedulingStarted());
    await settle();
    bloc.add(InterviewFiltersApplied(
        job: kAllJobs,
        interviewer: kAllInterviewers,
        status: kAllStatus,
        range: DateTimeRange(
            start: DateTime(2026, 3, 1), end: DateTime(2026, 3, 10))));
    await settle();
    expect(visible(), ['late']);
  });

}
