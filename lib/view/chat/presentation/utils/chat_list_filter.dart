import 'package:employeeos/view/chat/domain/index.dart';

/// The list's tabs, in display order.
enum ChatListTab {
  all('All'),
  unread('Unread'),
  groups('Groups'),
  contacts('Contacts');

  const ChatListTab(this.label);
  final String label;
}

/// Who the chat is with: the other people, comma-joined.
String conversationTitle(Conversation c, String currentUserId) {
  final names = [
    for (final p in c.participants)
      if (p.id != currentUserId) p.name,
  ];
  if (names.isEmpty) return c.name ?? 'Unknown user';
  return names.join(', ');
}

/// The list row's second line: the last message, "You: " when it is mine.
String conversationSnippet(Conversation c, String currentUserId) {
  if (c.messages.isEmpty) return 'Say hi';
  final last = c.messages.last;
  final you = last.authorId == currentUserId ? 'You: ' : '';
  return switch (last) {
    TextMessage(:final text) => '$you$text',
    ImageMessage() => '${you}Photo',
    FileMessage() => '${you}File',
    SystemMessage(:final text) => text,
    _ => '${you}Message',
  };
}

/// Newest activity first. A chat with no messages yet was just made, so it
/// goes on top.
List<Conversation> sortByActivity(Iterable<Conversation> items) {
  DateTime? last(Conversation c) =>
      c.messages.isEmpty ? null : c.messages.last.createdAt;
  return items.toList()
    ..sort((a, b) {
      final at = last(a), bt = last(b);
      if (at == null || bt == null) {
        return (at == null ? 0 : 1) - (bt == null ? 0 : 1);
      }
      return bt.compareTo(at);
    });
}

/// [items] narrowed to [tab], then to chats whose title or last message
/// contains [query] (case-insensitive).
List<Conversation> filterConversations(
  Iterable<Conversation> items, {
  required String currentUserId,
  ChatListTab tab = ChatListTab.all,
  String query = '',
}) {
  final q = query.trim().toLowerCase();
  return [
    for (final c in items)
      if (switch (tab) {
            ChatListTab.all => true,
            ChatListTab.unread => c.unreadCount > 0,
            ChatListTab.groups => c.type == ConversationType.group,
            ChatListTab.contacts => c.type == ConversationType.oneToOne,
          } &&
          (q.isEmpty ||
              conversationTitle(c, currentUserId).toLowerCase().contains(q) ||
              conversationSnippet(c, currentUserId).toLowerCase().contains(q)))
        c,
  ];
}
