import 'package:employeeos/view/filemanager/domain/index.dart';

class UpdateSharePermissionUsecase {
  final FilemanagerRepository repository;

  const UpdateSharePermissionUsecase(this.repository);

  Future<void> call(String fileId, String userId, UserPermission permission) =>
      repository.updateSharePermission(fileId, userId, permission);
}
