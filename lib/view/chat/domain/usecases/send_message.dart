import 'dart:io';

import 'package:dartz/dartz.dart';

import 'package:employeeos/core/error/index.dart';
import 'package:employeeos/view/chat/domain/repositories/chat_repository.dart';

class SendMessageUseCase {
  final ChatRepository repository;

  SendMessageUseCase(this.repository);

  Future<Either<Failure, void>> call({
    required String conversationId,
    required String authorId,
    String? text,
    String? replyTo,
    List<File>? attachments,
  }) {
    return repository.sendMessage(
      conversationId: conversationId,
      authorId: authorId,
      text: text,
      replyTo: replyTo,
      attachments: attachments,
    );
  }
}
