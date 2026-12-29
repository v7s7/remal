import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/book.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/gear.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';

/// Far better armed than anybody comes, so a whole level is always seen.
const strong = Loadout(weapon: 120, rate: 40, arm: 7);

/// In the later worlds he wears the best set as well.
final stronger = Loadout(weapon: 120, rate: 40, arm: 7, worn: Worn.of([for (final g in gear) g.world == 6 ? 5 : 0], [for (final g in gear) if (g.world == 6) g.id]));

/// Plays a level to its end.
Sim play(int level, {Loadout loadout = strong, int seed = 4, double skill = 0.9, void Function(Sim)? watch}) {
  final s = Sim.level(allLevels[level], loadout: loadout, seed: seed), bot = Bot(skill, seed);
  for (var i = 0; i < 60 * 400 && s.phase != Phase.won && s.phase != Phase.lost; i++) {
    bot.play(s, 1 / 60);
    s.step(1 / 60);
    watch?.call(s);
    s.events.clear();
  }
  return s;
}

/// Walks with nobody around, so one enemy can be looked at.
Sim alone(int level, {Loadout loadout = const Loadout()}) {
  final s = Sim.level(allLevels[level], loadout: loadout, seed: 1);
  while (s.phase == Phase.choosing) {
    s.choose(s.offer.first);
  }
  s.powers.clear();
  s.spawnIn = 999;
  while (s.phase == Phase.countdown) {
    s.step(1 / 60);
  }
  return s;
}

