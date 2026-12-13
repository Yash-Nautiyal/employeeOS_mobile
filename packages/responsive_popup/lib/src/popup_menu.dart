import 'package:flutter/material.dart';

import 'placement.dart';
import 'popup_style.dart';
import 'responsive_popup.dart';

/// An icon or text button that opens a list of [items] in a
/// [ResponsivePopup]. The list scrolls when the screen is too short for it.
class ResponsivePopupMenu extends StatelessWidget {
  const ResponsivePopupMenu({
    super.key,
    required this.icon,
    required this.items,
    this.controller,
    this.position = PopupPosition.auto,
    this.offset = Offset.zero,
    this.width = 130,
    this.maxHeight = double.infinity,
    this.isTextButton = false,
    this.style,
  });

  /// The button's content.
  final Widget icon;

  /// The menu rows, usually [PopupItem]s.
  final List<Widget> items;

  final ResponsivePopupController? controller;
  final PopupPosition position;
  final Offset offset;
  final double width;

  /// Caps the menu's height; longer lists scroll.
  final double maxHeight;

  /// A [TextButton] instead of an [IconButton].
  final bool isTextButton;

  final ResponsivePopupStyle? style;

  @override
  Widget build(BuildContext context) {
    return ResponsivePopup(
      controller: controller,
      position: position,
      offset: offset,
      width: width,
      maxHeight: maxHeight,
      style: style,
      anchorBuilder: (context, controller) => isTextButton
          ? TextButton(onPressed: controller.toggle, child: icon)
          : IconButton(onPressed: controller.toggle, icon: icon),
      builder: (context) => SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: items),
      ),
    );
  }
}

/// A menu row: optional [leading] widget, then [title]. A tap closes the
/// popup it is in, animated, then calls [onTap].
class PopupItem extends StatelessWidget {
  const PopupItem({
    super.key,
    required this.title,
    required this.onTap,
    this.leading,
    this.color,
    this.gap = 8,
  });

  final String title;
  final VoidCallback onTap;
  final Widget? leading;

  /// Text color. Defaults to the theme's `labelLarge` color.
  final Color? color;

  /// Space between [leading] and [title].
  final double gap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        ResponsivePopup.maybeOf(context)?.hide();
        onTap();
      },
      child: Row(
        children: [
          if (leading != null) ...[leading!, SizedBox(width: gap)],
          Expanded(
            child: Text(
              title,
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
