import 'package:employeeos/view/kanban/domain/index.dart';

class UploadTaskAttachmentsUseCase {
  final KanbanRepository _repository;
  const UploadTaskAttachmentsUseCase(this._repository);

  Future<List<KanbanAttachment>> call({
    required String taskId,
    required List<KanbanUploadFile> files,
  }) {
    return _repository.uploadAttachments(
      taskId: taskId,
      files: files,
    );
  }
}
