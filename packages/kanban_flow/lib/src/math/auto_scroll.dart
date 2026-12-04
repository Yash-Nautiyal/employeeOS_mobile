import 'dart:math' as math;

/// Edge auto-scroll velocity while dragging.
///
/// Let d be how deep the pointer is inside an edge zone of size e
/// (d = 0 at the zone's inner border, d = e at the viewport edge, d > e
/// beyond it). With u = clamp(d / e, 0, 1) and the smoothstep
///
///     s(u) = u²(3 − 2u)
///
/// the speed is v = vMax · s(u)². Properties:
///  * v(0) = 0 and v'(0) = 0: entering the zone starts from rest, no jolt.
///  * v'(1) = 0: speed eases into vMax at the edge.
///  * Monotonic in u, so deeper always means faster.
/// The scroll step per frame is v · dt with dt measured from the vsync
/// ticker, so speed is identical at 60 Hz and 120 Hz.
abstract final class KanbanAutoScroll {
  /// Peak scroll speed in logical pixels per second.
  static const double defaultMaxSpeed = 1800;

  /// Edge zone size: 15 % of the viewport, clamped to [48, 120] px.
  static double edgeExtent(double viewportExtent) =>
      (viewportExtent * 0.15).clamp(48.0, 120.0);

  static double smoothstep(double u) {
    final x = u.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  /// Signed velocity (px/s) for a pointer at [position] in a viewport
  /// spanning [0, viewportExtent] along the scroll axis.
  /// Negative scrolls toward the start, positive toward the end.
  static double velocity(
    double position,
    double viewportExtent, {
    double maxSpeed = defaultMaxSpeed,
    double? edge,
  }) {
    edge ??= edgeExtent(viewportExtent);
    // A viewport narrower than both zones: split it at the middle.
    final zone = math.min(edge, viewportExtent / 2);
    if (zone <= 0) return 0;
    if (position < zone) {
      final s = smoothstep((zone - position) / zone);
      return -maxSpeed * s * s;
    }
    if (position > viewportExtent - zone) {
      final s = smoothstep((position - (viewportExtent - zone)) / zone);
      return maxSpeed * s * s;
    }
    return 0;
  }

  /// New scroll offset after [dtSeconds], clamped to the scroll range.
  static double step({
    required double offset,
    required double velocity,
    required double dtSeconds,
    required double minExtent,
    required double maxExtent,
  }) =>
      (offset + velocity * dtSeconds).clamp(minExtent, maxExtent);
}
