// The CEO, 29 December 2026: "the push-back is too strong, he goes back faster than he comes". Now everybody has a weight
// ([Weight]), and however many shots hit him, he comes on.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/gear.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';

/// A level where nobody comes by himself.
Sim level({Loadout loadout = const Loadout(), Map<Power, int> powers = const {}, bool duel = false}) {
  final s = duel ? Sim(era: eras[2], loadout: loadout, seed: 7, duel: true) : Sim.level(allLevels[25], loadout: loadout, seed: 7);
  while (s.phase != Phase.running) {
    s.phase == Phase.choosing ? s.choose(s.offer.first) : s.step(1 / 60);
  }
  return s
    ..powers.clear()
    ..powers.addAll(powers)
    ..foes.clear()
    ..jars.clear()
    ..shots.clear()
    ..events.clear()
    ..spawnIn = 999
    ..helpIn = 999
    ..xp = -1e9;
}

Enemy foe(Sim s, String id, double x) {
  final def = enemies[id]!, e = Enemy(def, x, def.flies ? 90 : 0, 1e12, 1e12, 900 + s.foes.length, 0.4);
  // a boss with a boulder over his head would let it fall on himself, and a slinger stands still
  e.act = 1e9;
  s.foes.add(e);
  return e;
}

/// How far he comes in [seconds], in shares of what his own speed asks for. [shoots]: he aims at his body all the time.
double comes(String id, {required bool shoots, Loadout loadout = const Loadout(), Map<Power, int> powers = const {}, bool duel = false, double seconds = 8}) {
  final s = level(loadout: loadout, powers: powers, duel: duel), e = foe(s, id, 620);
  var way = 0.0;
  for (var i = 0; i < seconds * 120; i++) {
    final x = e.x;
    final (mx, my) = s.muzzle(s.aim);
    s.aim = shoots ? math.atan2(s.enemyBase(e) + e.def.h * 0.45 - my, e.x - mx).clamp(aimMin, aimMax) : aimMax;
    if (!shoots) s.reload = 0;
    s
      ..charge = 0
      ..step(1 / 120)
      ..events.clear()
      ..jars.clear();
    s.foes.removeWhere((o) => o != e);
    way += x - e.x;
    // he stays where the fight is
    if (e.x < 430 || e.x > 780) e.x = 620;
  }
  return way / seconds / (e.def.speed * enemySpeedScale);
}

/// All that throws back most, together.
const most = {Power.heavy: 2, Power.twin: 3, Power.quick: 3};

