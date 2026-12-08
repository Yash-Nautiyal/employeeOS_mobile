import 'package:employeeos/view/recruitment/domain/index.dart';

class GetJobApplicationsPage {
  const GetJobApplicationsPage(this.repository);

  final JobPostingRepository repository;

  Future<JobApplicationsPage> call({
    required String jobBusinessId,
    required int offset,
    required int limit,
    required bool sortAscendingByAppliedOn,
  }) {
    return repository.getJobApplicationsPage(
      jobBusinessId: jobBusinessId,
      offset: offset,
      limit: limit,
      sortAscendingByAppliedOn: sortAscendingByAppliedOn,
    );
  }
}
