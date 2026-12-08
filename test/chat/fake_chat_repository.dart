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
  final threads = <String, StreamController<Either<Failure, Conversation>>>{};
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
  Stream<Either<Failure, Conversation>> listenToMessages(String id) =>
      (threads[id] = StreamController()).stream;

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
