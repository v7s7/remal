// The three power cards: a tap in a hurry counts, the thumb that aims does not,
// and no card is offered when the round is over.
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/gear.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/sim.dart';

import 'support/harness.dart';

void main() {
  group('a level-up when the round is over', () {
    Sim level() {
      final l = allLevels.firstWhere((l) => l.boss == null);
      final s = Sim(era: eras[l.world], loadout: const Loadout(), seed: 3, stage: l);
      if (s.phase == Phase.choosing) s.choose(s.offer.first);
      while (s.phase != Phase.running) {
        s.step(1 / 60);
      }
      return s;
    }

    test('brings no cards: he wins at once', () {
      final s = level()
        ..time = 9999
        ..foes.clear();
      final before = s.level;
      s
        ..xp = s.xpNeed
        ..step(1 / 60);
      expect(s.roundOver, isTrue);
      expect(s.phase, isNot(Phase.choosing));
      expect(s.level, before);
      s.step(1 / 60);
      expect(s.phase, Phase.won);
    });

    test('with treasure still on the sand he is not asked either', () {
      final s = level()
        ..time = 9999
        ..foes.clear();
      s
        ..chests.add(Chest(heroX + 300, 0))
        ..xp = s.xpNeed
        ..step(1 / 60);
      expect(s.phase, Phase.running);
      expect(s.offer, isEmpty);
    });

    test('while somebody is left the cards still come', () {
      final s = level()..time = 9999;
      s
        ..foes.add(Enemy(enemies['hyena']!, heroX + 400, 0, 9999, 9999, 900, 0.1))
        ..xp = s.xpNeed
        ..step(1 / 60);
      expect(s.roundOver, isFalse);
      expect(s.phase, Phase.choosing);
    });
  });

  group('taps on the cards', () {
    Future<(Player, Sim)> cards(WidgetTester t) async {
      final p = await Player.open(t, setup: (p) {
        p
          ..lang = 'en'
          ..tutorialDone = true;
      });
      p.app.newRun(seed: 5);
      await p.run(1);
      final sim = p.app.sim!;
      expect(sim.phase, Phase.choosing);
      expect(sim.offer, hasLength(3));
      return (p, sim);
    }

    Offset at(WidgetTester t, Player p, Power power) => t.getCenter(find.text(p.app.s.powerName(power)));

    testWidgets('a plain tap picks the card', (t) async {
      final (p, sim) = await cards(t);
      final want = sim.offer[1], had = sim.power(want);
      await t.tapAt(at(t, p, want));
      await p.run(0.5);
      expect(sim.power(want), had + 1);
      expect(sim.phase, isNot(Phase.choosing));
      await p.close();
    });

    // six pieces of one set bring a second choice at the start. Nothing else on the screen changes between the two,
    // and the second cards once stayed away until he paused the game
    testWidgets('two powers at the start: the second cards come by themselves', (t) async {
      final p = await Player.open(t, setup: (p) {
        p
          ..lang = 'en'
          ..tutorialDone = true;
        for (final g in gear.where((g) => g.world == 0).take(6)) {
          p.gearStep[g.id] = 1;
          p.wears[g.slot] = g.id;
        }
      });
      p.app.newRun(seed: 5);
      await p.run(1);
      final sim = p.app.sim!;
      for (var n = 1; n <= 2; n++) {
        expect(sim.phase, Phase.choosing);
        for (final o in sim.offer) {
          expect(find.text(p.app.s.powerName(o)), findsOneWidget, reason: 'choice $n shows $o');
        }
        await t.tapAt(at(t, p, sim.offer[1]));
        await p.run(1);
        expect(sim.powers.values.fold<int>(0, (a, b) => a + b), n);
      }
      expect(sim.phase, isNot(Phase.choosing));
      await p.close();
    });

    testWidgets('a tap that slides a little still counts', (t) async {
      final (p, sim) = await cards(t);
      final want = sim.offer[2], had = sim.power(want);
      final g = await t.startGesture(at(t, p, want));
      await t.pump(const Duration(milliseconds: 30));
      // more than a tap recognizer allows, less than an aiming thumb
      await g.moveBy(const Offset(22, 20));
      await t.pump(const Duration(milliseconds: 30));
      await g.up();
      await p.run(0.5);
      expect(sim.power(want), had + 1);
      await p.close();
    });

    testWidgets('a long slide is the aiming thumb: nothing is picked', (t) async {
      final (p, sim) = await cards(t);
      final want = sim.offer[0];
      final g = await t.startGesture(at(t, p, want));
      await g.moveBy(const Offset(0, -90));
      await t.pump(const Duration(milliseconds: 60));
      await g.up();
      await p.run(0.5);
      expect(sim.phase, Phase.choosing);
      expect(sim.powers.values.fold<int>(0, (a, b) => a + b), 0);
      // and the next tap works
      await t.tapAt(at(t, p, want));
      await p.run(0.5);
      expect(sim.power(want), 1);
      await p.close();
    });

    testWidgets('a finger that was down as the cards came picks nothing', (t) async {
      final p = await Player.open(t, setup: (p) {
        p
          ..lang = 'en'
          ..tutorialDone = true;
      });
      p.app.newRun(seed: 5);
      // the door is still opening: the cards are there but not awake
      await t.pump();
      await t.pump(const Duration(milliseconds: 120));
      final sim = p.app.sim!, want = sim.offer[1];
      await t.tapAt(at(t, p, want));
      await p.run(0.6);
      expect(sim.phase, Phase.choosing, reason: 'too early to be meant');
      await t.tapAt(at(t, p, want));
      await p.run(0.5);
      expect(sim.power(want), 1);
      await p.close();
    });

    testWidgets('a second finger does not pick a second card', (t) async {
      final (p, sim) = await cards(t);
      final a = await t.startGesture(at(t, p, sim.offer[0]), pointer: 7), b = await t.startGesture(at(t, p, sim.offer[2]), pointer: 8);
      await b.up();
      await t.pump(const Duration(milliseconds: 30));
      expect(sim.phase, Phase.choosing);
      final first = sim.offer[0];
      await a.up();
      await p.run(0.5);
      expect(sim.power(first), 1);
      expect(sim.powers.values.fold<int>(0, (x, y) => x + y), 1);
      await p.close();
    });
  });
}
