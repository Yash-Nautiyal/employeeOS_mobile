import 'package:flutter/material.dart';

import 'scroll_edge_fade.dart';

/// A [MaterialScrollBehavior] that wraps every list in a [ScrollEdgeFade].
///
/// Set it once on your app:
///
/// ```dart
/// MaterialApp(scrollBehavior: const ScrollEdgeFadeBehavior(), ...)
/// ```
///
/// Page views and wheel pickers are skipped: their edges are not "more
/// content". Text fields are skipped too, because they turn the overscroll
/// indicator off. A subtree with its own `ScrollConfiguration` uses that
/// behavior instead; derive it with `ScrollConfiguration.of(context).copyWith`
/// to keep the fade.
class ScrollEdgeFadeBehavior extends MaterialScrollBehavior {
  const ScrollEdgeFadeBehavior({
    this.extent = 24,
    this.strength = 1,
    this.duration = const Duration(milliseconds: 200),
  });

  /// See [ScrollEdgeFade.extent].
  final double extent;

  /// See [ScrollEdgeFade.strength].
  final double strength;

  /// See [ScrollEdgeFade.duration].
  final Duration duration;

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final indicator = super.buildOverscrollIndicator(context, child, details);
    final controller = details.controller;
    if (controller is PageController ||
        controller is FixedExtentScrollController) {
      return indicator;
    }
    return ScrollEdgeFade(
      axis: axisDirectionToAxis(details.direction),
      extent: extent,
      strength: strength,
      duration: duration,
      child: indicator,
    );
  }
}
