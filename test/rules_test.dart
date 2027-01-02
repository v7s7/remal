import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/strings.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/daily.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/faces.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/ui/numbers.dart';

Sim started({int era = 0, int seed = 1, Loadout loadout = const Loadout()}) {
  final s = Sim(era: eras[era], loadout: loadout, seed: seed);
  s.choose(s.offer.first);
  return s;
}

/// Clears powers so damage can be checked exactly.
Sim plain({int era = 0, Loadout loadout = const Loadout()}) {
  final s = started(era: era, loadout: loadout);
  s.powers.clear();
  s.secondWinds = 0;
  s.spawnIn = 999;
  return s;
}

Enemy put(Sim s, String id, double x, {double hp = 100}) {
  final e = Enemy(enemies[id]!, x, 0, hp, hp, 900 + s.foes.length, 0);
  s.foes.add(e);
  return e;
}

/// Fires one shot from the current aim and lets it land.
List<SimEvent> shootAt(Sim s, double x, double y) {
  for (var i = 0; i < 6; i++) {
    final (mx, my) = s.muzzle(s.aim);
    s.aim = math.atan2(y - my, x - mx);
  }
  s.reload = 0.9999;
  final all = <SimEvent>[];
  for (var i = 0; i < 120; i++) {
    s.step(1 / 240);
    all.addAll(s.events);
    s.events.clear();
    if (all.any((e) => e.type == Ev.hit)) break;
  }
  return all;
}

