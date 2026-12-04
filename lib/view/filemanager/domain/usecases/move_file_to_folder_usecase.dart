import 'package:employeeos/view/filemanager/domain/repositories/filemanager_repository.dart';

class MoveFileToFolderUsecase {
  final FilemanagerRepository repository;

  const MoveFileToFolderUsecase(this.repository);

  Future<void> call(String fileId, String folderId) =>
      repository.moveFileToFolder(fileId, folderId);
}
