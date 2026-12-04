import 'package:employeeos/view/filemanager/domain/repositories/filemanager_repository.dart';

class LogFileActivityUsecase {
  final FilemanagerRepository repository;

  const LogFileActivityUsecase(this.repository);

  Future<void> call(String fileId) => repository.logFileActivity(fileId);
}
