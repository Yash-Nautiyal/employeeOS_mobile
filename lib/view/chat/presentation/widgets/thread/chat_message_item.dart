import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:swipe_to/swipe_to.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';

class ChatMessageItem extends StatefulWidget {
  final ChatMessage message;
  final List<Participant> participants;
  final bool isMe;
  final bool showTimestamp;
  final String currentUserId;
  final ChatMessage? repliedMessage;
  final Function(ChatMessage message) onSwipeMessage;
  final Map<String, String> imageUrlsandFileName;
  final Function(String reaction, ChatMessage messageId) handleReaction;
  final List<ImageMessage>? batch; // Add batch for image messages

  const ChatMessageItem({
    super.key,
    required this.message,
    required this.isMe,
    required this.showTimestamp,
    required this.currentUserId,
    required this.onSwipeMessage,
    required this.handleReaction,
    this.imageUrlsandFileName = const {},
    this.repliedMessage,
    this.batch,
    required this.participants,
  });

  @override
  State<ChatMessageItem> createState() => _ChatMessageItemState();
}

const double _avatarRadius = AppSizes.avatarSmall / 2;

class _ChatMessageItemState extends State<ChatMessageItem> {
  final LayerLink _anchor = LayerLink();
  final GlobalKey _bubbleKey = GlobalKey();

  final ValueNotifier<double> _liftT = ValueNotifier<double>(0.0);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bgColor = widget.isMe
        ? theme.colorScheme.primaryContainer
        : theme.colorScheme.surface;
    // Names and faces only tell people apart in a group.
    final isGroup = widget.participants.length > 2;

