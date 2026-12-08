import 'package:employeeos/view/recruitment/domain/index.dart';

class UpdateJob {
  final JobPostingRepository repository;
  const UpdateJob(this.repository);

  Future<void> call(JobPosting job) {
    return repository.updateJob(job);
  }
}
