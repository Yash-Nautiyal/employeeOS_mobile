import 'package:flutter/material.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';

/// Conversation list for the portrait chat page.
class ChatNavItem extends StatelessWidget {
  final ThemeData theme;
  final String currentUserId;
  final Function onConversationTap;
  final List<Conversation> items;
  const ChatNavItem(
      {super.key,
      required this.theme,
      required this.onConversationTap,
      required this.items,
      required this.currentUserId});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final c in items)
          ConversationTile(
            conversation: c,
            currentUserId: currentUserId,
            onTap: () => onConversationTap(c),
          ),
      ],
    );
  }
}

/// Maps a [Conversation] onto a [ChatConversationTile].
class ConversationTile extends StatelessWidget {
  const ConversationTile({
    super.key,
    required this.conversation,
    required this.currentUserId,
    this.selected = false,
    this.compact = false,
    this.onTap,
  });

  final Conversation conversation;
  final String currentUserId;
  final bool selected;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final others =
        conversation.participants.where((p) => p.id != currentUserId).toList();
    final lastMsg =
        conversation.messages.isNotEmpty ? conversation.messages.last : null;
    final isGroup = conversation.type == ConversationType.group;

    return ChatConversationTile(
      title: conversationTitle(conversation, currentUserId),
      avatarUrls: [
        for (final p in isGroup ? others : others.take(1)) p.avatarUrl
      ],
      subtitle: conversationSnippet(conversation, currentUserId),
      time: lastMsg != null ? formatChatListTime(lastMsg.createdAt) : '',
      unreadCount: conversation.unreadCount,
      status: !isGroup && others.isNotEmpty
          ? others.first.status.statusBadge(Theme.of(context))
          : null,
      selected: selected,
      compact: compact,
      onTap: onTap,
      heroId: isGroup || compact ? null : conversation.id,
    );
  }
}
