import 'package:employeeos/view/recruitment/domain/index.dart';

class AddJob {
  final JobPostingRepository repository;

  const AddJob(this.repository);

  Future<void> call(JobPosting job) {
    return repository.addJob(job);
  }
}
