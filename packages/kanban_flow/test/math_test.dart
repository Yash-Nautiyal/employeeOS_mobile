import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_flow/src/math/auto_scroll.dart';
import 'package:kanban_flow/src/math/drop_index.dart';
import 'package:kanban_flow/src/math/order_key.dart';
import 'package:kanban_flow/src/math/spring.dart';

void main() {
  group('KanbanSpring', () {
    test('settle constant solves (1 + x)e^-x = ε', () {
      for (final eps in [1e-2, 1e-3, 1e-4]) {
        final x = KanbanSpring.settleConstant(eps);
        expect((1 + x) * math.exp(-x), closeTo(eps, 1e-12));
      }
      expect(KanbanSpring.settleConstant(1e-3), closeTo(9.2335, 1e-4));
    });

    test('damping ratio is exactly 1', () {
      for (final s in [
        KanbanSpring.lift,
        KanbanSpring.displace,
        KanbanSpring.settle
      ]) {
        final zeta = s.damping / (2 * math.sqrt(s.stiffness * s.mass));
        expect(zeta, closeTo(1, 1e-12));
      }
    });

    test('released from rest: settles to ε at T, never overshoots', () {
      const settle = Duration(milliseconds: 300);
      final sim = SpringSimulation(KanbanSpring.critical(settle), 100, 0, 0);
      expect(sim.x(0.3), closeTo(100 * KanbanSpring.settleEpsilon, 1e-9));
      var prev = sim.x(0);
      for (var i = 1; i <= 2000; i++) {
        final x = sim.x(i * 0.001);
        expect(x, greaterThanOrEqualTo(0)); // no overshoot past target
        expect(x, lessThanOrEqualTo(prev)); // monotonic approach
        prev = x;
      }
    });

    test('keeps initial velocity: dx/dt(0) = v0 (no jerk on release)', () {
      final sim = SpringSimulation(KanbanSpring.settle, 0, 200, 1500);
      expect(sim.dx(0), closeTo(1500, 1e-9));
      expect(sim.x(0), closeTo(0, 1e-9));
    });
  });

  group('KanbanAutoScroll', () {
    const w = 375.0;
    final zone = KanbanAutoScroll.edgeExtent(w);
    const vmax = KanbanAutoScroll.defaultMaxSpeed;

    test('edge zone is 15% of viewport clamped to [48, 120]', () {
      expect(KanbanAutoScroll.edgeExtent(375), closeTo(56.25, 1e-12));
      expect(KanbanAutoScroll.edgeExtent(200), 48);
      expect(KanbanAutoScroll.edgeExtent(1200), 120);
    });

    test('zero in the middle and at the zone border', () {
      expect(KanbanAutoScroll.velocity(w / 2, w), 0);
      expect(KanbanAutoScroll.velocity(zone, w), 0);
      expect(KanbanAutoScroll.velocity(w - zone, w), 0);
    });

    test('full speed at the edge and beyond it', () {
      expect(KanbanAutoScroll.velocity(0, w), -vmax);
      expect(KanbanAutoScroll.velocity(-30, w), -vmax);
      expect(KanbanAutoScroll.velocity(w, w), vmax);
      expect(KanbanAutoScroll.velocity(w + 30, w), vmax);
    });

    test('continuous on entry: no jump (old code jumped to 25%)', () {
      final v = KanbanAutoScroll.velocity(zone - 0.5, w).abs();
      expect(v, lessThan(vmax * 1e-6));
    });

    test('monotonic and symmetric', () {
      var prev = 0.0;
      for (var p = zone; p >= -10; p -= 0.25) {
        final v = KanbanAutoScroll.velocity(p, w);
        expect(v, lessThanOrEqualTo(prev));
        expect(KanbanAutoScroll.velocity(w - p, w), closeTo(-v, 1e-9));
        prev = v;
      }
    });

    test('frame-rate independent: 60 Hz and 120 Hz travel equally', () {
      double run(int hz) {
        var offset = 0.0;
        final v = KanbanAutoScroll.velocity(w - 10, w);
        for (var i = 0; i < hz; i++) {
          offset = KanbanAutoScroll.step(
              offset: offset,
              velocity: v,
              dtSeconds: 1 / hz,
              minExtent: 0,
              maxExtent: 1e9);
        }
        return offset;
      }

      expect(run(60), closeTo(run(120), 1e-6));
    });

    test('step clamps to the scroll range', () {
      expect(
          KanbanAutoScroll.step(
              offset: 10,
              velocity: -vmax,
              dtSeconds: 1,
              minExtent: 0,
              maxExtent: 500),
          0);
    });

    test('narrow viewport splits at the middle', () {
      expect(KanbanAutoScroll.velocity(20, 40), 0);
      expect(KanbanAutoScroll.velocity(0, 40), -vmax);
    });
  });

  group('KanbanDropIndex', () {
    final extents = [94.0, 94.0, 120.0];
    final mids = KanbanDropIndex.midpoints(extents, start: 12, gap: 16);

    test('midpoints use visual extent, not extent + gap', () {
      expect(mids, [12 + 47, 12 + 110 + 47, 12 + 220 + 60]);
    });

    test('raw index counts midpoints above y', () {
      expect(KanbanDropIndex.resolve(y: 0, midpoints: mids, extents: extents),
          0);
      expect(
          KanbanDropIndex.resolve(
              y: mids[0] + 1, midpoints: mids, extents: extents),
          1);
      expect(
          KanbanDropIndex.resolve(y: 1e6, midpoints: mids, extents: extents),
          3);
    });

    test('hysteresis holds inside the dead band, switches outside', () {
      final h = KanbanDropIndex.hysteresisFor(94); // min(8, 14.1) = 8
      expect(h, 8);
      int at(double y, int cur) => KanbanDropIndex.resolve(
          y: y, midpoints: mids, extents: extents, current: cur);
      expect(at(mids[0] + h - 0.01, 0), 0);
      expect(at(mids[0] + h + 0.01, 0), 1);
      expect(at(mids[0] - h + 0.01, 1), 1);
      expect(at(mids[0] - h - 0.01, 1), 0);
    });

    test('hysteresis jumps several slots in one call', () {
      expect(
          KanbanDropIndex.resolve(
              y: 1e6, midpoints: mids, extents: extents, current: 0),
          3);
    });

    test('small items use 15% of their extent', () {
      expect(KanbanDropIndex.hysteresisFor(20), closeTo(3, 1e-12));
    });

    test('slotShift matches remove-then-insert for every move', () {
      for (var n = 1; n <= 7; n++) {
        for (var from = 0; from < n; from++) {
          for (var to = 0; to < n; to++) {
            final list = List.generate(n, (i) => i)..removeAt(from);
            list.insert(to, from);
            for (var i = 0; i < n; i++) {
              if (i == from) continue;
              final expected = list.indexOf(i) - i;
              expect(KanbanDropIndex.slotShift(index: i, from: from, to: to),
                  expected,
                  reason: 'n=$n from=$from to=$to i=$i');
            }
          }
        }
      }
    });

    test('slotShift across lists', () {
      // Item left this list: everything after it closes the gap.
      expect(KanbanDropIndex.slotShift(index: 0, from: 1), 0);
      expect(KanbanDropIndex.slotShift(index: 2, from: 1), -1);
      // Item arriving at slot 1: items from 1 on open the gap.
      expect(KanbanDropIndex.slotShift(index: 0, to: 1), 0);
      expect(KanbanDropIndex.slotShift(index: 1, to: 1), 1);
    });
  });

  group('KanbanOrderKey', () {
    test('first key, neighbours, and midpoint', () {
      expect(KanbanOrderKey.between(null, null), 'a0');
      expect(KanbanOrderKey.between('a0', null), 'a1');
      expect(KanbanOrderKey.between(null, 'a0'), 'Zz');
      expect(KanbanOrderKey.between('a0', 'a1'), 'a0V');
      expect(KanbanOrderKey.between('az', null), 'b00');
    });

    test('2000 random inserts stay strictly ordered', () {
      final rng = math.Random(42);
      final keys = <String>[];
      for (var i = 0; i < 2000; i++) {
        final at = rng.nextInt(keys.length + 1);
        final a = at == 0 ? null : keys[at - 1];
        final b = at == keys.length ? null : keys[at];
        final k = KanbanOrderKey.between(a, b);
        if (a != null) expect(a.compareTo(k), lessThan(0));
        if (b != null) expect(k.compareTo(b), lessThan(0));
        keys.insert(at, k);
      }
      final sorted = [...keys]..sort();
      expect(keys, sorted);
    });

    test('append and prepend 1000 times grow keys slowly', () {
      var last = KanbanOrderKey.between(null, null);
      var first = last;
      for (var i = 0; i < 1000; i++) {
        last = KanbanOrderKey.between(last, null);
        first = KanbanOrderKey.between(null, first);
      }
      // Integer head grows logarithmically: 1000 < 62^2.
      expect(last.length, lessThanOrEqualTo(3));
      expect(first.length, lessThanOrEqualTo(3));
    });

    test('spread gives ascending keys', () {
      final keys = KanbanOrderKey.spread(50);
      expect(keys, [...keys]..sort());
      expect(keys.toSet().length, 50);
    });

    test('rejects bad input', () {
      expect(() => KanbanOrderKey.between('a1', 'a0'), throwsArgumentError);
      expect(() => KanbanOrderKey.between('a0', 'a0'), throwsArgumentError);
      expect(() => KanbanOrderKey.between('a0V0', null), throwsArgumentError);
      expect(() => KanbanOrderKey.between('b', null), throwsArgumentError);
      expect(() => KanbanOrderKey.between('?', null), throwsArgumentError);
    });
  });
}
