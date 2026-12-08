import 'package:employeeos/view/filemanager/domain/repositories/filemanager_repository.dart';

class GetRecentFileIdsUsecase {
  final FilemanagerRepository repository;

  const GetRecentFileIdsUsecase(this.repository);

  Future<List<String>> call() => repository.getRecentFileIds();
}
