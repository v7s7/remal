import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Banner;
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/app.dart';
import 'package:rimal/app/share.dart';
import 'package:rimal/app/sfx.dart';
import 'package:rimal/app/store.dart';
import 'package:rimal/app/strings.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/gear.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/daily.dart';
import 'package:rimal/core/faces.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/game/art.dart';
import 'package:rimal/game/run_game.dart';
import 'package:rimal/main.dart';
import 'package:rimal/ui/profile_page.dart';
import 'package:rimal/ui/collection.dart';
import 'package:rimal/ui/duel.dart';
import 'package:rimal/ui/faces.dart';
import 'package:rimal/ui/gear_tab.dart';
import 'package:rimal/ui/home_screen.dart';
import 'package:rimal/ui/sheets.dart';
import 'package:rimal/ui/kit.dart';
import 'package:rimal/ui/numbers.dart';
import 'package:rimal/ui/pages.dart';
import 'package:rimal/ui/training.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';

class _LoggingStore extends Store {
  _LoggingStore(super.prefs);

  final log = <String>[];

  @override
  Future<void> saveProfile(Profile p) {
    log.add('profile');
    return super.saveProfile(p);
  }

  @override
  Future<void> clearRun() {
    log.add('clear');
    return super.clearRun();
  }
}

/// These tests play the real app: real screens, pictures, fonts and saving.
/// Taps something in the rows of the bag and scrolls them until it can be seen.
Future<void> tapRow(WidgetTester t, String name) async {
  final list = find.descendant(of: find.byType(Rows), matching: find.byType(Scrollable)), at = t.state<ScrollableState>(list).position;
  for (var y = 0.0;; y += at.viewportDimension / 4) {
    final it = find.descendant(of: list, matching: find.bySemanticsLabel(name)), box = t.getRect(list);
    if (it.evaluate().isNotEmpty && box.contains(t.getCenter(it.last))) return t.tap(it.last);
    expect(y, lessThan(at.maxScrollExtent + at.viewportDimension), reason: '$name is not in the rows');
    at.jumpTo(math.min(y, at.maxScrollExtent));
    await t.pump();
  }
}

/// The green button that buys the thing with this name.
Finder buyButton(String name) => find.byWidgetPredicate((w) => w is PriceButton && w.label == name).last;

