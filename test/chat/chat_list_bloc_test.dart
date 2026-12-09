import 'package:dartz/dartz.dart';
import 'package:employeeos/core/error/failures.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_chat_repository.dart';

void main() {
  late FakeChatRepository repo;
  late ChatListBloc bloc;

  setUp(() {
    repo = FakeChatRepository();
    bloc = ChatListBloc(
      listenToConversations: ListenToConversationsUseCase(repo),
      getAvailableUsers: GetAvailableUsersUseCase(repo),
    );
  });

  tearDown(() => bloc.close());

  test('inbox stream updates conversations', () async {
    bloc.add(const ChatListStarted(userId: 'me'));
    await pumpEventQueue();
    expect(bloc.state.status, ChatListStatus.loading);
    repo.inbox.add(Right([conv('a'), conv('b')]));
    await pumpEventQueue();
    expect(bloc.state.status, ChatListStatus.loaded);
    expect(bloc.state.conversations.map((c) => c.id), ['a', 'b']);
    expect(bloc.state.byId('b')?.id, 'b');
    expect(bloc.state.byId('zz'), isNull);
  });

  test('inbox failure surfaces error action', () async {
    bloc.add(const ChatListStarted(userId: 'me'));
    await pumpEventQueue();
    repo.inbox.add(const Left(ServerFailure(message: 'down')));
    await pumpEventQueue();
    expect(bloc.state.status, ChatListStatus.error);
    expect(bloc.state.lastAction!.message, 'down');
  });

  test('available users are fetched once', () async {
    bloc.add(const ChatUsersRequested(currentUserId: 'me'));
    bloc.add(const ChatUsersRequested(currentUserId: 'me'));
    await pumpEventQueue();
    bloc.add(const ChatUsersRequested(currentUserId: 'me'));
    await pumpEventQueue();
    expect(repo.usersCalls, 1);
    expect(bloc.state.onlineUsers, hasLength(1));
  });
}
