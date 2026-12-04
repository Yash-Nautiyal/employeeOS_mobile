import 'package:employeeos/view/recruitment/domain/index.dart';
import 'package:employeeos/view/recruitment/presentation/utils/filter/logic/job_application_filter_logic.dart';
import 'package:employeeos/view/recruitment/presentation/utils/filter/logic/job_posting_filter_logic.dart';
import 'package:employeeos/view/recruitment/presentation/utils/job_applications_list_query_mapper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

JobPosting job(String id,
        {String joining = 'immediate',
        bool intern = false,
        DateTime? createdAt,
        String hr = 'Alice'}) =>
    JobPosting(
      id: id,
      title: 'Flutter Dev $id',
      department: 'Eng',
      joiningType: joining,
      isInternship: intern,
      postedByName: hr,
      postedByEmail: '${hr.toLowerCase()}@x.com',
      createdAt: createdAt,
    );

JobApplication app(String id, String jobId, DateTime on,
        {String status = 'pending'}) =>
    JobApplication(
      id: id,
      jobId: jobId,
      jobTitle: 'T',
      fullName: 'Name $id',
      email: '$id@x.com',
      phone: '',
      status: status,
      appliedOn: on,
      resumeUrl: '',
    );

void main() {
  group('applyJobPostingFiltersAndSort', () {
    final jobs = [
      job('1', createdAt: DateTime(2026, 3, 10, 14)),
      job('2', joining: 'Notice Period', intern: true, createdAt: DateTime(2026, 3, 1), hr: 'Bob'),
      job('3', joining: 'flexible', createdAt: DateTime(2026, 2, 1)),
    ];

    List<String> run(JobPostingFilterCriteria c) =>
        applyJobPostingFiltersAndSort(jobs, c).map((j) => j.id).toList();

    test('default sorts latest first',
        () => expect(run(const JobPostingFilterCriteria()), ['1', '2', '3']));
    test('oldest',
        () => expect(run(const JobPostingFilterCriteria(sortBy: 'Oldest')),
            ['3', '2', '1']));
    test('hr filter',
        () => expect(run(const JobPostingFilterCriteria(hrQuery: 'bob')), ['2']));
    test('after-months joining',
        () => expect(run(const JobPostingFilterCriteria(joinAfterMonths: true)),
            ['2', '3']));
    test('internship only',
        () => expect(run(const JobPostingFilterCriteria(jobType: 'Internship')),
            ['2']));
    test('date range includes jobs created during the end day', () {
      expect(
          run(JobPostingFilterCriteria(
              dateRange: DateTimeRange(
                  start: DateTime(2026, 3, 1), end: DateTime(2026, 3, 10)))),
          ['1', '2']);
    });
  });

  group('applyJobApplicationFiltersAndSort', () {
    final jobs = [job('j1'), job('j2', intern: true)];
    final apps = [
      app('a', 'j1', DateTime(2026, 3, 1)),
      app('b', 'j2', DateTime(2026, 3, 5), status: 'Applied'),
      app('c', 'j1', DateTime(2026, 3, 9), status: 'rejected'),
    ];
    List<String> run(JobApplicationFilterCriteria c) =>
        applyJobApplicationFiltersAndSort(apps, c, jobs).map((a) => a.id).toList();

    test('latest first', () => expect(run(const JobApplicationFilterCriteria()), ['c', 'b', 'a']));
    test('pending includes legacy "applied"',
        () => expect(run(const JobApplicationFilterCriteria(applicationStatus: 'pending')),
            ['b', 'a']));
    test('job type uses linked posting',
        () => expect(run(const JobApplicationFilterCriteria(jobType: 'Full-time')),
            ['c', 'a']));
    test('search', () => expect(run(const JobApplicationFilterCriteria(searchQuery: 'name b')), ['b']));
    test('date range is inclusive of end day', () {
      expect(
          run(JobApplicationFilterCriteria(
              dateRange: DateTimeRange(
                  start: DateTime(2026, 3, 5), end: DateTime(2026, 3, 9)))),
          ['c', 'b']);
    });
  });

  test('listQueryFromFilterCriteria makes end exclusive and maps sort', () {
    final q = listQueryFromFilterCriteria(
      JobApplicationFilterCriteria(
        sortBy: 'Oldest',
        dateRange: DateTimeRange(
            start: DateTime(2026, 3, 5, 13), end: DateTime(2026, 3, 9, 7)),
      ),
      page: 2,
    );
    expect(q.dateRangeStart, DateTime(2026, 3, 5));
    expect(q.dateRangeEndExclusive, DateTime(2026, 3, 10));
    expect(q.sortAscending, isTrue);
    expect(q.page, 2);
    expect(q.pageSize, kJobApplicationsPageSize);
  });
}
