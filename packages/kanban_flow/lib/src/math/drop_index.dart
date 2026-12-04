import 'dart:math' as math;

/// Drop-position math for one vertical list.
///
/// All positions come from a layout snapshot taken when the drag starts,
/// with the dragged item removed. Cards only move by transforms during the
/// drag, so the snapshot stays valid and the index cannot feed back into
/// the layout it was measured from (the old flicker loop).
abstract final class KanbanDropIndex {
  /// Maximum dead band around each boundary, in px.
  static const double maxHysteresis = 8;

  /// Dead band for an item of [extent]: min(8, 0.15 · extent).
  static double hysteresisFor(double extent) =>
      math.min(maxHysteresis, 0.15 * extent);

  /// Midpoint of each item, given the list's top [start], item [extents]
  /// (visual height, excluding the gap) and the [gap] between items.
  ///
  ///     top_0 = start,  top_{i+1} = top_i + extent_i + gap
  ///     mid_i = top_i + extent_i / 2
  static List<double> midpoints(List<double> extents,
      {double start = 0, double gap = 0}) {
    final mids = List<double>.filled(extents.length, 0);
    var top = start;
    for (var i = 0; i < extents.length; i++) {
      mids[i] = top + extents[i] / 2;
      top += extents[i] + gap;
    }
    return mids;
  }

  /// Insertion index in 0..n for a dragged item whose centre is at [y].
  ///
  /// Without hysteresis the index is the number of midpoints above y.
  /// With [current] given, boundary i (between slots i and i+1) must be
  /// crossed by more than hysteresisFor(extents[i]) before the index
  /// changes, so a finger resting near a boundary cannot flicker.
  static int resolve({
    required double y,
    required List<double> midpoints,
    required List<double> extents,
    int? current,
  }) {
    assert(midpoints.length == extents.length);
    final n = midpoints.length;
    if (current == null) {
      var k = 0;
      while (k < n && y > midpoints[k]) {
        k++;
      }
      return k;
    }
    var k = current.clamp(0, n);
    while (k < n && y > midpoints[k] + hysteresisFor(extents[k])) {
      k++;
    }
    while (k > 0 && y < midpoints[k - 1] - hysteresisFor(extents[k - 1])) {
      k--;
    }
    return k;
  }

  /// How far item [index] (in the list as rendered, dragged item included)
  /// must shift, in units of (dragged extent + gap): −1 up, 0, +1 down.
  ///
  /// [from] is the dragged item's index in this list, or null if it came
  /// from another list. [to] is the insertion index in the list without the
  /// dragged item, or null if the pointer is over another list.
  static int slotShift({required int index, int? from, int? to}) {
    if (index == from) return 0;
    // Index in the list without the dragged item.
    final j = (from != null && index > from) ? index - 1 : index;
    // Index after insertion at [to].
    final finalIndex = (to != null && j >= to) ? j + 1 : j;
    return finalIndex - index;
  }
}
