import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart';

import 'package:employeeos/core/error/index.dart';
import 'package:employeeos/view/chat/data/datasources/chat_remote_datasource.dart';
import 'package:employeeos/view/chat/domain/index.dart';

class ChatRepositoryImpl implements ChatRepository {
  final ChatRemoteDataSource remoteDataSource;

  ChatRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, List<Conversation>>> getConversations(
      String userId) async {
    try {
      final conversations = await remoteDataSource.getConversations(userId);
      return Right(conversations);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Stream<Either<Failure, List<Conversation>>> listenToConversations(
      String userId) {
    return _either(remoteDataSource.listenToConversations(userId));
  }

  @override
  Future<Either<Failure, Conversation>> getConversationById(String id) async {
    try {
      final conversation = await remoteDataSource.getConversationById(id);
      return Right(conversation);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Stream<Either<Failure, ThreadUpdate>> listenToMessages(
      String conversationId) {
    return _either(remoteDataSource.listenToMessages(conversationId));
  }

  @override
  Future<Either<Failure, MessagePage>> getOlderMessages({
    required String conversationId,
    required ChatMessage before,
  }) async {
    try {
      return Right(await remoteDataSource.getMessagesPage(
        conversationId,
        beforeCreatedAt: before.createdAt,
        beforeId: before.dbId,
      ));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<ChatMessage>>> getMessagesByIds({
    required String conversationId,
    required List<String> messageIds,
  }) async {
    try {
      return Right(
          await remoteDataSource.getMessagesByIds(conversationId, messageIds));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, String>> createConversation({
    required List<String> participantIds,
    required String authorId,
    String? firstMessageText,
    List<File>? attachments,
    bool isGroup = false,
    String? groupName,
  }) async {
    try {
      final newConversationId = await remoteDataSource.createConversation(
        participantIds: participantIds,
        authorId: authorId,
        firstMessageText: firstMessageText,
        attachments: attachments,
        isGroup: isGroup,
        groupName: groupName,
      );
      return Right(newConversationId);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> sendMessage({
    required String conversationId,
    required String authorId,
    String? text,
    String? replyTo,
    List<File>? attachments,
  }) async {
    try {
      await remoteDataSource.sendMessage(
        conversationId: conversationId,
        authorId: authorId,
        text: text,
        replyTo: replyTo,
        attachments: attachments,
      );
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> addReaction({
    required String conversationId,
    required String messageId,
    required String emoji,
    required String userId,
  }) async {
    try {
      await remoteDataSource.addReaction(
        conversationId: conversationId,
        messageId: messageId,
        emoji: emoji,
        userId: userId,
      );
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<Participant>>> getAvailableUsers(
      String currentUserId) async {
    try {
      final users = await remoteDataSource.getAvailableUsers(currentUserId);
      return Right(users);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> markConversationAsRead({
    required String conversationId,
    required String userId,
  }) async {
    try {
      await remoteDataSource.markConversationAsRead(conversationId, userId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  /// Data as Right, errors as Left, and the stream stays open.
  /// (`handleError` would drop the error, so a failure never reached the UI.)
  Stream<Either<Failure, T>> _either<T>(Stream<T> source) => source
      // map first: the source is often a subtype stream (Stream<…Model>),
      // which a transformer typed on T would reject at runtime.
      .map<Either<Failure, T>>((data) => Right(data))
      .transform(StreamTransformer.fromHandlers(
        handleError: (error, _, sink) =>
            sink.add(Left(ServerFailure(message: error.toString()))),
      ));
}
