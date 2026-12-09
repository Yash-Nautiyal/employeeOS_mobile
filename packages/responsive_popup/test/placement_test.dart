import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:responsive_popup/responsive_popup.dart';

void main() {
  // A 390 x 844 phone with an 8 pt margin all round.
  const bounds = Rect.fromLTRB(8, 8, 382, 836);
  const size = Size(180, 120);

  PopupPlacement place(
    Rect anchor, {
    PopupPosition position = PopupPosition.bottom,
    Size size = size,
    Rect bounds = bounds,
    Offset offset = Offset.zero,
  }) =>
      computePopupPlacement(
        anchor: anchor,
        bounds: bounds,
        size: size,
        position: position,
        offset: offset,
      );

  void expectInside(PopupPlacement p, Rect bounds) {
    expect(p.rect.left, greaterThanOrEqualTo(bounds.left - 1e-9));
    expect(p.rect.top, greaterThanOrEqualTo(bounds.top - 1e-9));
    expect(p.rect.right, lessThanOrEqualTo(bounds.right + 1e-9));
    expect(p.rect.bottom, lessThanOrEqualTo(bounds.bottom + 1e-9));
  }

  test('opens below, centered, arrow on the anchor center', () {
    const anchor = Rect.fromLTWH(170, 300, 48, 48);
    final p = place(anchor);
    expect(p.arrowSide, PopupArrowSide.top);
    expect(p.rect, const Rect.fromLTWH(104, 356, 180, 120));
    expect(p.arrowTip(10), const Offset(194, 346));
  });

  test('flips above when there is no room below', () {
    const anchor = Rect.fromLTWH(170, 760, 48, 48);
    final p = place(anchor);
    expect(p.side, PopupPosition.top);
    expect(p.rect.bottom, anchor.top - 8);
    expect(p.rect.height, size.height);
  });

  test('flips below when there is no room above', () {
    const anchor = Rect.fromLTWH(170, 20, 48, 48);
    final p = place(anchor, position: PopupPosition.top);
    expect(p.side, PopupPosition.bottom);
    expect(p.rect.top, anchor.bottom + 8);
  });

  test('no room either way: takes the roomier side and shrinks to it', () {
    const anchor = Rect.fromLTWH(170, 300, 48, 48);
    final p = place(anchor, size: const Size(180, 700));
    // 528 pt below against 284 above.
    expect(p.side, PopupPosition.bottom);
    expect(p.rect.top, anchor.bottom + 8);
    expect(p.rect.bottom, bounds.bottom);
    expect(p.rect.height, lessThan(700));
  });

  test('left falls back to right, then below', () {
    const leftEdge = Rect.fromLTWH(8, 300, 48, 48);
    expect(place(leftEdge, position: PopupPosition.left).side,
        PopupPosition.right);
    const wide = Rect.fromLTWH(100, 300, 190, 48);
    expect(
        place(wide, position: PopupPosition.left).side, PopupPosition.bottom);
  });

  test('auto takes the side with the most room that fits', () {
    expect(
        place(const Rect.fromLTWH(170, 700, 48, 48),
                position: PopupPosition.auto)
            .side,
        PopupPosition.top);
    expect(
        place(const Rect.fromLTWH(170, 100, 48, 48),
                position: PopupPosition.auto)
            .side,
        PopupPosition.bottom);
  });

  group('anchor at each edge and corner', () {
    const a = 48.0;
    final anchors = <String, Rect>{
      'top left': const Rect.fromLTWH(0, 0, a, a),
      'top': const Rect.fromLTWH(171, 0, a, a),
      'top right': const Rect.fromLTWH(390 - a, 0, a, a),
      'left': const Rect.fromLTWH(0, 398, a, a),
      'right': const Rect.fromLTWH(390 - a, 398, a, a),
      'bottom left': const Rect.fromLTWH(0, 844 - a, a, a),
      'bottom': const Rect.fromLTWH(171, 844 - a, a, a),
      'bottom right': const Rect.fromLTWH(390 - a, 844 - a, a, a),
    };
    for (final position in PopupPosition.values) {
      for (final MapEntry(key: name, value: anchor) in anchors.entries) {
        test('$name, ${position.name}', () {
          final p = place(anchor, position: position);
          expectInside(p, bounds);
          expect(p.rect.overlaps(anchor), isFalse);
          // The arrow points at the anchor from the side it opened on.
          final tip = p.arrowTip(10);
          switch (p.arrowSide) {
            case PopupArrowSide.top:
            case PopupArrowSide.bottom:
              expect(tip.dx, inInclusiveRange(anchor.left, anchor.right));
            case PopupArrowSide.left:
            case PopupArrowSide.right:
              expect(tip.dy, inInclusiveRange(anchor.top, anchor.bottom));
          }
          // Kept off the rounded corners.
          expect(p.arrowPosition, greaterThanOrEqualTo(22));
        });
      }
    }
  });

  test('wider than the screen is clamped to it', () {
    final p = place(const Rect.fromLTWH(170, 300, 48, 48),
        size: const Size(1000, 120));
    expect(p.rect.left, bounds.left);
    expect(p.rect.width, bounds.width);
  });

  test('taller than the screen is clamped to the roomier side', () {
    final p = place(const Rect.fromLTWH(170, 300, 48, 48),
        size: const Size(180, 2000));
    expectInside(p, bounds);
  });

  test('anchor covering the screen: overlaps it but stays inside', () {
    final p = place(const Rect.fromLTWH(0, 0, 390, 844));
    expectInside(p, bounds);
    expect(p.rect.height, size.height);
  });

  test('offset nudges but never leaves the bounds', () {
    const anchor = Rect.fromLTWH(170, 300, 48, 48);
    expect(place(anchor, offset: const Offset(10, 4)).rect.topLeft,
        const Offset(114, 360));
    expectInside(place(anchor, offset: const Offset(-900, 0)), bounds);
  });

  test('arrow clamped to the corner inset when the popup is clamped', () {
    // Anchor center at x = 4; the popup cannot go further left than 8.
    final p = place(const Rect.fromLTWH(0, 300, 8, 48));
    expect(p.rect.left, 8);
    expect(p.arrowPosition, 22);
  });
}
