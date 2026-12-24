import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/app/strings.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/daily.dart';
import 'package:rimal2/core/profile.dart';
import 'package:rimal2/core/sim.dart';
import 'package:rimal2/ui/collection.dart';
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
    for (final text in [s.best(11), s.bestRoad(412), s.metresShort(7), s.continueRun(0, 11), s.continueRoad(88), s.shortOfBest(11), s.atWeaponLevel(15), s.chestRule, s.devGold, for (final p in Power.values) s.powerText(p), for (var i = 0; i < heroes.length; i++) s.heroText(i), for (var i = 0; i < weapons.length; i++) s.weaponText(i)]) {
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
    await t.tap(find.text('29').last);
    await p.run(1);
    expect(p.app.profile.level(Upgrade.weapon), 5);
    expect(find.text('Recurve bow'), findsWidgets);
    expect(t.getSize(find.byType(HomeScreen)).width, greaterThan(879));
    expect(await t.binding.handlePopRoute(), isTrue);
    await p.run(0.3);
    expect(find.text('Recurve bow'), findsNothing);
    expect(p.app.profile.arm, 0, reason: 'Back keeps his old weapon');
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

  testWidgets('a new weapon can be used at once', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..gold = 100
      ..levels[Upgrade.weapon] = 4);
    await t.tap(find.text('29').last);
    await p.run(1);
    await t.tap(find.text('Use it').last);
    await p.run(0.3);
    expect(p.app.profile.arm, 1);
    expect(p.app.store.loadProfile()!.arm, 1);
    expect(find.text('Recurve bow'), findsNothing);
    await p.close();
  });

  testWidgets('heroes, outfits and weapons: look, buy, wear, and take them into a run', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..gold = 1100);
    Finder card(String name) => find.bySemanticsLabel(name).last;
    await t.tap(find.text('Heroes & weapons').last);
    await p.run(0.5);
    expect(find.text('In use'), findsWidgets);
    // not his yet: its outfits can be looked at, but the hero comes first
    await t.tap(card('The Falconer'));
    await p.run(0.2);
    await t.tap(card('Outfits 2'));
    await p.run(0.2);
    expect(find.text('Get this hero first'), findsOneWidget);
    await t.tap(card('Outfits 1'));
    await p.run(0.2);
    await t.tap(find.text('Buy').last);
    await p.run(0.4);
    expect([p.app.profile.gold, p.app.profile.hero], [800, falconer]);
    await t.tap(card('Outfits 2'));
    await p.run(0.2);
    await t.tap(find.text('Buy').last);
    await p.run(0.4);
    expect([p.app.profile.gold, p.app.profile.outfits[falconer]], [650, 1]);
    // earned, not sold
    await t.tap(card('The Tower Guard'));
    await p.run(0.2);
    expect(find.text('Buy'), findsNothing);
    // too expensive
    await t.tap(card('The Knight'));
    await p.run(0.2);
    await t.tap(find.text('Not enough gold').last);
    await p.run(0.2);
    expect(p.app.profile.gold, 650);
    await t.tap(find.text('Weapons').last);
    await p.run(0.2);
    expect((t.widget(find.byType(HeroView).last) as HeroView).hero, falconer, reason: 'weapons are shown in the hands of his own hero');
    await t.tap(card(p.app.s.weaponName(5)));
    await p.run(0.2);
    await t.tap(find.text('Buy').last);
    await p.run(0.4);
    expect([p.app.profile.gold, p.app.profile.arm], [50, 5]);
    await t.tap(card('Hunting bow'));
    await p.run(0.2);
    await t.tap(find.text('Use').last);
    await p.run(0.2);
    expect(p.app.profile.arm, 0);
    expect(await t.binding.handlePopRoute(), isTrue);
    await p.run(0.4);
    expect(find.byType(Collection), findsNothing);
    await t.tap(find.text('PLAY').last);
    await p.run(0.5);
    final l = p.app.sim!.loadout;
    expect([l.hero, l.outfit, l.arm], [falconer, 1, 0]);
    // he goes on with what he left with, also after a change at home
    p.app.sim!.choose(p.app.sim!.offer.first);
    await p.run(1);
    p.app.leaveRun();
    await p.run(0.5);
    p.app.profile.useHero(0);
    p.app.continueRun();
    await p.run(0.5);
    expect([p.app.sim!.loadout.hero, p.app.sim!.loadout.outfit], [falconer, 1]);
    await p.close();
  });

  testWidgets('worlds: a closed one can be seen but not played, the road opens after the first', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en');
    await t.tap(find.bySemanticsLabel('Next world').last);
    await p.run(0.5);
    expect(find.text(p.app.s.beatToOpen('golem')), findsWidgets);
    await t.tap(find.text('PLAY').last);
    await p.run(0.4);
    expect(p.app.sim, isNull);
    expect(p.app.profile.era, 0);
    p.app.profile.wins[0] = 1;
    p.app.changed();
    await p.run(0.2);
    await t.tap(find.bySemanticsLabel('Next world').last);
    await p.run(0.5);
    await t.tap(find.bySemanticsLabel('Next world').last);
    await p.run(0.5);
    expect(find.text('Endless Road'), findsWidgets);
    expect(p.app.profile.endless, isTrue);
    await t.tap(find.text('PLAY').last);
    await p.run(0.5);
    expect(p.app.sim!.endless, isTrue);
    p.app.sim!.choose(p.app.sim!.offer.first);
    await p.run(5);
    p.app.leaveRun();
    await p.run(0.5);
    await t.tap(find.textContaining('Continue: Endless Road').last);
    await p.run(0.5);
    expect(p.app.sim!.endless, isTrue);
    p.app.leaveRun();
    await p.run(0.5);
    await t.tap(find.bySemanticsLabel('Previous world').last);
    await p.run(0.5);
    await t.tap(find.bySemanticsLabel('Previous world').last);
    await p.run(0.5);
    expect([p.app.profile.endless, p.app.profile.era], [false, 1]);
    await p.close();
  });

  testWidgets('daily challenge: play, stars, copy, try again, go on later', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final p = await Player.open(t, setup: (p) => p.lang = 'en'), d = p.app.dailyToday;
    await t.tap(find.text('Daily challenge').last);
    await p.run(0.6);
    expect(find.text('+${dailyReward(3, 1)}'), findsWidgets, reason: 'he sees what every star brings');
    await t.tap(find.text('PLAY').last);
    await p.run(1);
    final sim = p.app.sim!;
    expect([sim.daily, sim.loadout.hero, sim.loadout.arm], [d.day, d.hero, d.arm]);
    expect(p.app.profile.hero, 0, reason: 'only borrowed');
    sim.choose(sim.offer.first);
    await p.run(1);
    sim.scroll = d.goals[0] * unitsPerMetre - 5;
    await p.run(1);
    expect(p.game.stars, 1);
    // go home and come back
    p.app.leaveRun();
    await p.run(1);
    await t.tap(find.textContaining('Continue: Daily').last);
    await p.run(4);
    final again = p.app.sim!;
    expect([again.daily, again.phase], [d.day, Phase.running]);
    again.foes.add(Enemy(enemies['hyena']!, heroX + 30, 0, 9, 9, 900, 0.1));
    await p.run(6, until: () => find.text('Copy for friends').evaluate().isNotEmpty);
    await p.run(1.5);
    expect([p.app.profile.gold, p.app.profile.starsOn(d.day)], [dailyReward(1, 1), 1]);
    await t.tap(find.text('Copy for friends').last);
    await p.run(0.2);
    expect(copied, allOf(contains('24/12'), contains('★☆☆'), contains('${again.metres} metres')));
    expect(find.text('Copied!'), findsWidgets);
    await t.tap(find.text('Try again').last);
    await p.run(1);
    expect(p.app.sim, isNot(same(again)));
    expect(p.app.sim!.daily, d.day);
    await p.close();
  });

  testWidgets('a bot on the endless road: new worlds, a loss, and metres in the results', (t) async {
    final p = await Player.open(t, ratio: 1, bot: 0.8, setup: (p) => p
      ..lang = 'en'
      ..wins[0] = 1
      ..grant(arm: 2, hero: nokhatha)
      ..endless = true
      ..levels[Upgrade.rate] = 3);
    p.app.newRun(seed: 6);
    await p.run(0.2);
    final sim = p.app.sim!;
    expect(await p.run(600, until: () => p.game.ended), isTrue);
    expect(sim.lap, greaterThan(0));
    await p.run(6);
    p.expectFullGame();
    expect(p.app.profile.road, sim.metres);
    expect(find.text('${sim.metres} m'), findsWidgets);
    expect(p.app.profile.best, [0, 0, 0]);
    await p.close();
  });

  for (final (era, lang, level) in [(0, 'ar', 0), (0, 'en', 8), (1, 'ar', 8), (1, 'en', 0), (2, 'en', 10), (2, 'ar', 0)]) {
    testWidgets('a bot plays a whole run: era ${era + 1}, $lang, upgrades $level', (t) async {
      final p = await Player.open(t, ratio: 1, bot: 0.8, setup: (p) => p
        ..lang = lang
        ..wins.fillRange(0, era, 1)
        ..era = era
        ..grant(arm: [0, firstGun, 7][era], hero: [0, falconer, knight][era])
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
        final logo = t.getRect(find.byType(Logo)), gift = t.getRect(find.text(p.app.s.gift).last), coin = t.getRect(find.byWidgetPredicate((w) => w is Chunky && w.colors == Look.green).first);
        expect(logo.overlaps(coin) || logo.overlaps(gift) || coin.overlaps(gift), isFalse);
        expect((Offset.zero & size).contains(logo.topLeft) && (Offset.zero & size).contains(logo.bottomRight), isTrue);
        for (final name in [p.app.s.missions, p.app.s.gift, p.app.s.collection]) {
          await t.tap(find.text(name).last);
          await p.run(0.4);
          if (name == p.app.s.collection) {
            for (var i = 0; i < heroes.length; i++) {
              await t.tap(find.bySemanticsLabel(p.app.s.heroName(i)).last);
              await p.run(0.05);
            }
            await t.tap(find.text(p.app.s.weaponsTab).last);
            await p.run(0.05);
            for (var i = 0; i < weapons.length; i++) {
              await t.tap(find.bySemanticsLabel(p.app.s.weaponName(i)).last);
              await p.run(0.05);
            }
          }
          await t.binding.handlePopRoute();
          await p.run(0.1);
        }
        for (var i = 0; i < 3; i++) {
          await t.tap(find.bySemanticsLabel(p.app.s.nextWorld).last);
          await p.run(0.4);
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
