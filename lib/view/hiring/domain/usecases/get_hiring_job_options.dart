import 'package:employeeos/view/hiring/domain/index.dart';

class GetHiringJobOptions {
  const GetHiringJobOptions(this.repository);

  final HiringRepository repository;

  Future<List<JobOption>> call() {
    return repository.getJobDropdownOptions();
  }
}
