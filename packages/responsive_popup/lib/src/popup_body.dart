import 'package:flutter/material.dart';

import 'popup_style.dart';

/// The popup's card: fill, gradient, corners, shadow and padding. The arrow
/// is painted by the layout around it.
class PopupBody extends StatelessWidget {
  const PopupBody({super.key, required this.style, required this.child});

  final ResolvedPopupStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(style.borderRadius);
    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: style.color,
          gradient: style.gradient,
          borderRadius: radius,
          boxShadow: style.shadows,
        ),
        child: Padding(
          padding: style.padding,
          child: ClipRRect(borderRadius: radius, child: child),
        ),
      ),
    );
  }
}
