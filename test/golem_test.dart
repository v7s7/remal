import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/sim.dart';
import 'package:rimal2/game/golem.dart';

double _far((double, double) a, (double, double) b) => math.sqrt(math.pow(a.$1 - b.$1, 2) + math.pow(a.$2 - b.$2, 2));

/// The sand giant is a puppet. The rules know nothing about it, so his head,
/// his feet and his boulder have to stay where the rules expect them.
void main() {
  final def = enemies['golem']!, w = def.w, h = def.h;
  double px(double u) => (u - 0.5) * w;
  double py(double v) => (v - 1) * h;
  final headAt = (px(def.head.$1), py(def.head.$2));

  /// One fight, a frame at a time: he walks, lifts for 0.9 seconds, throws, and
  /// gets angry in the middle of the next walk.
  Iterable<(double, GolemPose)> fight() sync* {
    const frame = 1 / 60;
    for (var t = 0.0; t < 9; t += frame) {
      final lift = t < 2 ? 0.0 : (t < 2.9 ? (t - 2) / 0.9 : 0.0), threw = t < 2.9 ? 9.0 : t - 2.9, rage = t < 5 ? 9.0 : t - 5;
      yield (t, GolemPose(def, t, 0.3, lift: lift, threw: threw, rage: rage));
    }
  }

  test('his head stays where a headshot is counted', () {
    for (final (t, p) in fight()) {
      expect(_far(p.head.at(headAt.$1, headAt.$2), headAt), lessThan(1.6), reason: 'at ${t.toStringAsFixed(2)}');
    }
  });

  test('a foot is always on the sand, and none goes under it', () {
    for (final (t, p) in fight()) {
      double low(Place leg, double left, double right, double sole) => math.max(leg.at(px(left), py(sole)).$2, leg.at(px(right), py(sole)).$2) - py(sole);
      final l = low(p.legL, 0.14, 0.415, 0.977), r = low(p.legR, 0.66, 0.895, 0.98), why = 'at ${t.toStringAsFixed(2)}';
      expect(l, lessThan(0.01), reason: 'left foot, $why');
      expect(r, lessThan(0.01), reason: 'right foot, $why');
      expect(math.max(l, r), greaterThan(-0.01), reason: 'both feet in the air, $why');
    }
  });

  test('nothing jumps from one picture to the next', () {
    GolemPose? before;
    for (final (t, p) in fight()) {
      final b = before;
      before = p;
      if (b == null) continue;
      final why = 'at ${t.toStringAsFixed(2)}';
      for (final (name, now, then, u, v, most) in [
        // an arm that throws is fast, about 15 units in a picture. A real jump
        // would be a turn the wrong way round: more than 60.
        ('left fist', p.armL, b.armL, 0.1, 0.62, 20.0),
        ('right fist', p.armR, b.armR, 0.862, 0.625, 20.0),
        ('left foot', p.legL, b.legL, 0.28, 0.977, 1.6),
        ('right foot', p.legR, b.legR, 0.78, 0.98, 1.6),
        ('belly', p.body, b.body, 0.5, 0.6, 1.2),
      ]) {
        expect(_far(now.at(px(u), py(v)), then.at(px(u), py(v))), lessThan(most), reason: '$name, $why');
      }
    }
  });

  test('the boulder leaves his hands where the rules let it fly', () {
    final sim = Sim(era: eras[0], loadout: const Loadout(), seed: 1);
    final boss = Enemy(def, 600, 0, 100, 100, 1, 0);
    final (x, y) = sim.rockAt(boss);
    final held = GolemPose(def, 3, 0, lift: 1).boulder!;
    expect(held.$1, closeTo(x - boss.x, 0.01));
    expect(-held.$2, closeTo(y - sim.enemyBase(boss), 0.01));
    expect(held.$3, closeTo(1, 0.001));
    // it comes up behind his head, and both fists are on it
    expect(GolemPose(def, 3, 0, lift: 0.3).boulder, isNull);
    final up = GolemPose(def, 3, 0, lift: 1);
    expect(_far(up.armL.at(px(0.1), py(0.62)), (held.$1, held.$2)), lessThan(34));
    expect(_far(up.armR.at(px(0.862), py(0.625)), (held.$1, held.$2)), lessThan(34));
  });

  test('the throw starts in the pose the lift ended in', () {
    final lifted = GolemPose(def, 3, 0, lift: 1), thrown = GolemPose(def, 3, 0, threw: 0);
    for (final (a, b) in [(lifted.armL, thrown.armL), (lifted.armR, thrown.armR), (lifted.body, thrown.body)]) {
      expect(_far(a.at(px(0.5), py(0.5)), b.at(px(0.5), py(0.5))), lessThan(0.01));
      expect(_far(a.at(px(0.1), py(0.62)), b.at(px(0.1), py(0.62))), lessThan(0.01));
    }
    expect(thrown.boulder, isNull);
  });

  test('a beaten giant falls as he was painted', () {
    final p = GolemPose(def, 3.3, 0.4, lift: 0.7, threw: 0.1, rage: 0.2, bend: 0);
    for (final part in [p.body, p.head, p.armL, p.armR, p.legL, p.legR]) {
      expect(_far(part.at(10, -40), (10, -40)), lessThan(0.001));
    }
    expect(p.boulder, isNull);
  });

  test('his steps come one after the other, two in a stride', () {
    var steps = 0, last = GolemPose.foot(0, 0.3);
    for (var t = 0.0; t < GolemPose.stride * 5; t += 1 / 60) {
      final now = GolemPose.foot(t, 0.3);
      expect(now - last, anyOf(0, 1));
      steps += now - last;
      last = now;
    }
    expect(steps, 10);
  });
}
