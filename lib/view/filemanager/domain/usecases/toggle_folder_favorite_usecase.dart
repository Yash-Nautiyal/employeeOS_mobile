import 'package:employeeos/view/filemanager/domain/repositories/filemanager_repository.dart';

class ToggleFolderFavoriteUsecase {
  final FilemanagerRepository repository;

  const ToggleFolderFavoriteUsecase(this.repository);

  Future<void> call(String folderId, bool currentlyFavorited) =>
      repository.toggleFavoriteFolder(folderId, currentlyFavorited);
}
