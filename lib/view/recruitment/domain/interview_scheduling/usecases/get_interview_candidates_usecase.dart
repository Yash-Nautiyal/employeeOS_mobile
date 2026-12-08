import 'package:employeeos/view/recruitment/domain/index.dart';

class GetInterviewCandidatesUseCase {
  final InterviewSchedulingRepository repository;

  const GetInterviewCandidatesUseCase(this.repository);

  Future<List<InterviewCandidate>> call() {
    return repository.fetchCandidates();
  }
}