void main() {
  test('however many shots hit somebody, he comes on, whoever he is', () {
    for (final load in const [Loadout(weapon: 60, rate: 60, arm: 12), Loadout(weapon: 15, rate: 12, arm: 11), Loadout(weapon: 200, rate: 200, arm: 1)]) {
      for (final d in enemies.values) {
        final free = comes(d.id, shoots: false), shot = comes(d.id, shoots: true, loadout: load, powers: most);
        expect(shot, greaterThan(free * (d.weight == Weight.light ? 0.1 : 0.2)), reason: '${d.id} with weapon ${load.arm}: $shot of $free');
      }
    }
  });

  test('a light one loses most of his way, a heavy one little', () {
    double left(String id) => comes(id, shoots: true, loadout: const Loadout(weapon: 60, rate: 60, arm: 12), powers: most) / comes(id, shoots: false);
    // all of them walk, so only their weight is different
    final light = left('viper'), mid = left('marine'), heavy = left('brute');
    expect(light, lessThan(mid));
    expect(mid, lessThan(heavy));
    expect(heavy, greaterThan(0.5));
  });

  test('one hit pushes a light one further than a heavy one, and a boss hardly', () {
    double far(String id) {
      final s = level(), e = foe(s, id, 500);
      s.reload = 0;
      s.shots.add(Shot(e.left - 1, s.enemyBase(e) + e.def.h * 0.4, 900, 0, 0));
      for (var i = 0; i < 6 && e.hp == e.maxHp; i++) {
        s.step(1 / 240);
      }
      expect(e.hp, lessThan(e.maxHp), reason: id);
      return e.def.weight.room - e.give;
    }

    final all = [for (final id in ['jackal', 'marine', 'brute', 'chief']) far(id)];
    expect(all, [...all]..sort((a, b) => b.compareTo(a)));
    expect(all.toSet(), hasLength(4));
  });

  test('everybody has a weight that goes with how he looks', () {
    expect([for (final id in ['scorpion', 'kite', 'locust', 'jerboa', 'gazelle', 'fennec']) enemies[id]!.weight], everyElement(Weight.light));
    expect([for (final id in ['hyena', 'marine', 'wolf', 'beetle', 'eagle', 'porcupine']) enemies[id]!.weight], everyElement(Weight.mid));
    expect([for (final id in ['ibex', 'brute', 'bear', 'basalt', 'sentinel', 'camel', 'big_hawk', 'big_viper']) enemies[id]!.weight], everyElement(Weight.heavy));
    expect([for (final e in enemies.values) if (e.isBoss) e.weight], everyElement(Weight.boss));
  });

  test('in a duel by link everything stays as it was', () {
    // there a hit still pushes as far as the first one did, so old links play the same
    final s = level(loadout: const Loadout(fair: true), duel: true), e = foe(s, 'marine', 500);
    for (var i = 0; i < 20; i++) {
      s.shots.add(Shot(e.left + e.def.box.$1 * e.def.w - 1, s.enemyBase(e) + e.def.h * 0.4, 900, 0, 0));
    }
    s
      ..reload = 0
      ..step(1 / 360);
    expect(e.shove, closeTo(20 * 6 * shoveMul - 420 / 360, 0.01));
    expect(e.give, e.def.weight.room);
  });

  test('the shield push throws a light one furthest', () {
    double far(String id) {
      final s = level(loadout: const Loadout(hero: guard)), e = foe(s, id, 400);
      s
        ..aim = aimMax
        ..charge = 1
        ..strike();
      var top = e.x;
      for (var i = 0; i < 180; i++) {
        s
          ..reload = 0
          ..step(1 / 60);
        top = math.max(top, e.x);
      }
      return top - 400;
    }

    final light = far('jackal'), mid = far('marine'), heavy = far('brute'), boss = far('chief');
    expect([light > mid, mid > heavy, heavy > boss, boss > 0], everyElement(isTrue), reason: '$light $mid $heavy $boss');
  });

  test('the dog pushes nobody, and holds a light one longer than a heavy one', () {
    (double, double) bite(String id, {bool strike = false}) {
      final s = level(loadout: const Loadout(hero: hunter)), e = foe(s, id, strike ? 420 : heroX + 190);
      s.aim = aimMax;
      if (strike) {
        s
          ..charge = 1
          ..strike();
      } else {
        s.helpIn = 0;
      }
      var held = 0.0, back = 0.0;
      for (var i = 0; i < 60 * 9; i++) {
        final x = e.x;
        s
          ..reload = 0
          ..step(1 / 60);
        s.helpIn = 99;
        back = math.max(back, e.x - x);
        if (e.hound) held += 1 / 60;
        if (held > 0 && !e.hound) break;
      }
      return (held, back);
    }

    for (final strike in [false, true]) {
      final [(light, a), (mid, b), (heavy, c), (boss, d)] = [for (final id in ['jackal', 'marine', 'brute', 'chief']) bite(id, strike: strike)];
      expect([a, b, c, d], everyElement(0), reason: 'strike $strike: nobody goes back');
      expect([light > mid, mid > heavy, heavy > boss, boss > 0.3], everyElement(isTrue), reason: '$light $mid $heavy $boss');
    }
  });

  test('whoever is held in the middle of a leap comes down and then stands, nobody hangs in the air', () {
    for (final d in enemies.values) {
      if (d.motion != Motion.bound && d.motion != Motion.hop) continue;
      for (var k = 0.0; k < 1; k += 0.07) {
        final s = level(), e = Enemy(d, 560, 0, 1e12, 1e12, 900, k)..act = 1e9;
        s
          ..foes.add(e)
          ..aim = aimMax;
        final from = s.enemyBase(e) - s.groundAt(e.x);
        e.net = 2;
        var up = from;
        for (var t = 0.0; t < 1.9; t += 1 / 60) {
          s
            ..reload = 9
            ..step(1 / 60);
          final now = s.enemyBase(e) - s.groundAt(e.x);
          expect((now - up).abs(), lessThan(14), reason: '${d.id} jumps');
          up = now;
          if (t > 0.95) expect(now, lessThan(1), reason: '${d.id} hangs in the air, caught at $k');
        }
      }
    }
  });

  test('taking gear apart brings back all gold that went into it, and the material is used up', () {
    final p = Profile()
      ..reach(12)
      ..wear(0)
      ..gold = 50000
      ..stuff[0] = 200;
    expect(p.canTakeApart(0), isFalse, reason: 'nothing was put into it yet');
    expect([p.takeApart(0), p.gold], [0, 50000]);
    expect(p.canTakeApart(40), isFalse, reason: 'he does not own it');
    while (p.improve(0)) {}
    expect(p.gearStep[0], gearSteps);
    final (gold, stuff) = gearSpent(gear[0], gearSteps);
    expect([p.gold, p.stuff[0]], [50000 - gold, 200 - stuff]);
    expect(p.takeApart(0), gold);
    expect([p.gold, p.stuff[0], p.gearStep[0], p.wearing(0)], [50000, 200 - stuff, 1, true]);
    // and once more: nothing left to take out
    expect([p.takeApart(0), p.gold], [0, 50000]);
  });
}
