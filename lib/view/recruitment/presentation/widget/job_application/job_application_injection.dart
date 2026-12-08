import 'package:employeeos/view/recruitment/data/index.dart';
import 'package:employeeos/view/recruitment/domain/index.dart';
import 'package:employeeos/view/recruitment/presentation/bloc/job_application/job_application_bloc.dart';

class JobApplicationInjection {
  JobApplicationInjection._();

  static JobApplicationRepository? _repository;

  static JobApplicationRepository get repository {
    return _repository ??=
        JobApplicationRepositoryImpl(JobApplicationRemoteDatasource());
  }

  static JobApplicationBloc createBloc({JobApplicationRepository? repository}) {
    final repo = repository ?? JobApplicationInjection.repository;
    return JobApplicationBloc(
      getJobApplicationsListPageUseCase:
          GetJobApplicationsListPageUseCase(repo),
      shortlistJobApplicationUseCase: ShortlistJobApplicationUseCase(repo),
      rejectJobApplicationUseCase: RejectJobApplicationUseCase(repo),
    );
  }
}
