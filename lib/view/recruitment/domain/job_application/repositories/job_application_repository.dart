import 'package:employeeos/view/recruitment/domain/index.dart';

abstract class JobApplicationRepository {
  Future<List<JobApplication>> getApplications({String? jobId});

  Future<JobApplicationsListResult> getApplicationsPage(
    JobApplicationsListQuery query,
  );

  Future<JobApplication?> shortlist(String applicationId);

  Future<JobApplication?> reject(String applicationId);
}
