import 'package:dartz/dartz.dart';

import 'package:employeeos/core/error/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';

class GetOlderMessagesUseCase {
  final ChatRepository repository;

  GetOlderMessagesUseCase(this.repository);

  /// The page of messages just before [before].
  Future<Either<Failure, MessagePage>> call({
    required String conversationId,
    required ChatMessage before,
  }) {
    return repository.getOlderMessages(
        conversationId: conversationId, before: before);
  }
}