void main() {
  group('damage', () {
    test('a head hit does double, a body hit does normal damage', () {
      final s = plain(), e = put(s, 'marine', 420);
      final (hx, hy) = s.headOf(e);
      expect(shootAt(s, hx, hy).firstWhere((v) => v.type == Ev.hit).head, isTrue);
      expect(e.hp, closeTo(98, 0.001));
      final low = shootAt(s, e.x, s.groundAt(e.x) + 25).firstWhere((v) => v.type == Ev.hit);
      expect(low.head, isFalse);
      expect(e.hp, closeTo(97, 0.001));
    });

    test('weapon level raises damage, not fire rate', () {
      final a = plain(), b = plain(loadout: const Loadout(weapon: 4));
      expect(b.damage, closeTo(a.damage * 2.4, 1e-9));
      expect(b.fireRate, a.fireRate);
    });

    test('every fire-rate level and Quick Hands still helps at the top', () {
      for (final era in [0, 1, 2]) {
        var last = 0.0;
        for (var l = 0; l <= handLevel; l++) {
          final r = plain(era: era, loadout: Loadout(rate: l)).fireRate;
          expect(r, greaterThan(last));
          last = r;
        }
        final s = plain(era: era, loadout: const Loadout(rate: handLevel));
        s.powers[Power.quick] = 1;
        expect(s.fireRate, greaterThan(last));
      }
    });

    test('piercing goes through, marksman and thorns work', () {
      final s = plain();
      s.powers.addAll({Power.pierce: 1, Power.marksman: 1, Power.thorns: 1});
      final a = put(s, 'marine', 380), b = put(s, 'marine', 460);
      final (hx, hy) = s.headOf(a);
      shootAt(s, hx, hy);
      for (var i = 0; i < 20; i++) {
        s.step(1 / 240);
      }
      expect(a.hp, lessThanOrEqualTo(97.5));
      expect(b.hp, lessThan(100));
      final before = a.hp;
      for (var i = 0; i < 60; i++) {
        s.reload = 0;
        s.step(1 / 60);
      }
      expect(a.hp, lessThan(before));
    });
  });

  test('headshot streak adds 10% gold up to double, a body hit resets it', () {
    final s = plain();
    s.streak = 4;
    expect(s.streakMul, closeTo(1.4, 1e-9));
    s.streak = 40;
    expect(s.streakMul, 2);
    final e = put(s, 'brute', 420);
    shootAt(s, e.x, s.groundAt(e.x) + 20);
    expect(s.streak, 0);
  });

  test('being overrun ends the run, Second Wind saves it once', () {
    final s = plain();
    s.secondWinds = 1;
    put(s, 'scorpion', 160);
    s.step(1 / 60);
    expect(s.phase, Phase.running);
    expect(s.foes.first.x, greaterThan(400));
    s.foes.first.x = 160;
    s.step(1 / 60);
    expect(s.phase, Phase.lost);
  });

  test('the way stops at 99% until the boss is dead', () {
    final s = plain(loadout: const Loadout(invincible: true));
    s.time = 0.8 * s.era.length;
    s.step(1 / 60);
    expect(s.boss, isNotNull);
    s.time = s.era.length * 1.4;
    s.step(1 / 60);
    expect(s.progress, 0.99);
    s.boss!.hp = 0.5;
    s.boss!.x = 380;
    final (x, y) = s.headOf(s.boss!);
    shootAt(s, x, y);
    expect(s.phase, Phase.won);
    expect(s.distance, 1);
  });

  test('a level-up pauses and offers three different cards', () {
    final s = plain();
    s.xp = 6;
    s.step(1 / 60);
    expect(s.phase, Phase.choosing);
    expect(s.offer.toSet().length, 3);
    final t = s.time;
    s.step(1);
    expect(s.time, t);
  });

  test('Falcon Sight is never offered when the aim line is off', () {
    for (var i = 0; i < 300; i++) {
      expect(Sim(era: eras[0], loadout: const Loadout(aimLine: false), seed: i).offer, isNot(contains(Power.eagle)));
    }
  });

  test('a saved run comes back exactly, with a 3-second countdown', () {
    final bot = Bot(0.6, 5);
    final s = Sim(era: eras[0], loadout: const Loadout(weapon: 3), seed: 77);
    for (var i = 0; i < 60 * 22 && s.phase != Phase.lost; i++) {
      bot.play(s, 1 / 60);
      s.step(1 / 60);
    }
    if (s.phase == Phase.choosing) s.choose(s.offer.first);
    final j = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
    final r = Sim.fromJson(j, const Loadout(weapon: 3));
    expect(r.phase, Phase.countdown);
    expect(r.countdown, 3);
    expect(r.foes.length, s.foes.length);
    expect(r.foes.first.hp, s.foes.first.hp);
    final x = r.foes.first.x;
    r.step(1);
    expect(r.foes.first.x, x, reason: 'nothing moves during the countdown');
    r.step(2.1);
    expect(r.phase, Phase.running);
    s.shots.clear();
    for (var i = 0; i < 120; i++) {
      s.step(1 / 60);
      r.step(1 / 60);
    }
    expect(r.time, closeTo(s.time, 1e-9));
    expect(r.gold, s.gold);
    expect([for (final e in r.foes) e.hp], [for (final e in s.foes) e.hp]);
  });

  group('balance', () {
    // a whole world in one run: nobody plays that any more, but it shows quickly whether the numbers fit together
    // 400 runs: with 120 the same rules came out up to 0.02 apart, and the test failed or passed by the seeds. The least a beginner
    // has to come is 5% below what 1000 runs gave in December 2026 (0.441, 0.464 and 0.258)
    for (final (era, least, need) in [(0, 0.42, 5), (1, 0.44, 5), (2, 0.245, 8)]) {
      test('era ${era + 1}: upgrades are needed, and they work', () {
        (double, double) play(Loadout l, double skill, {int runs = 400}) {
          var d = 0.0, w = 0;
          for (var i = 0; i < runs; i++) {
            // seeds from the whole range, as in the game: small ones were kinder
            final s = playRun(era: era, seed: (i * 1103515245 + 12345) % 2147483646 + 1, loadout: l, skill: skill);
            expect(s.phase, anyOf(Phase.won, Phase.lost), reason: 'every run must end');
            d += s.distance;
            if (s.phase == Phase.won) w++;
          }
          return (d / runs, w / runs);
        }

        final (beginner, freshWins) = play(const Loadout(), 0);
        final (sharp, _) = play(const Loadout(), 0.8, runs: 120);
        final (_, laterWins) = play(Loadout(weapon: need, rate: need), 0.4);
        expect(beginner, inInclusiveRange(least, 0.65));
        expect(freshWins, lessThan(0.05));
        expect(sharp, greaterThan(beginner));
        expect(laterWins, greaterThan(0.5));
      });
    }

  });

  test('treasure is never left to chance: every tenth enemy, and ten heads in a row', () {
    for (var seed = 1; seed < 6; seed++) {
      final s = started(seed: seed);
      s.powers.clear();
      s.xpNeed = 1e9;
      s.spawnIn = 9999;
      for (var i = 1; i <= 40; i++) {
        final e = put(s, 'marine', 420, hp: 0.1);
        shootAt(s, e.x, s.groundAt(e.x) + 25);
        expect(s.kills, i);
        expect(s.chests.length, i % chestEvery == 0 ? 1 : 0, reason: 'enemy $i');
        if (s.chests.isEmpty) continue;
        final gold = s.gold;
        s.chests.single.t = 0.001;
        s.freeze = 0;
        s.step(1 / 60);
        expect(s.gold - gold, chestGold);
      }
    }
    final s = plain();
    s.streak = 9;
    final e = put(s, 'marine', 420);
    final (x, y) = s.headOf(e);
    shootAt(s, x, y);
    expect(s.streak, 10);
    expect(s.chests.single.golden, isTrue);
  });

  group('weapons', () {
    test('every hero hits what he aims at with every weapon', () {
      for (var arm = 0; arm < weapons.length; arm++) {
        for (var hero = 0; hero < heroes.length; hero++) {
          for (final x in [260.0, 420.0, 700.0]) {
            final s = plain(loadout: Loadout(arm: arm, hero: hero)), e = put(s, 'marine', x);
            s.helpIn = 99;
            final (hx, hy) = s.headOf(e);
            final hit = shootAt(s, hx, hy).firstWhere((v) => v.type == Ev.hit);
            expect(hit.head, isTrue, reason: 'weapon $arm, hero $hero, $x');
          }
        }
      }
    });

    test('they differ: head damage, piercing, three balls, blast', () {
      // [lent]: the weapon itself, without its place on the ladder
      double lost(int arm, {bool head = false, int foe = 0, bool lent = true}) {
        final s = plain(loadout: Loadout(arm: arm, lent: lent));
        final foes = [put(s, 'marine', 380), put(s, 'marine', 440)];
        final (x, y) = head ? s.headOf(foes[0]) : (foes[0].x, s.groundAt(380) + 25);
        shootAt(s, x, y);
        for (var i = 0; i < 30; i++) {
          s.reload = 0;
          s.step(1 / 240);
        }
        return 100 - foes[foe].hp;
      }

      expect(lost(0), closeTo(1, 1e-9));
      expect(lost(0, foe: 1), 0);
      expect(lost(2, head: true), closeTo(0.95 * 2.6, 1e-9));
      expect(lost(3, foe: 1), closeTo(1.6, 1e-9));
      expect(lost(5, foe: 1), closeTo(3, 1e-9));
      expect(lost(6), closeTo(0.68 * 3, 1e-9));
      expect(lost(7, foe: 1), closeTo(0.75, 1e-9));
      for (final (arm, foe) in [(0, 0), (3, 1), (5, 1), (6, 0), (7, 1)]) {
        expect(lost(arm, foe: foe, lent: false), closeTo(lost(arm, foe: foe) * weapons[arm].might, 1e-9), reason: 'his own weapon $arm');
      }
    });

    test('every weapon has its place on the ladder of power, and a dearer one is stronger', () {
      const ladder = [0, 1, 4, 5, 2, 6, 3, 7, 8, 10, 9, 11, 12];
      expect([for (final i in ladder) weaponPower(i)], [40, 44, 48, 56, 60, 66, 72, 80, 86, 94, 102, 112, 124]);
      expect(ladder.toSet(), hasLength(weapons.length));
      final bought = [for (final w in weapons) if (w.price > 0) w]..sort((a, b) => a.price.compareTo(b.price));
      expect([for (final w in bought) w.id], [5, 6, 7, 10, 9]);
      for (var i = 1; i < bought.length; i++) {
        expect(bought[i].power, greaterThan(bought[i - 1].power), reason: 'weapon ${bought[i].id}');
      }
      for (final w in weapons) {
        expect(w.might, greaterThan(0.99), reason: 'nobody lost strength when the ladder came: weapon ${w.id}');
        expect(w.might * w.raw, closeTo(w.power / 40, 1e-9), reason: 'weapon ${w.id}');
      }
    });

    test('the ladder is true in a run: against tough enemies a stronger weapon wins more', () {
      int wins(int arm) => [
            for (var i = 0; i < 160; i++)
              runToEnd(Sim.level(allLevels[20 + i % 10], loadout: Loadout(weapon: 17, rate: 12, arm: arm), seed: i * 17 + 3, ease: 0.7), Bot(0.5, i * 31 + 5), 600).phase,
          ].where((p) => p == Phase.won).length;
      // 400 runs give 8, 40, 68, 94 and 141
      final won = [for (final arm in [0, 2, 7, 9, 12]) wins(arm)];
      for (var i = 1; i < won.length; i++) {
        expect(won[i], greaterThan(won[i - 1]), reason: '$won');
      }
    });

    test('in a duel and in the Daily Challenge the ladder does not count', () {
      final seen = <int>{};
      for (var seed = 0; seed < duelArms; seed++) {
        final l = duelSim(seed, hero: 0, outfit: 0).loadout;
        seen.add(l.arm);
        expect(l.damage, weapons[l.arm].damage * weaponMul(l.weapon), reason: 'duel $seed');
      }
      expect(seen, hasLength(duelArms));
      for (var day = Daily.futureFrom; day < Daily.futureFrom + Daily.kinds; day++) {
        final d = Daily(day), l = d.start().loadout;
        expect(l.damage, weapons[d.arm].damage * weaponMul(l.weapon), reason: 'day $day');
        expect(l.helpDamage, closeTo(switch (l.helper) { Helper.falcon => falconHit, Helper.hound => houndHit, Helper.net => netThorns, _ => 0 } * weaponMul(l.weapon), 1e-9), reason: 'day $day');
        // also after a break, and with something else in his hands
        final again = Sim.fromJson((jsonDecode(jsonEncode(d.start().toJson())) as Map).cast<String, dynamic>(), d.loadout(best: 0, aimLine: true));
        expect([again.damage, again.loadout.having().lent], [l.damage, true]);
      }
      expect(const Loadout(arm: 9).damage, closeTo(weapons[9].damage * weapons[9].might, 1e-9), reason: 'his own counts');
      // the health on the road of the day is the one its goals were made for
      expect(roadHp(eras[0], eras[0], 3, lent: true), 3.375);
      expect(roadHp(eras[0], eras[0], 0, lent: false), 1);
      expect(roadHp(eras[0], eras[0], 3, lent: false), greaterThan(3.375));
    });

    test('the screen shows the damage that a run does, with every weapon', () {
      final p = Profile()..levels[Upgrade.weapon] = 6;
      p.reach(24, step: 3);
      for (final w in weapons) {
        final shown = loadoutWith(p, arm: w.id);
        final s = plain(loadout: shown), e = put(s, 'marine', 420, hp: 1e6);
        final hit = shootAt(s, e.x, s.groundAt(e.x) + 25).firstWhere((v) => v.type == Ev.hit);
        expect(hit.head, isFalse);
        expect(hit.value * weaponShots(w.id) * 10, closeTo(shown.stat(Stat.damage), 1e-6), reason: 'weapon ${w.id}');
      }
      expect(loadoutWith(p, arm: 9).stat(Stat.damage), closeTo(loadoutWith(p, arm: 0).stat(Stat.damage) * 0.95 * weapons[9].might, 1e-6));
    });

    test('the strongest weapon he owns', () {
      final p = Profile();
      expect(p.bestArm, 0);
      p.levels[Upgrade.weapon] = 10;
      expect(p.bestArm, 2);
      p.gold = 600;
      expect(p.buyArm(5), isTrue);
      expect(p.bestArm, 2, reason: 'the long musket is weaker than the bow he has');
      p.gold = 3000;
      expect(p.buyArm(7), isTrue);
      expect(p.bestArm, 7);
    });

    test('what a shot hits behind the first enemy leaves the headshot streak alone', () {
      for (final behind in ['hyena', 'big_ibex']) {
        final s = plain()..aim = aimMax, near = put(s, 'hyena', 300), far = put(s, behind, 480);
        s
          ..powers[Power.pierce] = 1
          ..streak = 3;
        // level through the head of the first, and then into the head of a second one or into the leg of a large one
        final (x, y) = s.headOf(near);
        s.shots.add(Shot(x - 14, y, 1500, 0, 1));
        for (var i = 0; i < 100; i++) {
          s
            ..reload = 0
            ..step(1 / 240);
        }
        expect(near.hp, lessThan(near.maxHp));
        expect(far.hp, lessThan(far.maxHp), reason: 'it went through');
        expect(s.streak, 4, reason: 'one headshot, one step, whatever is behind ($behind)');
      }
    });

    test('the outer balls of a scatter gun never break a headshot streak', () {
      final s = plain(loadout: const Loadout(arm: 6)), e = put(s, 'marine', 420);
      s.streak = 3;
      final (x, y) = s.headOf(e);
      shootAt(s, x, y);
      for (var i = 0; i < 20; i++) {
        s.reload = 0;
        s.step(1 / 240);
      }
      expect(s.streak, 4);
    });
  });

  group('heroes', () {
    test('the falcon strikes birds first and hurts by itself', () {
      final s = plain(loadout: const Loadout(hero: falconer));
      final near = put(s, 'marine', 400), bird = put(s, 'crow', 600);
      s.helpIn = 0;
      s.aim = aimMax;
      for (var i = 0; i < 40; i++) {
        s.reload = 0;
        s.step(1 / 60);
      }
      expect(near.hp, 100);
      expect(bird.hp, closeTo(100 - falconHit, 1e-9));
      expect(s.helpIn, greaterThan(6));
    });

    test('the net holds the closest enemy, and his gold grows', () {
      final s = plain(loadout: const Loadout(hero: nokhatha)), e = put(s, 'marine', 330);
      s.helpIn = 0;
      s.aim = aimMax;
      for (var i = 0; i < 30; i++) {
        s.reload = 0;
        s.step(1 / 60);
      }
      expect(e.net, greaterThan(1));
      final x = e.x;
      s.reload = 0;
      s.step(1 / 60);
      expect(e.x, x);
      expect(s.goldMul, closeTo(1.15, 1e-9));
    });

    test('the guard starts with a Second Wind, the knight hits heads harder', () {
      expect(Sim(era: eras[0], loadout: const Loadout(hero: guard), seed: 1).secondWinds, 1);
      final s = plain(loadout: const Loadout(hero: knight)), e = put(s, 'marine', 420);
      final (x, y) = s.headOf(e);
      shootAt(s, x, y);
      expect(e.hp, closeTo(100 - 2.6, 1e-9));
    });
  });

  group('bosses', () {
    test('a giant warns, throws, and the boulder makes the hero dizzy', () {
      final s = plain();
      put(s, 'golem', 700, hp: 999).act = 1;
      s.aim = aimMin;
      final heard = <Ev>[];
      for (var i = 0; i < 60 * 5; i++) {
        s.reload = 0;
        s.step(1 / 60);
        heard.addAll([for (final e in s.events) if (e.type == Ev.windUp || e.type == Ev.rock || e.type == Ev.rockLand) e.type]);
        s.events.clear();
        if (heard.length == 3) break;
      }
      expect(heard, [Ev.windUp, Ev.rock, Ev.rockLand]);
      expect(s.phase, Phase.running, reason: 'a boulder never ends the run');
      expect(s.stun, greaterThan(1));
      final fired = s.fired;
      for (var i = 0; i < 60; i++) {
        s.step(1 / 60);
      }
      expect(s.fired, fired);
    });

    test('a flying boulder can be shot down for gold', () {
      final s = plain();
      s.rocks.add(Rock(420, s.groundAt(420) + 120, 0, 0));
      for (var i = 0; i < 2; i++) {
        s.rocks.single
          ..vy = 0
          ..y = s.groundAt(420) + 120;
        final (x, y) = (s.rocks.single.x, s.rocks.single.y);
        for (var k = 0; k < 6; k++) {
          final (mx, my) = s.muzzle(s.aim);
          s.aim = math.atan2(y - my, x - mx);
        }
        s.reload = 0.9999;
        for (var k = 0; k < 60; k++) {
          s.step(1 / 240);
        }
      }
      expect(s.rocks, isEmpty);
      expect(s.gold, 3);
      expect(s.events.any((e) => e.type == Ev.rockBreak), isTrue);
    });

    test('the captain calls two of his men', () {
      final s = plain(era: 1);
      put(s, 'captain', 600, hp: 999).act = 0.01;
      s.reload = 0;
      s.step(1 / 60);
      expect([for (final e in s.foes) e.def.id], ['captain', 'corsair', 'corsair']);
    });
  });

  group('the later worlds', () {
    /// Steps [seconds] without a shot of his own and gives every event back.
    List<SimEvent> wait(Sim s, double seconds, {bool Function()? until}) {
      final all = <SimEvent>[];
      for (var t = 0.0; t < seconds; t += 1 / 60) {
        s.reload = 0;
        s.step(1 / 60);
        all.addAll(s.events);
        s.events.clear();
        if (until != null && until()) break;
      }
      return all;
    }

    test('a spiny lizard digs: nothing hits it under the sand, and close to him it stays up', () {
      final s = plain(), e = put(s, 'dhabb', 700);
      final seen = wait(s, 6, until: () => e.deep == 1);
      expect(e.hidden, isTrue);
      expect(seen.where((v) => v.type == Ev.dig).map((v) => v.value), [1]);
      s.shots.add(Shot(e.x - 30, s.enemyBase(e) + e.def.h * 0.5, 900, 0, 0));
      wait(s, 0.2);
      expect(e.hp, 100);
      final x = e.x;
      expect(wait(s, 4, until: () => e.deep == 0).where((v) => v.type == Ev.dig).map((v) => v.value), [0]);
      expect(e.x, lessThan(x));
      e.x = heroX + digNear;
      wait(s, 3);
      expect(e.deep, 0);
    });

    test('an owl warns before it comes down, and a hit in the face stops a leopard', () {
      final s = plain(), owl = put(s, 'owl', 590)
        ..alt = 205
        ..act = 0;
      expect(wait(s, 1, until: () => owl.rush > 0).any((v) => v.type == Ev.warn), isTrue);
      expect(owl.warning, isTrue);
      final high = owl.alt;
      wait(s, 0.6);
      expect(owl.warning, isTrue, reason: 'there is time to aim');
      wait(s, 1.6);
      expect(owl.alt, lessThan(high - 60));

      final f = plain(), king = put(f, 'king_leopard', 700, hp: 9000)..act = 0.01;
      f.aim = aimMin;
      wait(f, 0.1);
      expect(king.warning, isTrue);
      final (x, y) = f.headOf(king);
      f.shots.add(Shot(x - 25, y, 900, 0, 0));
      wait(f, 0.1);
      expect(king.rush, lessThanOrEqualTo(0));
      expect(king.x, greaterThan(690));
      // nobody stops this one: he jumps, and lands long before he is there
      king.act = 0.01;
      final from = king.x;
      wait(f, pounceWarn + pounceRun + 0.1);
      expect(king.rush, lessThanOrEqualTo(0));
      expect(king.x, lessThan(from - 25));
      expect(f.phase, Phase.running);
    });

    test('a slinger stands to throw; his stone falls to one hit and makes dizzy only for a moment', () {
      final s = plain(), e = put(s, 'slinger', 600)..act = slingWind;
      s.aim = aimMax;
      final x = e.x;
      expect(wait(s, slingWind + 0.1, until: () => s.rocks.isNotEmpty).where((v) => v.type == Ev.rock), hasLength(1));
      expect(e.x, closeTo(x, 1), reason: 'he stands while he swings');
      expect(s.rocks.single.small, isTrue);
      wait(s, stoneFlight + 0.2, until: () => s.stun > 0);
      expect(s.stun, inInclusiveRange(0.1, stunTime * stoneStun));
      expect(s.phase, Phase.running);
      final r = s.rocks;
      r.add(Rock(400, 200, 0, 0, small: true));
      s.shots.add(Shot(370, 200, 900, 0, 0));
      wait(s, 0.1);
      expect(r, isEmpty);
    });

    test('behind his flag everybody is faster, but not the one who carries it', () {
      double walked(String id, {required bool flag}) {
        final s = plain(), e = put(s, id, 700);
        if (flag) put(s, 'bearer', 760);
        s.aim = aimMin;
        wait(s, 1);
        return 700 - e.x;
      }

      expect(walked('mongoose', flag: true) / walked('mongoose', flag: false), closeTo(bannerPace, 0.02));
      expect(walked('bearer', flag: true), closeTo(walked('bearer', flag: false), 0.01));
    });

    test('a rolled-up porcupine feels little, also in the head', () {
      final s = plain(), e = put(s, 'porcupine', 600);
      double hurt() {
        final hp = e.hp;
        s.shots.add(Shot(e.x - 60, s.enemyBase(e) + e.def.h * 0.5, 900, 0, 0));
        s.aim = aimMin;
        wait(s, 0.15);
        return hp - e.hp;
      }

      final open = hurt();
      e.clock = rollWalk + 0.1;
      expect(e.rolled, isTrue);
      final ball = hurt();
      expect(ball, greaterThan(0));
      expect(ball, lessThanOrEqualTo(open * rollHurt + 1e-9));
    });

    test('a man gets off his fallen camel, a stone man breaks in two, all on one page of the book', () {
      final s = plain();
      put(s, 'rider', 600, hp: 0.1);
      s.shots.add(Shot(560, s.enemyBase(s.foes.single) + 40, 900, 0, 0));
      expect(wait(s, 0.3).where((v) => v.type == Ev.leave), hasLength(1));
      expect(s.foes.single.def.id, 'raider');
      final b = plain();
      put(b, 'basalt', 600, hp: 0.1);
      b.shots.add(Shot(500, b.enemyBase(b.foes.single) + 40, 900, 0, 0));
      wait(b, 0.3);
      expect([for (final e in b.foes) e.def.id], ['basalt_s', 'basalt_s']);
      expect(b.foes.every((e) => e.hp > 0), isTrue);
      expect(enemies['basalt_s']!.page, 'basalt', reason: 'the book has one page for all of them');
    });

    test('the four new weapons: jumps on, holds back, two balls, pushes away', () {
      expect([for (final w in weapons.skip(8).take(4)) (w.bounce > 0, w.sticky > 0, w.burst > 1, w.push > 5)], [(true, false, false, false), (false, true, false, false), (false, false, true, false), (false, false, false, true)]);

      final a = plain(loadout: const Loadout(arm: 8)), a1 = put(a, 'raider', 500), a2 = put(a, 'raider', 620);
      shootAt(a, 500, a.enemyBase(a1) + 25);
      wait(a, 0.5);
      expect([a1.hp < 100, a2.hp < 100], [true, true]);
      expect(100 - a2.hp, lessThan(100 - a1.hp), reason: 'weaker with every jump');

      final b = plain(loadout: const Loadout(arm: 9)), b1 = put(b, 'raider', 500);
      shootAt(b, 500, b.enemyBase(b1) + 25);
      expect(b1.sticky, greaterThan(1));

      final c = plain(loadout: const Loadout(arm: 10));
      put(c, 'raider', 780);
      c.reload = 0.9999;
      final before = c.fired;
      for (var t = 0.0; t < 0.5; t += 1 / 60) {
        c.step(1 / 60);
      }
      expect(c.fired - before, 2);

      final d = plain(loadout: const Loadout(arm: 11)), d1 = put(d, 'raider', 500);
      shootAt(d, 500, d.enemyBase(d1) + 25);
      final e = plain(), e1 = put(e, 'raider', 500);
      shootAt(e, 500, e.enemyBase(e1) + 25);
      expect(d1.shove, greaterThan(e1.shove * 5));
    });

    test('a shot hits whatever is seen of an enemy at the right edge, but a duel keeps its old rule', () {
      for (final fair in [false, true]) {
        for (final id in ['raider', 'hyena', 'camel']) {
          final s = plain(loadout: Loadout(fair: fair)), def = enemies[id]!;
          // only a small part of him has come in
          final e = put(s, id, stageW + def.w / 2 - def.box.$1 * def.w - 6);
          var hit = false;
          for (var y = 8.0; y < def.h && !hit; y += 6) {
            s.shots.add(Shot(stageW - 60, s.enemyBase(e) + y, 900, 0, 0));
            s.reload = 0;
            for (var i = 0; i < 12 && !hit; i++) {
              s.step(1 / 60);
              e.x = stageW + def.w / 2 - def.box.$1 * def.w - 6;
              hit = e.hp < 100;
            }
          }
          expect(hit, !fair, reason: '$id fair $fair');
        }
      }
    });

    test('a shot is seen until it has left the picture', () {
      final s = plain()..aim = 0;
      s.shots.add(Shot(stageW - 80, 300, 900, 200, 0));
      var last = 0.0;
      while (s.shots.isNotEmpty) {
        s.reload = 0;
        last = math.max(last, s.shots.first.x);
        s.step(1 / 60);
      }
      expect(last, greaterThan(stageW + 40));
    });

    test('the net also catches everybody beside the first one', () {
      final s = plain(loadout: const Loadout(hero: nokhatha)), near = put(s, 'marine', 330), beside = put(s, 'marine', 330 + netWide - 20), far = put(s, 'marine', 330 + netWide + 60);
      s.helpIn = 0.01;
      wait(s, 2, until: () => near.net > 0);
      expect([near.net > 1, beside.net > 1, far.net], [true, true, 0]);
    });

    test('the dog guards him: it stays beside him until somebody comes close, holds him where he is and comes home', () {
      final s = plain(loadout: const Loadout(hero: hunter)), dog = s.hounds.single, e = put(s, 'raider', 520);
      expect([dog.x, dog.does], [dog.place, Dog.beside]);
      s.helpIn = 0;
      wait(s, 0.5);
      expect([dog.does, e.net], [Dog.beside, 0], reason: 'he is still too far');
      e.x = heroX + houndNear;
      wait(s, 3, until: () => dog.does == Dog.holds);
      expect([dog.does, e.net > 0, dog.x > heroX + 60], [Dog.holds, true, true]);
      final from = e.x;
      // it never jumps from one place to another, and it pushes nobody
      var x = dog.x, far = 0.0, back = 0.0;
      s.helpIn = 99;
      wait(s, 6, until: () {
        far = math.max(far, (dog.x - x).abs());
        x = dog.x;
        back = math.max(back, e.x - from);
        return dog.does == Dog.beside;
      });
      expect(back, 0);
      expect([dog.does, dog.x], [Dog.beside, dog.place]);
      expect(far, lessThan(houndSpeed / 30));
      // a bird is nothing for a dog
      s.foes.clear();
      s.helpIn = 0;
      final bird = put(s, 'eagle', heroX + 120)..alt = 90;
      wait(s, 0.3);
      expect([dog.does, bird.net], [Dog.beside, 0]);
      for (final h in [0, falconer, nokhatha, tracker]) {
        expect(plain(loadout: Loadout(hero: h)).hounds, isEmpty);
      }
    });

    test('training costs gold, only for a hero who is his, and is never lost', () {
      final p = Profile()..gold = 100000;
      expect([p.canTrain(hunter), p.train(hunter), p.trained[hunter]], [false, false, 0]);
      expect([p.trainPrice(0), p.canTrain(0)], [null, false], reason: 'the archer has nobody to train');
      p.grant(hero: hunter);
      for (final price in trainPrices[hunter]!) {
        final before = p.gold;
        expect(p.trainPrice(hunter), price);
        expect(p.train(hunter), isTrue);
        expect(before - p.gold, price);
      }
      expect([p.trained[hunter], p.trainPrice(hunter), p.canTrain(hunter), p.train(hunter)], [trainSteps, null, false, false]);
      expect(p.loadout(0).training, trainSteps);
      final back = Profile.fromJson((jsonDecode(jsonEncode(p.toJson())) as Map).cast<String, dynamic>());
      expect(back.trained, p.trained);
      // a save from before there was training
      final old = p.toJson()..remove('trained');
      expect(Profile.fromJson((jsonDecode(jsonEncode(old)) as Map).cast<String, dynamic>()).trained, everyElement(0));
      p.gold = trainPrices[falconer]!.first - 1;
      p.grant(hero: falconer);
      expect(p.canTrain(falconer), isFalse, reason: 'too little gold');
      p.reset();
      expect(p.trained, everyElement(0));
    });

    test('training does not count in a duel and in the Daily Challenge', () {
      final all = List.filled(heroes.length, trainSteps);
      for (final h in [falconer, nokhatha, hunter]) {
        final free = Loadout(hero: h, trained: all), lent = Loadout(hero: h, trained: all, lent: true), base = Loadout(hero: h, lent: true);
        expect(free.training, trainSteps);
        expect([lent.training, lent.helpDamage, lent.helpEvery], [0, base.helpDamage, base.helpEvery]);
        expect([for (final l in Lesson.values) if (lent.knows(l)) l], isEmpty);
        expect([for (final l in Lesson.values) if (free.knows(l)) l], Lesson.of(free.helper!));
        expect(Loadout(hero: h, trained: all, fair: true).helper, isNull);
      }
      for (var day = Daily.futureFrom; day < Daily.futureFrom + Daily.kinds; day++) {
        expect(Daily(day).start().loadout.training, 0);
      }
    });

    test("the hunter's dog holds the closest, and the tracker's first hit is harder", () {
      final s = plain(loadout: const Loadout(hero: hunter)), e = put(s, 'raider', 300);
      put(s, 'raider', 350);
      s.helpIn = 0.01;
      final heard = wait(s, 2, until: () => e.net > 0);
      expect(heard.any((v) => v.type == Ev.hound), isTrue);
      expect([e.hound, e.net > houndHold / 2, e.hp < 100], [true, true, true]);

      double first(int hero) {
        final s = plain(loadout: Loadout(hero: hero)), e = put(s, 'raider', 500);
        shootAt(s, 500, s.enemyBase(e) + 25);
        return 100 - e.hp;
      }

      expect(first(tracker) / first(0), closeTo(trackerFirst, 0.01));
      final t = plain(loadout: const Loadout(hero: tracker)), one = put(t, 'raider', 500);
      shootAt(t, 500, t.enemyBase(one) + 25);
      final hp = one.hp;
      shootAt(t, one.x, t.enemyBase(one) + 25);
      expect(hp - one.hp, closeTo(first(0), 0.01), reason: 'only the first hit');
    });

    test('a fixer mends whoever is hurt most, and a hit in the face stops him', () {
      final s = plain(era: 6), f = put(s, 'fixer', 640)..act = mendWind + 0.05, a = put(s, 'camel', 850, hp: 60), b = put(s, 'fennec', 560, hp: 90);
      for (final e in s.foes) {
        e.hp = e == f ? e.hp : e.hp / 2;
      }
      a.hp = 10;
      s.aim = aimMax;
      wait(s, 0.1);
      expect(f.mending, greaterThan(0));
      expect(s.mends(f), a);
      final x = f.x, half = b.hp;
      expect(wait(s, mendWind + 0.1, until: () => f.mending == 0).where((v) => v.type == Ev.mend).single.foe, a);
      expect(f.x, closeTo(x, 1), reason: 'he stands while he mends');
      expect(a.hp, closeTo(10 + a.maxHp * mendShare, 1e-6));
      expect(b.hp, half);
      // a headshot in time
      f.act = mendWind + 0.02;
      wait(s, 0.1);
      expect(f.mending, greaterThan(0));
      final (hx, hy) = s.headOf(f);
      s.shots.add(Shot(hx - 25, hy, 900, 0, 0));
      wait(s, 0.1);
      expect(f.mending, 0);
      expect(wait(s, 1.2).where((v) => v.type == Ev.mend), isEmpty);
      // nobody is hurt: he walks on and does not stop
      s.foes.removeWhere((e) => e != f);
      f.act = mendWind + 0.02;
      final from = f.x;
      wait(s, 1);
      expect(f.x, lessThan(from - 10));
    });

    test('fixers cannot mend each other for ever', () {
      final s = plain(era: 6), a = put(s, 'fixer', 640, hp: 1e6), b = put(s, 'fixer', 700, hp: 1e6);
      s.aim = aimMax;
      var times = 0;
      for (var i = 0; i < 60 * 120; i++) {
        // a weapon that throws back keeps them where they are, and always a little hurt
        a.x = 640;
        b.x = 700;
        a.hp = b.hp = 5e5;
        s.events.clear();
        s.step(1 / 60);
        times += s.events.where((e) => e.type == Ev.mend).length;
      }
      expect((times, a.mended, b.mended), (2 * mendMost, mendMost, mendMost));
      expect(Enemy.fromJson(a.toJson()).mended, mendMost);
    });

    test('a lantern sets its fennec down; beaten before, both are gone', () {
      final s = plain(era: 6), e = put(s, 'lantern', carryTo + 12)..alt = 120;
      s.aim = aimMax;
      expect(e.loaded, isTrue);
      final seen = wait(s, 2, until: () => s.foes.length > 1);
      expect(seen.where((v) => v.type == Ev.leave), hasLength(1));
      final small = s.foes.last;
      expect([e.loaded, small.def.id, small.alt > 30], [false, 'fennec', true]);
      wait(s, 1.2);
      expect(small.alt, 0);

      final f = plain(era: 6), one = put(f, 'lantern', 600, hp: 0.1)..alt = 120;
      // a shot at the small one is a hit too
      f.shots.add(Shot(one.x - 40, f.hangs(one) + 15, 900, 0, 0));
      wait(f, 0.3);
      expect(f.foes, isEmpty);
    });

    test('two images run with a gazelle: a hit takes one away, they never touch him, and they pay nothing', () {
      final s = plain(era: 6), e = put(s, 'gazelle', mirageAt + 4);
      s.aim = aimMax;
      wait(s, 0.6);
      final images = [for (final o in s.foes) if (o.fake) o];
      expect([images.length, images.every((o) => o.of == e.uid)], [2, true]);
      final gold = s.gold, kills = s.kills, streak = s.streak, landed = s.landed, o = images.first;
      s.shots.add(Shot(o.x - 40, s.enemyBase(o) + o.def.h * 0.3, 900, 0, 0));
      expect(wait(s, 0.15).where((v) => v.type == Ev.pop), hasLength(1));
      expect([s.foes.length, s.gold, s.kills, s.streak, s.landed], [2, gold, kills, streak, landed]);
      images.last.x = heroX + 60;
      wait(s, 0.1);
      expect([s.foes.single, s.phase], [e, Phase.running]);
      // and with the real one the last image goes
      final f = plain(era: 6), real = put(f, 'gazelle', mirageAt - 5, hp: 0.1);
      wait(f, 0.1);
      expect(f.foes, hasLength(3));
      f.shots.add(Shot(real.x - 30, f.enemyBase(real) + real.def.h * 0.35, 900, 0, 0));
      wait(f, 0.2);
      expect(f.foes, isEmpty);
    });

    test('a shield of light fills up again when nobody hits him', () {
      final s = plain(era: 6), e = put(s, 'sentinel', 620)..maxShield = 60;
      s.aim = aimMax;
      wait(s, refillAfter - 0.2);
      expect(e.shield, 0);
      expect(wait(s, refillTime + 0.4).where((v) => v.type == Ev.refill), hasLength(1));
      expect(e.shield, e.maxShield);
      s.shots.add(Shot(e.x - 40, s.enemyBase(e) + e.def.h * 0.5, 900, 0, 0));
      wait(s, 0.2);
      expect(e.shield, lessThan(e.maxShield));
      expect(e.clock, lessThan(0.3), reason: 'every hit starts the wait again');
    });

    test('behind his mane the lion feels little; open he throws light that falls to one hit', () {
      final s = plain(era: 6), e = put(s, 'lion', 700, hp: 9000);
      s.aim = aimMax;
      final seen = wait(s, maneThrow + 0.1);
      expect([for (final v in seen) if (v.type == Ev.windUp || v.type == Ev.rock) v.type], [Ev.windUp, Ev.rock, Ev.rock]);
      expect(s.rocks.every((r) => r.small && r.light), isTrue);
      s.rocks.removeLast();
      // no spice jar in the way
      s.jars.clear();
      final r = s.rocks.single;
      s.shots.add(Shot(r.x - 25, r.y, 900, 0, 0));
      expect(wait(s, 0.1).where((v) => v.type == Ev.rockBreak).single.id, 'light');
      double hurt() {
        final hp = e.hp;
        s.shots.add(Shot(e.x - 100, s.enemyBase(e) + e.def.h * 0.4, 900, 0, 0));
        wait(s, 0.2);
        return hp - e.hp;
      }

      final open = hurt();
      expect(wait(s, maneOpen, until: () => e.rolled).where((v) => v.type == Ev.mane).map((v) => v.value), [1]);
      expect(hurt(), lessThanOrEqualTo(open * rollHurt + 1e-9));
      expect(wait(s, maneShut + 0.1, until: () => !e.rolled).where((v) => v.type == Ev.mane).map((v) => v.value), [0]);
    });

    test('every fifth arrow of the light bow goes through all and hits harder, also after a break', () {
      final s = plain(era: 6, loadout: const Loadout(arm: 12))..aim = 0.3;
      final light = <bool>[];
      for (var t = 0.0; t < 14; t += 1 / 60) {
        s.step(1 / 60);
        light.addAll([for (final v in s.events) if (v.type == Ev.shot) v.value > 0]);
        s.events.clear();
      }
      expect(light.length, greaterThan(9));
      expect([for (var i = 0; i < light.length; i++) light[i]], [for (var i = 0; i < light.length; i++) i % 5 == 4]);
      final again = Sim.fromJson((jsonDecode(jsonEncode(s.toJson())) as Map).cast<String, dynamic>(), s.loadout);
      expect(again.rayNext, s.rayNext);

      final f = plain(era: 6, loadout: const Loadout(arm: 12)), row = [for (final x in [420.0, 480.0, 540.0, 600.0]) put(f, 'camel', x)];
      f.aim = aimMax;
      final hp = row.first.hp;
      f.shots.add(Shot(330, f.enemyBase(row.first) + 45, 1500, 0, 99, light: true));
      wait(f, 0.4);
      expect(row.every((e) => e.hp < hp), isTrue);
      expect(hp - row.first.hp, greaterThan(f.damage * 2));
    });

    test('images, light and shields are in a saved run', () {
      final s = plain(era: 6), e = put(s, 'gazelle', mirageAt - 5), l = put(s, 'sentinel', 700)..clock = 1.5;
      wait(s, 0.05);
      final again = Sim.fromJson((jsonDecode(jsonEncode(s.toJson())) as Map).cast<String, dynamic>(), s.loadout);
      expect([for (final o in again.foes) o.of], [for (final o in s.foes) o.of]);
      expect(again.foes.where((o) => o.of == e.uid), hasLength(2));
      expect(again.foes.firstWhere((o) => o.uid == l.uid).clock, l.clock);
    });

    test('everything new is in a saved run', () {
      final s = plain(era: 3), e = put(s, 'dhabb', 600)
        ..clock = 3
        ..sticky = 1.2
        ..known = true;
      final again = Sim.fromJson((jsonDecode(jsonEncode(s.toJson())) as Map).cast<String, dynamic>(), s.loadout).foes.single;
      expect([again.clock, again.deep, again.sticky, again.known], [e.clock, e.deep, e.sticky, true]);
    });

    test('the road of a day that has begun does not change: six worlds from 27 December 2026, all seven from 3 January', () {
      expect(Daily.laterFrom, dayNumber(DateTime(2026, 12, 27)));
      expect([for (var d = Daily.laterFrom - 30; d < Daily.laterFrom; d++) Daily(d).era], everyElement(lessThan(3)));
      expect(Daily.futureFrom, dayNumber(DateTime(2027, 1, 3)));
      expect([for (var d = Daily.laterFrom; d < Daily.futureFrom; d++) Daily(d).era], everyElement(lessThan(6)));
      expect({for (var d = Daily.futureFrom; d < Daily.futureFrom + Daily.kinds; d++) Daily(d).era}, {0, 1, 2, 3, 4, 5, 6});
    });
  });

  group('the endless road', () {
    test('one more shuffle with every new world, never more than three', () {
      final s = Sim(era: eras[0], loadout: const Loadout(), seed: 4, endless: true);
      expect(s.me.shuffles, shuffleFirst);
      s.choose(s.offer.first);
      final seen = [s.me.shuffles];
      for (var lap = 1; lap <= 4; lap++) {
        s
          ..powers.clear()
          ..foes.clear()
          ..spawnIn = 999
          ..xp = 0;
        final b = put(s, s.era.boss, 420, hp: 0.5);
        s.bossOut = true;
        final (x, y) = s.headOf(b);
        shootAt(s, x, y);
        expect(s.lap, lap);
        seen.add(s.me.shuffles);
        if (s.phase == Phase.choosing) s.choose(s.offer.first);
      }
      expect(seen, [1, 2, 3, 3, 3]);
    });

    test('beating a boss leads to the next world, with tougher enemies', () {
      final s = Sim(era: eras[0], loadout: const Loadout(), seed: 1, endless: true);
      s.choose(s.offer.first);
      for (var lap = 1; lap <= eras.length + 1; lap++) {
        s.powers.clear();
        s.foes.clear();
        s.spawnIn = 999;
        s.xp = 0;
        final b = put(s, s.era.boss, 420, hp: 0.5);
        s.bossOut = true;
        final (x, y) = s.headOf(b);
        shootAt(s, x, y);
        expect(s.lap, lap);
        expect([s.era.id, s.round], [lap % eras.length, lap ~/ 3 + 1]);
        expect(s.phase, anyOf(Phase.running, Phase.choosing));
        if (s.phase == Phase.choosing) s.choose(s.offer.first);
      }
      s.foes.clear();
      s.spawnIn = 0;
      s.freeze = 0;
      s.step(1 / 60);
      expect(s.foes.first.maxHp, greaterThan(s.foes.first.def.hp * s.era.hpMul * 4));
    });

    test('it always ends, and pays by the metre', () {
      for (var seed = 1; seed < 12; seed++) {
        final s = playRun(era: 0, seed: seed, loadout: const Loadout(weapon: 12, rate: 8, arm: 7), skill: 0.6, endless: true, maxTime: 1200);
        expect(s.phase, Phase.lost);
        final p = Profile();
        p.wins[0] = 1;
        expect(p.payRun(s), roadBonus(s.metres));
        expect(p.road, s.metres);
        expect(p.best, everyElement(0));
      }
    });
  });

  group('daily challenge', () {
    Sim play(int day, {double skill = 0.6, double most = 900}) => runToEnd(Daily(day).start(), Bot(skill, 9), most);

    test('is the same for everybody, and another one the next day', () {
      final a = play(20446), b = play(20446);
      expect([a.metres, a.kills, a.headshots], [b.metres, b.kills, b.headshots]);
      expect(Daily(20446).seed, isNot(Daily(20447).seed));
      expect(Daily(20446).hero, isNot(Daily(20447).hero));
    });

    test('takes nothing from his own progress: no gold on the way, no gold cards', () {
      for (var day = Daily.futureFrom; day < Daily.futureFrom + Daily.kinds; day++) {
        final s = Daily(day).start(), bot = Bot(0.8, 3);
        for (var t = 0.0; t < 200 && s.phase != Phase.lost; t += 1 / 60) {
          expect(s.offer, isNot(contains(Power.trade)));
          bot.play(s, 1 / 60);
          s.step(1 / 60);
          expect(s.events.where((e) => e.type == Ev.chestDrop), isEmpty);
          s.events.clear();
        }
        expect(s.gold, 0);
        expect(s.kills, greaterThan(3));
      }
    });

    test('every star is paid once a day, and yesterday is over', () {
      final p = Profile()..gold = 0, d = Daily(100), s = d.start()..scroll = (d.goals[1] + 5) * unitsPerMetre;
      expect(p.payRun(s), dailyReward(1, 1, 0) + dailyReward(2, 1, 0));
      expect([p.gold, p.starsOn(100), p.bestOn(100), p.road], [90, 2, d.goals[1] + 5, 0]);
      expect(p.payRun(s), 0);
      s.scroll = (d.goals[2] + 1) * unitsPerMetre;
      expect(p.payRun(s), dailyReward(3, 1, 0));
      expect(p.payRun(Daily(99).start()..scroll = 9e4), 0);
      expect([p.starsOn(100), p.starsOn(101), p.bestOn(101), p.allStars], [3, 0, 0, 3]);
      final again = Profile.fromJson((jsonDecode(jsonEncode(p.toJson())) as Map).cast<String, dynamic>());
      expect([again.starsOn(100), again.bestOn(100), again.allStars], [3, d.goals[2] + 1, 3]);
      expect(p.payRun(Daily(101).start()..scroll = 9e4), greaterThan(0));
    });

    test('a saved challenge goes on as the same challenge', () {
      final s = play(7, most: 60), d = Daily(7);
      final again = Sim.fromJson((jsonDecode(jsonEncode(s.toJson())) as Map).cast<String, dynamic>(), d.loadout(best: 0, aimLine: true));
      expect([again.daily, again.endless, again.loadout.hero, again.loadout.arm, again.metres], [7, true, d.hero, d.arm, s.metres]);
    });

    test('it is still the same challenge that its goals were made for', () {
      final metres = [for (final k in [1, 3, 9, 14, 17]) runToEnd(Daily(Daily.futureFrom + k).start(), Bot(0.8, 9), 1500).metres];
      expect(metres, [350, 526, 503, 1120, 1234], reason: 'A number or a rule of the road of the day changed: measure the goals again (tool/balance.dart daily), then write the new metres here.');
    });

    test('the goals rise, and good players can reach them', () {
      for (var day = Daily.futureFrom; day < Daily.futureFrom + Daily.kinds; day++) {
        final g = Daily(day).goals;
        expect(g[0] < g[1] && g[1] < g[2], isTrue);
        final runs = [for (var i = 0; i < 6; i++) runToEnd(Daily(day + i * Daily.kinds).start(), Bot(0.8, i), 1500).metres]..sort();
        expect(runs[3], greaterThanOrEqualTo(g[0]), reason: 'day $day');
        expect(runs.last, greaterThanOrEqualTo(g[1]), reason: 'day $day');
      }
    });
  });

  group('profile', () {
    test('upgrade prices and a new bow every five levels', () {
      final p = Profile()..gold = 100000;
      expect([for (var i = 0; i < 4; i++) upgradeCost(i)], [5, 8, 12, 19]);
      final looks = [for (var i = 0; i < 16; i++) p.buy(Upgrade.weapon)];
      expect({for (var i = 0; i < 16; i++) if (looks[i] != null) i + 1: looks[i]}, {5: 1, 10: 2, 15: 3});
    });

    test('the three upgrades never end, for prices that rise as his income does', () {
      var last = 0;
      for (var i = 0; i < 5000; i++) {
        final price = upgradeCost(i);
        // (later two in a row can be the same, with three digits that count)
        expect(price, i <= 100 ? greaterThan(last) : greaterThanOrEqualTo(last), reason: 'level $i');
        // steep as it always was at first, gentle later
        if (i > 0) expect(price / last, lessThan(i <= steepLevel ? 1.61 : 1.05), reason: 'level $i');
        last = price;
      }
      expect([for (final i in [steepLevel, 100, 1000, 100000]) upgradeCost(i)], [76960, 350000, 3500000, 350000000], reason: 'After a change play it: tool/balance.dart endless and spend.');
      // what a level costs against what one kill pays stays the same for ever
      double kills(int level) => upgradeCost(level) / incomeMul(level);
      for (final level in [50, 200, 1000, 50000, 1000000]) {
        expect(kills(level) / kills(steepLevel), inInclusiveRange(0.99, 1.16), reason: 'level $level');
      }
      final p = Profile()..gold = 1 << 50;
      for (final u in Upgrade.values) {
        p.levels[u] = 7654321;
        expect(p.canBuy(u), isTrue);
        p.buy(u);
      }
      final again = Profile.fromJson((jsonDecode(jsonEncode(p.toJson())) as Map).cast<String, dynamic>());
      expect([for (final u in Upgrade.values) again.level(u)], [7654322, 7654322, 7654322]);
      expect([again.loadout(0).damage, again.loadout(0).fireRate(), again.loadout(0).goldMul()].every((v) => v.isFinite), isTrue);
    });

    test('a level of the weapon, the fire rate and the income is worth about the same, at every height', () {
      double power(Loadout l) => l.damage * l.fireRate();
      for (final level in [steepLevel, 40, 70, 100, 300, 1000, 20000]) {
        final now = Loadout(weapon: level, rate: level, income: level);
        // more shots bring him nearly twice as far as stronger ones (tool/balance.dart spend)
        final many = now.sent < swiftShots ? 1.8 : 1.0;
        final weapon = power(now.having(weapon: level + 1)) / power(now) - 1, rate = (power(now.having(rate: level + 1)) / power(now) - 1) * many, income = now.having(income: level + 1).goldMul() / now.goldMul() - 1;
        for (final v in [rate, income]) {
          expect(v / weapon, inInclusiveRange(0.75, 1.75), reason: 'level $level: $weapon $rate $income');
        }
      }
    });

    test('the prizes of every day are worth something at every level', () {
      expect([levelWorth(0, 0, 0), levelWorth(22, 22, 21), levelWorth(66, 0, 0)], [0, 0, 76960]);
      // on the way through the levels they stay as they were
      expect([giftAmount(1, 1, 0), giftAmount(7, 7, 0), dailyReward(3, 1, 0), weekPrize(2, 1, 0).$1, medalGold(3, 0), Mission(MissionKind.kills, 0).reward(0)], [20, 640, 120, 320, 93, 15]);
      for (final level in [steepLevel, 100, 5000]) {
        final price = upgradeCost(level), worth = levelWorth(level, level, level);
        double part(int gold) => gold / price;
        expect(part(giftAmount(7, 7, worth)), closeTo(1, 0.01), reason: 'the seventh gift is a level');
        expect(part([for (var d = 1; d <= 7; d++) giftAmount(d, 7, worth)].reduce((a, b) => a + b)), closeTo(2.4, 0.02));
        expect(part([for (var i = 1; i <= 3; i++) dailyReward(i, 7, worth)].reduce((a, b) => a + b)), closeTo(0.9, 0.01));
        expect(part(weekPrize(2, 7, worth).$1), closeTo(1.2, 0.01));
        expect(part(Mission(MissionKind.headshots, 5).reward(worth)), closeTo(0.2, 0.01));
        expect(part(medalGold(69, worth)), closeTo(0.2, 0.01));
        expect(part(roadMark(20, worth).$2), closeTo(1, 0.01));
      }
    });

    test('no level of the fire rate is paid for nothing, with every weapon and all gear', () {
      for (final step in [0, 3, 8]) {
        final p = Profile();
        if (step > 0) p.reach(allLevels.length, step: step);
        final worn = p.worn;
        for (final w in weapons) {
          var last = 0.0, shots = 0.0;
          for (var l = 0; l <= 1500; l++) {
            final now = Loadout(rate: l, arm: w.id, worn: worn), r = now.fireRate() * now.damage;
            expect(r, greaterThan(last * 1.0005), reason: 'weapon ${w.id}, gear $step, level $l');
            expect(now.fireRate(), greaterThanOrEqualTo(shots), reason: 'more shots never make fewer');
            (last, shots) = (r, now.fireRate());
          }
        }
      }
    });

    test('the shots a second and the damage on the screen are what really flies, at every fire rate', () {
      for (final w in weapons.where((w) => w.ray == 0)) {
        for (final level in [0, 12, 40, 150, 1000, 100000]) {
          final l = Loadout(rate: level, arm: w.id), s = plain(loadout: l);
          final seen = <Shot>{};
          var most = 0;
          for (var i = 0; i < 120 * 60; i++) {
            s.foes.clear();
            s.step(1 / 120);
            seen.addAll(s.shots);
            most = math.max(most, s.shots.length);
          }
          expect(seen.every((x) => x.power == 1), isTrue);
          expect(seen.length / s.volley() / 60, closeTo(l.fireRate(), l.fireRate() * 0.04 + 0.05), reason: 'weapon ${w.id}, level $level');
          expect(most, lessThan(60), reason: 'slow phones draw all of them');
        }
      }
    });

    test('the high fire rate counts for him alone, not where everybody gets the same', () {
      expect(const Loadout(rate: 100).swift, closeTo(1 + 88 * swiftStep, 1e-9));
      for (final l in const [Loadout(rate: 1000, fair: true), Loadout(rate: 1000, lent: true)]) {
        expect([l.swift, l.sent, l.damage], [1, 1, weapons[0].damage]);
      }
    });

    test('buying: the price is paid once, and nothing can be used before it is his', () {
      final p = Profile()..gold = 299;
      expect(p.buyHero(falconer), isFalse);
      p.useHero(falconer);
      expect(p.hero, 0);
      expect(p.buyOutfit(falconer, 1), isFalse, reason: 'the hero comes first');
      p.gold = 1000;
      expect(p.buyHero(falconer) && !p.buyHero(falconer), isTrue);
      expect(p.buyOutfit(falconer, 1) && !p.buyOutfit(falconer, 1), isTrue);
      expect(p.gold, 1000 - 300 - 150);
      p.useHero(falconer, 1);
      expect([p.hero, p.outfits[falconer], p.outfits[0]], [falconer, 1, 0]);
      p.useArm(3);
      expect(p.arm, 0);
      expect(p.buyArm(3) || p.buyArm(firstGun) || p.buyHero(guard), isFalse, reason: 'these are earned, not bought');
      p.gold = 600;
      expect(p.armWaits, isTrue);
      expect(p.buyArm(5), isTrue);
      expect([p.gold, p.armWaits, p.canCollect], [0, false, false]);
    });

    test('progress from the first version is kept', () {
      final p = Profile(seed: 4)
        ..gold = 77
        ..levels[Upgrade.weapon] = 11;
      p.wins[0] = 1;
      final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
      j['v'] = 1;
      j['best'] = [1, 0.4];
      j['wins'] = [1, 0];
      j['era'] = 1;
      for (final k in ['road', 'endless', 'arm', 'hero', 'outfits', 'arms', 'heroes', 'clothes']) {
        j.remove(k);
      }
      final q = Profile.fromJson(j);
      expect([q.gold, q.era, q.best, q.erasUnlocked, q.arm, q.hero], [77, 1, [1, 0.4, 0, 0, 0, 0, 0], 2, 0, 0]);
      expect([for (var i = 0; i < weapons.length; i++) if (q.ownsArm(i)) i], [0, 1, 2, 4, 5, 6], reason: 'his musket looks stay his');
    });

    test('a player who had won all thirty levels goes on in the fourth world', () {
      final p = Profile()..reach(30);
      final j = (jsonDecode(jsonEncode(p.toJson())) as Map).cast<String, dynamic>();
      // as the version with three worlds saved him
      j['stars'] = (j['stars'] as List).sublist(0, 30);
      if (j['medals'] is List) j['medals'] = (j['medals'] as List).sublist(0, math.min(30, (j['medals'] as List).length));
      j['wins'] = [1, 1, 1];
      j['best'] = [100, 100, 100];
      j['stage'] = 29;
      j['era'] = 2;
      final again = Profile.fromJson(j);
      expect([again.stage, again.era], [30, 3], reason: 'Home shows the world of his next level');
      expect([again.stars.length, again.best.length, again.wins.length], [allLevels.length, eras.length, eras.length]);
      expect(again.erasUnlocked, 4);
      expect(again.levelOpen(30), isTrue);
      expect(again.levelOpen(31), isFalse);
    });

    test('daily gift grows, restarts after a missed day, and pays once a day', () {
      final p = Profile();
      expect([for (var d = 100; d < 107; d++) p.claimGift(d)], [for (final (gold, _) in giftDays) gold]);
      expect(p.claimGift(106), 0);
      expect(p.giftMissed(110), isTrue);
      expect(p.claimGift(110), 20);
      p.wins[0] = 1;
      expect(p.claimGift(111), 45);
    });

    test('two rest days keep the row of gifts, and a week brings one back', () {
      final p = Profile();
      for (var d = 100; d < 103; d++) {
        p.claimGift(d);
      }
      expect([p.restNeeded(103), p.restNeeded(104), p.giftNext(104)], [0, 1, 4]);
      p.claimGift(104);
      expect([p.giftStreak, p.rest], [4, 1]);
      expect(p.giftMissed(107), isTrue, reason: 'two days, and only one is left');
      p
        ..claimGift(105)
        ..claimGift(106);
      expect(p.frames, {0});
      p.claimGift(107);
      expect([p.giftStreak, p.rest], [7, 2]);
      expect(p.frames, {0, silkFrame}, reason: 'a week in a row earns the silk frame');
      p.claimGift(120);
      expect([p.giftStreak, p.rest], [1, 2]);
    });

    test('a trainer pays once and in order, a friend never, and all of it is kept', () {
      final p = Profile()..name = 'أبو فهد';
      expect(p.payDuel(won: true, step: 2), (0, null), reason: 'the first one comes first');
      for (var k = 1; k <= trainers; k++) {
        expect(p.payDuel(won: false, step: k), (0, null));
        expect(p.payDuel(won: true, step: k), (trainerGold(k), trainerFrame(k)));
        expect(p.payDuel(won: true, step: k), (0, null));
      }
      final gold = p.gold;
      expect(p.payDuel(won: true), (0, null));
      expect(p.gold, gold);
      p.frame = shalFrame;
      final q = Profile.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
      expect([q.name, q.frame, q.trainer, q.duelsWon, q.duelsPlayed, q.frames.length], ['أبو فهد', shalFrame, trainers, 22, 32, 3]);
      final old = p.toJson()..removeWhere((k, _) => const ['rest', 'name', 'frame', 'frames', 'duels'].contains(k));
      expect(Profile.fromJson(jsonDecode(jsonEncode(old)) as Map<String, dynamic>).rest, maxRest, reason: 'saves from before still load');
    });

    test('pictures: nineteen for gold in rising steps, nine for a deed, all with their own name', () {
      expect({for (final f in faces) f.id}.length, faces.length);
      final seen = [for (final n in faceOrder) faces[n - 1]], sold = [for (final f in seen) if (f.price > 0) f.price];
      expect((sold.length, faces.length), (19, 28));
      expect(faceOrder.toSet(), hasLength(faces.length));
      expect(sold, [...sold]..sort());
      expect(sold.toSet(), hasLength(sold.length));
      expect([for (final f in seen.skip(sold.length)) f.price], everyElement(0), reason: 'what he earns comes last');
      // saves and the server know them by their place
      expect(faces.take(16).map((f) => f.id), ['fennec', 'camel', 'saluki', 'falcon', 'oryx', 'diver', 'incense', 'smith', 'horse', 'leopard', 'golem', 'captain', 'wolf', 'sentinel', 'nightwalker', 'lion']);
      for (final f in faces) {
        expect((f.price > 0) != (f.deed != null), isTrue, reason: '${f.id}: gold or a deed, never both and never nothing');
        for (final ar in [true, false]) {
          expect(S(ar).faceName(f), isNotEmpty);
          if (f.deed != null) expect(S(ar).faceHow(f), isNotEmpty);
        }
      }
      for (final ar in [true, false]) {
        expect({for (final f in faces) S(ar).faceName(f)}.length, faces.length);
      }
    });

    test('pictures: buy, earn, use, and keep them', () {
      final p = Profile(seed: 2)..gold = 450;
      int at(String id) => faces.indexWhere((f) => f.id == id) + 1;
      expect([p.face, p.ownsFace(0), p.ownsFace(at('fennec'))], [0, true, false]);
      p.useFace(at('fennec'));
      expect(p.face, 0, reason: 'not his yet');
      expect(p.buyFace(at('saluki')) && !p.buyFace(at('saluki')), isTrue);
      expect((p.gold, p.buyFace(at('camel'))), (100, false), reason: 'too dear now');
      for (final id in ['golem', 'captain', 'wolf', 'sentinel', 'nightwalker', 'lion']) {
        expect(p.ownsFace(at(id)) || p.buyFace(at(id)), isFalse, reason: '$id is earned, not bought');
      }
      expect([p.buyFace(0), p.buyFace(faces.length + 1), p.buyFace(-1), p.gold], [false, false, false, 100]);
      p.wins[0] = 1;
      p.trainer = 8;
      p.road = 1000;
      expect([for (final f in faces.indexed) if (p.ownsFace(f.$1 + 1)) f.$2.id], ['saluki', 'golem', 'wolf', 'nightwalker']);
      p.useFace(at('wolf'));
      final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>, q = Profile.fromJson(j);
      expect([q.face, q.ownsFace(at('saluki')), q.ownsFace(at('fennec'))], [at('wolf'), true, false]);
      // a save from before the pictures, one from a newer game, and one that somebody wrote himself
      expect(Profile.fromJson({...j}..remove('face')..remove('faces')).face, 0);
      final newer = Profile.fromJson({...j, 'face': 40, 'faces': [40, at('saluki')]});
      expect([newer.face, newer.ownsFace(40), newer.toJson()['faces']], [0, false, [40, at('saluki')]]);
      expect(Profile.fromJson({...j, 'face': at('lion')}).face, 0);
      p.reset();
      expect([p.face, p.ownsFace(at('saluki')), p.ownsFace(at('wolf'))], [0, false, false]);
    });

    test('whom a weapon is good against follows from its numbers', () {
      for (final w in weapons) {
        expect(goodAgainst(w), isNotEmpty);
        expect(goodAgainst(w).length, lessThan(4), reason: 'weapon ${w.id}: the words stay in one line');
      }
      expect(goodAgainst(weapons[0]), [Foes.all]);
      expect(goodAgainst(weapons[3]), contains(Foes.groups), reason: 'its arrow goes through one');
      expect(goodAgainst(weapons[6]), containsAll([Foes.big, Foes.near]), reason: 'three balls that fly apart');
      expect([for (final w in weapons) weaponShots(w.id)], [for (final w in weapons) w.pellets * w.burst]);
    });

    test('the sign on the weapons: only when gold buys a stronger one than all of his', () {
      final p = Profile()..gold = 100;
      expect(p.armWaits, isFalse);
      p.gold = 1000000;
      expect(p.armWaits, isTrue);
      for (final w in weapons) {
        p.buyArm(w.id);
      }
      expect(p.armWaits, isFalse, reason: 'he has all that gold can buy');
    });

    test('missions pay, get harder, and never show the same kind twice', () {
      for (var seed = 1; seed < 40; seed++) {
        final p = Profile(seed: seed);
        for (var i = 0; i < 200; i++) {
          for (final k in MissionKind.values) {
            final gold = p.gold, done = p.advance(k, 6);
            expect(p.gold - gold, done.fold<int>(0, (a, m) => a + m.reward(p.worth)));
          }
          expect(p.missions.length, 3);
          expect({for (final m in p.missions) m.kind}.length, 3);
        }
      }
    });

    test('saving and loading keeps everything; reset keeps the settings', () {
      final p = Profile(seed: 9)
        ..gold = 321
        ..lang = 'en'
        ..sound = false
        ..tutorialDone = true;
      p.wins[0] = 2;
      p.best[1] = 0.41;
      p.era = 1;
      p.claimGift(50);
      p.grant(arm: 6, hero: knight, outfit: 2);
      p.road = 120;
      p.endless = true;
      final q = Profile.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
      expect(jsonEncode(q.toJson()), jsonEncode(p.toJson()));
      expect([q.arm, q.hero, q.outfits[knight], q.road, q.endless], [6, knight, 2, 120, true]);
      q.reset();
      expect([q.gold, q.era, q.erasUnlocked, q.lang, q.sound, q.giftStreak], [0, 0, 1, 'en', false, 1]);
      expect([q.arm, q.hero, q.road, q.endless, q.ownsArm(6), q.ownsHero(knight)], [0, 0, 0, false, false, false]);
    });

    test('winning the first world opens the next, the road and the musket, and pays the bonus', () {
      final p = Profile(), s = plain();
      s.gold = 50;
      s.phase = Phase.won;
      expect(p.payRun(s), 25);
      expect(p.gold, 75);
      expect(p.erasUnlocked, 2);
      expect(p.roadOpen && p.ownsArm(firstGun), isTrue);
      expect(p.ownsHero(guard), isFalse);
      p.wins = [1, 1, 1];
      expect(p.ownsHero(guard), isTrue);
    });

    test('a day from a clock that was ahead becomes today, already claimed', () {
      final p = Profile()
        ..giftDay = 130
        ..dailyDay = 102
        ..dailyStars = 2;
      expect(p.forgetFutureDays(101), isTrue);
      expect([p.giftDay, p.dailyDay], [101, 102], reason: 'one day ahead is a traveller, not a fault');
      expect(p.giftReady(101), isFalse);
      expect(p.giftReady(102), isTrue);
      p.dailyDay = 500;
      expect(p.forgetFutureDays(101), isTrue);
      expect([p.dailyDay, p.starsOn(101)], [101, 2]);
      expect(p.forgetFutureDays(101), isFalse);
    });
  });
}
