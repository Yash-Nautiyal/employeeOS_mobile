import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// Look and timing of a drag.
///
/// Durations are settle times of critically damped springs: the motion
/// never overshoots and is within 0.1 % of its target after this long.
@immutable
class KanbanDragTheme {
  const KanbanDragTheme({
    this.liftScale = 1.03,
    this.liftShadow = const BoxShadow(
      color: Color(0x2E000000), // black at 18 %
      blurRadius: 24,
      offset: Offset(0, 12),
    ),
    this.ghostOpacity = 0.45,
    this.placeholderOpacity = 0.2,
    this.placeholderGrayscale = true,
    this.liftDuration = const Duration(milliseconds: 220),
    this.displaceDuration = const Duration(milliseconds: 280),
    this.settleDuration = const Duration(milliseconds: 360),
  })  : assert(liftScale > 0),
        assert(ghostOpacity >= 0 && ghostOpacity <= 1),
        assert(placeholderOpacity >= 0 && placeholderOpacity <= 1);

  /// Scale of the card under the finger at full lift.
  final double liftScale;

  /// Shadow of the card at full lift; it grows in with the lift. Null for
  /// no shadow.
  final BoxShadow? liftShadow;

  /// Opacity of the ghost that marks where the card will land.
  final double ghostOpacity;

  /// Opacity of the placeholder left in the card's own list while it
  /// hovers another list. 0 hides it (the gap stays).
  final double placeholderOpacity;

  /// Draw the placeholder in grayscale.
  final bool placeholderGrayscale;

  /// Card lifting under the finger.
  final Duration liftDuration;

  /// Other cards sliding to make room.
  final Duration displaceDuration;

  /// Drop flight, and cards gliding to new positions after a data change.
  final Duration settleDuration;
}

/// Edge auto-scroll while dragging near a viewport edge.
///
/// Speed rises smoothly from 0 at the inner border of the edge zone to
/// [maxSpeed] at the edge (v = maxSpeed · s(u)², s the smoothstep).
@immutable
class KanbanAutoScrollConfig {
  const KanbanAutoScrollConfig({this.maxSpeed = 1800, this.edgeExtent})
      : assert(maxSpeed > 0),
        assert(edgeExtent == null || edgeExtent > 0);

  /// Peak speed in logical pixels per second.
  final double maxSpeed;

  /// Depth of the edge zone in logical pixels. Null adapts it to the
  /// viewport: 15 % of its size, clamped to 48–120 px.
  final double? edgeExtent;
}

/// Haptic feedback at drag events. Each callback may be null for none.
@immutable
class KanbanHaptics {
  const KanbanHaptics({this.onLift, this.onEnterList, this.onDrop});

  /// A selection tick on lift and on entering another list.
  static const KanbanHaptics standard = KanbanHaptics(
    onLift: HapticFeedback.selectionClick,
    onEnterList: HapticFeedback.selectionClick,
  );

  /// No haptics.
  static const KanbanHaptics none = KanbanHaptics();

  /// Card lifted under the finger.
  final void Function()? onLift;

  /// Card moved over a different list (column or group).
  final void Function()? onEnterList;

  /// Card released into a new position.
  final void Function()? onDrop;
}
