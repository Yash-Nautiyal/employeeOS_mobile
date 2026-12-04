import 'package:employeeos/view/recruitment/domain/index.dart';

abstract class InterviewSchedulingRepository {
  Future<List<InterviewCandidate>> fetchCandidates();

  Future<InterviewBatchMutationResult> scheduleInterviews(
    Set<String> applicationIds,
    InterviewRound round,
    InterviewScheduleDetails details,
  );

  Future<InterviewBatchMutationResult> selectAfterInterview(
    Set<String> ids,
    InterviewRound round,
  );

  Future<InterviewBatchMutationResult> rejectInterviews(
    Set<String> ids,
    InterviewRound fromRound,
  );

  Future<InterviewBatchMutationResult> onboardFromSelected(Set<String> ids);

  Future<InterviewBatchMutationResult> flushOnboardingToEmployees(
    Set<String> ids,
  );
}
