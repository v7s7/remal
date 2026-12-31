// What counts as a headshot (a tester's film, 31 December 2026): with Twin Shot the upper ball hit the head of the sentinel in
// every pull and the row still said nothing, and balls flew through the top of his helmet.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/game/outline.dart';

/// A run without anybody, and he does not shoot by himself.
Sim quiet({int era = 0, int arm = 0, Map<Power, int> powers = const {}}) {
  final s = Sim(era: eras[era], loadout: Loadout(arm: arm), seed: 4);
  s.choose(s.offer.first);
  while (s.phase != Phase.running) {
    s.step(1 / 60);
  }
  return s
    ..powers.clear()
    ..powers.addAll(powers)
    ..foes.clear()
    ..shots.clear()
    ..events.clear()
    ..spawnIn = 999
    ..helpIn = 999
    ..reload = 0;
}

/// He stands still at [x], or as good as.
Enemy stand(Sim s, String id, double x, {double shield = 0}) {
  final e = Enemy(enemies[id]!, x, 0, 1e6, 1e6, 900 + s.foes.length, 0)
    ..shield = shield
    ..maxShield = shield
    ..act = 99;
  s.foes.add(e);
  return e;
}

/// How high above the feet of [e] his head begins and ends, by the painting.
(double, double) headOf(Sim s, Enemy e) {
  final y = s.headOf(e).$2 - s.enemyBase(e);
  return (y - e.def.headR, y + e.def.headR + e.def.crown);
}

/// One pull whose shots fly level at these heights above the feet of [e], the first one first. What it did.
List<SimEvent> pull(Sim s, Enemy e, List<double> high, {int no = 1, int pierce = 0}) {
  for (final (i, h) in high.indexed) {
    s.shots.add(Shot(e.left - 60, s.enemyBase(e) + h, weapons[0].speed, 0, pierce, extra: i > 0)..n = no * 64 + i * 8);
  }
  final all = <SimEvent>[];
  for (var t = 0.0; t < 1.5 && s.shots.isNotEmpty; t += 1 / 240) {
    s
      ..reload = 0
      ..step(1 / 240);
    all.addAll(s.events);
    s.events.clear();
  }
  return all;
}

