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
      expect([p.onlineOn(100), p.onlineRow], [0, [60, 30, 30]]);
      expect([for (var i = 0; i < 5; i++) p.payOnline(100, 90)], [(60, 1), (30, 2), (30, 3), (0, 4), (0, 4)]);
      expect(p.gold, 120);
      p = back(p);
      expect([p.onlineOn(100), p.payOnline(100, 90), p.gold], [3, (0, 4), 120], reason: 'closing the game brings no new prizes');
      expect([p.onlineOn(101), p.payOnline(101, 90)], [0, (60, 1)]);
    });

    test('a game that was hardly played does not count, and takes nothing away', () {
      final p = Profile();
      expect([p.payOnline(100, onlineLeast - 1), p.onlineOn(100), p.payOnline(100, onlineLeast)], [(0, 0), 0, (60, 1)]);
    });

    test('it grows with him, and never above a level a day', () {
      for (final level in [30, 100, 1000]) {
        final p = Profile();
        for (final u in Upgrade.values) {
          p.levels[u] = level;
        }
        final [first, second, third] = p.onlineRow;
        expect([first > 60, second * 2 / first, second == third], [true, closeTo(1, 0.05), true], reason: 'level $level');
        expect((first + second + third) / p.worth, inInclusiveRange(0.5, 0.7), reason: 'level $level');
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
      final prize = weekPrize(0, p.erasUnlocked, p.worth);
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
