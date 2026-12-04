import 'package:employeeos/view/recruitment/domain/job_posting/repositories/job_posting_repository.dart';

class UpdateApplicationsStatus {
  const UpdateApplicationsStatus(this.repository);

  final JobPostingRepository repository;

  Future<void> call({
    required List<String> applicationIds,
    required String status,
    String? currentStage,
  }) {
    return repository.updateApplicationsStatus(
      applicationIds: applicationIds,
      status: status,
      currentStage: currentStage,
    );
  }
}
