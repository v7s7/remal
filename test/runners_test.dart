// Who runs, charges, dives or leaps goes on when a shot hits his body (the CEO: "the hit makes them stop running"). A
// headshot stops him, but nobody stands still from one picture to the next.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/sim.dart';

/// A level where nobody comes by himself, and he aims at the sky.
Sim level(int i) {
  final s = Sim.level(allLevels[i], loadout: const Loadout(weapon: 6, rate: 5), seed: 7);
  while (s.phase == Phase.choosing) {
    s.choose(s.offer.first);
  }
  while (s.phase != Phase.running) {
    s.step(1 / 60);
  }
  return s
    ..powers.clear()
    ..foes.clear()
    ..jars.clear()
    ..shots.clear()
    ..events.clear()
    ..spawnIn = 999
    ..helpIn = 999
    ..xp = -9999
    ..aim = aimMax;
}

Enemy foe(Sim s, String id, double x, {double act = 99}) {
  final e = Enemy(enemies[id]!, x, 0, 1e6, 1e6, 900 + s.foes.length, 0.1)..act = act;
  s.foes.add(e);
  return e;
}

/// A shot that is in him in the next moment.
void hit(Sim s, Enemy e, {bool head = false}) {
  final b = e.def.box;
  // behind the head, in the middle of what can be hit
  final (x, y) = head ? s.headOf(e) : (e.left + e.def.w * (b.$1 * 0.3 + b.$3 * 0.7), s.enemyBase(e) + e.def.h * (1 - (b.$2 + b.$4) / 2));
  s.shots.add(Shot(x - (head ? 14 : 1), y, 900, 0, 0));
}

/// How far he comes in every picture of 1/60 s, and how high he is.
(List<double>, List<double>) walk(Sim s, Enemy e, double seconds, {void Function(int)? at}) {
  final steps = <double>[], high = <double>[];
  for (var i = 0; i < seconds * 60; i++) {
    at?.call(i);
    s
      ..reload = 0
      ..jars.clear();
    final x = e.x;
    s.step(1 / 60);
    steps.add(x - e.x);
    high.add(e.alt + Sim.lift(e));
  }
  return (steps, high);
}

void main() {
  final chargers = [for (final e in enemies.values) if (e.charges || e.trick == Trick.pounce || e.trick == Trick.swoop) e.id];

  test('somebody who runs is as fast after a hit in the body as before it', () {
    for (final id in ['hyena', 'corsair', 'locust']) {
      final a = level(12), b = level(12), free = foe(a, id, 620), shot = foe(b, id, 620);
      walk(a, free, 1.2);
      walk(b, shot, 1.2, at: (i) => i == 20 || i == 32 || i == 44 ? hit(b, shot) : null);
      expect(shot.hp, lessThan(shot.maxHp), reason: id);
      // the push of the shot is all that he loses
      expect(shot.x - free.x, inInclusiveRange(0, 22), reason: '$id is stopped by a hit');
    }
  });

  test('a charge goes on when it is hit in the body, and ends with a headshot', () {
    expect(chargers, contains('bear'));
    for (final id in chargers) {
      final s = level(25), e = foe(s, id, 600);
      if (e.def.flies) e.alt = 150;
      e.rush = e.runTime;
      walk(s, e, 0.1);
      hit(s, e);
      walk(s, e, 0.1);
      expect(e.hp, lessThan(e.maxHp), reason: '$id was not hit');
      expect(e.rush, greaterThan(0), reason: id);
      expect(e.slow, 0, reason: '$id slows down');
      s.events.clear();
      for (var i = 0; i < 12 && e.rush > 0; i++) {
        hit(s, e, head: true);
        s.step(1 / 60);
      }
      expect(e.rush, 0, reason: '$id: a headshot still stops it');
      expect(s.events.map((x) => x.type), contains(Ev.trip), reason: id);
    }
  });

  test('nobody stands still or drops from one picture to the next when he is stopped', () {
    for (final id in chargers) {
      for (final from in [0.05, 0.25, 0.45]) {
        final s = level(25), e = foe(s, id, 600);
        if (e.def.flies) e.alt = 150;
        e.rush = e.runTime;
        final (before, up) = walk(s, e, from);
        while (e.rush > 0) {
          hit(s, e, head: true);
          final (a, b) = walk(s, e, 1 / 60);
          before.addAll(a);
          up.addAll(b);
        }
        final (after, down) = walk(s, e, 0.5);
        final steps = [before.last, ...after], high = [up.last, ...down], most = before.reduce(math.max);
        for (var i = 1; i < steps.length; i++) {
          expect(steps[i - 1] - steps[i], lessThan(most * 0.42), reason: '$id at $from: from ${steps[i - 1].toStringAsFixed(1)} to ${steps[i].toStringAsFixed(1)} units in picture $i');
          if (!e.def.flies) expect(high[i - 1] - high[i], lessThan(14), reason: '$id at $from falls ${(high[i - 1] - high[i]).toStringAsFixed(1)} units in picture $i');
        }
      }
    }
  });
}
