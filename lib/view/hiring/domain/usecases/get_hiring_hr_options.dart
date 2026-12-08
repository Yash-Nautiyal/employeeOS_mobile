import 'package:employeeos/view/hiring/domain/index.dart';

class GetHiringHrOptions {
  const GetHiringHrOptions(this.repository);

  final HiringRepository repository;

  Future<List<HrOption>> call() {
    return repository.getHrDropdownOptions();
  }
}
