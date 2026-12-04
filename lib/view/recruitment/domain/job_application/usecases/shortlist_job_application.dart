import 'package:employeeos/view/recruitment/domain/index.dart';

class ShortlistJobApplicationUseCase {
  final JobApplicationRepository repository;

  const ShortlistJobApplicationUseCase(this.repository);

  Future<JobApplication?> call(String applicationId) {
    return repository.shortlist(applicationId);
  }
}
