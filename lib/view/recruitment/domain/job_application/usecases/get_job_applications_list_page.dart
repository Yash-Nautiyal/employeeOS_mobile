import 'package:employeeos/view/recruitment/domain/index.dart';

class GetJobApplicationsListPageUseCase {
  final JobApplicationRepository repository;

  const GetJobApplicationsListPageUseCase(this.repository);

  Future<JobApplicationsListResult> call(JobApplicationsListQuery query) {
    return repository.getApplicationsPage(query);
  }
}