void main() {
  group('one pull of the trigger is one headshot, whichever of its shots hit the head', () {
    test('the film: the first ball hits the shield, the one above it the head, pull after pull', () {
      for (final arm in [0, 4, 10]) {
        final s = quiet(era: 6, arm: arm, powers: {Power.twin: 1, Power.pierce: 1}), e = stand(s, 'sentinel', heroX + 430, shield: 1e6);
        var heads = 0, shields = 0;
        for (var t = 0.0; t < 10; t += 1 / 240) {
          // the second one flies up by the fan, so the first has to go into the shield
          final (hx, hy) = s.headOf(e);
          final (mx, my) = s.muzzle(s.aim);
          s
            ..aim = math.atan2(hy - my, hx - mx) - s.fanOf(s.me)[1]
            ..step(1 / 240);
          e.x = heroX + 430;
          for (final v in s.events) {
            if (v.type == Ev.hit && v.head) heads++;
            if (v.type == Ev.clang) shields++;
          }
          s.events.clear();
          expect(s.streak, heads, reason: 'weapon $arm: every one of them counts, and none ends the row');
        }
        expect([heads > 3, shields > 3], [true, true], reason: 'weapon $arm: $heads heads, $shields shields');
      }
    });

    test('both on the head count once', () {
      final s = quiet(), e = stand(s, 'marine', 500);
      final (low, high) = headOf(s, e);
      final all = pull(s, e, [(low + high) / 2, high - 3]);
      expect(all.where((v) => v.type == Ev.hit && v.head), hasLength(2));
      expect([s.streak, s.headshots], [1, 1]);
    });

    test('an extra shot in the body ends no row, the first one alone does', () {
      final s = quiet(), e = stand(s, 'marine', 500);
      final (low, high) = headOf(s, e);
      final mid = (low + high) / 2;
      s.streak = 4;
      pull(s, e, [mid, 30]);
      expect(s.streak, 5);
      // the first one goes past him, the second into his legs
      pull(s, e, [high + 30, 30], no: 2);
      expect(s.streak, 5);
      pull(s, e, [30, 40], no: 3);
      expect(s.streak, 0);
    });

    test('a head behind the one it has gone through does not count', () {
      final s = quiet(), a = stand(s, 'marine', 420), b = stand(s, 'marine', 520);
      final (low, high) = headOf(s, a);
      s.streak = 2;
      pull(s, a, [30, 20], pierce: 1);
      expect(s.streak, 0);
      final all = pull(s, a, [(low + high) / 2], no: 2, pierce: 1);
      expect([for (final v in all) if (v.type == Ev.hit && v.head) v.foe], [a, b]);
      expect(s.streak, 1);
    });

    test('the outer balls of a scatter gun count too', () {
      final arm = weapons.indexWhere((w) => w.pellets > 1), s = quiet(arm: arm);
      s.reload = 0.9999;
      while (s.shots.isEmpty) {
        s.step(1 / 240);
      }
      expect(s.shots.where((x) => x.side), isEmpty);
      expect(s.shots.where((x) => !x.extra), hasLength(1), reason: 'only the first goes exactly where he aims');
    });

    test('every shot in the air has a number of its own, also alone', () {
      final s = quiet(arm: 0, powers: {Power.twin: 3, Power.quick: 3});
      for (var t = 0.0; t < 3; t += 1 / 240) {
        s.step(1 / 240);
        expect({for (final x in s.shots) x.n}, hasLength(s.shots.length));
      }
    });
  });

  group('a head is where it is painted', () {
    test('what stands out above the circle is really painted, for every enemy', () {
      for (final d in enemies.values.where((d) => d.crown > 0)) {
        final hx = (d.head.$1 - 0.5) * d.w, top = (1 - d.head.$2) * d.h + d.headR + d.crown - d.h / Outline.n;
        expect([for (var x = hx - d.headR; x <= hx + d.headR * 1.4; x += 0.5) Outline.of(d).at(x, top)], contains(true), reason: d.id);
      }
    });

    test('no level shot goes through his head or his neck, and the top is a headshot', () {
      for (final d in enemies.values) {
        if (d.flies) continue;
        final s = quiet(era: 6), e = stand(s, d.id, 560);
        if (e.hidden) continue;
        final (low, high) = headOf(s, e);
        // close to the ground the sand, which goes up and down, takes the shot
        for (var y = high; y > math.max(low - 14, 18); y -= 2) {
          e
            ..x = 560
            ..step = 0
            ..hp = 1e6;
          final hits = pull(s, e, [y]).where((v) => v.type == Ev.hit || v.type == Ev.clang);
          expect(hits, isNotEmpty, reason: '${d.id} at ${y.toStringAsFixed(1)}, head $low to $high');
          if (y > high - 1.5 && hx(d) < 0.25) expect(hits.first.head, isTrue, reason: '${d.id} at the top of his head');
        }
      }
    });

    test('the helmet of the sentinel counts, what flies above it does not', () {
      final s = quiet(era: 6), e = stand(s, 'sentinel', 500);
      final (_, high) = headOf(s, e);
      expect(pull(s, e, [high]).where((v) => v.type == Ev.hit && v.head), hasLength(1));
      expect(pull(s, e, [high + shotEdge + 5], no: 2).where((v) => v.type == Ev.hit), isEmpty);
    });

    test('a duel in a link goes by the old rules, so old links stay good', () {
      final s = duelSim(3, hero: 0, outfit: 0);
      while (s.phase != Phase.running) {
        if (s.phase == Phase.choosing) s.choose(s.offer.first);
        s.step(duelStep);
      }
      s
        ..foes.clear()
        ..shots.clear()
        ..spawnIn = 999;
      final e = stand(s, 'jerboa', 500);
      final (_, high) = headOf(s, e);
      s.shots.add(Shot(e.left - 40, s.enemyBase(e) + high, weapons[0].speed, 0, 0));
      for (var i = 0; i < 120; i++) {
        s
          ..reload = 0
          ..step(duelStep);
        expect(s.events.where((v) => v.type == Ev.hit), isEmpty);
        s.events.clear();
      }
    });
  });
}

/// How far from the front his head begins: of those with the head in front it is the first thing a shot meets.
double hx(EnemyDef d) => d.head.$1 - d.headR / d.w;
