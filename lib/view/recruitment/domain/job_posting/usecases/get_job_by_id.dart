import 'package:employeeos/view/recruitment/domain/index.dart';

class GetJobById {
  final JobPostingRepository repository;

  const GetJobById(this.repository);

  Future<JobPosting?> call(String id) {
    return repository.getJobById(id);
  }
}
