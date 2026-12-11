import 'package:dartz/dartz.dart';

import 'package:employeeos/core/error/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';

class RefreshMessagesUseCase {
  final ChatRepository repository;

  RefreshMessagesUseCase(this.repository);

  /// The current state of these messages (database ids) of the conversation.
  Future<Either<Failure, List<ChatMessage>>> call({
    required String conversationId,
    required List<String> messageIds,
  }) {
    return repository.getMessagesByIds(
        conversationId: conversationId, messageIds: messageIds);
  }
}
