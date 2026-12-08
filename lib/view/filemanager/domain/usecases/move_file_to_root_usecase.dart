import 'package:employeeos/view/filemanager/domain/repositories/filemanager_repository.dart';

class MoveFileToRootUsecase {
  final FilemanagerRepository repository;

  const MoveFileToRootUsecase(this.repository);

  Future<void> call(String fileId) => repository.moveFileToRoot(fileId);
}
