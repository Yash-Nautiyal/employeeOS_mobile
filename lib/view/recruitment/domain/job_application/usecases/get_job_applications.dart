import 'package:employeeos/view/recruitment/domain/index.dart';

class GetJobApplicationsUseCase {
  final JobApplicationRepository repository;

  const GetJobApplicationsUseCase(this.repository);

  Future<List<JobApplication>> call({String? jobId}) {
    return repository.getApplications(jobId: jobId);
  }
}
