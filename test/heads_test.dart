// What counts as a headshot (a tester's film, 31 December 2026): with Twin Shot the upper ball hit the head of the sentinel in
// every pull and the row still said nothing, and balls flew through the top of his helmet.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/game/outline.dart';

import 'support/harness.dart';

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
      final s = quiet(), a = stand(s, 'marine', 420), b = stand(s, 'marine', 450);
      s.streak = 2;
      pull(s, a, [30, 20], pierce: 1);
      expect(s.streak, 0);
      // his steps go up and down, so measure him now
      final (low, high) = headOf(s, a);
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

    test('a shot at the middle of his head is a headshot, wherever he leaps, dives, crouches or charges', () {
      for (final d in enemies.values) {
        for (var i = 0; i < 16; i++) {
          final s = quiet(era: 6), e = stand(s, d.id, 560);
          e.step = i * 0.13;
          if (d.flies) e.alt = 40 + 10.0 * i;
          // a charge, a dive or a leap from its warning to its end
          if (d.charges || d.trick == Trick.swoop || d.trick == Trick.pounce) e.rush = (e.warnTime + e.runTime) * (1 - i / 16);
          if (d.throws) e.act = windUp * i / 16;
          if (e.hidden || e.rolled) continue;
          for (final a in [0.0, -0.35, 0.3, -0.8]) {
            // steep from above he would hit the boulder a giant holds over his head
            if (d.throws && a < -0.5) continue;
            final (x, y) = s.headOf(e);
            final from = (x - 90 * math.cos(a), y - 90 * math.sin(a));
            if (from.$2 < s.groundAt(from.$1) + 6) continue;
            s.shots.add(Shot(from.$1, from.$2, 24000 * math.cos(a), 24000 * math.sin(a), 0)..n = (i + 1) * 64);
            s
              ..reload = 0
              ..step(1 / 240);
            final hit = s.events.where((v) => v.type == Ev.hit).toList(), jar = s.events.any((v) => v.type == Ev.jar);
            s.events.clear();
            // a spice jar hung in the way
            if (jar) continue;
            expect(hit, hasLength(1), reason: '${d.id} at $i, $a');
            expect(hit.first.head, isTrue, reason: '${d.id} at $i, $a');
          }
        }
      }
    });

    testWidgets('the head that is drawn is the head that counts, in every movement and under quick shots', (t) async {
      final p = await Player.open(t, ratio: 1, setup: (p) {
        p.wins.fillRange(0, eras.length, 1);
        p.era = 6;
        p.grant(arm: 1, hero: 0);
        p.reach(6 * levelsPerWorld + 9, step: 4);
      });
      p.app.newRun(seed: 21);
      await p.run(0.2);
      final sim = p.app.sim!;
      while (sim.phase == Phase.choosing) {
        sim.choose(sim.offer.first);
      }
      await p.run(5, until: () => sim.phase == Phase.running);
      for (final quick in [false, true]) {
        final most = <String, double>{};
        // ten at a time, each at another moment of his steps
        final all = enemies.values.toList();
        for (var n = 0; n < all.length; n += 10) {
          sim
            ..foes.clear()
            ..shots.clear()
            ..rocks.clear()
            ..spawnIn = 999
            ..helpIn = 999
            ..xp = -999
            ..aim = 1.1;
          for (final (i, d) in all.skip(n).take(10).indexed) {
            sim.foes.add(Enemy(d, 640, d.flies ? 170 : 0, 1e6, 1e6, 5000 + n + i + (quick ? 500 : 0), i / 10)..act = quick ? 99 : 0.2);
          }
          await p.run(0.1);
          for (var f = 0; f < (quick ? 50 : 130); f++) {
            if (quick && f % 5 == 0) {
              for (final e in sim.foes.toList()) {
                final (x, y) = sim.headOf(e);
                // only this one is hit
                sim.shots.add(Shot(x - 30, y, 1400, 0, 0)..hit.addAll([for (final o in sim.foes) if (o != e) o.uid]));
              }
            }
            await p.run(1 / 60);
            for (final e in sim.foes) {
              if (e.hidden || e.rolled || e.dead) continue;
              final (x, y) = p.game.drawnHead(e);
              final (hx, hy) = sim.headOf(e);
              most[e.def.id] = math.max(most[e.def.id] ?? 0, math.sqrt((x - hx) * (x - hx) + (y - hy) * (y - hy)) / (quick ? e.def.headR : 1));
            }
          }
        }
        expect(most, hasLength(greaterThan(50)));
        for (final MapEntry(key: id, value: far) in most.entries) {
          // his steps rock him a little; under quick shots he leans back, but never so far that the shot flies past his head
          expect(far, lessThan(quick ? 1.0 : 5.0), reason: '$id${quick ? ' under quick shots, in heads' : ''}');
        }
      }
      await p.close();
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
