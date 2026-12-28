import 'dart:convert';

// What calls a player back: the star prize on the result, the sign on today's
// challenge, and the count of headshots in a row.
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/strings.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/book.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/daily.dart';
import 'package:rimal/core/ladder.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';

import 'support/harness.dart';

void main() {
  testWidgets('the next star prize of a world', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en'), app = p.app, profile = app.profile;
    expect(app.starGoal(0), (starGoals[0], starPrize(0, 0).$1));
    profile.stars
      ..[0] = 3
      ..[1] = 3
      ..[2] = 2;
    expect(app.starGoal(0), (2, starPrize(0, 0).$1));
    profile.stars[3] = 3;
    expect(app.starGoal(0)!.$1, 0, reason: 'ready: it waits on the map');
    profile.starTaken[0] = starGoals.length;
    expect(app.starGoal(0), isNull, reason: 'all three are taken');
    expect(app.starGoal(1)!.$2, starPrize(1, 0).$1, reason: 'each world has its own');
    await p.close();
  });

  test('the words for the missing stars', () {
    const ar = S(true), en = S(false);
    expect(ar.moreStars(1, 60), contains('نجمة واحدة'));
    expect(ar.moreStars(2, 60), contains('نجمتان'));
    // numbers in Arabic words carry a mark that keeps them left to right
    expect(ar.moreStars(3, 60), allOf(contains('3'), contains('نجوم هنا'), isNot(contains('نجمتان'))));
    expect(en.moreStars(1, 60), startsWith('1 more star '));
    expect(en.moreStars(3, 180), allOf(startsWith('3 more stars '), contains('+180')));
  });

  testWidgets('today\'s challenge has a sign until it is played', (t) async {
    final day = DateTime(2026, 12, 25);
    final p = await Player.open(t, now: day, setup: (p) => p.lang = 'en');
    final before = find.text('!').evaluate().length;
    expect(before, greaterThan(0));
    p.app.profile.dailyDay = dayNumber(day);
    p.app.changed();
    await t.pump();
    expect(find.text('!').evaluate().length, before - 1);
    await p.close();
  });

  testWidgets('headshots in a row are counted on the screen', (t) async {
    final p = await Player.open(t, setup: (p) {
      p
        ..lang = 'en'
        ..tutorialDone = true;
    });
    p.app.newRun(seed: 5);
    await p.run(1);
    final sim = p.app.sim!;
    if (sim.offer.isNotEmpty) sim.choose(sim.offer.first);
    await p.run(0.2);
    expect(find.text('×2'), findsNothing);
    sim.streak = 1;
    await p.run(0.1);
    expect(find.textContaining('×'), findsNothing, reason: 'one headshot is not a row yet');
    sim.streak = 7;
    await p.run(0.1);
    expect(find.text('×7'), findsWidgets);
    expect(find.text('+70%'), findsWidgets);
    expect(p.game.streakPulse, greaterThan(0), reason: 'the counter jumps at a new one');
    sim.streak = 0;
    await p.run(0.1);
    expect(find.text('×7'), findsNothing, reason: 'a body hit ends it');
    await p.close();
  });

  group('the prize of the day for playing with a friend', () {
    Profile back(Profile p) => Profile.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);

    test('three games a day, the first one double, and again tomorrow', () {
      var p = Profile();
      expect([p.onlineOn(100), p.onlineRow], [0, [100, 50, 50]]);
      expect([for (var i = 0; i < 5; i++) p.payOnline(100, 90)], [(100, 1), (50, 2), (50, 3), (0, 4), (0, 4)]);
      expect(p.gold, 200);
      p = back(p);
      expect([p.onlineOn(100), p.payOnline(100, 90), p.gold], [3, (0, 4), 200], reason: 'closing the game brings no new prizes');
      expect([p.onlineOn(101), p.payOnline(101, 90)], [0, (100, 1)]);
    });

    test('a game that was hardly played does not count, and takes nothing away', () {
      final p = Profile();
      expect([p.payOnline(100, onlineLeast - 1), p.onlineOn(100), p.payOnline(100, onlineLeast)], [(0, 0), 0, (100, 1)]);
    });

    test('it grows with him, and never above a level a day', () {
      for (final level in [10, 16, 30, 100, 1000]) {
        final p = Profile();
        for (final u in Upgrade.values) {
          p.levels[u] = level;
        }
        final [first, second, third] = p.onlineRow;
        expect([first > 100, second * 2 / first, second == third], [true, closeTo(1, 0.05), true], reason: 'level $level');
        expect((first + second + third) / p.dayWorth, closeTo(1, 0.02), reason: 'level $level');
      }
    });

    test('a clock that goes back or was ahead', () {
      final p = Profile()..payOnline(100, 90);
      expect([p.onlineOn(99), p.payOnline(99, 90)], [3, (0, 4)], reason: 'yesterday is over');
      p.payOnline(200, 90);
      expect([p.forgetFutureDays(101), p.onlineOn(101), p.onlineOn(102)], [true, 1, 0]);
    });

    test('an old save and nonsense in it', () {
      final j = Profile().toJson();
      expect(j.containsKey('online'), false);
      expect(Profile.fromJson({...jsonDecode(jsonEncode(j)) as Map<String, dynamic>, 'online': [100, 99]}).onlineOn(100), 3);
    });
  });

  group('the caravan', () {
    const hour = 3600000, t0 = 1000 * hour;

    test('it gathers for eight hours, and not more', () {
      final p = Profile();
      expect([p.caravanGold(t0), p.caravanLeft(t0)], [40, 0], reason: 'the first one is full');
      expect([p.takeCaravan(t0), p.gold, p.caravanGold(t0), p.takeCaravan(t0)], [40, 40, 0, 0]);
      expect([for (final h in [2, 4, 8, 50]) p.caravanGold(t0 + h * hour)], [10, 20, 40, 40]);
      expect([p.caravanLeft(t0 + 5 * hour), p.caravanLeft(t0 + 9 * hour)], [180, 0]);
      // taking it early costs nothing: the rest comes later
      expect([p.takeCaravan(t0 + 4 * hour), p.caravanGold(t0 + 8 * hour)], [20, 20]);
      final q = Profile.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
      expect(q.caravanAt, p.caravanAt);
    });

    test('it grows with him', () {
      final loads = [for (final l in [0, 10, 16, 40, 1000]) (Profile()..levels.updateAll((_, _) => l)).caravanGold(t0) / upgradeCost(l)];
      expect(loads.skip(1), everyElement(closeTo(0.35, 0.02)));
    });

    test('moving the clock forward and back brings nothing', () {
      final p = Profile()..takeCaravan(t0);
      p.takeCaravan(t0 + 1000 * hour);
      final gold = p.gold;
      expect(p.forgetFutureDays(1, t0), true);
      expect([p.caravanGold(t0), p.caravanGold(t0 + 8 * hour), p.caravanLeft(t0)], [0, 0, 16 * 60]);
      expect([p.caravanGold(t0 + 16 * hour), p.gold, p.forgetFutureDays(1, t0)], [40, gold, false]);
    });

    testWidgets('one tap on Home', (t) async {
      final p = await Player.open(t, setup: (p) => p.reach(5)), pr = p.app.profile, load = pr.caravanGold(p.app.now), had = pr.gold;
      await t.tap(find.text('+$load').last);
      await p.run(0.6);
      expect([pr.gold, pr.caravanGold(p.app.now)], [had + load, 0]);
      await p.close();
    });

    testWidgets('not in his first minutes', (t) async {
      final p = await Player.open(t, setup: (p) => p.reach(2));
      expect(find.text(p.app.s.caravan), findsNothing);
      await p.close();
    });
  });

  group('the chest of the day', () {
    Profile done(int day) => Profile()
      ..claimGift(day)
      ..dailyDay = day
      ..countPlayed(day, 10)
      ..countPlayed(day, 10)
      ..countPlayed(day, 9);

    test('all four things, once a day', () {
      final p = done(100);
      expect([for (final g in DayGoal.values) p.dayGoal(g, 100)], [(1, 1), (1, 1), (3, 3), (25, 25)]);
      expect(p.chestReady(100), true);
      final load = p.chestLoad, had = p.gold;
      expect([load, p.takeChest(100), p.gold, p.takeChest(100), p.hasChest(100)], [80, 80, had + 80, 0, true]);
      final q = Profile.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
      expect([q.hasChest(100), q.takeChest(100), q.hasChest(101), q.chestReady(101)], [true, 0, false, false]);
      expect([for (final g in DayGoal.values) q.dayGoal(g, 101).$1], [0, 0, 0, 0], reason: 'a new day begins with nothing');
    });

    test('one missing thing is enough to keep it shut', () {
      expect((done(100)..playedRuns = 2).chestReady(100), false);
      expect((done(100)..playedHeads = 24).chestReady(100), false);
      expect((done(100)..dailyDay = 99).chestReady(100), false);
      expect((done(100)..giftDay = 99).chestReady(100), false);
    });

    test('a clock that was ahead', () {
      final p = done(200)..takeChest(200);
      expect([p.hasChest(101), p.forgetFutureDays(101), p.playedDay], [true, true, 101], reason: 'no second one today');
      p.countPlayed(102, 3);
      expect([p.hasChest(102), p.playedRuns, p.playedHeads], [false, 1, 3]);
    });

    testWidgets('the red sign, and one tap in the window', (t) async {
      final p = await Player.open(t, setup: (p) => p.reach(5)), pr = p.app.profile, day = p.app.today;
      pr
        ..claimGift(day)
        ..dailyDay = day
        ..playedDay = day
        ..playedRuns = 3
        ..playedHeads = 30;
      p.app.changed();
      await p.run(0.5);
      await t.tap(find.text(p.app.s.missions).last);
      await p.run(0.8);
      final had = pr.gold, load = pr.chestLoad;
      await t.tap(find.text('+$load').last);
      await p.run(0.8);
      expect([pr.gold, pr.hasChest(day)], [had + load, true]);
      expect(find.text(p.app.s.chestGone), findsOneWidget);
      await p.close();
    });
  });

  group('new levels won one after the other', () {
    Sim end(int i, Phase how, {bool hard = false}) => Sim.level(allLevels[i], loadout: const Loadout(), seed: 1, hard: hard)..phase = how;

    test('each fills his big strike more, a loss ends it', () {
      final p = Profile();
      expect(rowCharge.first, chargeStart, reason: 'without a row nothing changes');
      expect([
        for (var i = 0; i < 5; i++) ...[p.chargeAt(i), () { p.payRun(end(i, Phase.won)); return p.winRow; }()],
      ], [0.4, 1, 0.6, 2, 0.8, 3, 1.0, 4, 1.0, 5]);
      expect(Profile.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>).winRow, 5);
      p.payRun(end(5, Phase.lost));
      expect([p.winRow, p.chargeAt(5)], [0, 0.4]);
    });

    test('a level he has won before neither helps nor hurts, and is not made easier', () {
      final p = Profile();
      for (var i = 0; i < 3; i++) {
        p.payRun(end(i, Phase.won));
      }
      p.payRun(end(0, Phase.won));
      expect(p.winRow, 3);
      p.payRun(end(1, Phase.lost));
      expect([p.winRow, p.chargeAt(1), p.chargeAt(3)], [3, 0.4, 1.0]);
    });

    test('beginning a new level again ends it, an old one or the road does not', () {
      Profile three() => Profile()
        ..reach(3)
        ..winRow = 3;
      expect((three()..payCollected(end(3, Phase.running)..kills = 4)).winRow, 0);
      expect((three()..payCollected(end(3, Phase.running))).winRow, 3, reason: 'he has hardly begun');
      expect((three()..payCollected(end(1, Phase.running)..kills = 4)).winRow, 3);
      expect((three()..payCollected(Sim(era: eras[0], loadout: const Loadout(), seed: 1, endless: true)..kills = 4)).winRow, 3);
    });

    testWidgets('the next run begins with it, the road and an old level do not', (t) async {
      final p = await Player.open(t, setup: (p) => p
        ..reach(5)
        ..winRow = 2), app = p.app;
      app.newRun(seed: 3);
      expect(app.sim!.charge, 0.8);
      app.leaveRun();
      app.playLevel(1);
      expect(app.sim!.charge, chargeStart);
      app.leaveRun();
      await p.run(1);
      await p.close();
    });
  });

  group('marks of the endless road', () {
    const strong = Loadout(weapon: 12, rate: 8, arm: 7);
    Sim road(Loadout l) => playRun(era: 0, seed: 7, loadout: l, skill: 0.6, endless: true, maxTime: 1200);

    test('each pays once, as he passes it', () {
      final first = road(strong), reached = roadMarks.where((m) => first.metres >= m.$1).length;
      expect(reached, greaterThan(1));
      expect(first.marks, reached);
      // the same run for someone who has them all: the same way, less gold by their sum
      final later = road(strong.having().wearing(arm: 7, hero: 0, outfit: 0)), all = road(const Loadout(weapon: 12, rate: 8, arm: 7, marks: 99));
      expect(later.marks, reached);
      expect(all.metres, first.metres);
      expect(all.marks, 99, reason: 'nothing more to reach');
      expect((first.gold - all.gold).round(), roadMarks.take(reached).fold<int>(0, (a, m) => a + m.$2));
    });

    test('they never end, and each further one pays as much as a level', () {
      expect([roadMark(13, 0), roadMark(14, 0), roadMark(15, 0), roadMark(21, 350000)], [roadMarks.last, (2250, 1300), (2500, 1500), (4000, 350000)]);
      final s = Sim(era: eras[0], loadout: const Loadout(weapon: 100, rate: 100, income: 100, marks: 14), seed: 3, endless: true);
      s.choose(s.offer.first);
      s.scroll = 2251 * unitsPerMetre;
      s.step(1 / 60);
      expect((s.marks, s.gold), (15, upgradeCost(100)));
      expect(Profile.fromJson((Profile()..marksTaken = 40).toJson()).marksTaken, 40);
    });

    test('the daily challenge has none', () {
      final s = runToEnd(Daily(20447).start(), Bot(0.6, 9), 900);
      expect(s.metres, greaterThan(roadMarks.first.$1));
      expect(s.marks, 0);
    });

    test('a saved run and the profile keep them', () {
      final s = road(strong), again = Sim.fromJson(s.toJson(), strong);
      expect(again.marks, s.marks);
      final old = s.toJson()..remove('marks');
      expect(Sim.fromJson(old, const Loadout(marks: 3)).marks, 3, reason: 'a run saved before there were marks');

      final p = Profile()..payRun(s);
      expect(p.marksTaken, s.marks);
      expect(p.loadout(0).marks, s.marks);
      expect(Profile.fromJson(p.toJson()).marksTaken, s.marks);
      expect(Profile.fromJson(p.toJson()..remove('marks')).marksTaken, 0, reason: 'a save from before');
      final q = Profile()..payCollected(s);
      expect(q.marksTaken, s.marks, reason: 'a run he gave up paid them too');
    });
  });

  group('the week of the daily challenge', () {
    // 20443 is a Sunday: the week begins
    const sunday = 20443;
    Sim played(int day, int stars) {
      final d = Daily(day), s = d.start();
      if (stars > 0) s.scroll = d.goals[stars - 1] * unitsPerMetre + 1;
      expect(d.stars(s.metres), stars);
      return s;
    }

    test('weeks begin on Sunday', () {
      expect(dayNumber(DateTime(2025, 12, 21)), sunday);
      expect(DateTime(2025, 12, 21).weekday, DateTime.sunday);
      expect(weekOf(sunday), weekOf(sunday + 6));
      expect(weekOf(sunday - 1), weekOf(sunday) - 1);
      expect(weekOf(sunday + 7), weekOf(sunday) + 1);
    });

    test('stars add up and a prize is paid when its goal is reached', () {
      final p = Profile();
      p.payDaily(played(sunday, 2));
      expect((p.weekStarsOn(sunday), p.weekTakenOn(sunday), p.weekWon), (2, 0, (0, 0)));
      final gold = p.gold, stuff = p.stuff[0];
      final stars = p.payDaily(played(sunday + 1, 3));
      final prize = weekPrize(0, p.erasUnlocked, p.dayWorth);
      expect((p.weekStars, p.weekTaken, p.weekWon), (5, 1, prize));
      expect(p.gold, gold + stars + prize.$1);
      expect(p.stuff[0], stuff + prize.$2);
      // the same day again: nothing new, and the prize is not shown twice
      p.payDaily(played(sunday + 1, 3));
      expect((p.weekStars, p.weekTaken, p.weekWon), (5, 1, (0, 0)));
      // a better run on a day counts only what is new
      p.payDaily(played(sunday + 2, 1));
      p.payDaily(played(sunday + 2, 3));
      expect(p.weekStars, 8);
    });

    test('three days of three stars reach two prizes, five reach all', () {
      final p = Profile();
      for (var i = 0; i < 5; i++) {
        p.payDaily(played(sunday + i, 3));
        expect(p.weekTaken, const [0, 1, 1, 2, 3][i]);
      }
      p.payDaily(played(sunday + 5, 3));
      expect((p.weekStars, p.weekTaken, p.weekWon), (18, 3, (0, 0)), reason: 'there is no fourth');
    });

    test('a new week starts empty, and saving keeps the week', () {
      final p = Profile()..payDaily(played(sunday + 6, 3));
      expect(p.weekStarsOn(sunday + 6), 3);
      expect(p.weekStarsOn(sunday + 7), 0, reason: 'next Sunday');
      final q = Profile.fromJson(p.toJson());
      expect((q.weekId, q.weekStars, q.weekTaken), (p.weekId, 3, 0));
      q.payDaily(played(sunday + 7, 1));
      expect((q.weekStars, q.weekTaken), (1, 0));
      expect(Profile.fromJson(p.toJson()..remove('week')).weekStars, 0, reason: 'a save from before');
    });

    test('a clock that was ahead does not lock the week', () {
      final p = Profile()..payDaily(played(sunday + 70, 1));
      expect(p.forgetFutureDays(sunday), isTrue);
      p.payDaily(played(sunday, 2));
      expect(p.weekStarsOn(sunday), greaterThan(0));
    });
  });
}
