import 'package:employeeos/view/filemanager/domain/index.dart';

class FetchFilesUsecase {
  final FilemanagerRepository repository;

  const FetchFilesUsecase(this.repository);

  Future<List<FilemanagerItem>> fetchFoldersFiles() {
    return repository.fetchFiles();
  }
}
