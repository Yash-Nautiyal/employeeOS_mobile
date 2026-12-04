import 'package:employeeos/view/filemanager/domain/repositories/filemanager_repository.dart';

class DeleteFileUsecase {
  final FilemanagerRepository repository;

  const DeleteFileUsecase(this.repository);

  Future<void> call(String fileId) => repository.deleteFile(fileId);
}
