import 'dart:async';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:employeeos/core/error/failures.dart';
import 'package:employeeos/view/chat/domain/entities/conversation.dart';
import 'package:employeeos/view/chat/domain/entities/participant.dart';
import 'package:employeeos/view/chat/domain/repositories/chat_repository.dart';
import 'package:employeeos/view/chat/domain/usecases/add_reaction.dart';
import 'package:employeeos/view/chat/domain/usecases/create_conversation.dart';
import 'package:employeeos/view/chat/domain/usecases/get_available_users.dart';
import 'package:employeeos/view/chat/domain/usecases/listen_to_conversations.dart';
import 'package:employeeos/view/chat/domain/usecases/listen_to_messages.dart';
import 'package:employeeos/view/chat/domain/usecases/mark_conversation_as_read.dart';
import 'package:employeeos/view/chat/domain/usecases/send_message.dart';
import 'package:employeeos/view/chat/presentation/bloc/chat_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

Conversation conv(String id) => Conversation(
    id: id, participants: const [], messages: const [], type: ConversationType.oneToOne);

class _FakeRepo implements ChatRepository {
  final inbox = StreamController<Either<Failure, List<Conversation>>>();
  final threads = <String, StreamController<Either<Failure, Conversation>>>{};
  final markedRead = <String>[];
  Either<Failure, void> sendResult = const Right(null);
  Either<Failure, String> createResult = const Right('new-id');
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
          String? groupName}) async =>
      createResult;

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

void main() {
  late _FakeRepo repo;
  late ChatBloc bloc;

  setUp(() {
    repo = _FakeRepo();
    bloc = ChatBloc(
      listenToConversations: ListenToConversationsUseCase(repo),
      listenToMessages: ListenToMessagesUseCase(repo),
      sendMessage: SendMessageUseCase(repo),
      addReaction: AddReactionUseCase(repo),
      createConversation: CreateConversationUseCase(repo),
      getAvailableUsers: GetAvailableUsersUseCase(repo),
      markConversationAsRead: MarkConversationAsReadUseCase(repo),
    );
  });

  tearDown(() => bloc.close());

  test('inbox stream updates conversations', () async {
    bloc.add(const StartListeningConversationsEvent(userId: 'me'));
    await pumpEventQueue();
    expect(bloc.state.status, ChatStatus.loading);
    repo.inbox.add(Right([conv('a'), conv('b')]));
    await pumpEventQueue();
    expect(bloc.state.status, ChatStatus.loaded);
    expect(bloc.state.conversations.map((c) => c.id), ['a', 'b']);
  });

  test('inbox failure surfaces error action', () async {
    bloc.add(const StartListeningConversationsEvent(userId: 'me'));
    await pumpEventQueue();
    repo.inbox.add(const Left(ServerFailure(message: 'down')));
    await pumpEventQueue();
    expect(bloc.state.status, ChatStatus.error);
    expect(bloc.state.lastAction!.message, 'down');
  });

  test('selecting a conversation marks it read and follows its thread',
      () async {
    bloc.add(const SelectConversationEvent(
        conversationId: 'a', currentUserId: 'me'));
    await pumpEventQueue();
    expect(repo.markedRead, ['a']);
    repo.threads['a']!.add(Right(conv('a')));
    await pumpEventQueue();
    expect(bloc.state.selectedConversation!.id, 'a');
  });

  test('stale thread update from previous conversation is ignored', () async {
    bloc.add(const SelectConversationEvent(
        conversationId: 'a', currentUserId: 'me'));
    await pumpEventQueue();
    final oldThread = repo.threads['a']!;
    // Event from A is queued in the same tick as switching to B.
    oldThread.add(Right(conv('a')));
    bloc.add(const SelectConversationEvent(
        conversationId: 'b', currentUserId: 'me'));
    await pumpEventQueue();
    expect(bloc.state.selectedConversation?.id, isNot('a'));
    repo.threads['b']!.add(Right(conv('b')));
    await pumpEventQueue();
    expect(bloc.state.selectedConversation!.id, 'b');
  });

  test('thread update after clearing selection is ignored', () async {
    bloc.add(const SelectConversationEvent(
        conversationId: 'a', currentUserId: 'me'));
    await pumpEventQueue();
    repo.threads['a']!.add(Right(conv('a')));
    bloc.add(const ClearSelectedConversationEvent());
    await pumpEventQueue();
    expect(bloc.state.selectedConversation, isNull);
  });

  test('send failure surfaces error action', () async {
    repo.sendResult = const Left(NetworkFailure(message: 'offline'));
    bloc.add(const SendMessageEvent(
        conversationId: 'a', authorId: 'me', text: 'hi'));
    await pumpEventQueue();
    expect(bloc.state.lastAction!.type, UIActionType.error);
    expect(bloc.state.lastAction!.message, 'offline');
  });

  test('available users are fetched once', () async {
    bloc.add(const LoadAvailableUsersEvent(currentUserId: 'me'));
    await pumpEventQueue();
    bloc.add(const LoadAvailableUsersEvent(currentUserId: 'me'));
    await pumpEventQueue();
    expect(repo.usersCalls, 1);
    expect(bloc.state.availableUsers, hasLength(1));
  });

}
