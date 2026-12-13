import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:employeeos/core/error/failures.dart';
import 'package:employeeos/view/chat/domain/index.dart';

Participant person(String id) => Participant(
    id: id, name: id, avatarUrl: '', status: ParticipantStatus.online);

Conversation conv(String id,
        {List<Participant> participants = const [],
        ConversationType type = ConversationType.oneToOne}) =>
    Conversation(
        id: id, participants: participants, messages: const [], type: type);

class FakeChatRepository implements ChatRepository {
  final inbox = StreamController<Either<Failure, List<Conversation>>>();
  final threads = <String, StreamController<Either<Failure, ThreadUpdate>>>{};

  /// What getOlderMessages answers, and the cursors it was asked with.
  Either<Failure, MessagePage> olderResult =
      const Right(MessagePage(messages: [], hasMore: false));
  final olderBefore = <String>[];

  /// What getMessagesByIds answers, and the ids it was asked for.
  Either<Failure, List<ChatMessage>> byIdsResult = const Right([]);
  final refreshed = <List<String>>[];
  final markedRead = <String>[];
  Either<Failure, void> sendResult = const Right(null);
  Either<Failure, String> createResult = const Right('new-id');
  final reactions = <String>[];
  final created = <List<String>>[];
  int usersCalls = 0;

  @override
  Stream<Either<Failure, List<Conversation>>> listenToConversations(
          String userId) =>
      inbox.stream;

  @override
  Stream<Either<Failure, ThreadUpdate>> listenToMessages(String id) =>
      (threads[id] = StreamController()).stream;

  @override
  Future<Either<Failure, MessagePage>> getOlderMessages(
      {required String conversationId, required ChatMessage before}) async {
    olderBefore.add(before.dbId);
    return olderResult;
  }

  @override
  Future<Either<Failure, List<ChatMessage>>> getMessagesByIds(
      {required String conversationId,
      required List<String> messageIds}) async {
    refreshed.add(messageIds);
    return byIdsResult;
  }

  @override
  Future<Either<Failure, void>> markConversationAsRead(
      {required String conversationId, required String userId}) async {
    markedRead.add(conversationId);
    return const Right(null);
  }

  @override
  Future<Either<Failure, void>> sendMessage(
          {required String conversationId,
          required String authorId,
          String? text,
          String? replyTo,
          List<File>? attachments}) async =>
      sendResult;

  @override
  Future<Either<Failure, String>> createConversation(
          {required List<String> participantIds,
          required String authorId,
          String? firstMessageText,
          List<File>? attachments,
          bool isGroup = false,
          String? groupName}) =>
      _create(participantIds);

  Future<Either<Failure, String>> _create(List<String> ids) async {
    created.add(ids);
    return createResult;
  }

  @override
  Future<Either<Failure, void>> addReaction(
      {required String conversationId,
      required String messageId,
      required String emoji,
      required String userId}) async {
    reactions.add('$messageId:$emoji');
    return const Right(null);
  }

  @override
  Future<Either<Failure, List<Participant>>> getAvailableUsers(
      String currentUserId) async {
    usersCalls++;
    return Right([
      Participant(
          id: 'u2', name: 'B', avatarUrl: '', status: ParticipantStatus.online)
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
