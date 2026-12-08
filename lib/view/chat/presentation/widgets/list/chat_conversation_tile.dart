import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:employeeos/view/chat/presentation/theme/chat_dimensions.dart';
import 'package:employeeos/view/chat/presentation/widgets/chat_hero.dart';

/// One conversation row: avatar, title, last message, time, unread count.
///
/// Takes plain values, not app models, so the portrait list and the
/// landscape rail render the same row. [compact] shows the avatar only.
class ChatConversationTile extends StatelessWidget {
  const ChatConversationTile({
    super.key,
    required this.title,
    required this.avatarUrls,
    this.subtitle = '',
    this.time = '',
    this.unreadCount = 0,
    this.status,
    this.selected = false,
    this.compact = false,
    this.onTap,
    this.heroId,
  });

  final String title;

  /// One URL for a direct chat; two or more draw a group avatar.
  final List<String> avatarUrls;
  final String subtitle;
  final String time;
  final int unreadCount;

  /// Presence badge at the avatar's bottom right, or null for none.
  final Widget? status;
  final bool selected;
  final bool compact;
  final VoidCallback? onTap;

  /// Conversation id for the switch into its thread ([ChatHero]); null for
  /// none. Only a full row of a direct chat flies.
  final String? heroId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasUnread = unreadCount > 0;

    return _PressScale(
      builder: (onHighlightChanged) => Material(
        color: selected
            ? theme.colorScheme.primary.withValues(alpha: 0.12)
            : Colors.transparent,
        // Compact: a circle around the avatar, like the rail header.
        borderRadius: BorderRadius.circular(
            compact ? ChatDimensions.railHeaderHeight / 2 : AppRadius.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onHighlightChanged: onHighlightChanged,
          child: Padding(
            padding: compact
                ? ChatDimensions.compactTilePadding
                : ChatDimensions.tilePadding,
            child: compact
                ? Center(child: _avatar(theme, showUnreadDot: hasUnread))
                : Row(
                    children: [
                      _avatar(theme),
                      const SizedBox(width: AppSpacing.component),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: _hero(
                                          heroId == null
                                              ? null
                                              : ChatHero.name(heroId!),
                                          Text(
                                            title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: theme.colorScheme.tertiary,
                                            ),
                                          ),
                                          shuttle: ChatHero.nameShuttle,
                                        ),
                                      ),
                                      // Count rides right after the name.
                                      if (hasUnread) ...[
                                        const SizedBox(
                                            width: AppSpacing.inline),
                                        _UnreadPill(count: unreadCount),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.inline),
                                Text(
                                  time,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: hasUnread
                                        ? theme.colorScheme.primary
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.tight),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.disabledColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _avatar(ThemeData theme, {bool showUnreadDot = false}) {
    const size = ChatDimensions.avatarRadius * 2;
    const badge = ChatDimensions.statusBadgeSize;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (avatarUrls.length > 1) ...[
            // Group: two smaller avatars on the diagonal.
            _circle(avatarUrls[0], size * 0.35),
            Positioned(
              right: 0,
              bottom: 0,
              child: _ringed(theme, _circle(avatarUrls[1], size * 0.35)),
            ),
          ] else if (avatarUrls.isNotEmpty)
            _hero(
              heroId == null || compact ? null : ChatHero.avatar(heroId!),
              _circle(avatarUrls.first, ChatDimensions.avatarRadius),
            ),
          if (status != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: SizedBox.square(dimension: badge, child: status),
            ),
          if (showUnreadDot)
            Positioned(
              right: 0,
              top: 0,
              child: _ringed(
                theme,
                CircleAvatar(
                  radius: AppSizes.dot / 2,
                  backgroundColor: theme.colorScheme.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  static Widget _hero(Object? tag, Widget child,
          {HeroFlightShuttleBuilder? shuttle}) =>
      tag == null
          ? child
          : Hero(tag: tag, flightShuttleBuilder: shuttle, child: child);

  static Widget _circle(String url, double radius) => CircleAvatar(
        radius: radius,
        backgroundImage: CachedNetworkImageProvider(url),
      );

  /// Separates an overlapping circle from what is under it.
  static Widget _ringed(ThemeData theme, Widget child) => Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          shape: BoxShape.circle,
        ),
        child: child,
      );
}

class _UnreadPill extends StatelessWidget {
  const _UnreadPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Pops when the count changes.
    return TweenAnimationBuilder<double>(
      key: ValueKey(count),
      tween: Tween(begin: 1.3, end: 1),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Container(
        constraints: const BoxConstraints(
          minWidth: AppSizes.badge,
          minHeight: AppSizes.badge,
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.tight),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: theme.colorScheme.error,
          borderRadius: BorderRadius.circular(AppRadius.sheet),
        ),
        child: Text(
          count > 99 ? '99+' : '$count',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onError,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Shrinks a row a little while it is pressed. The ink highlight drives it,
/// so a press that turns into a scroll lets go at once.
class _PressScale extends StatefulWidget {
  const _PressScale({required this.builder});

  final Widget Function(ValueChanged<bool> onHighlightChanged) builder;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed ? 0.97 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: widget.builder((pressed) {
        if (pressed != _pressed) setState(() => _pressed = pressed);
      }),
    );
  }
}
