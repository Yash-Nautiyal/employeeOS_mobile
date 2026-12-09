import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Which side of the anchor the popup should open on.
enum PopupPosition {
  /// The side with the most room that fits the popup whole.
  auto,

  /// Above the anchor.
  top,

  /// Below the anchor.
  bottom,

  /// Left of the anchor.
  left,

  /// Right of the anchor.
  right,
}

/// Which edge of the popup carries the arrow. The arrow points out of this
/// edge, toward the anchor.
enum PopupArrowSide { top, bottom, left, right }

/// Where a popup ended up: its rect on screen and where its arrow sits.
@immutable
class PopupPlacement {
  const PopupPlacement({
    required this.rect,
    required this.arrowSide,
    required this.arrowPosition,
  });

  /// The popup's body in global coordinates, arrow not included.
  final Rect rect;

  /// The edge the arrow is drawn on.
  final PopupArrowSide arrowSide;

  /// Distance from the start of [arrowSide] (left for top and bottom, top
  /// for left and right) to the arrow's center line.
  final double arrowPosition;

  /// The side of the anchor the popup opened on.
  PopupPosition get side => switch (arrowSide) {
        PopupArrowSide.top => PopupPosition.bottom,
        PopupArrowSide.bottom => PopupPosition.top,
        PopupArrowSide.left => PopupPosition.right,
        PopupArrowSide.right => PopupPosition.left,
      };

  /// The arrow's tip in global coordinates, for an arrow [arrowSize] long.
  /// With no arrow this is the point on the edge that faces the anchor.
  Offset arrowTip(double arrowSize) => switch (arrowSide) {
        PopupArrowSide.top =>
          Offset(rect.left + arrowPosition, rect.top - arrowSize),
        PopupArrowSide.bottom =>
          Offset(rect.left + arrowPosition, rect.bottom + arrowSize),
        PopupArrowSide.left =>
          Offset(rect.left - arrowSize, rect.top + arrowPosition),
        PopupArrowSide.right =>
          Offset(rect.right + arrowSize, rect.top + arrowPosition),
      };

  @override
  bool operator ==(Object other) =>
      other is PopupPlacement &&
      other.rect == rect &&
      other.arrowSide == arrowSide &&
      other.arrowPosition == arrowPosition;

  @override
  int get hashCode => Object.hash(rect, arrowSide, arrowPosition);

  @override
  String toString() =>
      'PopupPlacement($rect, arrow: ${arrowSide.name} @ ${arrowPosition.toStringAsFixed(1)})';
}

/// Places a popup of natural [size] next to [anchor], inside [bounds].
///
/// All rects are in the same coordinate space. [bounds] is the area the
/// popup may use: the screen less safe area, keyboard and margin. [size]
/// should already fit [bounds]; the width is used as given and the height
/// shrinks when no side has room for all of it, so the content must scroll.
///
/// Sides are tried in order: the [position] asked for, then the opposite
/// side. [PopupPosition.left] and [PopupPosition.right] fall back to below
/// and above. [PopupPosition.auto] takes the side with the most room that
/// fits. When nothing fits, the popup goes above or below, whichever has
/// more room, and is clamped to it.
///
/// [offset] nudges the popup after placing; it never pushes it out of
/// [bounds]. The arrow stays on the anchor's center line, kept [arrowInset]
/// from the popup's corners.
PopupPlacement computePopupPlacement({
  required Rect anchor,
  required Rect bounds,
  required Size size,
  PopupPosition position = PopupPosition.auto,
  Offset offset = Offset.zero,
  double anchorGap = 8,
  double arrowInset = 22,
}) {
  final w = math.min(size.width, bounds.width);

  double room(PopupPosition side) => switch (side) {
        PopupPosition.top => anchor.top - anchorGap - bounds.top,
        PopupPosition.bottom => bounds.bottom - anchor.bottom - anchorGap,
        PopupPosition.left => anchor.left - anchorGap - bounds.left,
        PopupPosition.right => bounds.right - anchor.right - anchorGap,
        PopupPosition.auto => 0,
      };

  bool isVertical(PopupPosition side) =>
      side == PopupPosition.top || side == PopupPosition.bottom;

  bool fits(PopupPosition side) =>
      room(side) >= (isVertical(side) ? size.height : w);

  PopupPosition roomier(PopupPosition a, PopupPosition b) =>
      room(b) > room(a) ? b : a;

  final verticalFallback = roomier(PopupPosition.bottom, PopupPosition.top);

  final PopupPosition side;
  switch (position) {
    case PopupPosition.auto:
      const all = [
        PopupPosition.bottom,
        PopupPosition.top,
        PopupPosition.right,
        PopupPosition.left,
      ];
      PopupPosition? best;
      for (final s in all) {
        if (fits(s) && (best == null || room(s) > room(best))) best = s;
      }
      side = best ?? verticalFallback;
    case PopupPosition.top:
    case PopupPosition.bottom:
      final opposite = position == PopupPosition.top
          ? PopupPosition.bottom
          : PopupPosition.top;
      side = fits(position)
          ? position
          : fits(opposite)
              ? opposite
              : roomier(position, opposite);
    case PopupPosition.left:
    case PopupPosition.right:
      final opposite = position == PopupPosition.left
          ? PopupPosition.right
          : PopupPosition.left;
      side = fits(position)
          ? position
          : fits(opposite)
              ? opposite
              : fits(PopupPosition.bottom)
                  ? PopupPosition.bottom
                  : fits(PopupPosition.top)
                      ? PopupPosition.top
                      : verticalFallback;
  }

  // No room at all (the anchor fills the screen): overlap the anchor.
  final h = isVertical(side) && room(side) > 0
      ? math.min(size.height, room(side))
      : math.min(size.height, bounds.height);

  var x = switch (side) {
    PopupPosition.left => anchor.left - anchorGap - w,
    PopupPosition.right => anchor.right + anchorGap,
    _ => anchor.center.dx - w / 2,
  };
  var y = switch (side) {
    PopupPosition.top => anchor.top - anchorGap - h,
    PopupPosition.bottom => anchor.bottom + anchorGap,
    _ => anchor.center.dy - h / 2,
  };
  x = _clamp(x + offset.dx, bounds.left, bounds.right - w);
  y = _clamp(y + offset.dy, bounds.top, bounds.bottom - h);

  final rect = Rect.fromLTWH(x, y, w, h);
  final arrowSide = switch (side) {
    PopupPosition.top => PopupArrowSide.bottom,
    PopupPosition.bottom => PopupArrowSide.top,
    PopupPosition.left => PopupArrowSide.right,
    _ => PopupArrowSide.left,
  };
  final along = isVertical(side)
      ? _clampArrow(anchor.center.dx - x, w, arrowInset)
      : _clampArrow(anchor.center.dy - y, h, arrowInset);

  return PopupPlacement(rect: rect, arrowSide: arrowSide, arrowPosition: along);
}

double _clamp(double v, double lo, double hi) =>
    hi < lo ? lo : v.clamp(lo, hi).toDouble();

double _clampArrow(double v, double length, double inset) =>
    length < inset * 2 ? length / 2 : v.clamp(inset, length - inset).toDouble();
