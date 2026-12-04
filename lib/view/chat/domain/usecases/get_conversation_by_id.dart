import 'package:dartz/dartz.dart';

import 'package:employeeos/core/error/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';

class GetConversationByIdUseCase {
  final ChatRepository repository;

  GetConversationByIdUseCase(this.repository);

  Future<Either<Failure, Conversation>> call(String id) {
    return repository.getConversationById(id);
  }
}
