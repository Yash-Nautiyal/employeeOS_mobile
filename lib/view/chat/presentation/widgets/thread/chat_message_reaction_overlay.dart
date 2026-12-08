import 'dart:ui';

import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:flutter/material.dart';

import 'package:employeeos/view/chat/presentation/theme/chat_dimensions.dart';
import 'package:employeeos/core/index.dart';

class ChatMessageReactionsOverlay extends StatefulWidget {
  const ChatMessageReactionsOverlay({
    super.key,
    required this.anchor,
    required this.bubbleWidth,
    required this.isMe,
    required this.bubble,
    required this.onPick,
    required this.onProgress,
    required this.onRequestClose,
  });

  final LayerLink anchor;
  final double bubbleWidth;
  final bool isMe;
  final Widget bubble;
  final void Function(String emoji) onPick;
  final void Function(double v) onProgress; // reports 0..1 progress

  final VoidCallback onRequestClose;

  @override
  State<ChatMessageReactionsOverlay> createState() =>
      _ChatMessageReactionsOverlayState();
}

class _ChatMessageReactionsOverlayState
    extends State<ChatMessageReactionsOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    reverseDuration: const Duration(milliseconds: 160),
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _anim,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  )..addListener(() {
      widget.onProgress(_t.value); // drive ghosting outside
    });

  @override
  void initState() {
    super.initState();
    _anim.forward();
  }

  Future<void> _close() async {
    await _anim.reverse(); // fly back
    if (mounted) widget.onRequestClose();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void showEmojiBottomSheet({
    required ThemeData theme,
  }) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SizedBox(
          height: 310,
          child: EmojiPicker(
            config: Config(
              height: 256,
              checkPlatformCompatibility: true,
              emojiViewConfig: EmojiViewConfig(
                backgroundColor: theme.colorScheme.surface,
                emojiSizeMax: 28 *
                    (foundation.defaultTargetPlatform == TargetPlatform.iOS
                        ? 1.20
                        : 1.0),
              ),
              viewOrderConfig: const ViewOrderConfig(
                top: EmojiPickerItem.searchBar,
                middle: EmojiPickerItem.emojiView,
                bottom: EmojiPickerItem.categoryBar,
              ),
              skinToneConfig: const SkinToneConfig(),
              categoryViewConfig: CategoryViewConfig(
                backgroundColor: theme.colorScheme.surfaceContainer,
                iconColorSelected: AppPallete.primaryMain,
                indicatorColor: AppPallete.primaryMain,
              ),
              bottomActionBarConfig: BottomActionBarConfig(
                backgroundColor: theme.colorScheme.surfaceDim,
                buttonColor: Colors.transparent,
              ),
              searchViewConfig: const SearchViewConfig(),
            ),
            onEmojiSelected: ((category, emoji) {
              // pop the bottom sheet
              Navigator.pop(context);
              widget.onPick(emoji.emoji);
            }),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMe = widget.isMe;

    const Offset lift = Offset(0, -2); // gentle outward lift

    return AnimatedBuilder(
      animation: _t,
      builder: (context, _) {
        final v = _t.value;
        return Stack(
          children: [
            // Frosted backdrop
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _close,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 5 * v, sigmaY: 5 * v),
                  child: Container(
                    color: Colors.black.withOpacity(0.5 * v),
                  ),
                ),
              ),
            ),

            // ----------------------------------------------------
            // FIX 1: THE ELEVATED BUBBLE (Prevents text clipping)
            // ----------------------------------------------------
            CompositedTransformFollower(
              link: widget.anchor,
              showWhenUnlinked: false,
              offset: lift * v,
              child: Opacity(
                opacity: v,
                child: Transform.scale(
                  scale: 1 + 0.03 * v,
                  // Scale from the correct edge so it expands inward, not outward!
                  alignment:
                      isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: SizedBox(
                    // Lock the overlay bubble to its original exact pixel width!
                    width: widget.bubbleWidth,
                    child: widget.bubble,
                  ),
                ),
              ),
            ),

            // ----------------------------------------------------
            // FIX 2: THE EMOJI BAR (Prevents yellow/black overflow)
            // ----------------------------------------------------
            CompositedTransformFollower(
              link: widget.anchor,
              showWhenUnlinked: false,
              // Anchor perfectly to the edge of the bubble
              offset: Offset(isMe ? widget.bubbleWidth : 0, -70),

              child: FractionalTranslation(
                // Pull the bar backward by 100% of its own intrinsic width
                translation: Offset(isMe ? -1 : 0, 0),

                child: Transform.translate(
                  offset: Offset(0, 12 * (1 - v)),
                  child: Transform.scale(
                    scale: 0.9 + 0.1 * v,
                    alignment:
                        isMe ? Alignment.bottomRight : Alignment.bottomLeft,
                    child: Opacity(
                      opacity: v,
                      child: Material(
                        elevation: 8,
                        borderRadius: BorderRadius.circular(AppRadius.sheet),
                        color: theme.colorScheme.surface,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.inline,
                              vertical: AppSpacing.tight),
                          child: Row(
                            mainAxisSize:
                                MainAxisSize.min, // Allows natural width
                            children: const [
                              '👍',
                              '❤️',
                              '😂',
                              '😮',
                              '😢',
                              '😠',
                              '➕',
                            ]
                                .map((e) => InkWell(
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.card),
                                      onTap: () {
                                        if (e == '➕') {
                                          showEmojiBottomSheet(
                                            theme: theme,
                                          );
                                        } else {
                                          widget.onPick(e);
                                        }
                                        _close();
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.tight),
                                        child: Text(e,
                                            style:
                                                const TextStyle(fontSize: 22)),
                                      ),
                                    ))
                                .toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
