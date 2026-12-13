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
        getOlderMessages: GetOlderMessagesUseCase(repo),
        refreshMessages: RefreshMessagesUseCase(repo),
        sendMessage: SendMessageUseCase(repo),
        addReaction: AddReactionUseCase(repo),
        markConversationAsRead: MarkConversationAsReadUseCase(repo),
        initial: initial,
      );

  /// Message [id] by [author], [minute] minutes after [base].
  final base = DateTime(2026, 1, 1);
  TextMessage msg(String id, int minute,
          {String author = 'ann', List<Reaction>? reactions, DateTime? at}) =>
      TextMessage(
        id: '$id-text',
        authorId: author,
        createdAt: (at ?? base).add(Duration(minutes: minute)),
        text: id,
        reactions: reactions,
      );

  Conversation thread(List<ChatMessage> messages) => Conversation(
        id: 'a',
        participants: [person('me'), person('ann')],
        messages: messages,
        type: ConversationType.oneToOne,
      );

  void push(ThreadUpdate update) => repo.threads['a']!.add(Right(update));

  List<String> ids(ChatThreadCubit c) =>
      [for (final m in c.state.conversation!.messages) m.dbId];

  setUp(() => repo = FakeChatRepository());

  test('start marks read and follows the thread', () async {
    final c = cubit('a')..start();
    expect(c.state.status, ChatThreadStatus.loading);
    await pumpEventQueue();
    expect(repo.markedRead, ['a']);
    push(ThreadSnapshot(conv('a'), hasMore: false));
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
    final stream = repo.threads['a']!;
    await c.close();
    stream.add(Right(ThreadSnapshot(conv('a'), hasMore: false)));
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

  group('paging', () {
    test('the first snapshot replaces the seeded list and sets hasMore',
        () async {
      // The inbox seeds every message it has; the thread shows one page.
      final c = cubit('a', initial: thread([msg('old', 0), msg('m1', 1)]))
        ..start();
      push(ThreadSnapshot(thread([msg('m1', 1)]), hasMore: true));
      await pumpEventQueue();
      expect(ids(c), ['m1']);
      expect(c.state.hasMore, isTrue);
      await c.close();
    });

    test('loadOlder asks before the oldest and prepends the page', () async {
      final c = cubit('a')..start();
      push(ThreadSnapshot(thread([msg('m3', 3), msg('m4', 4)]), hasMore: true));
      await pumpEventQueue();

      repo.olderResult = Right(
          MessagePage(messages: [msg('m1', 1), msg('m2', 2)], hasMore: false));
      final loading = c.loadOlder();
      expect(c.state.loadingOlder, isTrue);
      await loading;

      expect(repo.olderBefore, ['m3']);
      expect(ids(c), ['m1', 'm2', 'm3', 'm4']);
      expect(c.state.hasMore, isFalse);
      expect(c.state.loadingOlder, isFalse);
      await c.close();
    });

    test('loadOlder does nothing without more, or while loading', () async {
      final c = cubit('a')..start();
      push(ThreadSnapshot(thread([msg('m3', 3)]), hasMore: false));
      await pumpEventQueue();
      await c.loadOlder();
      expect(repo.olderBefore, isEmpty);
      await c.close();

      final d = cubit('a')..start();
      push(ThreadSnapshot(thread([msg('m3', 3)]), hasMore: true));
      await pumpEventQueue();
      final first = d.loadOlder();
      final second = d.loadOlder();
      await Future.wait([first, second]);
      expect(repo.olderBefore, ['m3'], reason: 'one request at a time');
      await d.close();
    });

    test('an overlapping page is de-duplicated', () async {
      final c = cubit('a')..start();
      push(ThreadSnapshot(thread([msg('m2', 2), msg('m3', 3)]), hasMore: true));
      await pumpEventQueue();
      repo.olderResult = Right(
          MessagePage(messages: [msg('m1', 1), msg('m2', 2)], hasMore: true));
      await c.loadOlder();
      expect(ids(c), ['m1', 'm2', 'm3']);
      expect(c.state.hasMore, isTrue);
      await c.close();
    });

    test('a failed page toasts and waits before asking again', () async {
      final c = cubit('a')..start();
      push(ThreadSnapshot(thread([msg('m3', 3)]), hasMore: true));
      await pumpEventQueue();
      repo.olderResult = const Left(NetworkFailure(message: 'offline'));
      await c.loadOlder();
      expect(c.state.lastAction!.message, 'offline');
      expect(c.state.loadingOlder, isFalse);
      expect(c.state.hasMore, isTrue);
      await c.loadOlder();
      expect(repo.olderBefore, ['m3'], reason: 'scrolling must not spam');
      await c.close();
    });

    test('a later snapshot merges and keeps older pages', () async {
      final c = cubit('a')..start();
      push(ThreadSnapshot(thread([msg('m3', 3)]), hasMore: true));
      await pumpEventQueue();
      repo.olderResult =
          Right(MessagePage(messages: [msg('m1', 1)], hasMore: false));
      await c.loadOlder();
      // Reconnected: the newest page again, with one missed message.
      push(ThreadSnapshot(thread([msg('m3', 3), msg('m4', 4)]), hasMore: true));
      await pumpEventQueue();
      expect(ids(c), ['m1', 'm3', 'm4']);
      expect(c.state.hasMore, isFalse);
      await c.close();
    });
  });

  group('realtime', () {
    test('a changed message replaces all its parts in place', () async {
      final c = cubit('a')..start();
      final photo = ImageMessage(
          id: 'm2-att-0',
          authorId: 'ann',
          createdAt: base.add(const Duration(minutes: 2)),
          url: 'u',
          name: 'p',
          size: 1);
      push(ThreadSnapshot(thread([msg('m1', 1), msg('m2', 2), msg('m3', 3)]),
          hasMore: false));
      await pumpEventQueue();
      // Its attachment arrived: now two parts, photo first.
      push(MessagesChanged([photo, msg('m2', 2)]));
      await pumpEventQueue();
      expect([for (final m in c.state.conversation!.messages) m.id],
          ['m1-text', 'm2-att-0', 'm2-text', 'm3-text']);
      await c.close();
    });

    test('a new message lands in order; removed ones go', () async {
      final c = cubit('a')..start();
      push(
          ThreadSnapshot(thread([msg('m1', 1), msg('m3', 3)]), hasMore: false));
      await pumpEventQueue();
      push(MessagesChanged([msg('m2', 2)]));
      push(const MessageRemoved('m1'));
      await pumpEventQueue();
      expect(ids(c), ['m2', 'm3']);
      await c.close();
    });

    test('a new message from them while open marks it read', () async {
      final c = cubit('a')..start();
      push(ThreadSnapshot(thread([]), hasMore: false));
      await pumpEventQueue();
      expect(repo.markedRead, ['a']);
      // Inside the window after opening: held, then written once at its end.
      push(MessagesChanged([msg('x', 9)]));
      push(MessagesChanged([msg('y', 10)]));
      await pumpEventQueue();
      expect(repo.markedRead, ['a']);
      await Future<void>.delayed(
          ChatThreadCubit.markReadEvery + const Duration(milliseconds: 50));
      expect(repo.markedRead, ['a', 'a']);
      // An edit to a message already shown is not new.
      await Future<void>.delayed(ChatThreadCubit.markReadEvery);
      push(MessagesChanged([msg('x', 9)]));
      await pumpEventQueue();
      expect(repo.markedRead, ['a', 'a']);
      await c.close();
    });

    test('a reaction on a loaded message refreshes only that message',
        () async {
      final c = cubit('a')..start();
      push(ThreadSnapshot(thread([msg('m1', 1)]), hasMore: false));
      await pumpEventQueue();
      final liked = msg('m1', 1,
          reactions: [Reaction(id: 'r1', userId: 'ann', emoji: '👍')]);
      repo.byIdsResult = Right([liked]);
      push(const ReactionChanged(messageId: 'm1', reactionId: 'r1'));
      await pumpEventQueue();
      expect(repo.refreshed, [
        ['m1']
      ]);
      expect(
          c.state.conversation!.messages.single.reactions.single.emoji, '👍');
      await c.close();
    });

    test('a removed reaction is found by its id', () async {
      final c = cubit('a')..start();
      push(ThreadSnapshot(
          thread([
            msg('m1', 1),
            msg('m2', 2,
                reactions: [Reaction(id: 'r9', userId: 'ann', emoji: '🔥')]),
          ]),
          hasMore: false));
      await pumpEventQueue();
      repo.byIdsResult = Right([msg('m2', 2)]);
      // Deletes carry only the reaction's id.
      push(const ReactionChanged(reactionId: 'r9'));
      await pumpEventQueue();
      expect(repo.refreshed, [
        ['m2']
      ]);
      expect(c.state.conversation!.messages.last.reactions, isEmpty);
      await c.close();
    });

    test('reactions on messages not loaded are ignored', () async {
      final c = cubit('a')..start();
      push(ThreadSnapshot(thread([msg('m1', 1)]), hasMore: false));
      await pumpEventQueue();
      push(const ReactionChanged(messageId: 'elsewhere', reactionId: 'r2'));
      await pumpEventQueue();
      expect(repo.refreshed, isEmpty);
      await c.close();
    });
  });

  group('pending sends', () {
    // Mine are stamped after the thread opened, like a real send.
    late DateTime now;
    setUp(() => now = DateTime.now().add(const Duration(seconds: 1)));

    List<ChatMessage> mine(int count) => [
          for (var i = 0; i < count; i++)
            msg('mine$i', i, author: 'me', at: now),
        ];

    test('shows at once, goes when the stream delivers it', () async {
      final c = cubit('a', initial: thread([]))..start();
      final sending = c.send(text: 'hi');
      expect(c.state.pending.single.text, 'hi');
      expect(c.state.pending.single.failed, isFalse);
      await sending;
      // Request done, real message not here yet: still shown.
      expect(c.state.pending, hasLength(1));
      push(MessagesChanged(mine(1)));
      await pumpEventQueue();
      expect(c.state.pending, isEmpty);
      await c.close();
    });

    test('goes at once if the stream was first', () async {
      final c = cubit('a', initial: thread([]))..start();
      final sending = c.send(text: 'hi');
      push(MessagesChanged(mine(1)));
      await pumpEventQueue();
      await sending;
      expect(c.state.pending, isEmpty);
      await c.close();
    });

    test('failure keeps it as failed; retry sends again', () async {
      repo.sendResult = const Left(NetworkFailure(message: 'offline'));
      final c = cubit('a', initial: thread([]))..start();
      await c.send(text: 'hi', replyTo: 'r1');
      final failed = c.state.pending.single;
      expect(failed.failed, isTrue);
      expect(failed.replyTo, 'r1');

      repo.sendResult = const Right(null);
      await c.retry(failed.localId);
      expect(c.state.pending.single.failed, isFalse);
      push(MessagesChanged(mine(1)));
      await pumpEventQueue();
      expect(c.state.pending, isEmpty);
      await c.close();
    });

    test('discard drops a failed one', () async {
      repo.sendResult = const Left(NetworkFailure(message: 'offline'));
      final c = cubit('a', initial: thread([]));
      await c.send(text: 'hi');
      c.discard(c.state.pending.single.localId);
      expect(c.state.pending, isEmpty);
      await c.close();
    });

    test('two in flight settle one at a time', () async {
      final c = cubit('a', initial: thread([]))..start();
      await c.send(text: 'one');
      await c.send(text: 'two');
      push(MessagesChanged(mine(1)));
      await pumpEventQueue();
      expect(c.state.pending.single.text, 'two');
      push(MessagesChanged(mine(2)));
      await pumpEventQueue();
      expect(c.state.pending, isEmpty);
      await c.close();
    });

    test('an older page of mine does not settle a pending send', () async {
      final c = cubit('a')..start();
      push(ThreadSnapshot(thread([msg('m3', 3)]), hasMore: true));
      await pumpEventQueue();
      await c.send(text: 'hi');
      repo.olderResult = Right(
          MessagePage(messages: [msg('old', 1, author: 'me')], hasMore: false));
      await c.loadOlder();
      expect(c.state.pending.single.text, 'hi');
      await c.close();
    });
  });
}
