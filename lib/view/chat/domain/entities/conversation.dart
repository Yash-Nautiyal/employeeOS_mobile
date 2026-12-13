import 'package:employeeos/view/chat/domain/index.dart';

enum ConversationType { oneToOne, group }

class Conversation {
  final String id;
  final String? name; // Added for group chats
  final List<Participant> participants;
  final List<ChatMessage> messages;
  final ConversationType type;
  final int unreadCount; // Crucial for the inbox UI

  Conversation({
    required this.id,
    this.name,
    required this.participants,
    required this.messages,
    required this.type,
    this.unreadCount = 0,
  });
}

extension ConversationX on Conversation {
  /// The first participant who isn't [userId], or null (e.g. the other
  /// person left).
  Participant? otherThan(String userId) {
    for (final p in participants) {
      if (p.id != userId) return p;
    }
    return null;
  }
}

extension ConversationListX on Iterable<Conversation> {
  /// The 1:1 conversation that includes [userId], if there is one.
  Conversation? directWith(String userId) {
    for (final c in this) {
      if (c.type == ConversationType.oneToOne &&
          c.participants.any((p) => p.id == userId)) {
        return c;
      }
    }
    return null;
  }
}
