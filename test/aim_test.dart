import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/ui/kit.dart';
import 'package:rimal/ui/run_screen.dart';

import 'support/harness.dart';

/// Notes of the CEO, 29 December 2026: "you cannot take the arrow down far enough, so some monsters slip through", Arabic as the
/// first language, and a phone that folds open with a black bar.
void main() {
  // whether a shot with this aim meets the box of an enemy before the ground
  bool hits(Sim s, Enemy e, double a) {
    final (x, y) = s.muzzle(a);
    final c = math.cos(a), n = math.sin(a), g = e.def.box, b = s.enemyBase(e), w = e.def.w, h = e.def.h;
    for (var d = 0.0; d < 400; d += 3) {
      final px = x + c * d, py = y + n * d;
      if (py < s.groundAt(px)) return false;
      if (px >= e.left + g.$1 * w && px <= e.left + g.$3 * w && py >= b + (1 - g.$4) * h && py <= b + (1 - g.$2) * h) return true;
    }
    return false;
  }

  test('nobody slips under his shots: every enemy can be hit until the moment it reaches him, by every hero with bow and gun', () {
    for (var hero = 0; hero < heroes.length; hero++) {
      for (final arm in const [0, 4]) {
        final s = Sim.level(allLevels[25], loadout: Loadout(hero: hero, arm: arm), seed: 7);
        for (final d in enemies.values.where((d) => !d.isBoss)) {
          for (final near in [reach + 1, 50.0, 80.0, 140.0]) {
            final e = Enemy(d, heroX + near + d.w / 2 - d.box.$1 * d.w, 0, 10, 10, 1, 0.1);
            var a = aimMax;
            while (a > s.aimLow && !hits(s, e, a)) {
              a -= math.pi / 180;
            }
            expect(hits(s, e, math.max(a, s.aimLow)), isTrue, reason: '${heroes[hero].id}, weapon $arm: ${d.id} at $near');
          }
        }
      }
    }
  });

  test('a duel by link keeps its old lowest aim, so old links stay good', () {
    expect(Sim.level(allLevels[0], loadout: const Loadout(), seed: 1).aimLow, aimDeep);
    expect(Sim(era: eras[0], loadout: const Loadout(), seed: 1, endless: true).aimLow, aimDeep);
    expect(duelSim(1, hero: 0, outfit: 0, lineup: const Lineup(rivals: [1])).aimLow, aimDeep, reason: 'live, both have this version');
    expect(duelSim(1, hero: 0, outfit: 0).aimLow, aimMin);
  });

  test('an aim that goes over the line to a friend comes back as the same one, also far down', () {
    for (final low in const [aimMin, aimDeep]) {
      for (var a = low; a <= aimMax; a += 0.013) {
        final step = aimStep(a, low);
        expect(stepAim(step, low), closeTo(a, 0.001));
        expect(aimStep(stepAim(step, low), low), step);
      }
      expect([stepAim(aimStep(low, low), low), stepAim(aimStep(aimMax, low), low)], [closeTo(low, 1e-9), closeTo(aimMax, 1e-3)]);
    }
  });

  testWidgets('a finger from the middle of the screen brings the arrow all the way down, and stays exact for who is far away', (t) async {
    for (final size in const [Size(844, 390), Size(667, 375), Size(1180, 820), Size(390, 844)]) {
      final p = await Player.open(t, size: size, setup: (p) => p.reach(3));
      p.app.newRun(seed: 5);
      await p.run(0.5);
      // every run begins with a power, and the cards take the finger
      p.app.sim!.choose(p.app.sim!.offer.first);
      await p.run(0.3);
      expect(p.app.sim!.phase, Phase.running);
      final s = p.app.sim!, up = size.width < size.height, short = math.min(size.width, size.height);
      // the stage of an upright phone is turned: its height runs along the width of the phone
      Offset at(double y) => up ? Offset(size.width * (1 - y), size.height * 0.7) : Offset(size.width * 0.7, size.height * y);
      final g = await t.startGesture(at(0.5));
      Future<double> slide(double from, double to, {int pieces = 20}) async {
        final a = s.aim;
        for (var i = 1; i <= pieces; i++) {
          await g.moveTo(at(from + (to - from) * i / pieces));
        }
        return s.aim - a;
      }

      s.aim = 0;
      expect(await slide(0.5, 0.95), closeTo(aimDeep, 0.001), reason: '$size: the arrow does not come down');
      // and the same way up again
      await slide(0.95, 0.5);
      expect(s.aim, greaterThan(-0.1), reason: '$size');
      // a quick swipe comes in few pieces: it brings him as far as a slow one, and back to where he was
      final ends = <double>[];
      for (final pieces in const [2, 5, 60]) {
        s.aim = 0.1;
        await slide(0.5, 0.8, pieces: pieces);
        ends.add(s.aim);
        await slide(0.8, 0.5, pieces: pieces);
        expect(s.aim, closeTo(0.1, 0.02), reason: '$size: back up in $pieces pieces');
      }
      expect(ends[0], closeTo(ends[2], 0.02), reason: '$size: 2 pieces against 60');
      expect(ends[1], closeTo(ends[2], 0.02), reason: '$size: 5 pieces against 60');
      // 5% of the height, close to level: about 4 degrees, as it always was
      s.aim = 0.1;
      expect(await slide(0.5, 0.55) * 180 / math.pi, closeTo(-0.17 * 0.05 * short / Stage.of(t.element(find.byType(RunScreen))).scale, 0.1), reason: '$size');
      await g.up();
      await p.close();
    }
  });

  test('a new game begins in Arabic', () => expect(Profile(seed: 1).lang, 'ar'));

  testWidgets('a screen that is nearly square stands as it is, an upright phone is turned, and a tablet keeps what it had', (t) async {
    for (final (size, turned) in const [
      (Size(707, 823), false),
      (Size(823, 707), false),
      (Size(390, 844), true),
      (Size(375, 553), true),
      (Size(844, 390), false),
      (Size(820, 1180), true),
      (Size(768, 1024), true),
    ]) {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      late Stage stage;
      await t.pumpWidget(MediaQuery(
        data: MediaQueryData(size: size),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: StageFit(child: Builder(builder: (c) {
            stage = Stage.of(c);
            return const SizedBox.expand();
          })),
        ),
      ));
      expect(stage.upright, turned, reason: '$size');
      expect([stage.size.width >= stageW - 0.01, stage.size.height >= stageH - 0.01], [true, true], reason: '$size');
      // it fills the whole screen
      expect([stage.size.width * stage.scale, stage.size.height * stage.scale], turned ? [closeTo(size.height, 0.01), closeTo(size.width, 0.01)] : [closeTo(size.width, 0.01), closeTo(size.height, 0.01)]);
    }
    addTearDown(t.view.reset);
  });
}
