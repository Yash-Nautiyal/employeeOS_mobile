import 'package:employeeos/view/chat/domain/index.dart';

/// A page of a thread's messages, oldest first.
class MessagePage {
  final List<ChatMessage> messages;

  /// Older messages exist before this page.
  final bool hasMore;

  const MessagePage({required this.messages, required this.hasMore});
}

/// One change to an open thread, from its live stream.
sealed class ThreadUpdate {
  const ThreadUpdate();
}

/// The conversation with its newest page of messages. Comes first, and again
/// after the live connection (re)joins, so nothing missed while away is lost.
class ThreadSnapshot extends ThreadUpdate {
  final Conversation conversation;
  final bool hasMore;

  const ThreadSnapshot(this.conversation, {required this.hasMore});
}

/// The current state of these messages: every part of each one (see
/// [ChatMessageIdBridge.dbId]), new or changed.
class MessagesChanged extends ThreadUpdate {
  final List<ChatMessage> messages;

  const MessagesChanged(this.messages);
}

class MessageRemoved extends ThreadUpdate {
  final String messageId;

  const MessageRemoved(this.messageId);
}

/// A reaction changed somewhere, maybe in another thread. Gives the message
/// id when known; a removal gives only the reaction's id.
class ReactionChanged extends ThreadUpdate {
  final String? messageId;
  final String? reactionId;

  const ReactionChanged({this.messageId, this.reactionId});
}
