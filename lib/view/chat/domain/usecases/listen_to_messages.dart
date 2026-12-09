import 'package:dartz/dartz.dart';

import 'package:employeeos/core/error/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';

class ListenToMessagesUseCase {
  final ChatRepository repository;

  ListenToMessagesUseCase(this.repository);

  Stream<Either<Failure, Conversation>> call(String conversationId) {
    return repository.listenToMessages(conversationId);
  }
}
