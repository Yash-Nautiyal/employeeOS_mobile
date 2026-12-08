import 'package:employeeos/view/filemanager/domain/repositories/filemanager_repository.dart';

class DeleteTagUsecase {
  final FilemanagerRepository repository;

  const DeleteTagUsecase(this.repository);

  Future<void> call(String fileId, String tagName,
          {required bool isPersonal}) =>
      repository.deleteTag(fileId, tagName, isPersonal: isPersonal);
}
