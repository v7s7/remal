import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/bot.dart';
import 'package:rimal2/core/daily.dart';
import 'package:rimal2/core/duel.dart';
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
    for (final (era, least, need) in [(0, 0.45, 5), (1, 0.45, 5), (2, 0.33, 8)]) {
      test('era ${era + 1}: upgrades are needed, and they work', () {
        (double, double) play(Loadout l, double skill) {
          var d = 0.0, w = 0;
          for (var i = 0; i < 120; i++) {
            // seeds from the whole range, as in the game: small ones were kinder
            final s = playRun(era: era, seed: (i * 1103515245 + 12345) % 2147483646 + 1, loadout: l, skill: skill);
            expect(s.phase, anyOf(Phase.won, Phase.lost), reason: 'every run must end');
            d += s.distance;
            if (s.phase == Phase.won) w++;
          }
          return (d / 120, w / 120);
        }

        final (beginner, freshWins) = play(const Loadout(), 0);
        final (sharp, _) = play(const Loadout(), 0.8);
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
      double lost(int arm, {bool head = false, int foe = 0}) {
        final s = plain(loadout: Loadout(arm: arm));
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

  group('the endless road', () {
    test('beating a boss leads to the next world, with tougher enemies', () {
      final s = Sim(era: eras[0], loadout: const Loadout(), seed: 1, endless: true);
      s.choose(s.offer.first);
      for (var lap = 1; lap <= 4; lap++) {
        s.powers.clear();
        s.foes.clear();
        s.spawnIn = 999;
        s.xp = 0;
        final b = put(s, s.era.boss, 420, hp: 0.5);
        s.bossOut = true;
        final (x, y) = s.headOf(b);
        shootAt(s, x, y);
        expect(s.lap, lap);
        expect(s.era.id, lap % 3);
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
      for (var day = 1; day <= Daily.kinds; day++) {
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
      expect(p.payRun(s), dailyReward(1, 1) + dailyReward(2, 1));
      expect([p.gold, p.starsOn(100), p.bestOn(100), p.road], [90, 2, d.goals[1] + 5, 0]);
      expect(p.payRun(s), 0);
      s.scroll = (d.goals[2] + 1) * unitsPerMetre;
      expect(p.payRun(s), dailyReward(3, 1));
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

    test('the goals rise, and good players can reach them', () {
      for (var day = 1000; day < 1000 + Daily.kinds; day++) {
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
      expect([nextBowLevel(0), nextBowLevel(9), nextBowLevel(15)], [5, 10, null]);
      for (var i = 0; i < 20; i++) {
        p.buy(Upgrade.rate);
      }
      expect(p.level(Upgrade.rate), 12);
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
      expect(p.canCollect, isTrue);
      expect(p.buyArm(5), isTrue);
      expect([p.gold, p.canCollect], [0, false]);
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
      expect([q.gold, q.era, q.best, q.erasUnlocked, q.arm, q.hero], [77, 1, [1, 0.4, 0], 2, 0, 0]);
      expect([for (var i = 0; i < weapons.length; i++) if (q.ownsArm(i)) i], [0, 1, 2, 4, 5, 6], reason: 'his musket looks stay his');
    });

    test('daily gift grows, restarts after a missed day, and pays once a day', () {
      final p = Profile();
      expect([for (var d = 100; d < 107; d++) p.claimGift(d)], giftDays);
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

    test('missions pay, get harder, and never show the same kind twice', () {
      for (var seed = 1; seed < 40; seed++) {
        final p = Profile(seed: seed);
        for (var i = 0; i < 200; i++) {
          for (final k in MissionKind.values) {
            final gold = p.gold, done = p.advance(k, 6);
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
