import 'package:flutter/widgets.dart';

/// Fades a scroll view out at its start and end edges, but only at an edge
/// that has more content beyond it, so content melts into whatever is behind
/// the list instead of being cut off.
///
/// Wrap a scroll view (or anything that contains one) with it:
///
/// ```dart
/// ScrollEdgeFade(child: ListView(children: items))
/// ```
///
/// It paints no color. It is an alpha mask, so the real background shows
/// through, and it renders the same on Skia and Impeller. Reversed lists
/// work. Only the nearest scroll view on [axis] drives the fade; nested
/// ones are ignored.
///
/// To fade every list in an app, use `ScrollEdgeFadeBehavior` instead.
class ScrollEdgeFade extends StatefulWidget {
  const ScrollEdgeFade({
    super.key,
    required this.child,
    this.axis = Axis.vertical,
    this.extent = 24,
    this.strength = 1,
    this.duration = const Duration(milliseconds: 200),
  })  : assert(extent >= 0),
        assert(strength >= 0 && strength <= 1);

  final Widget child;

  /// The scroll axis to fade along.
  final Axis axis;

  /// Length of each fade, in logical pixels. Capped at half the viewport.
  final double extent;

  /// How far the edge row fades: 1 is fully clear, 0 is no fade. Below 1
  /// the viewport clip shows as a hard line where content is cut off.
  final double strength;

  /// How long an edge takes to fade in or out when it gains or loses
  /// hidden content.
  final Duration duration;

  @override
  State<ScrollEdgeFade> createState() => ScrollEdgeFadeState();
}

/// State for [ScrollEdgeFade]. Exposes which edges are faded.
class ScrollEdgeFadeState extends State<ScrollEdgeFade> {
  bool _fadeStart = false;
  bool _fadeEnd = false;

  /// Whether the top (or left) edge has hidden content and is faded.
  bool get fadeStart => _fadeStart;

  /// Whether the bottom (or right) edge has hidden content and is faded.
  bool get fadeEnd => _fadeEnd;

  bool _update(ScrollMetrics m, int depth) {
    if (depth != 0 || m.axis != widget.axis) return false;
    final before = m.extentBefore > 0.5;
    final after = m.extentAfter > 0.5;
    // A reversed list's "before" is at the bottom (or right) on screen.
    final reversed = m.axisDirection == AxisDirection.up ||
        m.axisDirection == AxisDirection.left;
    final start = reversed ? after : before;
    final end = reversed ? before : after;
    if (start != _fadeStart || end != _fadeEnd) {
      setState(() {
        _fadeStart = start;
        _fadeEnd = end;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // Animate each edge (0..1) so the fade never pops in or out. The tree
    // shape never changes, so toggling a fade never rebuilds the list.
    return TweenAnimationBuilder<double>(
      tween: Tween(end: _fadeStart ? 1 : 0),
      duration: widget.duration,
      builder: (context, start, _) => TweenAnimationBuilder<double>(
        tween: Tween(end: _fadeEnd ? 1 : 0),
        duration: widget.duration,
        builder: (context, end, child) => ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => _mask(rect, start, end),
          child: child,
        ),
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) => _update(n.metrics, n.depth),
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) => _update(n.metrics, n.depth),
            child: widget.child,
          ),
        ),
      ),
    );
  }

  /// Alpha mask: opaque in the middle, easing to clear at a faded edge.
  /// Smoothstep stops avoid the visible band a linear ramp leaves.
  Shader _mask(Rect rect, double start, double end) {
    final vertical = widget.axis == Axis.vertical;
    final length = vertical ? rect.height : rect.width;
    final f = length == 0 ? 0.0 : (widget.extent / length).clamp(0.0, 0.5);
    final s = widget.strength;
    final colors = <Color>[];
    final stops = <double>[];
    for (var i = 0; i <= _steps; i++) {
      final t = i / _steps;
      final eased = t * t * (3 - 2 * t);
      colors.add(_black.withValues(alpha: 1 - s * start * (1 - eased)));
      stops.add(f * t);
    }
    for (var i = 0; i <= _steps; i++) {
      final t = i / _steps;
      final eased = t * t * (3 - 2 * t);
      colors.add(_black.withValues(alpha: 1 - s * end * eased));
      stops.add(1 - f + f * t);
    }
    return LinearGradient(
      begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
      end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
      colors: colors,
      stops: stops,
    ).createShader(rect);
  }
}

const _steps = 8;
const _black = Color(0xFF000000);
