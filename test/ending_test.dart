import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/app.dart';
import 'package:rimal/app/sfx.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/ui/crest.dart';
import 'package:rimal/ui/kit.dart';
import 'package:rimal/ui/results.dart';

import 'support/harness.dart';

/// Writes down what would be heard.
class _Heard extends Sfx {
  _Heard() : super(available: false);

  final names = <String>[];

  @override
  void play(String name, {double volume = 1}) => names.add(name);
}

/// Ends a level as won, with so many headshots and so much room to the closest enemy.
Future<(Player, _Heard)> _won(WidgetTester t, {required int heads, required int near, String lang = 'ar', int level = 1}) async {
  final sfx = _Heard(), p = await Player.open(t, sfx: sfx, setup: (p) => p
    ..lang = lang
    ..reach(level + 1));
  p.app.playLevel(level);
  await p.run(1.2);
  final s = p.app.sim!
    ..phase = Phase.won
    ..gold = 80
    ..kills = 18
    ..headKills = heads
    ..closest = near * unitsPerMetre + 1.0;
  sfx.names.clear();
  p.game.onEnd(RunResult(s, bonus: 20, missions: const [], newBest: false, bestBefore: 0, prize: LevelPrize(stuff: 10, stars: s.stars, newStars: s.stars, first: true)));
  await t.pump();
  return (p, sfx);
}

/// How well a word on the page can be seen, from 0 to 1.
double _seen(WidgetTester t, String word) => t.widgetList<Opacity>(find.ancestor(of: find.text(word).first, matching: find.byType(Opacity))).fold(1, (a, o) => a * o.opacity);

void main() {
  final l = allLevels[1];

  testWidgets('three stars land one after the other, then come the word and the gold', (t) async {
    final (p, sfx) = await _won(t, heads: l.heads + 2, near: l.near + 3);
    final s = p.app.s;
    final times = t.widget<CrestStars>(find.byType(CrestStars)).times;
    expect(times.full, isTrue);
    // the large one in the middle is for the win: it comes first
    expect(times.land[1], lessThan(times.land[2]!));
    expect(times.land[2], lessThan(times.land[0]!), reason: 'in Arabic the page is read from the right');
    await p.run(times.land[1]! - 0.05);
    expect(sfx.names, isEmpty, reason: 'nothing is heard before a star is there');
    expect(_seen(t, s.levelPerfect), 0, reason: 'the word waits for the stars');
    await p.run(0.12);
    expect(sfx.names, ['star1']);
    await p.run(times.last - times.land[1]!);
    expect(sfx.names, ['star1', 'star2', 'star3']);
    await p.run(0.6);
    expect(_seen(t, s.levelPerfect), 1);
    await p.run(2);
    expect(find.text('+100'), findsWidgets);
    expect(sfx.names, contains('coin'));
    await p.close();
  });

  testWidgets('a missing star stays empty and says what it was for', (t) async {
    final (p, sfx) = await _won(t, heads: l.heads - 1, near: l.near + 3, lang: 'en');
    final s = p.app.s;
    final times = t.widget<CrestStars>(find.byType(CrestStars)).times;
    expect(times.land[0], isNull, reason: 'headshots, on the left in English');
    expect(times.full, isFalse);
    await p.run(4);
    expect(sfx.names.where((n) => n.startsWith('star')), ['star1', 'star2']);
    expect(find.text(s.levelWon), findsWidgets);
    expect(find.text(s.levelPerfect), findsNothing);
    expect(find.text('${l.heads - 1}/${l.heads}'), findsWidgets);
    expect(_seen(t, s.goalHeads(l.heads)), 1);
    expect(find.text(s.tryAgain), findsWidgets, reason: 'once more, for the star');
    await p.close();
  });

  testWidgets('a tap beside the buttons shows all of it, and the button works from the first moment', (t) async {
    final (p, sfx) = await _won(t, heads: l.heads, near: l.near + 3);
    final s = p.app.s;
    await p.run(0.2);
    await t.tapAt(const Offset(30, 200));
    await t.pump();
    await t.pump();
    expect(_seen(t, s.levelPerfect), 1);
    expect(find.text('+100'), findsWidgets);
    expect(sfx.names.where((n) => n.startsWith('star')), ['star3'], reason: 'not three at once');
    await p.close();

    final (q, _) = await _won(t, heads: 0, near: 0);
    await q.run(0.5);
    await t.tap(find.text(q.app.s.next).last);
    await q.run(1.6);
    expect(find.byType(Results), findsNothing);
    expect(q.app.sim!.stage!.index, 2);
    await q.close();
  });

  testWidgets('without movement the stars are simply there', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (p, _) = await _won(t, heads: l.heads, near: l.near + 3);
    expect(t.widget<CrestStars>(find.byType(CrestStars)).calm, isTrue);
    await p.run(4);
    expect(_seen(t, p.app.s.levelPerfect), 1);
    await p.close();
  });

  testWidgets('the empty place has the shape of the painted star', (t) async {
    final p = await Player.open(t), img = ArtScope.of(t.element(find.byType(Pic).first))['ic_star'];
    late int wrong, all;
    await t.runAsync(() async {
      final data = (await img.toByteData())!, hole = star5(Offset(img.width / 2, img.height / 2), img.width.toDouble());
      wrong = all = 0;
      for (var y = 0; y < img.height; y += 3) {
        for (var x = 0; x < img.width; x += 3) {
          final on = data.getUint8((y * img.width + x) * 4 + 3) > 128;
          if (on) all++;
          if (on != hole.contains(Offset(x + 0.5, y + 0.5))) wrong++;
        }
      }
    });
    expect(wrong / all, lessThan(0.03));
    await p.close();
  });
}