    final reactionPills = () {
      final counts = <String, int>{};
      final userReactions = <String>{};
      for (var entry in widget.message.reactions) {
        counts[entry.emoji] = (counts[entry.emoji] ?? 0) + 1;
        if (entry.userId == widget.currentUserId) {
          userReactions.add(entry.emoji);
        }
      }
      return counts.entries.map((e) {
        final emoji = e.key;
        final cnt = e.value;
        final isUserReaction = userReactions.contains(emoji);
        return Container(
          // Ring in the page colour separates the pill from the bubble.
          padding: const EdgeInsets.all(AppSpacing.tight / 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.sheet),
            color: theme.scaffoldBackgroundColor,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.inline - AppSpacing.tight / 2,
              vertical: AppSpacing.tight / 2,
            ),
            decoration: BoxDecoration(
              color: isUserReaction
                  ? theme.colorScheme.primary.withValues(alpha: 0.24)
                  : theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.sheet),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(emoji, style: const TextStyle(fontSize: 15)),
                if (cnt > 1) ...[
                  const SizedBox(width: AppSpacing.tight / 2),
                  Text(
                    '$cnt',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList();
    }();
    return LayoutBuilder(builder: (context, constraints) {
      final paneWidth = constraints.maxWidth;
      return Row(
        mainAxisAlignment: widget.message.type != MessageType.system
            ? widget.isMe
                ? MainAxisAlignment.end
                : MainAxisAlignment.start
            : MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isGroup &&
              !widget.isMe &&
              widget.message.type != MessageType.system &&
              widget.showTimestamp)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.inline),
              child: Builder(builder: (context) {
                final url = widget.participants
                    .byId(widget.message.authorId)
                    ?.avatarUrl;
                return CircleAvatar(
                  radius: _avatarRadius,
                  backgroundImage: url == null || url.isEmpty
                      ? null
                      : CachedNetworkImageProvider(url),
                  child: url == null || url.isEmpty
                      ? const Icon(Icons.person, size: _avatarRadius)
                      : null,
                );
              }),
            ),
          // Keeps grouped messages in line with the first one's bubble.
          if (isGroup &&
              !widget.isMe &&
              widget.message.type != MessageType.system &&
              !widget.showTimestamp)
            const SizedBox(width: _avatarRadius * 2 + AppSpacing.inline),
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: widget.isMe
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    // Times live in the bubbles; a group still needs who.
                    if (isGroup &&
                        !widget.isMe &&
                        widget.showTimestamp &&
                        widget.message.type != MessageType.system)
                      Text(
                        widget.participants.nameOf(widget.message.authorId),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const SizedBox(height: AppSpacing.tight),
                    if (widget.repliedMessage != null)
                      ChatReply(
                        repliedMessage: widget.repliedMessage!,
                        currentUserId: widget.currentUserId,
                        theme: theme,
                        participants: widget.participants,
                        maxWidth: paneWidth,
                      ),
                    // Replied to something not loaded or deleted.
                    if (widget.repliedMessage == null &&
                        widget.message.replyTo != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.tight),
                        padding: const EdgeInsets.all(AppSpacing.inline),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainer,
                          borderRadius:
                              BorderRadius.circular(AppRadius.control),
                        ),
                        child: Text(
                          'Original message unavailable',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(fontStyle: FontStyle.italic),
                        ),
                      ),
                    // Albums swipe to reply and lift to react like any bubble;
                    // both act on the album's first message.
                    SwipeTo(
                      onRightSwipe: !widget.isMe
                          ? (details) {
                              // Pass the swiped message to the parent widget
                              widget.onSwipeMessage(widget.message);
                            }
                          : null,
                      onLeftSwipe: widget.isMe
                          ? (details) {
                              // Pass the swiped message to the parent widget
                              widget.onSwipeMessage(widget.message);
                            }
                          : null,
                      iconColor: AppPallete.grey600,
                      swipeSensitivity: 5,
                      offsetDx: .2,
                      iconSize: 24,
                      child: GestureDetector(
                        onLongPress: () {
                          // A lifted bubble never shares the screen with the keyboard.
                          FocusManager.instance.primaryFocus?.unfocus();
                          // measure current bubble width for edge-aligned reaction bar
                          final box = _bubbleKey.currentContext
                              ?.findRenderObject() as RenderBox?;
                          if (box == null) return;
                          final bubbleWidth = box.size.width;

                          final overlay =
                              Overlay.of(context, rootOverlay: true);
                          final route = ModalRoute.of(context);

                          OverlayEntry? entry;
                          LocalHistoryEntry? backEntry;
                          bool isClosed = false;

                          void requestClose() {
                            if (isClosed) return;
                            isClosed = true;
                            // fade the in-list bubble back
                            if (mounted) _liftT.value = 0.0;

                            // The route can be gone by the time the close
                            // animation ends (navigated away); its history
                            // entry went with it, so only drop the overlay.
                            if (backEntry != null &&
                                route != null &&
                                route.isActive) {
                              backEntry!
                                  .remove(); // onRemove will remove the entry exactly once
                              return;
                            }
                            if (entry?.mounted ?? false) entry!.remove();
                            entry = null;
                            backEntry = null;
                          }

                          entry = OverlayEntry(
                            builder: (_) => ChatMessageReactionsOverlay(
                              anchor: _anchor,
                              bubbleWidth: bubbleWidth,
                              isMe: widget.isMe,
                              bubble: ChatMessages(
                                message: widget.message,
                                isMe: widget.isMe,
                                bgColor: bgColor,
                                maxWidth: paneWidth,
                                batch: widget.batch,
                                imageUrlsandFileName:
                                    widget.imageUrlsandFileName,
                              ),
                              onPick: (emoji) =>
                                  widget.handleReaction(emoji, widget.message),
                              onProgress: (v) =>
                                  _liftT.value = v, // << sync ghosting progress
                              onRequestClose: requestClose,
                            ),
                          );

                          if (route != null) {
                            backEntry = LocalHistoryEntry(onRemove: () {
                              if (entry?.mounted ?? false) entry!.remove();
                              entry = null;
                              backEntry = null;
                            });
                            route.addLocalHistoryEntry(backEntry!);
                          }

                          overlay.insert(entry!);
                        },
                        child: CompositedTransformTarget(
                          link: _anchor,
                          child: KeyedSubtree(
                            key: _bubbleKey,
                            child: ValueListenableBuilder<double>(
                              valueListenable: _liftT,
                              builder: (context, t, child) {
                                // ghost the original bubble while lifted:
                                // opacity: 1 -> 0.35, scale: 1 -> 0.96
                                final opacity = 1.0 - 0.65 * t;
                                final scale = 1.0 - 0.04 * t;
                                return Opacity(
                                  opacity: opacity.clamp(0.0, 1.0),
                                  child: Transform.scale(
                                    scale: scale,
                                    alignment: widget.isMe
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                    child: child,
                                  ),
                                );
                              },
                              child: ChatMessages(
                                message: widget.message,
                                isMe: widget.isMe,
                                bgColor: bgColor,
                                maxWidth: paneWidth,
                                batch: widget.batch,
                                imageUrlsandFileName:
                                    widget.imageUrlsandFileName,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (reactionPills.isNotEmpty)
                      // Tucked under the bubble's edge, but laid out in the
                      // column so it never covers the next message.
                      Transform.translate(
                        offset: const Offset(0, -AppSpacing.tight),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.inline),
                          child: Wrap(
                            spacing: AppSpacing.tight,
                            children: reactionPills,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    });
  }
}
