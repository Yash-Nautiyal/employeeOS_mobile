import 'package:employeeos/view/kanban/domain/index.dart';

class FetchAssigneeUsersUseCase {
  final KanbanRepository _repository;
  const FetchAssigneeUsersUseCase(this._repository);

  Future<List<KanbanAssignee>> call() {
    return _repository.fetchUsersForAssignees();
  }
}
