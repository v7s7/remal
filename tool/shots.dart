// Pictures of the real app for checking the design:
//   flutter test tool/shots.dart --dart-define=SET=run   (home, run, end, sizes)
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/profile.dart';
import 'package:rimal2/core/sim.dart';
import 'package:rimal2/ui/kit.dart';

import '../test/support/harness.dart';

const _set = String.fromEnvironment('SET', defaultValue: 'run');

void main() {
  if (_set == 'run') {
    for (final era in [0, 1]) {
      testWidgets('run $era', (t) async {
        final p = await Player.open(t, bot: 0.75, setup: (p) {
          p.lang = era == 0 ? 'ar' : 'en';
          p.wins[0] = era;
          p.era = era;
          p.best[era] = 0.62;
          p.levels[Upgrade.weapon] = 5;
          p.levels[Upgrade.rate] = 3;
        });
        p.app.newRun(seed: 21);
        await p.run(0.2);
        final sim = p.app.sim!;
        await p.run(30, until: () => sim.foes.any((e) => e.x < 700));
        await p.shot('run${era}_a');
        await p.run(60, until: () => sim.kills > 3 && sim.foes.any((e) => e.x < 620));
        await p.shot('run${era}_b');
        await p.run(60, until: () => sim.time > sim.era.length * 0.62 && sim.foes.length > 2);
        await p.shot('run${era}_c');
        await p.run(60, until: () => sim.boss != null);
        await p.run(0.9);
        await p.shot('run${era}_boss1');
        await p.run(60, until: () => sim.boss == null || sim.boss!.x < 700);
        await p.shot('run${era}_boss2');
        await p.run(200, until: () => p.game.ended);
        for (final (i, s) in [0.45, 0.6, 0.9].indexed) {
          await p.run(s);
          await p.shot('run${era}_end$i');
        }
        await p.run(4);
        await p.shot('run${era}_result');
        debugPrint('era $era ${sim.phase} ${(sim.distance * 100).round()}% kills ${sim.kills} heads ${sim.headshots} streak ${sim.bestStreak}');
        await p.close();
      });
    }
  }

  void rich(Profile p) {
    p.gold = 1250;
    p.wins[0] = 1;
    p.best = [1, 0.38];
    p.levels[Upgrade.weapon] = 9;
    p.levels[Upgrade.rate] = 12;
    p.levels[Upgrade.income] = 3;
    p.giftDay = dayNumber(DateTime(2026, 12, 23));
    p.giftStreak = 3;
    p.missions = [Mission(MissionKind.kills, 1, 14), Mission(MissionKind.streak, 0, 3), Mission(MissionKind.bosses, 0)];
  }

  if (_set == 'home') {
    testWidgets('loading', (t) async {
      for (final (i, size) in const [Size(844, 390), Size(390, 844), Size(1024, 768)].indexed) {
        final p = await Player.open(t, size: size, loading: true);
        await p.shot('loading$i');
        await p.close();
      }
    });
    for (final lang in ['ar', 'en']) {
      testWidgets('home $lang', (t) async {
        final p = await Player.open(t, setup: (p) {
          rich(p);
          p.lang = lang;
          p.era = 1;
        });
        await p.shot('home_$lang');
        for (final (i, name) in [p.app.s.missions, p.app.s.gift].indexed) {
          await t.tap(find.text(name).last);
          await p.run(0.6);
          await p.shot('sheet$i$lang');
          await t.tapAt(const Offset(700, 200));
          await p.run(0.3);
        }
        await t.tap(find.bySemanticsLabel(p.app.s.settings).first);
        p.app.profile.dev = true;
        await p.run(0.6);
        await p.shot('sheet2$lang');
        await t.tapAt(const Offset(60, 200));
        await p.run(0.3);
        // buying weapon level 10 shows the new bow
        await t.tap(find.byType(Chunky).at(0));
        await p.run(1.2);
        await p.shot('reveal_$lang');
        await p.close();
      });
    }
  }

  if (_set == 'end') {
    testWidgets('lesson, bodies and loss', (t) async {
      final p = await Player.open(t, setup: (p) {
        p.lang = 'ar';
        p.tutorialDone = false;
        p.best[0] = 0.3;
      });
      p.app.newRun(seed: 5);
      await p.run(1);
      final sim = p.app.sim!;
      sim.choose(sim.offer.first);
      await p.run(30, until: () => p.game.lesson);
      await p.run(0.8);
      await p.shot('lesson');
      final g = await t.startGesture(const Offset(300, 200));
      await g.moveBy(const Offset(0, -60));
      await p.run(0.4);
      await p.shot('lesson_after');
      await t.tap(find.bySemanticsLabel(p.app.s.paused).first);
      await p.run(0.6);
      await p.shot('pause');
      await t.tapAt(const Offset(20, 200));
      await p.run(0.3);
      await p.run(60, until: () => sim.danger > 0.6);
      await p.shot('danger');
      await p.run(60, until: () => p.game.ended);
      for (final (i, s) in [0.2, 0.5, 0.9].indexed) {
        await p.run(s);
        await p.shot('loss$i');
      }
      await p.run(3);
      await p.shot('loss_result');
      await p.close();
    });
    testWidgets('bodies', (t) async {
      for (final era in [0, 1]) {
        final p = await Player.open(t, setup: (p) => p
          ..lang = 'en'
          ..wins[0] = 1
          ..era = era
          ..levels[Upgrade.weapon] = 15);
        p.app.newRun(seed: 5);
        await p.run(0.5);
        final sim = p.app.sim!;
        sim.choose(sim.offer.first);
        sim.powers[Power.burn] = 1;
        sim.spawnIn = 999;
        final e = eras[era];
        for (final (i, id) in [e.weak, e.medium, e.tank, e.flyer, e.boss].indexed) {
          final d = enemies[id]!, x = 250.0 + i * 135;
          sim.foes.add(Enemy(d, x, d.flies ? 60 : 0, d.isBoss ? 500 : 9, 500, 100 + i, 0.3)..burn = 2);
        }
        await p.run(0.4);
        await p.shot('foes$era');
        for (final f in [...sim.foes]) {
          final (x, y) = sim.headOf(f);
          final (mx, my) = sim.muzzle(0);
          sim.shots.add(Shot(x - 30, y, 1500, 0, 0));
          if (mx > my) f.hp = 1;
        }
        await p.run(0.35);
        await p.shot('fall$era');
        await p.run(0.9);
        await p.shot('bodies$era');
        await p.close();
      }
    });
  }

  if (_set == 'sizes') {
    const sizes = {
      'small': (Size(667, 375), EdgeInsets.zero),
      'notch': (Size(932, 430), EdgeInsets.fromLTRB(59, 0, 59, 21)),
      'wide': (Size(1000, 412), EdgeInsets.zero),
      'tablet': (Size(1024, 768), EdgeInsets.zero),
      'upright': (Size(390, 844), EdgeInsets.fromLTRB(0, 47, 0, 34)),
    };
    for (final MapEntry(key: name, value: (size, safe)) in sizes.entries) {
      testWidgets('size $name', (t) async {
        final p = await Player.open(t, size: size, safe: safe, bot: 0.8, setup: rich);
        await p.shot('size_${name}_home');
        p.app.newRun(seed: 8);
        await p.run(0.9);
        await p.shot('size_${name}_cards');
        await p.run(30, until: () => p.app.sim!.kills > 1 && p.app.sim!.foes.isNotEmpty);
        await p.shot('size_${name}_run');
        await p.close();
      });
    }
  }
}
