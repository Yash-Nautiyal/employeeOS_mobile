import 'package:employeeos/view/filemanager/domain/index.dart';

class FetchUsersUsecase {
  final FilemanagerRepository repository;

  const FetchUsersUsecase(this.repository);

  Future<List<SharedUser>> call() => repository.fetchUsers();
}
