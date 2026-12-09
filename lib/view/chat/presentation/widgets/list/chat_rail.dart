import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';

/// Wide-layout conversation list: a rail that collapses to avatars.
class ChatRail extends StatefulWidget {
  final String? selectedId;
  final String currentUserId;
  final List<Conversation> conversations;
  final void Function(Conversation) onConversationTap;
  final VoidCallback onNewChat;
  const ChatRail({
    super.key,
    this.selectedId,
    required this.currentUserId,
    required this.conversations,
    required this.onConversationTap,
    required this.onNewChat,
  });

  @override
  State<ChatRail> createState() => _ChatRailState();
}

class _ChatRailState extends State<ChatRail> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final expandedWidth = math.min(
      ChatDimensions.railExpandedWidth,
      MediaQuery.sizeOf(context).width * 0.4,
    );
    // Chats with no messages stay listed (a new chat shows "Say hi").
    final items = sortByActivity(widget.conversations);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      width: _expanded ? expandedWidth : ChatDimensions.railCollapsedWidth,
      margin: ChatDimensions.railMargin,
      padding: ChatDimensions.railPadding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        // A page-colour pill on the wide layout's surface, like the cards.
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(AppRadius.sheet),
      ),
      // Lay out by the animated width, not the target, so rows never
      // squeeze text while the rail is still narrow.
      child: LayoutBuilder(builder: (context, constraints) {
        final compact = constraints.maxWidth < 200;
        return Column(
          children: [
            _RailHeader(
              compact: compact,
              expanded: _expanded,
              onToggle: () => setState(() => _expanded = !_expanded),
              onNewChat: widget.onNewChat,
            ),
            const SizedBox(height: AppSpacing.inline),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: SvgPicture.asset(
                        'assets/icons/empty/ic-chat-active.svg',
                        width: compact ? 40 : 96,
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: items.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.tight),
                      itemBuilder: (context, index) {
                        final conv = items[index];
                        return ConversationTile(
                          conversation: conv,
                          currentUserId: widget.currentUserId,
                          compact: compact,
                          selected: conv.id == widget.selectedId,
                          onTap: () => widget.onConversationTap(conv),
                        );
                      },
                    ),
            ),
          ],
        );
      }),
    );
  }
}

/// A round pill in the page colour. Collapsed: the toggle alone.
/// Expanded: title, new chat, toggle.
class _RailHeader extends StatelessWidget {
  const _RailHeader({
    required this.compact,
    required this.expanded,
    required this.onToggle,
    required this.onNewChat,
  });

  final bool compact;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onNewChat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iconColor =
        ColorFilter.mode(theme.colorScheme.tertiary, BlendMode.srcIn);
    final toggle = IconButton(
      tooltip: expanded ? 'Collapse' : 'Expand',
      onPressed: onToggle,
      icon: AnimatedRotation(
        turns: expanded ? 0.5 : 0,
        duration: const Duration(milliseconds: 200),
        child: SvgPicture.asset(
          'assets/icons/arrow/ic-eva_arrow-ios-forward-fill.svg',
          colorFilter: iconColor,
        ),
      ),
    );

    return Container(
      height: ChatDimensions.railHeaderHeight,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 0 : AppSpacing.tight,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius:
            BorderRadius.circular(ChatDimensions.railHeaderHeight / 2),
      ),
      child: compact
          ? Center(child: toggle)
          : Row(
              children: [
                const SizedBox(width: AppSpacing.component),
                Expanded(
                  child: Text(
                    'Chats',
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'New chat',
                  onPressed: onNewChat,
                  icon: SvgPicture.asset(
                    'assets/icons/common/solid/ic-mingcute_add-line.svg',
                    colorFilter: iconColor,
                  ),
                ),
                toggle,
              ],
            ),
    );
  }
}
