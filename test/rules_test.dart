import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/bot.dart';
import 'package:rimal2/core/profile.dart';
import 'package:rimal2/core/sim.dart';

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
  for (var i = 0; i < 40; i++) {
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
      for (final era in [0, 1]) {
        var last = 0.0;
        for (var l = 0; l <= maxRateLevel; l++) {
          final r = plain(era: era, loadout: Loadout(rate: l)).fireRate;
          expect(r, greaterThan(last));
          last = r;
        }
        final s = plain(era: era, loadout: const Loadout(rate: maxRateLevel));
        s.powers[Power.quick] = 1;
        expect(s.fireRate, greaterThan(last));
      }
    });

    test('piercing goes through, marksman and burning work', () {
      final s = plain();
      s.powers.addAll({Power.pierce: 1, Power.marksman: 1, Power.burn: 1});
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

  test('Eagle Eye is never offered when the aim line is off', () {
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
    for (final era in [0, 1]) {
      test('era ${era + 1}: upgrades are needed, and they work', () {
        (double, double) play(Loadout l, double skill) {
          var d = 0.0, w = 0;
          for (var i = 0; i < 60; i++) {
            final s = playRun(era: era, seed: i * 91 + 7, loadout: l, skill: skill);
            expect(s.phase, anyOf(Phase.won, Phase.lost), reason: 'every run must end');
            d += s.distance;
            if (s.phase == Phase.won) w++;
          }
          return (d / 60, w / 60);
        }

        final (beginner, freshWins) = play(const Loadout(), 0);
        final (sharp, _) = play(const Loadout(), 0.8);
        final (_, laterWins) = play(const Loadout(weapon: 5, rate: 5), 0.4);
        expect(beginner, inInclusiveRange(0.45, 0.62));
        expect(freshWins, lessThan(0.05));
        expect(sharp, greaterThan(beginner));
        expect(laterWins, greaterThan(0.6));
      });
    }

    test('chests follow their odds', () {
      final tiers = [0, 0, 0];
      final s = plain();
      for (var i = 0; i < 6000; i++) {
        s.chests.add(Chest(400, 0.001));
        s.step(1 / 600);
        for (final e in s.events) {
          if (e.type == Ev.chestOpen) tiers[int.parse(e.id)]++;
        }
        s.events.clear();
        s.time = 1;
        s.reload = 0;
      }
      expect(tiers[0] / 6000, closeTo(0.68, 0.03));
      expect(tiers[1] / 6000, closeTo(0.26, 0.03));
      expect(tiers[2] / 6000, closeTo(0.06, 0.015));
    });
  });

  group('profile', () {
    test('upgrade prices and the new look every five levels', () {
      final p = Profile()..gold = 100000;
      expect([for (var i = 0; i < 4; i++) upgradeCost(i)], [5, 8, 12, 19]);
      final looks = [for (var i = 0; i < 16; i++) p.buy(Upgrade.weapon)];
      expect([for (var i = 0; i < 16; i++) if (looks[i]) i + 1], [5, 10, 15]);
      for (var i = 0; i < 20; i++) {
        p.buy(Upgrade.rate);
      }
      expect(p.level(Upgrade.rate), 12);
    });

    test('daily gift grows, restarts after a missed day, and pays once a day', () {
      final p = Profile();
      expect([for (var d = 100; d < 107; d++) p.claimGift(d)], giftDays);
      expect(p.claimGift(106), 0);
      expect(p.giftMissed(109), isTrue);
      expect(p.claimGift(109), 20);
      p.wins[0] = 1;
      expect(p.claimGift(110), 45);
    });

    test('missions pay, get harder, and never show the same kind twice', () {
      for (var seed = 1; seed < 40; seed++) {
        final p = Profile(seed: seed);
        for (var i = 0; i < 200; i++) {
          for (final k in MissionKind.values) {
            final gold = p.gold, done = p.advance(k, k == MissionKind.distance ? 100 : 6);
            expect(p.gold - gold, done.fold<int>(0, (a, m) => a + m.reward));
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
      final q = Profile.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
      expect(jsonEncode(q.toJson()), jsonEncode(p.toJson()));
      q.reset();
      expect([q.gold, q.era, q.erasUnlocked, q.lang, q.sound, q.giftStreak], [0, 0, 1, 'en', false, 1]);
    });

    test('winning Era I opens Era II and pays the bonus', () {
      final p = Profile(), s = plain();
      s.gold = 50;
      s.phase = Phase.won;
      expect(p.payRun(s), 25);
      expect(p.gold, 75);
      expect(p.erasUnlocked, 2);
    });
  });
}
