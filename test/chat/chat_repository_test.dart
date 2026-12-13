import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:employeeos/core/error/index.dart';
import 'package:employeeos/view/chat/data/datasources/chat_remote_datasource.dart';
import 'package:employeeos/view/chat/data/models/conversation_model.dart';
import 'package:employeeos/view/chat/data/repository/chat_repository_impl.dart';
import 'package:employeeos/view/chat/domain/index.dart';

class _Source implements ChatRemoteDataSource {
  final messages = StreamController<ThreadUpdate>();
  final pageCursors = <(DateTime, String)>[];
  Object? pageError;
  final conversations = StreamController<List<ConversationModel>>();

  @override
  Stream<ThreadUpdate> listenToMessages(String id) => messages.stream;

  @override
  Future<MessagePage> getMessagesPage(String conversationId,
      {required DateTime beforeCreatedAt, required String beforeId}) async {
    if (pageError != null) throw pageError!;
    pageCursors.add((beforeCreatedAt, beforeId));
    return const MessagePage(messages: [], hasMore: true);
  }

  @override
  Stream<List<ConversationModel>> listenToConversations(String id) =>
      conversations.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  // A stream error used to be swallowed, so "not found" and "couldn't load"
  // never showed: the UI waited on a skeleton forever.
  test('a thread stream error arrives as Left and the stream stays open',
      () async {
    final source = _Source();
    final events = <Object>[];
    ChatRepositoryImpl(remoteDataSource: source)
        .listenToMessages('x')
        .listen((e) => e.fold(events.add, events.add));

    source.messages.addError(Exception('Conversation not found'));
    await pumpEventQueue();

    expect(events.single, isA<ServerFailure>());
    expect(source.messages.hasListener, isTrue);
  });

  test('a list stream error arrives as Left', () async {
    final source = _Source();
    final events = <Object>[];
    ChatRepositoryImpl(remoteDataSource: source)
        .listenToConversations('me')
        .listen((e) => e.fold(events.add, events.add));

    source.conversations.addError(Exception('offline'));
    source.conversations.add(const []);
    await pumpEventQueue();

    expect(events.first, isA<ServerFailure>());
    expect(events.last, isEmpty);
  });

  test('an older page is asked with the oldest message as cursor', () async {
    final source = _Source();
    final at = DateTime.utc(2026, 12, 6, 13, 42, 25, 975, 839);
    final result =
        await ChatRepositoryImpl(remoteDataSource: source).getOlderMessages(
      conversationId: 'c',
      // A photo part: the cursor is its message's database id.
      before: ImageMessage(
          id: 'abc-att-0',
          authorId: 'u',
          createdAt: at,
          url: '',
          name: '',
          size: 0),
    );
    expect(source.pageCursors.single, (at, 'abc'));
    expect(result.getOrElse(() => throw 'Left').hasMore, isTrue);
  });

  test('an older page that fails arrives as Left', () async {
    final source = _Source()..pageError = Exception('offline');
    final result =
        await ChatRepositoryImpl(remoteDataSource: source).getOlderMessages(
      conversationId: 'c',
      before: TextMessage(
          id: 'abc-text', authorId: 'u', createdAt: DateTime(2026), text: ''),
    );
    expect(result.isLeft(), isTrue);
  });
}
