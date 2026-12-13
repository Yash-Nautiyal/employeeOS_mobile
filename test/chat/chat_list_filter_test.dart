import 'package:flutter_test/flutter_test.dart';

import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';

import 'fake_chat_repository.dart';

void main() {
  ChatMessage text(String author, String body, int minute) => TextMessage(
      id: '$author$minute',
      authorId: author,
      createdAt: DateTime(2026, 1, 1, 0, minute),
      text: body);

  Conversation chat(
    String id, {
    List<ChatMessage> messages = const [],
    int unread = 0,
    ConversationType type = ConversationType.oneToOne,
    List<String> others = const ['ann'],
  }) =>
      Conversation(
        id: id,
        participants: [person('me'), for (final o in others) person(o)],
        messages: messages,
        type: type,
        unreadCount: unread,
      );

  group('snippet', () {
    test('no messages says hi', () {
      expect(conversationSnippet(chat('a'), 'me'), 'Say hi');
    });
    test('mine gets "You: "', () {
      expect(
          conversationSnippet(chat('a', messages: [text('me', 'yo', 1)]), 'me'),
          'You: yo');
    });
    test('image and file read as words', () {
      final img = ImageMessage(
          id: 'i',
          authorId: 'ann',
          createdAt: DateTime(2026),
          url: 'u',
          name: 'n',
          size: 1);
      final file = FileMessage(
          id: 'f',
          authorId: 'me',
          createdAt: DateTime(2026),
          url: 'u',
          name: 'n',
          size: 1,
          fileType: 'pdf');
      expect(conversationSnippet(chat('a', messages: [img]), 'me'), 'Photo');
      expect(
          conversationSnippet(chat('a', messages: [file]), 'me'), 'You: File');
    });
  });

  test('title falls back when the other person left', () {
    final alone = Conversation(
        id: 'x',
        participants: [person('me')],
        messages: const [],
        type: ConversationType.oneToOne);
    expect(conversationTitle(alone, 'me'), 'Unknown user');
    expect(
        conversationTitle(chat('a', others: ['ann', 'bob']), 'me'), 'ann, bob');
  });

  test('sort: newest first, empty chats on top, no crash', () {
    final old = chat('old', messages: [text('ann', 'a', 1)]);
    final recent = chat('new', messages: [text('ann', 'b', 9)]);
    final empty = chat('empty');
    expect(sortByActivity([old, empty, recent]).map((c) => c.id),
        ['empty', 'new', 'old']);
  });

  group('filter', () {
    final items = [
      chat('direct', messages: [text('ann', 'lunch?', 1)], unread: 2),
      chat('group',
          type: ConversationType.group,
          others: ['bob', 'cat'],
          messages: [text('bob', 'standup', 2)]),
    ];
    List<String> ids(ChatListTab tab, [String q = '']) => filterConversations(
          items,
          currentUserId: 'me',
          tab: tab,
          query: q,
        ).map((c) => c.id).toList();

    test('tabs', () {
      expect(ids(ChatListTab.all), ['direct', 'group']);
      expect(ids(ChatListTab.unread), ['direct']);
      expect(ids(ChatListTab.groups), ['group']);
      expect(ids(ChatListTab.contacts), ['direct']);
    });
    test('search matches name or last message, any case', () {
      expect(ids(ChatListTab.all, 'BOB'), ['group']);
      expect(ids(ChatListTab.all, ' lunch '), ['direct']);
      expect(ids(ChatListTab.all, 'zzz'), isEmpty);
      expect(ids(ChatListTab.groups, 'lunch'), isEmpty);
    });
  });
}
