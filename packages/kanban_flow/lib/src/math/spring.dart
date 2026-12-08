import 'dart:math' as math;

import 'package:flutter/physics.dart';

/// Critically damped springs (damping ratio ζ = 1) tuned by settle time.
///
/// For a critically damped spring released from rest at displacement x0:
///
///     x(t) = x0 · (1 + ωt) · e^(−ωt),   ω = √(k / m)
///
/// It never overshoots and is the fastest non-oscillating response.
/// "Settled" means |x(t)| ≤ ε·|x0|. Solving (1 + ωT)·e^(−ωT) = ε for ωT
/// gives a constant c(ε), so ω = c / T and k = m·ω².
abstract final class KanbanSpring {
  /// Residual fraction that counts as settled (0.1 % of the distance).
  static const double settleEpsilon = 1e-3;

  /// Unit mass. Stiffness and damping scale with it, so the motion does not.
  static const double mass = 1;

  /// Spring that settles within [settle] from rest, never overshooting.
  static SpringDescription critical(Duration settle,
      {double epsilon = settleEpsilon}) {
    final seconds = settle.inMicroseconds / Duration.microsecondsPerSecond;
    assert(seconds > 0, 'settle must be positive');
    final omega = settleConstant(epsilon) / seconds;
    return SpringDescription.withDampingRatio(
      mass: mass,
      stiffness: mass * omega * omega,
      ratio: 1,
    );
  }

  /// Solves (1 + x)·e^(−x) = ε for x > 1 by Newton's method.
  ///
  /// f(x) = (1 + x)e^(−x) − ε,  f'(x) = −x·e^(−x).
  /// f is strictly decreasing on x > 0, so the root is unique; starting at
  /// x = −ln ε (where f > 0) Newton converges monotonically.
  static double settleConstant(double epsilon) {
    assert(epsilon > 0 && epsilon < 1);
    var x = -math.log(epsilon);
    for (var i = 0; i < 50; i++) {
      final e = math.exp(-x);
      final step = ((1 + x) * e - epsilon) / (-x * e);
      x -= step;
      if (step.abs() < 1e-12) break;
    }
    return x;
  }

  /// Card lift on long-press: quick, felt immediately.
  static final SpringDescription lift =
      critical(const Duration(milliseconds: 220));

  /// Neighbour cards sliding out of the way.
  static final SpringDescription displace =
      critical(const Duration(milliseconds: 280));

  /// Card travelling to its drop slot (or back on cancel).
  static final SpringDescription settle =
      critical(const Duration(milliseconds: 360));
}
