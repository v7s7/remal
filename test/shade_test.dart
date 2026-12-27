import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/core/balance.dart';

import 'support/harness.dart';

void main() {
  testWidgets('the shadows turn and grow slowly, also while one world becomes the next', (t) async {
    final p = await Player.open(t, bot: 1, setup: (p) => p
      ..wins.fillRange(0, eras.length, 1)
      ..grant(arm: 11, hero: 0)
      ..endless = true
      ..levels[Upgrade.weapon] = 60
      ..levels[Upgrade.rate] = 12);
    p.app.newRun(seed: 9);
    await p.run(0.5);
    final g = p.game, s = p.app.sim!;
    const places = [150.0, 420.0, 800.0];
    List<double> now() => [for (final x in places) ...[g.shade(x).$1, g.shade(x).$2], g.day];
    s.time = s.length * 0.85;
    expect(await p.run(30, until: () => s.boss != null), isTrue, reason: 'the boss has to come');
    final lap = s.lap;
    var before = now(), frames = 0, after = 0;
    final first = before;
    // until three seconds after the change
    while (frames++ < 1500 && after < 180) {
      await p.run(1 / 60);
      final here = now();
      for (final (i, v) in here.indexed) {
        expect((v - before[i]).abs(), lessThan(0.03), reason: 'number $i in picture $frames, $before then $here');
      }
      if (s.lap > lap) after++;
      before = here;
    }
    expect(after, 180, reason: 'the next world has to begin in this test');
    expect(before, isNot(first));
    await p.close();
  });
}
