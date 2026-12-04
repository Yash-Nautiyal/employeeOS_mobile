import 'package:employeeos/view/recruitment/domain/index.dart';

class GetAllJobs {
  final JobPostingRepository repository;

  const GetAllJobs(this.repository);

  Future<List<JobPosting>> call() {
    return repository.getAllJobs();
  }
}