/// Taps a picture in the window with all of them, which scrolls.
Future<void> _touchFace(WidgetTester t, String name) async {
  final all = find.descendant(of: find.byType(FaceWindow), matching: find.byType(GridView)), one = find.descendant(of: all, matching: find.bySemanticsLabel(name)), scroll = find.descendant(of: all, matching: find.byType(Scrollable));
  if (one.evaluate().isEmpty) {
    t.state<ScrollableState>(scroll).position.jumpTo(0);
    await t.pump();
    await t.scrollUntilVisible(one, 60, scrollable: scroll);
  }
  await t.ensureVisible(one);
  await t.pump();
  await t.tap(one);
}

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
    // he sees which powers he chose, and what the last one does
    expect(find.text('Your powers'), findsWidgets);
    expect(find.text(p.app.s.powerName(sim.powers.keys.last)), findsWidgets);
    expect(find.text(p.app.s.powerText(sim.powers.keys.last)), findsWidgets);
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
    await t.tap(find.text(p.app.s.reset).last);
    await p.run(0.2);
    expect(p.app.profile.gold, 500);
    await p.run(4.2);
    await t.tap(find.text(p.app.s.reset).last);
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

  test('every outfit has a name of its own, in both languages', () {
    for (final s in const [S(true), S(false)]) {
      final names = [for (var h = 0; h < heroes.length; h++) for (var o = 0; o < outfitPrices.length; o++) s.outfitName(h, o)];
      expect(names.toSet().length, heroes.length * outfitPrices.length);
      // a hero, a set of gear and a world keep their own names
      expect(names.toSet().intersection({for (var h = 0; h < heroes.length; h++) s.heroName(h)}), isEmpty);
    }
  });

  testWidgets('heroes, outfits and weapons: look, buy, wear, and take them into a run', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..gold = 1100);
    Finder card(String name) => find.bySemanticsLabel(name).last;
    await t.tap(find.text('My gear').last);
    await p.run(0.5);
    await t.tap(find.text('Heroes').last);
    await p.run(0.3);
    expect(find.text('In use'), findsWidgets);
    // not his yet: its outfits can be looked at, but the hero comes first
    await t.tap(card('The Falconer'));
    await p.run(0.2);
    await t.tap(card('Ghada Embers'));
    await p.run(0.2);
    expect(find.text('Get this hero first'), findsOneWidget);
    await t.tap(card('Desert Spring'));
    await p.run(0.2);
    await t.tap(find.text('Buy').last);
    await p.run(0.4);
    expect([p.app.profile.gold, p.app.profile.hero], [800, falconer]);
    await t.tap(card('Ghada Embers'));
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

  testWidgets('he trains his dog for gold, and Back closes that window first', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..grant(hero: hunter)
      ..gold = trainPrices[hunter]!.first + 10);
    await t.tap(find.text('My gear').last);
    await p.run(0.5);
    await t.tap(find.text('Heroes').last);
    await p.run(0.3);
    await t.tap(find.text('Train the dog').last);
    await p.run(0.4);
    expect(find.byType(TrainWindow), findsOneWidget);
    await t.tap(find.text('Train').last);
    await p.run(0.4);
    expect([p.app.profile.trained[hunter], p.app.profile.gold], [1, 10]);
    // the next step is too dear
    await t.tap(find.text('Not enough gold').last);
    await p.run(0.3);
    expect(p.app.profile.trained[hunter], 1);
    expect(await t.binding.handlePopRoute(), isTrue);
    await p.run(0.4);
    expect([find.byType(TrainWindow).evaluate().length, find.byType(Collection).evaluate().length], [0, 1]);
    // the archer has nobody to train
    await t.tap(find.bySemanticsLabel('The Archer').last);
    await p.run(0.3);
    expect(find.byType(TrainButton), findsNothing);
    expect(await t.binding.handlePopRoute(), isTrue);
    await p.run(0.4);
    expect(find.byType(Collection), findsNothing);
    // the dog walks along in the run
    p.app.newRun(seed: 3);
    await p.run(0.5);
    final sim = p.app.sim!;
    expect([sim.hounds.length, sim.loadout.training], [1, 1]);
    await p.close();
  });

  testWidgets('he takes a piece of gear apart: all its gold comes back, and Back closes that window first', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..reach(12)
      ..stuff[0] = 40
      ..gold = 5000);
    final s = p.app.s, profile = p.app.profile;
    await t.tap(find.text(s.collection).last);
    await p.run(0.8);
    await t.tap(find.bySemanticsLabel(s.gearName(gear.first.id)).first);
    await p.run(0.4);
    expect(find.text(s.apart), findsNothing, reason: 'nothing to take out of it yet');
    profile
      ..improve(0)
      ..improve(0);
    final (gold, stuff) = gearSpent(gear[0], 3);
    final left = profile.gold;
    expect([left, profile.stuff[0]], [5000 - gold, 40 - stuff]);
    await t.tap(find.bySemanticsLabel(s.gearName(gear.first.id)).first);
    await p.run(0.4);
    await t.tap(find.text(s.apart).last);
    await p.run(0.5);
    expect(find.byType(ApartWindow), findsOneWidget);
    expect(await t.binding.handlePopRoute(), isTrue);
    await p.run(0.5);
    expect([find.byType(ApartWindow).evaluate().length, find.byType(GearTab).evaluate().length, profile.gold], [0, 1, left], reason: 'only the window is closed, and nothing has happened');
    await t.tap(find.text(s.apart).last);
    await p.run(0.5);
    await t.tap(find.descendant(of: find.byType(ApartWindow), matching: find.text(s.apart)).last);
    await p.run(0.6);
    expect([profile.gold, profile.stuff[0], profile.gearStep[0]], [5000, 40 - stuff, 1]);
    expect(find.byType(ApartWindow), findsNothing);
    await p.close();
  });

  testWidgets('who holds an upgrade buys on, until he lets go, a new bow comes or his gold ends', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..gold = 100000
      ..levels[Upgrade.weapon] = 7);
    final q = p.app.profile;
    var hand = await t.startGesture(t.getCenter(buyButton('Income')));
    await p.run(0.3);
    expect(q.level(Upgrade.income), 0, reason: 'a tap counts when he lets go');
    await p.run(1.5);
    await hand.up();
    await p.run(0.1);
    final n = q.level(Upgrade.income);
    expect(n, greaterThan(5));
    await p.run(1);
    expect(q.level(Upgrade.income), n, reason: 'he let go');
    // the new bow at level 10 is shown, and nothing more is bought behind it
    hand = await t.startGesture(t.getCenter(buyButton('Weapon')));
    await p.run(3);
    expect(q.level(Upgrade.weapon), 10);
    await hand.up();
    await p.run(0.3);
    expect(await t.binding.handlePopRoute(), isTrue);
    await p.run(0.5);
    q.gold = 40;
    p.app.changed();
    await p.run(0.2);
    hand = await t.startGesture(t.getCenter(buyButton('Fire rate')));
    await p.run(3);
    await hand.up();
    await p.run(0.2);
    expect((q.level(Upgrade.rate), q.gold), (3, 40 - 5 - 8 - 12));
    await p.close();
  });

  testWidgets('a large number in few signs is never more than there is', (t) async {
    expect([for (final n in [0, 99999, 100000, 473999, 999999, 1000000, 7499999, 76960000, 123456789, 1999999999, 7654321098765, 9223372036854775]) brief(n)], ['0', '99,999', '100K', '473K', '999K', '1.00M', '7.49M', '76.9M', '123M', '1.99B', '7.65T', '9223T']);
  });

  testWidgets('the numbers of the three upgrades are hidden until he switches them on', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..gold = 500);
    final home = t.state<HomeScreenState>(find.byType(HomeScreen));
    expect([find.byType(Change).evaluate().length, find.text('Lv 0').evaluate().length], [0, 3]);
    await t.tap(buyButton('Weapon'));
    await p.run(0.4);
    expect(find.text('Lv 1'), findsOneWidget);
    home.show(SheetKind.settings);
    await p.run(0.6);
    await t.tap(find.bySemanticsLabel(p.app.s.upNumbers).last);
    await p.run(0.3);
    while (home.back()) {}
    await p.run(0.6);
    expect(find.byType(Change), findsNWidgets(3));
    expect(p.app.store.loadProfile()!.upNumbers, true, reason: 'kept');
    await p.close();
  });

  testWidgets('a number never looks smaller after he has paid for a level', (t) async {
    final p = await Player.open(t);
    final q = p.app.profile, s = p.app.s;
    for (final arm in [0, 4, 11]) {
      for (final (u, stat) in const [(Upgrade.rate, Stat.speed), (Upgrade.weapon, Stat.damage), (Upgrade.income, Stat.gold)]) {
        var was = -1.0;
        for (var level = 0; level < 400; level++) {
          q.levels[u] = level;
          final text = statText(s, stat, q.loadout(0).wearing(arm: arm, hero: 0, outfit: 0).stat(stat)), now = double.parse(text.replaceAll(RegExp('[^0-9.]'), ''));
          expect(now, greaterThanOrEqualTo(was), reason: '$u $level: $text');
          if (stat == Stat.speed) expect(text, matches(RegExp(r'^\d+\.\d\d$')));
          was = now;
        }
        q.levels[u] = 0;
      }
    }
    await p.close();
  });

  testWidgets('the three quick upgrades: one tap buys, too dear does nothing, and there is no last level', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..gold = 12
      ..upNumbers = true
      ..levels[Upgrade.rate] = 123456);
    final q = p.app.profile;
    expect(find.text('MAX'), findsNothing);
    expect(buyButton('Fire rate'), findsOneWidget);
    expect(find.text(brief(upgradeCost(123456))), findsWidgets);
    // the step is too small for the short number, so he sees it beside it
    q.levels[Upgrade.weapon] = 5000;
    p.app.changed();
    await p.run(0.4);
    final more = (q.loadout(0).having(rate: 123457).stat(Stat.damage) - q.loadout(0).stat(Stat.damage)).round();
    expect(find.text('+${thousands(more)}'), findsOneWidget);
    q.levels[Upgrade.weapon] = 0;
    await t.tap(buyButton('Income'));
    await p.run(0.3);
    expect((q.level(Upgrade.income), q.gold), (1, 12 - 5));
    expect(p.app.store.loadProfile()!.level(Upgrade.income), 1, reason: 'kept at once');
    q.gold = 1;
    p.app.changed();
    await p.run(0.2);
    await t.tap(buyButton('Weapon'));
    await p.run(0.3);
    expect((q.level(Upgrade.weapon), q.gold), (0, 1));
    // the button in the bar goes to the page with all weapons, not to the gear
    await t.tap(find.text('Weapons').last);
    await p.run(0.5);
    expect(find.byType(StatLines), findsOneWidget);
    await t.binding.handlePopRoute();
    await p.run(0.4);
    await t.tap(find.text('My gear').last);
    await p.run(0.5);
    expect(find.byType(GearTab), findsOneWidget);
    await p.close();
  });

  testWidgets('a picture: bought in the shop, worn at once, changed on his profile', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..gold = 320
      ..wins[0] = 1);
    final q = p.app.profile, camel = faces.indexWhere((f) => f.id == 'camel') + 1, golem = faces.indexWhere((f) => f.id == 'golem') + 1;
    await t.tap(find.text('Shop').last);
    await p.run(0.5);
    await t.tap(find.text('Pictures').last);
    await p.run(0.4);
    await t.tap(find.text('200').last);
    await p.run(0.4);
    expect((q.gold, q.ownsFace(camel), q.face), (120, true, camel));
    expect(p.app.store.loadProfile()!.face, camel, reason: 'kept at once');
    await t.binding.handlePopRoute();
    await p.run(0.4);
    expect(t.widgetList<Avatar>(find.byType(Avatar)).map((a) => a.face), contains(camel), reason: 'on Home');
    await t.tap(find.bySemanticsLabel(p.app.s.profile).last);
    await p.run(0.5);
    await t.tap(find.text('Pictures').last);
    await p.run(0.4);
    Future<void> touch(int n) => _touchFace(t, n == 0 ? p.app.s.heroFace : p.app.s.faceName(faceOf(n)!));
    await touch(golem);
    await p.run(0.3);
    expect(q.face, golem, reason: 'he has beaten the giant');
    // one he does not have only says what it costs
    await touch(golem - 1);
    await p.run(0.3);
    expect((q.face, q.gold), (golem, 120));
    expect(find.text('Not enough gold'), findsWidgets);
    await touch(0);
    await p.run(0.3);
    expect((q.face, p.app.store.loadProfile()!.face), (0, 0));
    // Back closes the window first, then the page
    await t.binding.handlePopRoute();
    await p.run(0.4);
    expect((find.byType(FaceWindow).evaluate().length, find.byType(ProfilePage).evaluate().length), (0, 1));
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
    p.app.profile.reach(10);
    p.app.profile.chooseLevel(9);
    p.app.changed();
    await p.run(0.2);
    // past the other worlds, to the road behind the last
    for (var i = 1; i < eras.length; i++) {
      await t.tap(find.bySemanticsLabel('Next world').last);
      await p.run(0.5);
    }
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
    for (var i = 1; i < eras.length; i++) {
      await t.tap(find.bySemanticsLabel('Previous world').last);
      await p.run(0.5);
    }
    expect([p.app.profile.endless, p.app.profile.era], [false, 1]);
    await p.close();
  });

  testWidgets('daily challenge: play, stars, share, try again, go on later', (t) async {
    String? copied, words;
    Uint8List? picture;
    Rect? from;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final p = await Player.open(t, setup: (p) => p.lang = 'en', share: (png, text, at) async {
      picture = png;
      words = text;
      from = at;
    }), d = p.app.dailyToday;
    await t.tap(find.text('Daily challenge').last);
    await p.run(0.6);
    expect(find.text('+${dailyReward(3, 1, 0)}'), findsWidgets, reason: 'he sees what every star brings');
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
    await p.run(6, until: () => find.text('Share').evaluate().isNotEmpty);
    await p.run(1.5);
    expect([p.app.profile.gold, p.app.profile.starsOn(d.day)], [dailyReward(1, 1, 0), 1]);
    // he sees the picture first, then it goes out with the words and the link
    await t.tap(find.text('Share').last);
    await p.run(0.8);
    expect(find.text('Can you beat me?'), findsWidgets);
    expect(picture, isNull, reason: 'nothing leaves before he says so');
    await t.runAsync(() async {
      await t.tap(find.text('Send').last);
      for (var i = 0; i < 50 && picture == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }
    });
    await p.run(0.3);
    expect(picture!.sublist(1, 4), 'PNG'.codeUnits);
    expect(picture!.length, greaterThan(20000), reason: 'a real picture, 900 dots wide');
    for (final text in [words, copied]) {
      expect(text, allOf(contains('24/12'), contains('★☆☆'), contains('${again.metres} metres'), contains(gameLink)));
    }
    expect(from!.isEmpty, false, reason: 'an iPad needs to know where the button is');
    expect(find.textContaining('copied too'), findsWidgets);
    await t.tap(find.text('Close').last);
    await p.run(0.5);
    expect(find.text('Send'), findsNothing);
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
    expect(p.app.profile.best, everyElement(0));
    await p.close();
  });

  testWidgets('the endless road goes through all six worlds and into the first again', (t) async {
    final p = await Player.open(t, ratio: 1, bot: 1, setup: (p) => p
      ..wins.fillRange(0, eras.length, 1)
      ..grant(arm: 11, hero: hunter)
      ..endless = true
      ..dev = true
      ..levels[Upgrade.weapon] = 60
      ..levels[Upgrade.rate] = handLevel);
    p.app.newRun(seed: 9);
    await p.run(0.3);
    final sim = p.app.sim!;
    for (var lap = 1; lap <= eras.length; lap++) {
      expect(await p.run(300, until: () => sim.lap >= lap), isTrue, reason: 'world $lap');
      expect(sim.era.id, lap % eras.length);
      // the next world has to be there soon, although its pictures come during the run
      await p.run(2.5);
      expect(p.game.scenery.air.world, sim.era.id);
    }
    await p.close();
  });

  // strong enough to win 19 roads of 20, so that a change of the road is no loss
  for (final (era, lang, level) in [(0, 'ar', 0), (0, 'en', 42), (1, 'ar', 64), (1, 'en', 0), (2, 'en', 50), (2, 'ar', 0), (3, 'ar', 0), (4, 'en', 0), (5, 'ar', 0), (6, 'en', 0)]) {
    testWidgets('a bot plays a whole run: era ${era + 1}, $lang, upgrades $level', (t) async {
      final p = await Player.open(t, ratio: 1, bot: level == 0 ? 0.8 : 1, setup: (p) => p
        ..lang = lang
        ..wins.fillRange(0, era, 1)
        ..era = era
        ..grant(arm: [0, firstGun, 7, 9, 10, 11, 12][era], hero: [0, falconer, knight, tracker, hunter, tracker, guard][era])
        ..levels[Upgrade.weapon] = level
        ..levels[Upgrade.rate] = math.min(level, handLevel)
        // the last level of the world, with its boss
        ..reach(era * levelsPerWorld + 9, step: level == 0 ? 1 : 6));
      final gold = p.app.profile.gold;
      p.app.newRun(seed: 11 + era);
      await p.run(0.2);
      final sim = p.app.sim!;
      expect(await p.run(240, until: () => p.game.ended), isTrue);
      await p.run(6);
      p.expectFullGame();
      final sky = await p.sky();
      // one point of the sky, and by night it is dark between the stars; without the painting only the veil is there, below 0.22
      expect(sky.r + sky.g + sky.b, greaterThan(0.4), reason: 'the painting must still be behind the results');
      expect(sim.phase, level == 0 ? Phase.lost : Phase.won);
      expect(p.app.profile.gold, greaterThan(gold));
      expect(find.text(level == 0 ? p.app.s.tryAgain : p.app.s.home), findsWidgets);
      await t.tap(find.text(p.app.s.home).last);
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
        // the logo, his picture, the three buttons, the quick upgrades, the way into the game and the bar stay clear of
        // each other, also with a run he left halfway
        for (final (halfway, top) in const [(false, false), (true, false), (true, true)]) {
          if (halfway) {
            p.app
              ..saved = Sim.level(allLevels[7], loadout: p.app.profile.loadout(0), seed: 3)
              ..changed();
            await p.run(0.3);
          }
          if (top) {
            p.app.profile
              ..gold = 987654321098
              ..levels[Upgrade.weapon] = 123456
              ..levels[Upgrade.rate] = 98765
              ..levels[Upgrade.income] = 123456;
            p.app.changed();
            await p.run(0.8);
          }
          final s = p.app.s;
          final places = [
            t.getRect(find.byType(Logo)),
            for (final f in [
              find.bySemanticsLabel(s.profile), find.bySemanticsLabel(s.settings), //
              for (final name in [s.gift, s.daily, s.missions]) find.bySemanticsLabel(name),
              for (final u in Upgrade.values) ...[find.text(s.upgradeName(u)), buyButton(s.upgradeName(u))],
              if (halfway) ...[find.text(s.continueLevel(7)), find.text(s.newRun)] else find.text(s.play),
              for (final name in [s.shop, s.collection, s.weaponsTab, s.map]) find.text(name),
            ])
              t.getRect(f.last),
          ];
          for (final (i, a) in places.indexed) {
            expect((Offset.zero & size).contains(a.topLeft) && (Offset.zero & size).contains(a.bottomRight), isTrue, reason: '$size $lang $i');
            for (final (k, b) in places.indexed.skip(i + 1)) {
              // the three tiles share their edges
              expect(a.deflate(0.5).overlaps(b), isFalse, reason: '$size $lang $halfway $i $k');
            }
          }
        }
        p.app
          ..saved = null
          ..changed();
        for (final name in [p.app.s.missions, p.app.s.gift, p.app.s.shop, p.app.s.weaponsTab, p.app.s.collection]) {
          await t.tap(find.text(name).last);
          await p.run(0.4);
          if (name == p.app.s.shop) {
            for (final tab in [p.app.s.heroesTab, p.app.s.outfits, p.app.s.faces]) {
              await t.tap(find.text(tab).last);
              await p.run(0.4);
            }
          }
          if (name == p.app.s.collection) {
            for (final slot in Slot.values) {
              // the six places around him, then the seven pieces for this one
              await t.tap(find.descendant(of: find.byType(GearSlots), matching: find.bySemanticsLabel(p.app.s.slotName(slot))).last);
              await p.run(0.05);
              for (final g in gear) {
                if (g.slot == slot) await t.tap(find.descendant(of: find.byType(GearTab), matching: find.bySemanticsLabel(p.app.s.gearName(g.id))).last);
                await p.run(0.03);
              }
            }
            // and the window that takes one apart
            final worn = p.app.profile.gearStep.indexWhere((n) => n > 1);
            if (worn >= 0) {
              await t.tap(find.descendant(of: find.byType(GearSlots), matching: find.bySemanticsLabel(p.app.s.slotName(gear[worn].slot))).last);
              await p.run(0.05);
              await t.tap(find.descendant(of: find.byType(GearTab), matching: find.bySemanticsLabel(p.app.s.gearName(gear[worn].id))).last);
              await p.run(0.05);
              await t.tap(find.text(p.app.s.apart).last);
              await p.run(0.4);
              await t.tap(find.text(p.app.s.keepSo).last);
              await p.run(0.4);
            }
            await t.tap(find.text(p.app.s.enemiesHere).last);
            await p.run(0.05);
            // nobody is known before he was met
            if (!p.app.profile.met('volcano')) {
              expect(find.bySemanticsLabel(p.app.s.enemyName('volcano')), findsNothing);
              await t.tap(find.bySemanticsLabel(p.app.s.unknown).first);
              await p.run(0.05);
              for (final id in enemies.keys) {
                p.app.profile.felled.putIfAbsent(id, () => 1);
              }
              p.app.changed();
              await p.run(0.05);
            }
            for (final id in enemies.keys) {
              await tapRow(t, p.app.s.enemyName(id));
              await p.run(0.05);
            }
            await t.tap(find.text(p.app.s.heroesTab).last);
            await p.run(0.05);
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
          // a page on its way out still has its words, and the shop has "weapons" too
          await p.run(0.5);
        }
        for (final name in [p.app.s.settings, p.app.s.profile]) {
          await t.tap(find.bySemanticsLabel(name).last);
          await p.run(0.4);
          if (name == p.app.s.profile) {
            await t.tap(find.text(p.app.s.frames).last);
            await p.run(0.4);
            // Back closes the small window first, then the page
            await t.binding.handlePopRoute();
            await p.run(0.4);
            expect(find.byType(ProfilePage), findsOneWidget);
            await t.tap(find.text(p.app.s.faces).last);
            await p.run(0.4);
            for (final n in faceOrder) {
              await _touchFace(t, p.app.s.faceName(faceOf(n)!));
              await p.run(0.05);
            }
            await t.binding.handlePopRoute();
            await p.run(0.4);
            expect(find.byType(FaceWindow), findsNothing);
          }
          await t.binding.handlePopRoute();
          await p.run(0.3);
        }
        await t.tap(find.text(p.app.s.map).last);
        await p.run(0.4);
        for (var w = 0; w < eras.length; w++) {
          for (var i = w * levelsPerWorld; i < (w + 1) * levelsPerWorld; i++) {
            await t.tap(find.bySemanticsLabel(p.app.s.levelName(i)).last);
            await p.run(0.05);
          }
          if (w < eras.length - 1) await t.tap(find.bySemanticsLabel(p.app.s.nextWorld).last);
          await p.run(0.1);
        }
        await t.binding.handlePopRoute();
        await p.run(0.3);
        for (var i = 0; i < eras.length; i++) {
          await t.tap(find.bySemanticsLabel(p.app.s.nextWorld).last);
          await p.run(0.4);
        }
        p.app.newRun(seed: 2);
        await p.run(0.7);
        await p.close();
      }
    }
  });

  testWidgets('a continued run is paid once, also after dying or restarting', (t) async {
    final p = await Player.open(t), app = p.app;
    for (final restart in [false, true]) {
      app.newRun(seed: 3);
      app.sim!.gold = 50;
      app.leaveRun();
      app.continueRun();
      expect(app.saved, isNull, reason: 'it is being played again');
      expect(app.store.loadRun(app.profile), isNotNull, reason: 'killing the app now loses nothing');
      final before = app.profile.gold;
      var paid = 50;
      if (restart) {
        app.restartRun();
      } else {
        paid += app.finishRunAfter(() {}).bonus;
        app.closeResults();
        expect(app.saved, isNull);
        app.newRun(seed: 4);
      }
      expect(app.profile.gold, before + paid);
      app.closeResults();
    }
    await p.run(0.8);
    await p.close();
  });

  testWidgets('a saved developer switch is ignored in the build players get', (t) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await Store(prefs).saveProfile(Profile()..dev = true);
    expect(Store(prefs).loadProfile()!.dev, isTrue, reason: 'debug and test-hook builds keep it');
    final release = Store(prefs, dev: false).loadProfile()!;
    expect([release.dev, release.loadout(0).invincible], [false, false]);
  });

  testWidgets('back on another day: the old challenge is paid and the gift is ready', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en'), store = p.app.store, profile = p.app.profile;
    late Art art;
    await t.runAsync(() async => art = await Art.load(everything: true));
    var now = DateTime(2026, 12, 24, 23);
    final app = App(store: store, profile: profile, sfx: Sfx(available: false), clock: () => now);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(RimalApp(app: app, art: art));
    await p.run(0.3);
    profile.claimGift(app.today);
    app.newDaily();
    app.sim!.gold = 0;
    app.sim!.scroll = app.dailyToday.goals[0] * unitsPerMetre + 5;
    app.leaveRun();
    await p.run(1);
    final gold = profile.gold;
    expect(find.textContaining('Continue: '), findsWidgets);
    void back() {
      for (final s in const [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
    }

    back();
    await p.run(0.3);
    expect(app.saved, isNotNull, reason: 'still the same day');
    now = DateTime(2026, 12, 25, 8);
    back();
    await p.run(0.3);
    expect(app.saved, isNull);
    expect(profile.gold, gold + dailyReward(1, 1, 0));
    expect(store.loadProfile()!.gold, profile.gold);
    expect(find.textContaining('Continue: '), findsNothing);
    expect(profile.giftReady(app.today), isTrue);
    // a run that is open is left alone
    app.newDaily();
    final open = app.sim;
    now = DateTime(2026, 12, 26, 8);
    app.wake();
    expect(app.sim, same(open));
    app.leaveRun();
    await p.run(1);
    await p.close();
  });

  testWidgets('the profile is saved before a finished run is forgotten', (t) async {
    SharedPreferences.setMockInitialValues({});
    final store = _LoggingStore(await SharedPreferences.getInstance());
    var day = DateTime(2026, 12, 24);
    final app = App(store: store, profile: Profile(), sfx: Sfx(available: false), clock: () => day);
    app.newRun(seed: 3);
    store.log.clear();
    app.finishRunAfter(() {});
    expect(store.log, ['profile', 'clear']);
    // the last hit of the run finishes a mission: its gold is saved at once
    store.log.clear();
    expect(app.countMission(MissionKind.streak, 99), isNotEmpty);
    expect(store.log, ['profile']);
    expect(store.loadProfile()!.gold, app.profile.gold);
    app.closeResults();
    app.newDaily();
    app.leaveRun();
    day = DateTime(2026, 12, 25);
    store.log.clear();
    app.wake();
    expect(store.log, ['profile', 'clear']);
  });

  testWidgets('a clock that was once ahead does not lock the gift for long', (t) async {
    SharedPreferences.setMockInitialValues({});
    final store = Store(await SharedPreferences.getInstance()), today = dayNumber(DateTime(2026, 12, 24));
    final profile = Profile()
      ..giftDay = today + 400
      ..dailyDay = today + 400;
    App(store: store, profile: profile, sfx: Sfx(available: false), clock: () => DateTime(2026, 12, 24));
    expect([profile.giftDay, profile.dailyDay], [today, today]);
    expect(store.loadProfile()!.giftDay, today, reason: 'saved, or it would lock again tomorrow');
  });

  testWidgets('hero pictures stay while the screen that draws them fades out', (t) async {
    final p = await Player.open(t, setup: (p) => p.grant(hero: falconer)), app = p.app;
    late Art art;
    await t.runAsync(() async => art = await Art.load(extra: {for (final h in [0, falconer]) ...[...Art.show(h, 0), ...Art.fight(h, 0)]}));
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(RimalApp(app: app, art: art));
    await p.run(0.3);
    app.newRun(seed: 3);
    await p.run(1.5);
    app.leaveRun();
    await p.run(1);
    app.profile.useHero(0);
    app.continueRun();
    await p.run(1.5);
    // restarting takes the chosen hero, while the old run is still on screen
    app.restartRun();
    await p.run(0.5);
    expect(art.has(Art.heroPic(falconer, 0, 'low1')), isTrue);
    await p.run(1);
    expect(art.has(Art.heroPic(falconer, 0, 'low1')), isFalse);
    await p.close();
  });

  testWidgets('reduce motion on either phone, and messages that still stay', (t) async {
    for (final features in const [FakeAccessibilityFeatures(reduceMotion: true), FakeAccessibilityFeatures(disableAnimations: true)]) {
      t.platformDispatcher.accessibilityFeaturesTestValue = features;
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final p = await Player.open(t);
      p.app.newRun(seed: 3);
      await p.run(0.5);
      p.app.sim!.choose(p.app.sim!.offer.first);
      expect(p.game.calm, isTrue);
      p.app.sim!.spawnIn = 99;
      p.game.banner.value = Banner(Shout.wind, 'HELLO');
      await p.run(1);
      final fade = t.widget<Opacity>(find.ancestor(of: find.text('HELLO').last, matching: find.byType(Opacity)).first);
      expect(fade.opacity, 1);
      await p.close();
    }
  });

  testWidgets('words keep their outline paint between builds', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en');
    List<Paint?> paints() => [for (final w in t.widgetList<Text>(find.text('PLAY'))) w.style!.foreground];
    final first = paints();
    p.app.changed();
    await p.run(0.2);
    expect(paints(), first);
    await p.close();
  });

  testWidgets('a second finger takes over the aim without a jump', (t) async {
    final p = await Player.open(t);
    p.app.newRun(seed: 3);
    await p.run(0.5);
    final sim = p.app.sim!..choose(p.app.sim!.offer.first);
    await p.run(0.3);
    final first = await t.startGesture(const Offset(600, 200), pointer: 1);
    await first.moveBy(const Offset(0, -30));
    final second = await t.startGesture(const Offset(200, 300), pointer: 2);
    final aim = sim.aim;
    await second.moveBy(const Offset(0, -20));
    expect(sim.aim, aim, reason: 'the first finger still aims');
    await first.up();
    await second.moveBy(const Offset(0, -2));
    expect(sim.aim - aim, inExclusiveRange(0, 0.02));
    await second.up();
    await p.close();
  });

  testWidgets('a slow phone is remembered for the next run', (t) async {
    final p = await Player.open(t);
    p.app.newRun(seed: 3);
    await p.run(0.5);
    expect(p.game.light, isFalse);
    p.app.slowPhone = true;
    p.app.restartRun();
    await p.run(1);
    expect(p.game.light, isTrue);
    await p.close();
  });

  testWidgets('the picture is drawn with the right letters', (t) async {
    // Arabic letters must join: one word is narrower than its separate letters
    final p = await Player.open(t);
    double width(String s) => (TextPainter(text: TextSpan(text: s, style: lalezar(60)), textDirection: ui.TextDirection.rtl)..layout()).width;
    expect(width('بببب'), lessThan(width('ب') * 4 * 0.85));
    await p.close();
  });
}
