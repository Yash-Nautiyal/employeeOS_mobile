import 'package:dartz/dartz.dart';

import 'package:employeeos/core/error/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';

class GetAvailableUsersUseCase {
  final ChatRepository repository;

  GetAvailableUsersUseCase(this.repository);

  Future<Either<Failure, List<Participant>>> call(String currentUserId) {
    return repository.getAvailableUsers(currentUserId);
  }
}
