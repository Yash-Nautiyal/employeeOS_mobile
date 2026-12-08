import 'package:dartz/dartz.dart';
import 'package:employeeos/core/error/failures.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_chat_repository.dart';

void main() {
  late FakeChatRepository repo;

  ChatThreadCubit cubit(String id, {Conversation? initial}) => ChatThreadCubit(
        conversationId: id,
        currentUserId: 'me',
        listenToMessages: ListenToMessagesUseCase(repo),
        sendMessage: SendMessageUseCase(repo),
        addReaction: AddReactionUseCase(repo),
        markConversationAsRead: MarkConversationAsReadUseCase(repo),
        initial: initial,
      );

  setUp(() => repo = FakeChatRepository());

  test('start marks read and follows the thread', () async {
    final c = cubit('a')..start();
    expect(c.state.status, ChatThreadStatus.loading);
    await pumpEventQueue();
    expect(repo.markedRead, ['a']);
    repo.threads['a']!.add(Right(conv('a')));
    await pumpEventQueue();
    expect(c.state.status, ChatThreadStatus.loaded);
    expect(c.state.conversation!.id, 'a');
    await c.close();
  });

  test('seeded conversation shows at once', () {
    final c = cubit('a', initial: conv('a'));
    expect(c.state.status, ChatThreadStatus.loaded);
    expect(c.state.conversation!.id, 'a');
    c.close();
  });

  test('failure with nothing loaded is not found', () async {
    final c = cubit('gone')..start();
    repo.threads['gone']!.add(const Left(ServerFailure(message: 'nope')));
    await pumpEventQueue();
    expect(c.state.status, ChatThreadStatus.notFound);
    expect(c.state.lastAction, isNull, reason: 'the screen says it; no toast');
    await c.close();
  });

  test('failure after load keeps the conversation', () async {
    final c = cubit('a', initial: conv('a'))..start();
    repo.threads['a']!.add(const Left(ServerFailure(message: 'blip')));
    await pumpEventQueue();
    expect(c.state.status, ChatThreadStatus.loaded);
    expect(c.state.conversation!.id, 'a');
    await c.close();
  });

  test('updates after close are dropped', () async {
    final c = cubit('a')..start();
    final thread = repo.threads['a']!;
    await c.close();
    thread.add(Right(conv('a')));
    await pumpEventQueue();
    expect(c.state.conversation, isNull);
  });

  test('send failure surfaces error action', () async {
    repo.sendResult = const Left(NetworkFailure(message: 'offline'));
    final c = cubit('a');
    await c.send(text: 'hi');
    expect(c.state.lastAction!.type, UIActionType.error);
    expect(c.state.lastAction!.message, 'offline');
    await c.close();
  });

  test('react sends to the repository', () async {
    final c = cubit('a');
    await c.react(messageId: 'm1', emoji: '👍');
    expect(repo.reactions, ['m1:👍']);
    await c.close();
  });

  group('pending sends', () {
    Conversation withMine(int count) => Conversation(
          id: 'a',
          participants: [person('me'), person('ann')],
          messages: [
            for (var i = 0; i < count; i++)
              TextMessage(
                  id: 'm$i',
                  authorId: 'me',
                  createdAt: DateTime(2026, 1, 1, 0, i),
                  text: 'm$i'),
          ],
          type: ConversationType.oneToOne,
        );

    test('shows at once, goes when the stream delivers it', () async {
      final c = cubit('a', initial: withMine(0))..start();
      final sending = c.send(text: 'hi');
      expect(c.state.pending.single.text, 'hi');
      expect(c.state.pending.single.failed, isFalse);
      await sending;
      // Request done, real message not here yet: still shown.
      expect(c.state.pending, hasLength(1));
      repo.threads['a']!.add(Right(withMine(1)));
      await pumpEventQueue();
      expect(c.state.pending, isEmpty);
      await c.close();
    });

    test('goes at once if the stream was first', () async {
      final c = cubit('a', initial: withMine(0))..start();
      final sending = c.send(text: 'hi');
      repo.threads['a']!.add(Right(withMine(1)));
      await pumpEventQueue();
      await sending;
      expect(c.state.pending, isEmpty);
      await c.close();
    });

    test('failure keeps it as failed; retry sends again', () async {
      repo.sendResult = const Left(NetworkFailure(message: 'offline'));
      final c = cubit('a', initial: withMine(0))..start();
      await c.send(text: 'hi', replyTo: 'r1');
      final failed = c.state.pending.single;
      expect(failed.failed, isTrue);
      expect(failed.replyTo, 'r1');

      repo.sendResult = const Right(null);
      await c.retry(failed.localId);
      expect(c.state.pending.single.failed, isFalse);
      repo.threads['a']!.add(Right(withMine(1)));
      await pumpEventQueue();
      expect(c.state.pending, isEmpty);
      await c.close();
    });

    test('discard drops a failed one', () async {
      repo.sendResult = const Left(NetworkFailure(message: 'offline'));
      final c = cubit('a', initial: withMine(0));
      await c.send(text: 'hi');
      c.discard(c.state.pending.single.localId);
      expect(c.state.pending, isEmpty);
      await c.close();
    });

    test('two in flight settle one at a time', () async {
      final c = cubit('a', initial: withMine(0))..start();
      await c.send(text: 'one');
      await c.send(text: 'two');
      repo.threads['a']!.add(Right(withMine(1)));
      await pumpEventQueue();
      expect(c.state.pending.single.text, 'two');
      repo.threads['a']!.add(Right(withMine(2)));
      await pumpEventQueue();
      expect(c.state.pending, isEmpty);
      await c.close();
    });
  });

  test('a new message from them while open marks it read', () async {
    final c = cubit('a')..start();
    await pumpEventQueue();
    repo.threads['a']!.add(Right(conv('a')));
    await pumpEventQueue();
    expect(repo.markedRead, ['a']);
    repo.threads['a']!.add(Right(Conversation(
      id: 'a',
      participants: [person('me'), person('ann')],
      messages: [
        TextMessage(
            id: 'x', authorId: 'ann', createdAt: DateTime(2026), text: 'yo')
      ],
      type: ConversationType.oneToOne,
    )));
    await pumpEventQueue();
    expect(repo.markedRead, ['a', 'a']);
    await c.close();
  });
}
