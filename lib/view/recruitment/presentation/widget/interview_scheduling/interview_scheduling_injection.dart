import 'package:employeeos/view/recruitment/data/index.dart';
import 'package:employeeos/view/recruitment/domain/index.dart';
import 'package:employeeos/view/recruitment/presentation/bloc/interview_scheduling/interview_scheduling_bloc.dart';

/// Wires interview scheduling data layer (Supabase) for the presentation tree.
class InterviewSchedulingInjection {
  InterviewSchedulingInjection._();

  static InterviewSchedulingBloc createBloc() {
    final remote = InterviewSchedulingRemoteDatasource();
    final repository = InterviewSchedulingRepositoryImpl(remote);
    return InterviewSchedulingBloc(
      getInterviewCandidatesUseCase: GetInterviewCandidatesUseCase(repository),
      repository: repository,
    );
  }
}
