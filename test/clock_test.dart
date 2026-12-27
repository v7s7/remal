// The small clock beside the button of the strike: when his falcon, his net or his dog comes again. It is no button.
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/ui/strike_button.dart';

import 'support/harness.dart';

void main() {
  testWidgets('it counts the seconds until his animal comes, and says when it is ready', (t) async {
    for (final hero in [falconer, nokhatha, hunter]) {
      final p = await Player.open(t, setup: (p) => p
        ..lang = 'en'
        ..grant(hero: hero)
        ..told = 0xffff
        ..reach(14));
      p.app.newRun(seed: 5);
      final sim = p.app.sim!, name = p.app.s.helperName(sim.loadout.helper!);
      sim.choose(sim.offer.first);
      await p.run(6, until: () => sim.phase == Phase.running);
      sim
        ..foes.clear()
        ..spawnIn = 999
        ..helpIn = 3.4;
      await p.run(0.2);
      expect(find.byType(HelperClock), findsOneWidget);
      expect(find.bySemanticsLabel('$name: in 4 s'), findsOneWidget);
      // it stands on the sand, and beside the strike
      final clock = t.getRect(find.byType(HelperClock)), strike = t.getRect(find.byType(StrikeButton));
      expect(clock.overlaps(strike), isFalse);
      expect(clock.top, greaterThan(strike.top));
      await p.run(1);
      expect(find.bySemanticsLabel('$name: in 3 s'), findsOneWidget);
      // a finger on it aims, as everywhere
      final aim = sim.aim, finger = await t.startGesture(clock.center);
      await finger.moveBy(const Offset(0, -60));
      await p.run(0.4);
      expect(sim.aim, isNot(closeTo(aim, 0.01)), reason: 'it is no button');
      await finger.up();
      // nobody is there: it waits
      sim.helpIn = 0.05;
      await p.run(0.3);
      expect(find.bySemanticsLabel('$name: Ready'), findsOneWidget);
      await p.close();
    }
  });

  testWidgets('who has no animal has no clock, and a duel neither', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..reach(14));
    p.app.newRun(seed: 5);
    p.app.sim!.choose(p.app.sim!.offer.first);
    await p.run(2);
    expect(find.byType(HelperClock), findsNothing);
    p.app.playDuel(step: 1);
    await p.run(2);
    expect(find.byType(HelperClock), findsNothing);
    await p.close();
  });
}
