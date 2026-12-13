import 'package:dartz/dartz.dart';

import 'package:employeeos/core/error/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';

class ListenToConversationsUseCase {
  final ChatRepository repository;

  ListenToConversationsUseCase(this.repository);

  Stream<Either<Failure, List<Conversation>>> call(String userId) {
    return repository.listenToConversations(userId);
  }
}
