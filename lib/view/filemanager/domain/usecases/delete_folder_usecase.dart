import 'package:employeeos/view/filemanager/domain/repositories/filemanager_repository.dart';

class DeleteFolderUsecase {
  final FilemanagerRepository repository;

  const DeleteFolderUsecase(this.repository);

  Future<void> call(String folderId) => repository.deleteFolder(folderId);
}
