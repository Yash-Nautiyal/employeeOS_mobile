import 'package:dartz/dartz.dart';
import 'package:employeeos/core/error/failures.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_chat_repository.dart';

void main() {
  late FakeChatRepository repo;
  late NewChatCubit cubit;

  setUp(() {
    repo = FakeChatRepository();
    cubit = NewChatCubit(
      currentUserId: 'me',
      createConversation: CreateConversationUseCase(repo),
    );
  });

  tearDown(() => cubit.close());

  final existing = conv('dm-b', participants: [person('me'), person('b')]);
  final group = conv('grp',
      participants: [person('me'), person('c'), person('d')],
      type: ConversationType.group);

  test('picking someone with a 1:1 opens it', () {
    cubit.pick(person('b'), [group, existing]);
    expect(cubit.state.openConversationId, 'dm-b');
    expect(cubit.state.participant, isNull);
  });

  test('a shared group does not count as a 1:1', () {
    cubit.pick(person('c'), [group, existing]);
    expect(cubit.state.openConversationId, isNull);
    expect(cubit.state.participant!.id, 'c');
  });

  test('first send creates the chat and opens it', () async {
    cubit.pick(person('c'), const []);
    await cubit.send(text: 'hi');
    expect(repo.created, [
      ['c']
    ]);
    expect(cubit.state.openConversationId, 'new-id');
    expect(cubit.state.isCreating, isFalse);
  });

  test('send before picking does nothing', () async {
    await cubit.send(text: 'hi');
    expect(repo.created, isEmpty);
  });

  test('create failure surfaces error and allows retry', () async {
    repo.createResult = const Left(ServerFailure(message: 'no'));
    cubit.pick(person('c'), const []);
    await cubit.send(text: 'hi');
    expect(cubit.state.lastAction!.message, 'no');
    expect(cubit.state.isCreating, isFalse);
    expect(cubit.state.openConversationId, isNull);
  });

  test('otherThan skips me and handles a lone participant', () {
    expect(existing.otherThan('me')!.id, 'b');
    expect(conv('solo', participants: [person('me')]).otherThan('me'), isNull);
  });
}
