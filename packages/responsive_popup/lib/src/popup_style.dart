import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// How popups look and move. Set it app-wide through
/// `ThemeData(extensions: [ResponsivePopupStyle(...)])`, or pass one to a
/// single popup. Unset fields fall back to the defaults below.
@immutable
class ResponsivePopupStyle extends ThemeExtension<ResponsivePopupStyle> {
  const ResponsivePopupStyle({
    this.color,
    this.gradient,
    this.foregroundColor,
    this.borderRadius,
    this.padding,
    this.shadows,
    this.arrowSize,
    this.arrowColor,
    this.anchorGap,
    this.screenMargin,
    this.duration,
    this.curve,
  });

  /// Fill behind [gradient]. Defaults to `colorScheme.surface`.
  final Color? color;

  /// Painted over [color], arrow included. Defaults to none.
  final Gradient? gradient;

  /// Text and icon color inside the popup, `PopupItem`s included.
  /// Defaults to the theme's own colors.
  final Color? foregroundColor;

  /// Corner radius of the body. Defaults to 12.
  final double? borderRadius;

  /// Space between the body's edge and its content. Defaults to 12 above
  /// and below, 4 at the sides.
  final EdgeInsets? padding;

  /// Defaults to one soft drop shadow.
  final List<BoxShadow>? shadows;

  /// How far the arrow sticks out of the body; its base is twice this.
  /// 0 draws no arrow. Defaults to 10.
  final double? arrowSize;

  /// Solid arrow color. Defaults to the body's own fill, gradient included,
  /// so the arrow reads as part of the body.
  final Color? arrowColor;

  /// Space between the anchor and the popup's body. Defaults to 8.
  final double? anchorGap;

  /// Least space between the popup and the screen edges, safe area and
  /// keyboard. Defaults to 8.
  final double? screenMargin;

  /// Open and close time. Defaults to 200 ms.
  final Duration? duration;

  /// Used both ways, so closing retraces opening. Defaults to
  /// [Curves.easeOutCubic].
  final Curve? curve;

  /// Every field filled: [style], then the theme's extension, then defaults.
  static ResolvedPopupStyle resolve(
      BuildContext context, ResponsivePopupStyle? style) {
    final theme = Theme.of(context);
    final s = (theme.extension<ResponsivePopupStyle>() ??
            const ResponsivePopupStyle())
        .merge(style);
    return ResolvedPopupStyle(
      color: s.color ?? theme.colorScheme.surface,
      gradient: s.gradient,
      foregroundColor: s.foregroundColor,
      borderRadius: s.borderRadius ?? 12,
      padding:
          s.padding ?? const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      shadows: s.shadows ??
          const [
            BoxShadow(
              blurRadius: 12,
              offset: Offset(0, 6),
              color: Color(0x42000000),
            ),
          ],
      arrowSize: s.arrowSize ?? 10,
      arrowColor: s.arrowColor,
      anchorGap: s.anchorGap ?? 8,
      screenMargin: s.screenMargin ?? 8,
      duration: s.duration ?? const Duration(milliseconds: 200),
      curve: s.curve ?? Curves.easeOutCubic,
    );
  }

  /// [other]'s set fields win.
  ResponsivePopupStyle merge(ResponsivePopupStyle? other) {
    if (other == null) return this;
    return copyWith(
      color: other.color,
      gradient: other.gradient,
      foregroundColor: other.foregroundColor,
      borderRadius: other.borderRadius,
      padding: other.padding,
      shadows: other.shadows,
      arrowSize: other.arrowSize,
      arrowColor: other.arrowColor,
      anchorGap: other.anchorGap,
      screenMargin: other.screenMargin,
      duration: other.duration,
      curve: other.curve,
    );
  }

  @override
  ResponsivePopupStyle copyWith({
    Color? color,
    Gradient? gradient,
    Color? foregroundColor,
    double? borderRadius,
    EdgeInsets? padding,
    List<BoxShadow>? shadows,
    double? arrowSize,
    Color? arrowColor,
    double? anchorGap,
    double? screenMargin,
    Duration? duration,
    Curve? curve,
  }) {
    return ResponsivePopupStyle(
      color: color ?? this.color,
      gradient: gradient ?? this.gradient,
      foregroundColor: foregroundColor ?? this.foregroundColor,
      borderRadius: borderRadius ?? this.borderRadius,
      padding: padding ?? this.padding,
      shadows: shadows ?? this.shadows,
      arrowSize: arrowSize ?? this.arrowSize,
      arrowColor: arrowColor ?? this.arrowColor,
      anchorGap: anchorGap ?? this.anchorGap,
      screenMargin: screenMargin ?? this.screenMargin,
      duration: duration ?? this.duration,
      curve: curve ?? this.curve,
    );
  }

  @override
  ResponsivePopupStyle lerp(ResponsivePopupStyle? other, double t) {
    if (other == null) return this;
    final near = t < 0.5 ? this : other;
    return ResponsivePopupStyle(
      color: Color.lerp(color, other.color, t),
      gradient: Gradient.lerp(gradient, other.gradient, t),
      foregroundColor: Color.lerp(foregroundColor, other.foregroundColor, t),
      borderRadius: lerpDouble(borderRadius, other.borderRadius, t),
      padding: EdgeInsets.lerp(padding, other.padding, t),
      shadows: BoxShadow.lerpList(shadows, other.shadows, t),
      arrowSize: lerpDouble(arrowSize, other.arrowSize, t),
      arrowColor: Color.lerp(arrowColor, other.arrowColor, t),
      anchorGap: lerpDouble(anchorGap, other.anchorGap, t),
      screenMargin: lerpDouble(screenMargin, other.screenMargin, t),
      duration: near.duration,
      curve: near.curve,
    );
  }
}

/// A [ResponsivePopupStyle] with every field filled.
@immutable
class ResolvedPopupStyle {
  const ResolvedPopupStyle({
    required this.color,
    required this.gradient,
    required this.foregroundColor,
    required this.borderRadius,
    required this.padding,
    required this.shadows,
    required this.arrowSize,
    required this.arrowColor,
    required this.anchorGap,
    required this.screenMargin,
    required this.duration,
    required this.curve,
  });

  final Color color;
  final Gradient? gradient;
  final Color? foregroundColor;
  final double borderRadius;
  final EdgeInsets padding;
  final List<BoxShadow> shadows;
  final double arrowSize;
  final Color? arrowColor;
  final double anchorGap;
  final double screenMargin;
  final Duration duration;
  final Curve curve;

  /// Least distance from a corner to the arrow's center line, so the arrow
  /// never sits on a rounded corner.
  double get arrowInset => borderRadius + arrowSize;
}