void main() {
  // the owner, 29 December 2026: "make the first levels easy to get 3 stars so the user likes it more"
  test('a player who aims poorly gets nearly all stars in the first five levels', () {
    const ups = [0, 2, 4, 5, 6];
    var stars = 0, lost = 0, n = 0;
    for (var l = 0; l < 5; l++) {
      for (var seed = 1; seed <= 10; seed++, n++) {
        final s = play(l, loadout: Loadout(weapon: ups[l], rate: ups[l], income: ups[l]), seed: 40 * l + seed, skill: 0.35);
        stars += s.stars;
        if (s.phase == Phase.lost) lost++;
      }
    }
    expect(stars / n, greaterThan(2.6));
    expect(lost / n, lessThan(0.12));
    // and they still mean something: the goals rise from level to level
    final heads = [for (final l in allLevels.take(levelsPerWorld)) l.heads];
    for (var i = 1; i < heads.length; i++) {
      expect(heads[i], greaterThanOrEqualTo(heads[i - 1]));
    }
    expect(heads.last, greaterThan(3 * heads.first));
  });

  test('the list of levels makes sense', () {
    expect(allLevels.length, eras.length * levelsPerWorld);
    final known = <String>{};
    for (final (i, l) in allLevels.indexed) {
      expect(l.index, i);
      expect(l.last, i % 10 == 9);
      for (final id in [...l.foes.keys, ?l.fresh, ?l.giant]) {
        expect(enemies, contains(id));
      }
      // nobody new walks in without being introduced
      if (l.fresh != null) {
        expect(known, isNot(contains(l.fresh)), reason: 'level ${i + 1} shows ${l.fresh} again');
        expect(l.foes, contains(l.fresh));
        known.add(l.fresh!);
      }
      expect(known, containsAll(l.foes.keys), reason: 'level ${i + 1}');
      expect(l.length, inInclusiveRange(20, 60));
      expect(l.stars(won: false, heads: 999, closest: 999), 0);
      expect(l.stars(won: true, heads: 0, closest: 0), 1);
      expect(l.stars(won: true, heads: l.heads, closest: 0), 2);
      expect(l.stars(won: true, heads: l.heads, closest: l.near.toDouble()), 3);
    }
    // on the whole every level is harder than the one three before it. In the
    // later worlds the enemies are stronger by themselves, see [EraDef.even]
    for (var i = 3; i < allLevels.length; i++) {
      if (i >= 30 && i % 10 < 3) continue;
      expect(levelTough(i), greaterThan(levelTough(i - 3) * (i < 30 ? 1 : 0.95)), reason: 'level ${i + 1}');
    }
  });

  test('every level can be won, shows its new enemy first and its boss last', () {
    for (final (i, l) in allLevels.indexed) {
      final ever = <String>{};
      var won = 0;
      for (var seed = 1; seed <= 4; seed++) {
        final seen = <String>[], told = <String>[];
        final s = play(i, seed: seed, loadout: l.world < 3 ? strong : stronger, watch: (s) {
          for (final e in s.foes) {
            if (!seen.contains(e.def.id)) seen.add(e.def.id);
          }
          told.addAll([for (final e in s.events) if (e.type == Ev.fresh || e.type == Ev.boss) e.id]);
        });
        // even so well armed he falls now and then before the last bosses
        if (s.phase != Phase.won) continue;
        won++;
        expect(told, [?l.fresh, ?l.giant, ?l.boss], reason: 'level ${i + 1}');
        if (l.fresh != null) expect(seen.first, l.fresh);
        expect(s.stars, inInclusiveRange(1, 3));
        ever.addAll(seen);
      }
      expect(won, greaterThan(1), reason: 'level ${i + 1}');
      expect(ever, containsAll(l.foes.keys), reason: 'level ${i + 1} never sent one of them');
    }
  });

  test('a jumper leaves the ground, comes back, and moves on in the air', () {
    for (final id in ['locust', 'crab', 'baboon', 'gazelle']) {
      final s = alone(5), d = enemies[id]!;
      final e = Enemy(d, 700, 0, 9e9, 9e9, 901, 0);
      s.foes.add(e);
      var low = 1e9, high = 0.0, still = 0;
      for (var i = 0; i < 60 * 3; i++) {
        final x = e.x;
        s.step(1 / 60);
        final up = Sim.lift(e);
        low = math.min(low, up);
        high = math.max(high, up);
        if (up < 1 && (x - e.x).abs() < d.speed / 200) still++;
      }
      expect(low, lessThan(1), reason: id);
      expect(high, closeTo(d.leap, 2), reason: id);
      expect(still, greaterThan(20), reason: '$id rests before it jumps, so he can aim');
    }
  });

  test('a charge comes after a warning, never without one', () {
    final s = alone(7), e = Enemy(enemies['ibex']!, 600, 0, 9e9, 9e9, 901, 0)..act = 0.5;
    s.foes.add(e);
    var warned = false, fastest = 0.0, charges = 0;
    for (var i = 0; i < 60 * 6; i++) {
      final x = e.x;
      s.events.clear();
      s.step(1 / 60);
      if (s.events.any((v) => v.type == Ev.warn)) warned = true;
      if (s.events.any((v) => v.type == Ev.charge)) {
        charges++;
        expect(warned, isTrue);
        warned = false;
      }
      fastest = math.max(fastest, (x - e.x) * 60);
    }
    expect(charges, greaterThan(0));
    expect(fastest, greaterThan(enemies['ibex']!.speed * enemySpeedScale * 3));
  });

  test('a shield takes the body shots, a headshot goes over it', () {
    for (final head in [false, true]) {
      final s = alone(15), d = enemies['marine_s']!;
      final e = Enemy(d, 500, 0, 1000, 1000, 901, 0)
        ..shield = 30
        ..maxShield = 30;
      s.foes.add(e);
      final (hx, hy) = s.headOf(e);
      s.shots.add(head ? Shot(hx - 90, hy, 1500, 0, 0) : Shot(e.x - 90, s.enemyBase(e) + d.h * 0.35, 1500, 0, 0));
      for (var i = 0; i < 20; i++) {
        s.step(1 / 60);
      }
      if (head) {
        expect(e.hp, lessThan(1000));
        expect(e.shield, 30);
      } else {
        expect(e.hp, 1000);
        expect(e.shield, lessThan(30));
      }
    }
  });

  test('a saved level goes on exactly where it was', () {
    for (final level in [7, 14, 19, 27]) {
      final a = Sim.level(allLevels[level], loadout: strong, seed: 9, ease: 0.88), bot = Bot(0.8, 2);
      for (var i = 0; i < 60 * 25; i++) {
        bot.play(a, 1 / 60);
        a.step(1 / 60);
      }
      final j = (jsonDecode(jsonEncode(a.toJson())) as Map).cast<String, dynamic>(), b = Sim.fromJson(j, strong);
      expect([b.stage?.index, b.ease, b.headKills, b.closest], [level, 0.88, a.headKills, closeTo(a.closest, 0.01)]);
      // arrows in the air are not saved, everything else is
      expect(b.toJson(), a.toJson());
      if (b.phase == Phase.choosing) b.choose(b.offer.first);
      for (var i = 0; i < 60 * 400 && b.phase != Phase.won && b.phase != Phase.lost; i++) {
        bot.play(b, 1 / 60);
        b.step(1 / 60);
      }
      expect(b.phase, Phase.won);
    }
  });

  test('a win pays its piece and its stars once', () {
    final p = Profile();
    expect(p.levelOpen(1), isFalse);
    p.chooseLevel(1);
    expect(p.stage, 0);
    p.reach(1, each: 1);
    p.stuff[0] = 0;
    final s = play(1);
    p.payRun(s);
    final prize = p.prize;
    expect(prize.first, isTrue);
    expect(prize.gear, gear.first.id);
    expect(p.ownsGear(0), isTrue);
    expect(p.wearing(0), isTrue, reason: 'the first piece goes into its empty place');
    expect(p.stuff[0], prize.stuff);
    expect(p.stars[1], s.stars);
    expect(p.stage, 2);
    // the same level again: a little material, no second piece
    p.chooseLevel(1);
    p.payRun(play(1));
    expect(p.prize.first, isFalse);
    expect(p.prize.gear, isNull);
    expect(p.prize.stuff, stuffAgain);
    expect(p.stage, 1);
    // a loss takes no stars away
    p.payRun(Sim.level(allLevels[1], loadout: const Loadout(), seed: 1)..phase = Phase.lost);
    expect(p.stars[1], s.stars);
  });

  test('after losses a level gets a little easier, until it is won', () {
    final p = Profile();
    Sim lose(int i) => Sim.level(allLevels[i], loadout: const Loadout(), seed: 1)..phase = Phase.lost;
    expect(p.ease(0), 1);
    p.payRun(lose(0));
    p.payRun(lose(0));
    expect(p.ease(0), closeTo(1 - 2 * easeStep, 1e-9));
    expect(p.ease(1), 1);
    for (var i = 0; i < 20; i++) {
      p.payRun(lose(0));
    }
    expect(p.ease(0), easeLeast);
    expect(Profile.fromJson((jsonDecode(jsonEncode(p.toJson())) as Map).cast<String, dynamic>()).ease(0), easeLeast);
    // another level, won or lost, does not take the help away
    p.payRun(lose(3));
    expect([p.ease(0), p.ease(3)], [easeLeast, closeTo(1 - easeStep, 1e-9)]);
    p.payRun(play(0));
    expect(p.ease(0), 1);
    expect(p.ease(3), closeTo(1 - easeStep, 1e-9));
    // the enemies really have less health
    Sim one(double ease) => Sim.level(allLevels[0], loadout: const Loadout(), seed: 5, ease: ease);
    double hp(Sim s) {
      while (s.phase == Phase.choosing) {
        s.choose(s.offer.first);
      }
      while (s.foes.isEmpty) {
        s.step(1 / 60);
      }
      return s.foes.first.maxHp;
    }

    expect(hp(one(0.7)), closeTo(hp(one(1)) * 0.7, 0.5));
  });

  test('gear: every piece has its own level, gets better, and helps in the run', () {
    expect(gear.map((g) => g.from).toSet().length, gear.length);
    for (final g in gear) {
      expect(gearFrom(g.from), g);
      for (var s = 1; s < gearSteps; s++) {
        expect(g.power(s + 1), greaterThan(g.power(s)));
        expect(gearCost(g, s + 1).$1, greaterThan(gearCost(g, s).$1));
      }
    }
    final p = Profile()..reach(11);
    expect(p.worn.damage, greaterThan(0.15), reason: 'six pieces of one world also give the damage of four');
    expect(p.worn.cards, 1);
    p.takeOff(Slot.boots);
    expect([p.worn.cards, p.wearsBest], [0, false]);
    p.wearBest();
    expect(p.wearsBest, isTrue);
    // improving costs what it says
    p
      ..gold = 1000
      ..stuff[0] = 20;
    final (gold, stuff) = gearCost(gear[0], 1);
    final before = p.worn.damage;
    expect(p.improve(0), isTrue);
    expect([p.gold, p.stuff[0]], [1000 - gold, 20 - stuff]);
    expect(p.worn.damage, greaterThan(before));
    p.stuff[0] = 0;
    expect(p.improve(0), isFalse);
    expect(p.improve(17), isFalse, reason: 'he does not own it yet');
    // a full set starts with one more power to choose
    int cards(Loadout l) {
      final s = Sim.level(allLevels[0], loadout: l, seed: 1);
      var n = 0;
      while (s.phase == Phase.choosing) {
        s.choose(s.offer.first);
        n++;
      }
      return n;
    }

    p.wearBest();
    expect(cards(p.loadout(0)), cards(const Loadout()) + 1);
  });

  test('the enemy book has everybody once, and pays every goal once', () {
    final all = book.expand((l) => l).toList();
    // the halves of a stone man count as the whole one
    final pages = {for (final e in enemies.values) if (!e.small) e.id};
    expect(all.toSet(), pages);
    expect(all.length, pages.length);
    final p = Profile();
    expect(p.met('scorpion'), isFalse);
    final s = play(0);
    expect(s.felled['scorpion'], s.kills);
    p.payRun(s);
    expect(p.met('scorpion'), isTrue);
    expect(p.beaten('scorpion'), s.kills);
    for (final id in all) {
      final goals = bookGoals(id);
      expect(goals[0] < goals[1] && goals[1] < goals[2], isTrue);
      p
        ..felled[id] = goals[1]
        ..gold = 0;
      expect(p.takeBook(id), bookGold(id, 0));
      expect(p.takeBook(id), bookGold(id, 1));
      expect(p.takeBook(id), 0, reason: 'the third goal is not reached');
      expect(p.gold, bookGold(id, 0) + bookGold(id, 1));
    }
    expect(p.bookWaits, isFalse);
    final again = Profile.fromJson((jsonDecode(jsonEncode(p.toJson())) as Map).cast<String, dynamic>());
    expect([again.felled, again.bookTaken], [p.felled, p.bookTaken]);
  });

  test('prizes for stars come at ten, twenty and thirty, once', () {
    final p = Profile()..reach(10, each: 2);
    p.gold = p.stuff[0] = 0;
    expect(p.starReady(0), isTrue);
    expect(p.starReady(1), isFalse);
    expect(p.takeStars(0), starPrize(0, 0));
    expect(p.takeStars(0), starPrize(0, 1));
    expect(p.takeStars(0), isNull);
    expect([p.gold, p.stuff[0]], [starPrize(0, 0).$1 + starPrize(0, 1).$1, starPrize(0, 0).$2 + starPrize(0, 1).$2]);
    p.reach(10, each: 3);
    expect(p.starsWait, isTrue);
    expect(p.takeStars(0), starPrize(0, 2));
    expect(p.starsWait, isFalse);
  });

  test('a boss gets angry once, with half of its health left', () {
    for (final level in [9, 19, 29]) {
      final s = alone(level), d = enemies[allLevels[level].boss]!, e = Enemy(d, 800, 0, 9e5, 9e5, 901, 0);
      s.foes.add(e);
      s.bossOut = true;
      var angry = 0;
      void go(double seconds) {
        for (var i = 0; i < 60 * seconds; i++) {
          s.events.clear();
          s.step(1 / 60);
          angry += s.events.where((v) => v.type == Ev.angry).length;
        }
      }

      go(2);
      expect(angry, 0);
      e.hp = 4e5;
      go(2);
      expect([angry, e.angry], [1, true]);
    }
  });

  test('progress is saved, and a game from before the levels keeps its worlds', () {
    final p = Profile()
      ..reach(14, step: 3)
      ..gold = 77;
    p.takeOff(Slot.glass);
    final j = (jsonDecode(jsonEncode(p.toJson())) as Map).cast<String, dynamic>(), again = Profile.fromJson(j);
    expect([again.stars, again.gearStep, again.stuff, again.stage, again.era], [p.stars, p.gearStep, p.stuff, 14, 1]);
    expect(again.wears, p.wears);

    final old = {...j}
      ..removeWhere((k, _) => ['stars', 'gear', 'stuff', 'stage', 'wears', 'newGear', 'losses'].contains(k))
      ..['v'] = 2
      ..['wins'] = [2, 0, 0]
      ..['era'] = 0;
    final o = Profile.fromJson((jsonDecode(jsonEncode(old)) as Map).cast<String, dynamic>());
    expect(o.gold, 77);
    expect(o.starCount, 10);
    // the old game stayed in the world he had won: home and Play must agree
    expect([o.stage, o.era], [10, 1]);
    expect(o.levelOpen(10), isTrue);
    expect(o.levelOpen(11), isFalse);
    expect(o.roadOpen, isTrue);
    expect([for (var i = 0; i < 6; i++) o.ownsGear(i)], everyElement(isTrue));

    // a run through the whole second world, saved before there were levels
    o.payRun(Sim(era: eras[1], loadout: const Loadout(), seed: 1)..phase = Phase.won);
    expect([o.starsIn(1), o.stage, o.era, o.wins[1]], [10, 20, 2, 1]);
    expect(o.levelOpen(20), isTrue);
  });

  test('both goals of every level can be reached, also by somebody very strong', () {
    // one headshot kills here, so nobody gives more than one
    final worn = (Profile()..reach(allLevels.length, step: 6)).worn;
    for (final l in allLevels) {
      final runs = <Sim>[];
      for (var i = 0; i < 60 && runs.length < 10; i++) {
        final s = play(l.index, loadout: Loadout(weapon: 20, rate: 12, arm: i % weapons.length, worn: worn), seed: i * 17 + 3, skill: 1);
        if (s.phase == Phase.won) runs.add(s);
      }
      expect(runs.length, greaterThan(3), reason: 'level ${l.index + 1} is too hard to say anything');
      expect(runs.map((s) => s.headKills).reduce(math.max), greaterThanOrEqualTo(l.heads), reason: 'level ${l.index + 1}');
    }
  });

  test('a level waits for the last treasure, and a boss does not bury it', () {
    final s = alone(0);
    s.time = s.length;
    s.chests.add(Chest(300, 1));
    s.step(1 / 60);
    expect(s.phase, Phase.running);
    for (var i = 0; i < 90 && s.phase == Phase.running; i++) {
      s.step(1 / 60);
    }
    expect([s.phase, s.gold], [Phase.won, greaterThan(0)]);
    for (var seed = 1; seed < 6; seed++) {
      final b = play(9, seed: seed);
      expect([b.phase, b.chests.length], [Phase.won, 0]);
    }
  });

  test('hard levels open with the boss, pay one medal, and count their own losses', () {
    Profile copy(Profile p) => Profile.fromJson((jsonDecode(jsonEncode(p.toJson())) as Map).cast<String, dynamic>());
    Sim end(int i, Phase how) => Sim.level(allLevels[i], loadout: const Loadout(), seed: 1, hard: true)..phase = how;
    final p = Profile()..reach(9);
    p.chooseLevel(3, hard: true);
    expect([p.hardOpen(0), p.hard], [false, false]);
    p.reach(12);
    p.chooseLevel(3, hard: true);
    expect([p.hardOpen(0), p.hardOpen(1), p.hard], [true, false, true]);
    expect(copy(p).hard, isTrue);

    p.payRun(end(3, Phase.lost));
    expect([p.ease(3), p.ease(3, hard: true)], [1, closeTo(1 - easeStep, 1e-9)]);
    expect(copy(p).ease(3, hard: true), closeTo(1 - easeStep, 1e-9));

    final gold = p.gold, stuff = p.stuff[0], stars = p.stars[3];
    p.payRun(end(3, Phase.won));
    expect([p.prize.medal, p.medalsIn(0), p.ease(3, hard: true)], [true, 1, 1]);
    expect(p.gold - gold, medalGold(3, 0));
    expect(p.stuff[0] - stuff, stuffMedal + math.max(0, p.stars[3] - stars) * stuffStar);
    expect([p.stage, p.hard], [4, true], reason: 'on to the next hard level');
    p.payRun(end(3, Phase.won));
    expect([p.prize.medal, p.medalsIn(0)], [false, 1]);
    expect(copy(p).medals, p.medals);
    // the boss is the last one, and a normal level is never played on hard
    p.payRun(end(9, Phase.won));
    expect([p.stage, p.hard], [9, false]);

    // the enemies are really stronger, and every sixth one more than that
    double hp(bool hard) {
      final s = alone(2);
      final t = Sim.level(allLevels[2], loadout: const Loadout(), seed: 5, hard: hard);
      while (t.phase == Phase.choosing) {
        t.choose(t.offer.first);
      }
      while (t.foes.isEmpty) {
        t.step(1 / 60);
      }
      expect(s.hard, isFalse);
      return t.foes.first.maxHp;
    }

    expect(hp(true) / hp(false), closeTo(allLevels[2].hard, 0.01));
    var strongOnes = 0;
    final seen = <int>{};
    final run = Sim.level(allLevels[2], loadout: strong, seed: 3, hard: true), bot = Bot(0.9, 3);
    for (var i = 0; i < 60 * 200 && run.phase != Phase.won && run.phase != Phase.lost; i++) {
      bot.play(run, 1 / 60);
      run.step(1 / 60);
      for (final e in run.foes) {
        if (seen.add(e.uid) && e.strong) strongOnes++;
      }
    }
    expect([run.phase, strongOnes], [Phase.won, greaterThan(1)]);
    // saved in the middle, it is still a hard one
    expect(Sim.fromJson((jsonDecode(jsonEncode(end(3, Phase.running).toJson())) as Map).cast<String, dynamic>(), const Loadout()).hard, isTrue);
  });

  test('no piece promises more than it does', () {
    for (final g in gear.where((g) => g.slot == Slot.vest)) {
      double calm(int step) => Worn.of([for (final o in gear) o == g ? step : 0], [g.id]).calm;
      for (var step = 1; step < gearSteps; step++) {
        expect(calm(step + 1), greaterThan(calm(step)), reason: '${g.id} step ${step + 1}');
      }
    }
  });
}
