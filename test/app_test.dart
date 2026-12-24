import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/app/strings.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/profile.dart';
import 'package:rimal2/core/sim.dart';
import 'package:rimal2/ui/home_screen.dart';
import 'package:rimal2/ui/kit.dart';

import 'support/harness.dart';

/// These tests play the real app: real screens, pictures, fonts and saving.
void main() {
  testWidgets('play, pick a card, pause, go home, continue with a countdown', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en');
    await t.tap(find.text('PLAY').last);
    await p.run(1);
    final sim = p.app.sim!;
    expect(sim.phase, Phase.choosing);
    await t.tap(find.text(p.app.s.powerName(sim.offer[1])).last);
    await p.run(0.5);
    expect(sim.phase, Phase.running);
    await p.run(6);
    await t.tap(find.bySemanticsLabel('Paused').first);
    await p.run(0.5);
    final at = sim.time;
    await p.run(1);
    expect(sim.time, at, reason: 'paused');
    p.expectFullGame();
    await t.tapAt(const Offset(20, 200));
    await p.run(0.5);
    expect(sim.time, greaterThan(at), reason: 'tapping outside the panel resumes');
    p.game.app.saveRun();
    await t.tap(find.bySemanticsLabel('Paused').first);
    await p.run(0.5);
    final left = sim.time;
    await t.tap(find.text('Home').last);
    await p.run(0.6);
    expect(p.app.sim, isNull);
    await t.tap(find.textContaining('Continue: ').last);
    await p.run(1);
    final again = p.app.sim!;
    expect(again.phase, Phase.countdown);
    expect(again.time, left);
    await p.run(2.6);
    expect(again.phase, Phase.running);
    await p.close();
  });

  testWidgets('sliding up aims up, anywhere, also on an upright phone', (t) async {
    final p = await Player.open(t);
    p.app.newRun(seed: 3);
    await p.run(0.5);
    p.app.sim!.choose(p.app.sim!.offer.first);
    await p.run(0.3);
    await t.dragFrom(const Offset(600, 200), const Offset(0, -60));
    expect(p.app.sim!.aim, greaterThan(0.1));
    await t.dragFrom(const Offset(100, 100), const Offset(0, 150));
    expect(p.app.sim!.aim, lessThan(-0.05));
    await p.close();

    final q = await Player.open(t, size: const Size(390, 844));
    q.app.newRun(seed: 3);
    await q.run(0.5);
    q.app.sim!.choose(q.app.sim!.offer.first);
    await q.run(0.3);
    // the stage is turned clockwise, so "up" in the game is right on the screen
    await t.dragFrom(const Offset(200, 500), const Offset(60, 0));
    expect(q.app.sim!.aim, greaterThan(0.1));
    await q.close();
  });

  testWidgets('keyboard aims and pauses', (t) async {
    final p = await Player.open(t);
    p.app.newRun(seed: 3);
    await p.run(0.5);
    p.app.sim!.choose(p.app.sim!.offer.first);
    await t.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    await p.run(0.3);
    await t.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    expect(p.app.sim!.aim, greaterThan(0.2));
    await t.sendKeyEvent(LogicalKeyboardKey.keyP);
    await p.run(0.1);
    expect(p.game.held, isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(p.game.held, isFalse);
    await p.close();
  });

  testWidgets('leaving the app saves and pauses; a new run pays the old gold', (t) async {
    final p = await Player.open(t);
    p.app.newRun(seed: 3);
    await p.run(0.4);
    final sim = p.app.sim!..choose(p.app.sim!.offer.first);
    await p.run(2);
    sim.gold = 37;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(p.game.held, isTrue);
    expect(p.app.store.loadRun(p.app.profile)!.gold, 37);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    p.app.leaveRun();
    await p.run(0.5);
    expect(p.app.profile.gold, 0);
    p.app.newRun(seed: 4);
    expect(p.app.profile.gold, 37);
    expect(p.app.store.loadRun(p.app.profile), isNull);
    await p.run(0.5);
    await p.close();
  });

  testWidgets('the first lesson waits for a slide, then talks about heads', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..tutorialDone = false);
    p.app.newRun(seed: 5);
    await p.run(0.5);
    p.app.sim!.choose(p.app.sim!.offer.first);
    expect(await p.run(30, until: () => p.game.lesson), isTrue);
    final at = p.app.sim!.time;
    await p.run(2);
    expect(p.app.sim!.time, at);
    expect(find.text(p.app.s.tutorial), findsWidgets);
    await t.dragFrom(const Offset(400, 250), const Offset(0, -70));
    await p.run(0.5);
    expect(p.app.sim!.time, greaterThan(at));
    expect(find.text(p.app.s.tutorialHead), findsWidgets);
    expect(p.app.store.loadProfile()!.tutorialDone, isTrue);
    await p.close();
  });

  testWidgets('Android is told when Back belongs to the game', (t) async {
    bool? ours;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') ours = call.arguments as bool;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final p = await Player.open(t, setup: (p) => p.lang = 'en');
    expect(ours, isNot(true), reason: 'on the home screen Back leaves the game');
    await t.tap(find.text('Missions').last);
    await p.run(0.4);
    expect(ours, isTrue);
    await t.binding.handlePopRoute();
    await p.run(0.4);
    expect(ours, isFalse);
    p.app.newRun(seed: 3);
    await p.run(0.5);
    expect(ours, isTrue);
    p.app.sim!.choose(p.app.sim!.offer.first);
    await p.run(0.5);
    await t.binding.handlePopRoute();
    await p.run(0.2);
    expect(p.game.held, isTrue, reason: 'Back pauses the run');
    p.app.leaveRun();
    await p.run(0.8);
    expect(ours, isFalse);
    await p.close();
  });

  testWidgets('numbers keep their signs in place inside Arabic text', (t) async {
    const s = S(true);
    for (final text in [s.best(11), s.continueRun(0, 11), s.shortOfBest(11), s.devGold, for (final p in Power.values) s.powerText(p)]) {
      final m = RegExp(r'[+-]?\d[\d.,]*[%×]?').firstMatch(text);
      if (m == null) continue;
      final line = TextPainter(text: TextSpan(text: text, style: rubik(16)), textDirection: flow(text))..layout();
      final lefts = [for (var i = m.start; i < m.end; i++) line.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1)).first.left];
      expect(lefts, [...lefts]..sort(), reason: text);
    }
  });

  testWidgets('settings: language, switches, and reset needs two taps', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..gold = 500);
    await t.tap(find.bySemanticsLabel('Settings').first);
    await p.run(0.5);
    await t.tap(find.text('العربية').last);
    await p.run(0.3);
    expect(p.app.profile.lang, 'ar');
    expect(find.text('الإعدادات'), findsWidgets);
    await t.tap(find.text('مسح كل التقدم').last);
    await p.run(0.2);
    expect(p.app.profile.gold, 500);
    await p.run(4.2);
    await t.tap(find.text('مسح كل التقدم').last);
    await p.run(0.2);
    expect(p.app.profile.gold, 500, reason: 'the first tap had run out');
    await t.tap(find.text(p.app.s.resetSure).last);
    await p.run(0.2);
    expect(p.app.profile.gold, 0);
    expect(p.app.profile.lang, 'ar');
    await p.close();
  });

  testWidgets('buying, the new weapon reveal, the gift, and the back button', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..gold = 100
      ..levels[Upgrade.weapon] = 4);
    await t.tap(find.descendant(of: find.byType(Chunky).at(0), matching: find.text('29')).last);
    await p.run(1);
    expect(p.app.profile.level(Upgrade.weapon), 5);
    expect(find.text('Recurve bow'), findsWidgets);
    expect(t.getSize(find.byType(HomeScreen)).width, greaterThan(879));
    expect(await t.binding.handlePopRoute(), isTrue);
    await p.run(0.3);
    expect(find.text('Recurve bow'), findsNothing);
    await t.tap(find.text('Daily gift').last);
    await p.run(0.5);
    await t.tap(find.text('Claim').last);
    await p.run(0.3);
    expect(p.app.profile.gold, 71 + 20);
    expect(find.text('Come back tomorrow'), findsOneWidget);
    await t.binding.handlePopRoute();
    await p.run(0.3);
    expect(find.text('Come back tomorrow'), findsNothing);
    await p.close();
  });

  for (final (era, lang, level) in [(0, 'ar', 0), (0, 'en', 8), (1, 'ar', 8), (1, 'en', 0)]) {
    testWidgets('a bot plays a whole run: era ${era + 1}, $lang, upgrades $level', (t) async {
      final p = await Player.open(t, ratio: 1, bot: 0.8, setup: (p) => p
        ..lang = lang
        ..wins[0] = era
        ..era = era
        ..levels[Upgrade.weapon] = level
        ..levels[Upgrade.rate] = level);
      final gold = p.app.profile.gold;
      p.app.newRun(seed: 11 + era);
      await p.run(0.2);
      final sim = p.app.sim!;
      expect(await p.run(240, until: () => p.game.ended), isTrue);
      await p.run(6);
      p.expectFullGame();
      final sky = await p.sky();
      expect(sky.r + sky.g + sky.b, greaterThan(0.59), reason: 'the painting must still be behind the results');
      expect(sim.phase, level == 0 ? Phase.lost : Phase.won);
      expect(p.app.profile.gold, greaterThan(gold));
      expect(find.text(p.app.s.cont), findsWidgets);
      await t.tap(find.text(p.app.s.cont).last);
      await p.run(0.6);
      expect(p.app.sim, isNull);
      expect(p.app.saved, isNull);
      await p.close();
    });
  }

  testWidgets('no text is cut or overflows at any size, in both languages', (t) async {
    for (final size in const [Size(568, 320), Size(667, 375), Size(844, 390), Size(1000, 400), Size(1024, 768), Size(390, 844)]) {
      for (final lang in ['ar', 'en']) {
        final p = await Player.open(t, size: size, ratio: 1, setup: (p) {
          p.lang = lang;
          p.gold = 1234567;
          p.levels[Upgrade.weapon] = 22;
          p.missions = [Mission(MissionKind.streak, 4), Mission(MissionKind.kills, 5), Mission(MissionKind.bosses, 4)];
        });
        // the logo, the upgrades and the buttons below stay clear of each other
        final logo = t.getRect(find.byType(Logo)), gift = t.getRect(find.text(p.app.s.gift).last), coin = t.getRect(find.byType(Chunky).at(0));
        expect(logo.overlaps(coin) || logo.overlaps(gift) || coin.overlaps(gift), isFalse);
        expect((Offset.zero & size).contains(logo.topLeft) && (Offset.zero & size).contains(logo.bottomRight), isTrue);
        for (final name in [p.app.s.missions, p.app.s.gift]) {
          await t.tap(find.text(name).last);
          await p.run(0.4);
          await t.binding.handlePopRoute();
          await p.run(0.1);
        }
        p.app.newRun(seed: 2);
        await p.run(0.7);
        await p.close();
      }
    }
  });

  testWidgets('the picture is drawn with the right letters', (t) async {
    // Arabic letters must join: one word is narrower than its separate letters
    final p = await Player.open(t);
    double width(String s) => (TextPainter(text: TextSpan(text: s, style: lalezar(60)), textDirection: ui.TextDirection.rtl)..layout()).width;
    expect(width('بببب'), lessThan(width('ب') * 4 * 0.85));
    await p.close();
  });
}
