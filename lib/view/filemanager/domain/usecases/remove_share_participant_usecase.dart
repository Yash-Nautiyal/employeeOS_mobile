import 'package:employeeos/view/filemanager/domain/repositories/filemanager_repository.dart';

class RemoveShareParticipantUsecase {
  final FilemanagerRepository repository;

  const RemoveShareParticipantUsecase(this.repository);

  Future<void> call(String fileId, String userId) =>
      repository.removeShareParticipant(fileId, userId);
}
