// What calls a player back: the star prize on the result, the sign on today's
// challenge, and the count of headshots in a row.
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/app/strings.dart';
import 'package:rimal2/core/book.dart';
import 'package:rimal2/core/profile.dart';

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
}
