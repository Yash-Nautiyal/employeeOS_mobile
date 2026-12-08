import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import 'package:employeeos/view/chat/presentation/theme/chat_dimensions.dart';
import 'package:employeeos/view/chat/presentation/utils/chat_list_filter.dart';

/// Bottom bar that picks the list's category.
///
/// One pill slides to the selected item, which shows its label; the others
/// show only their icon. [unreadChats] puts a dot on Unread, or a count in
/// its pill once it is selected.
class ChatCategoryBar extends StatefulWidget {
  const ChatCategoryBar({
    super.key,
    required this.selected,
    required this.onSelected,
    this.unreadChats = 0,
  });

  final ChatListTab selected;
  final ValueChanged<ChatListTab> onSelected;
  final int unreadChats;

  static const _icons = {
    ChatListTab.all:
        'assets/icons/common/solid/ic-solar_chat-round-dots-bold.svg',
    ChatListTab.unread: 'assets/icons/common/solid/ic-solar_inbox-bold.svg',
    ChatListTab.groups:
        'assets/icons/common/solid/ic-solar_users-group-rounded-bold.svg',
    ChatListTab.contacts: 'assets/icons/common/solid/ic-solar_user-id-bold.svg',
  };

  @override
  State<ChatCategoryBar> createState() => _ChatCategoryBarState();
}

class _ChatCategoryBarState extends State<ChatCategoryBar>
    with SingleTickerProviderStateMixin {
  final _stack = GlobalKey();
  final _items = {for (final tab in ChatListTab.values) tab: GlobalKey()};
  late final _slide =
      AnimationController(vsync: this, duration: _Item.duration, value: 1);

  /// Where the pill was painted last, and where this slide started.
  Rect? _painted;
  Rect? _from;

  @override
  void didUpdateWidget(ChatCategoryBar old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      _from = _painted;
      _slide.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  /// The selected item's box in the bar, read at paint time so the pill
  /// follows the item while its label is still growing.
  Rect? _target() {
    final item = _items[widget.selected]!.currentContext?.findRenderObject();
    final bar = _stack.currentContext?.findRenderObject();
    if (item is! RenderBox || bar is! RenderBox || !item.hasSize) return null;
    return item.localToGlobal(Offset.zero, ancestor: bar) & item.size;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.section, vertical: AppSpacing.inline),
      child: Stack(
        key: _stack,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _PillPainter(
                this,
                Theme.of(context).colorScheme.surfaceDim,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final tab in ChatListTab.values)
                _Item(
                  key: _items[tab],
                  tab: tab,
                  icon: ChatCategoryBar._icons[tab]!,
                  selected: tab == widget.selected,
                  badge: tab == ChatListTab.unread ? widget.unreadChats : 0,
                  onTap: () => widget.onSelected(tab),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PillPainter extends CustomPainter {
  _PillPainter(this.bar, this.color) : super(repaint: bar._slide);

  final _ChatCategoryBarState bar;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final target = bar._target();
    if (target == null) return;
    final t = Curves.easeOutCubic.transform(bar._slide.value);
    final rect = bar._from == null ? target : Rect.lerp(bar._from, target, t)!;
    bar._painted = rect;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(AppRadius.sheet)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_PillPainter old) => true;
}

class _Item extends StatelessWidget {
  const _Item({
    super.key,
    required this.tab,
    required this.icon,
    required this.selected,
    required this.badge,
    required this.onTap,
  });

  final ChatListTab tab;
  final String icon;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  static const duration = Duration(milliseconds: 300);
  static const _iconSize = AppSizes.icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = theme.colorScheme.tertiary;

    return Semantics(
      button: true,
      selected: selected,
      label: badge > 0 ? '${tab.label}, $badge' : tab.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: AppSizes.pill,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.component),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  // Pops when picked; the colour eases between states.
                  TweenAnimationBuilder<double>(
                    key: ValueKey(selected),
                    tween: Tween(begin: selected ? 0.7 : 1, end: 1),
                    duration: duration,
                    curve: Curves.easeOutBack,
                    builder: (context, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: TweenAnimationBuilder<Color?>(
                      tween: ColorTween(
                        end: selected
                            ? theme.colorScheme.primary
                            : theme.disabledColor,
                      ),
                      duration: duration,
                      builder: (context, color, _) => SvgPicture.asset(
                        icon,
                        width: _iconSize,
                        height: _iconSize,
                        colorFilter: ColorFilter.mode(color!, BlendMode.srcIn),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -AppSizes.dot / 4,
                    right: -AppSizes.dot / 4,
                    child: AnimatedScale(
                      scale: badge > 0 && !selected ? 1 : 0,
                      duration: duration,
                      curve: Curves.easeOutBack,
                      child: CircleAvatar(
                        radius: AppSizes.dot / 2,
                        backgroundColor: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
              // The label slides out of the icon as the pill reaches it.
              AnimatedSize(
                duration: duration,
                curve: Curves.easeOutCubic,
                child: selected
                    ? Padding(
                        padding: const EdgeInsets.only(left: AppSpacing.inline),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              tab.label,
                              style: theme.textTheme.labelLarge
                                  ?.copyWith(color: fg),
                            ),
                            if (badge > 0) ...[
                              const SizedBox(width: AppSpacing.tight),
                              Text(
                                badge > 99 ? '99+' : '$badge',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: fg.withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
