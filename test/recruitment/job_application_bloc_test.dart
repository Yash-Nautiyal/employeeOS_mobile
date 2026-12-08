import 'dart:async';

import 'package:employeeos/view/recruitment/domain/index.dart';
import 'package:employeeos/view/recruitment/presentation/bloc/job_application/job_application_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

JobApplication app(String id, {String status = 'pending'}) => JobApplication(
      id: id,
      jobId: 'j',
      jobTitle: 'T',
      fullName: id,
      email: '',
      phone: '',
      status: status,
      appliedOn: DateTime(2026),
      resumeUrl: '',
    );

/// In-memory server: [all] filtered by status/search, paginated.
class _Repo implements JobApplicationRepository {
  List<JobApplication> all = List.generate(25, (i) => app('a$i'));
  final pageCalls = <JobApplicationsListQuery>[];
  final gates = <String, Completer<void>>{};
  bool failPages = false;

  @override
  Future<JobApplicationsListResult> getApplicationsPage(
      JobApplicationsListQuery q) async {
    pageCalls.add(q);
    final gate = gates['${q.searchQuery}#${q.page}'];
    if (gate != null) await gate.future;
    if (failPages) throw Exception('server down');
    final filtered = all
        .where((a) => q.applicationStatus.isEmpty || a.status == q.applicationStatus)
        .where((a) => a.fullName.contains(q.searchQuery))
        .toList();
    final start = (q.page - 1) * q.pageSize;
    return JobApplicationsListResult(
      items: filtered.skip(start).take(q.pageSize).toList(),
      totalCount: filtered.length,
    );
  }

  @override
  Future<JobApplication?> reject(String id) async {
    all = [for (final a in all) a.id == id ? app(id, status: 'rejected') : a];
    return null;
  }

  @override
  Future<JobApplication?> shortlist(String id) async {
    all = [for (final a in all) a.id == id ? app(id, status: 'shortlisted') : a];
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

void main() {
  late _Repo repo;
  late JobApplicationBloc bloc;
  late List<JobApplicationState> emitted;

  Future<void> settle() => pumpEventQueue();
  JobApplicationsLoaded loaded() => bloc.state as JobApplicationsLoaded;
  List<String> shownIds() => loaded().applications.map((a) => a.id).toList();

  setUp(() {
    repo = _Repo();
    bloc = JobApplicationBloc(
      getJobApplicationsListPageUseCase: GetJobApplicationsListPageUseCase(repo),
      shortlistJobApplicationUseCase: ShortlistJobApplicationUseCase(repo),
      rejectJobApplicationUseCase: RejectJobApplicationUseCase(repo),
    );
    emitted = [];
    bloc.stream.listen(emitted.add);
  });

  tearDown(() => bloc.close());

  test('revisiting a page uses cache, no extra request', () async {
    bloc.add(const JobApplicationsListFetchRequested(JobApplicationsListQuery()));
    await settle();
    bloc.add(const JobApplicationsPageSelected(2));
    await settle();
    bloc.add(const JobApplicationsPageSelected(1));
    await settle();
    expect(repo.pageCalls.map((q) => q.page), [1, 2]);
    expect(shownIds().first, 'a0');
  });

  test('page failure keeps current page visible and shows error', () async {
    bloc.add(const JobApplicationsListFetchRequested(JobApplicationsListQuery()));
    await settle();
    repo.failPages = true;
    bloc.add(const JobApplicationsPageSelected(2));
    await settle();
    expect(emitted.whereType<JobApplicationError>(), hasLength(1));
    expect(loaded().query.page, 1);
    expect(loaded().isLoadingPage, isFalse);
  });

  test('stale response from an older filter is ignored and not cached',
      () async {
    repo.gates['a1#1'] = Completer();
    bloc.add(const JobApplicationsListFetchRequested(
        JobApplicationsListQuery(searchQuery: 'a1')));
    await settle();
    bloc.add(const JobApplicationsListFetchRequested(
        JobApplicationsListQuery(searchQuery: 'a2')));
    await settle();
    repo.gates.remove('a1#1')!.complete();
    await settle();
    expect(loaded().query.searchQuery, 'a2');
    expect(shownIds(), everyElement(contains('a2')));

    // Page 1 of the a2 filter must not have been overwritten in the cache.
    bloc.add(const JobApplicationsPageSelected(2));
    await settle();
    bloc.add(const JobApplicationsPageSelected(1));
    await settle();
    expect(shownIds(), everyElement(contains('a2')));
  });

  test('rapid page clicks end on the last page clicked', () async {
    bloc.add(const JobApplicationsListFetchRequested(JobApplicationsListQuery()));
    await settle();
    repo.gates['#2'] = Completer();
    bloc.add(const JobApplicationsPageSelected(2));
    await settle();
    bloc.add(const JobApplicationsPageSelected(3));
    await settle();
    repo.gates.remove('#2')!.complete();
    await settle();
    expect(loaded().query.page, 3);
    expect(shownIds().first, 'a20');
  });

  test('rejecting refetches current page with fresh data', () async {
    bloc.add(const JobApplicationsListFetchRequested(
        JobApplicationsListQuery(applicationStatus: 'pending')));
    await settle();
    bloc.add(const JobApplicationRejectRequested('a0'));
    await settle();
    expect(shownIds().first, 'a1');
    expect(loaded().totalCount, 24);
  });

  test('rejecting the only item on the last page moves to previous page',
      () async {
    bloc.add(const JobApplicationsListFetchRequested(
        JobApplicationsListQuery(applicationStatus: 'pending')));
    await settle();
    bloc.add(const JobApplicationsPageSelected(3));
    await settle();
    expect(shownIds(), ['a20', 'a21', 'a22', 'a23', 'a24']);
    for (final id in ['a20', 'a21', 'a22', 'a23', 'a24']) {
      bloc.add(JobApplicationShortlistRequested(id));
      await settle();
    }
    expect(loaded().query.page, 2);
    expect(shownIds(), hasLength(10));
  });
}
