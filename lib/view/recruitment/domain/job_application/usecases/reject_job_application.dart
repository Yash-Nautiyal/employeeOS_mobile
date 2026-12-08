import 'package:employeeos/view/recruitment/domain/index.dart';

class RejectJobApplicationUseCase {
  final JobApplicationRepository repository;

  const RejectJobApplicationUseCase(this.repository);

  Future<JobApplication?> call(String applicationId) {
    return repository.reject(applicationId);
  }
}
