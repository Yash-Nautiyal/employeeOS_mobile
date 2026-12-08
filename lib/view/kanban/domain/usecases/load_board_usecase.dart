import 'package:employeeos/view/kanban/domain/index.dart';

class LoadBoardUseCase {
  final KanbanRepository _repository;
  const LoadBoardUseCase(this._repository);

  Future<List<KanbanColumn>> call() => _repository.loadBoard();
}
