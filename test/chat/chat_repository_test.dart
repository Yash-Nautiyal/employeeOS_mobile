import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:employeeos/core/error/index.dart';
import 'package:employeeos/view/chat/data/datasources/chat_remote_datasource.dart';
import 'package:employeeos/view/chat/data/models/conversation_model.dart';
import 'package:employeeos/view/chat/data/repository/chat_repository_impl.dart';

class _Source implements ChatRemoteDataSource {
  final messages = StreamController<ConversationModel>();
  final conversations = StreamController<List<ConversationModel>>();

  @override
  Stream<ConversationModel> listenToMessages(String id) => messages.stream;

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
}
