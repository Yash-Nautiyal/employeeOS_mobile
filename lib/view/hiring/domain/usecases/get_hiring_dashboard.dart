import 'package:employeeos/view/hiring/domain/index.dart';

class GetHiringDashboard {
  const GetHiringDashboard(this.repository);

  final HiringRepository repository;

  Future<HiringDashboardModel> call(HiringFilterParams filters) {
    return repository.getDashboard(filters);
  }
}
