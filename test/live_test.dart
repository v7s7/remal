import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/app/live.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/sim.dart';
import 'package:rimal2/ui/admin_page.dart';
import 'package:rimal2/ui/home_screen.dart';
import 'package:rimal2/ui/sheets.dart';

import 'support/harness.dart';
import 'support/lists.dart';

void main() {
  test('the number of the build is that of pubspec.yaml', () => expect(File('pubspec.yaml').readAsStringSync(), contains(RegExp('^version: [0-9.]+\\+$buildNumber\$', multiLine: true))));

  testWidgets('without a server he walks forward, and nobody finds the page of the owner', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en');
    expect([p.app.live, p.app.back], [null, false]);
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.settings);
    await p.run(0.6);
    for (var i = 0; i < 6; i++) {
      await t.tap(find.textContaining('Rimal 2 v8').last);
      await p.run(0.1);
    }
    expect(find.byType(AdminPage), findsNothing);
    await p.close();
  });

  testWidgets('what the owner chooses comes to every phone, also in the middle of a run', (t) async {
    final fake = FakeLists()..walk = 'back';
    final p = await Player.open(t, bot: 0.9, online: fake.call, setup: (p) => p
      ..lang = 'en'
      ..reach(6));
    expect(p.app.back, true, reason: 'asked when the game opens');
    expect(p.app.store.loadLive()?['walk'], 'back');
    p.app.newRun(seed: 5);
    await p.run(12, until: () => p.app.sim!.phase == Phase.running && p.app.sim!.time > 2);
    final sim = p.app.sim!, was = sim.slid;
    // he hurries when nobody is to be seen
    expect([sim.back, sim.fullSpeed], [true, groundRun(true) * (1 + (hurryPace - 1) * sim.haste)]);
    await p.run(1);
    expect(sim.slid, greaterThan(was), reason: 'the ground goes away in front of him');

    // the owner's word arrives while he plays: he turns to the other way softly
    p.app.tryBack = false;
    await p.run(0.1);
    expect(sim.groundSpeed, lessThan(groundRun(false)), reason: 'not at once');
    if (sim.phase == Phase.running) await p.run(2.5);
    expect(sim.back, false);
    // and the run is saved with its way
    p.app.tryBack = true;
    await p.run(0.1);
    p.app.saveRun();
    if (sim.phase == Phase.running) expect(p.app.store.loadRun(p.app.profile)!.back, true);
    p.app.leaveRun();
    await p.run(0.5);

    // a duel stays on its old road, because old links need it
    p.app.playDuel(seed: 21);
    await p.run(0.5);
    expect([p.app.sim!.back, p.app.sim!.oldGround], [false, true]);
    await p.close();
  });

  testWidgets('without a connection the last word stays, and a phone is counted once in a day', (t) async {
    final fake = FakeLists()..walk = 'back';
    final p = await Player.open(t, online: fake.call);
    final live = p.app.live!;
    expect(fake.nows, ['d&w&m&n&b=android$buildNumber'], reason: 'the first question of a day, a week, a month, and ever');
    await live.ask();
    expect(fake.nows.length, 1, reason: 'not again at once');
    final again = Live(online: live.online, store: p.app.store, today: () => p.app.today, played: false);
    expect([again.back, again.admin], [true, false], reason: 'it is remembered');
    await again.ask();
    expect(fake.nows.last, '', reason: 'it was counted today already');
    fake.down = true;
    final third = Live(online: live.online, store: p.app.store, today: () => p.app.today + 1, played: false);
    await third.ask();
    expect(third.back, true, reason: 'no connection');
    fake.down = false;
    await Live(online: live.online, store: p.app.store, today: () => p.app.today + 1, played: false).ask();
    expect(fake.nows.last, startsWith('d&'), reason: 'a new day, and no new player');
    expect(fake.nows.last, isNot(contains('n&')));
    await p.close();
  });

  for (final lang in ['ar', 'en']) {
    testWidgets('the page of the owner in $lang: a code opens it, and one button changes it for all', (t) async {
      final fake = FakeLists()..code = 'ABCDE23456';
      final p = await Player.open(t, online: fake.call, cloud: fake.keep, setup: (p) => p.lang = lang);
      final home = t.state<HomeScreenState>(find.byType(HomeScreen))..show(SheetKind.settings), s = p.app.s;
      await p.run(0.6);
      expect(find.text(s.adminPage), findsNothing);
      for (var i = 0; i < 5; i++) {
        await t.tap(find.textContaining(s.version).last);
        await p.run(0.1);
      }
      await p.run(0.6);
      expect(find.byType(AdminPage), findsOneWidget);
      expect(find.text(s.trouble(p.app.live!.trouble!)), findsNothing, reason: 'he has not sent a code yet');
      await t.enterText(find.byType(EditableText), 'wrong');
      await t.tap(find.text(s.enter).last);
      await p.run(0.5);
      expect([find.text(s.trouble(p.app.live!.trouble!)).evaluate().length, p.app.live!.admin], [1, false]);
      await t.enterText(find.byType(EditableText), 'abcde-23456');
      await t.tap(find.text(s.enter).last);
      await p.run(0.8);
      expect([p.app.live!.admin, p.app.live!.numbers!.today], [true, 87]);

      await t.tap(find.bySemanticsLabel(s.walkBack));
      await p.run(0.3);
      expect([fake.walk, p.app.back], ['ahead', false], reason: 'looking changes nothing');
      await t.tap(find.text(s.setForAll).last);
      await p.run(0.5);
      expect([fake.walk, p.app.back], ['back', true]);
      expect(find.text(s.isSet), findsOneWidget);

      // on his phone only
      await t.tap(find.bySemanticsLabel(s.walkAhead));
      await p.run(0.2);
      await t.tap(find.text(s.tryIt).last);
      await p.run(0.6);
      expect([p.app.sim!.back, p.app.live!.back, fake.walk], [false, true, 'back']);
      p.app.leaveRun();
      await p.run(0.5);

      // from now on it stands in the settings
      while (home.mounted && home.back()) {}
      t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.settings);
      await p.run(0.6);
      expect(find.text(s.adminPage), findsOneWidget);
      // taken away on the server: the page is closed again
      fake.owners.clear();
      await t.tap(find.text(s.adminPage).last);
      await p.run(0.8);
      expect([p.app.live!.admin, find.byType(EditableText).evaluate().length], [false, 1]);
      await p.close();
    });
  }

  testWidgets('whose account is that of an owner finds his page in the settings by itself', (t) async {
    for (final owner in [true, false]) {
      final fake = FakeLists();
      final p = await Player.open(t, online: fake.call, cloud: fake.keep, setup: (p) => p.lang = 'en');
      final home = t.state<HomeScreenState>(find.byType(HomeScreen))..show(SheetKind.account);
      await p.run(0.6);
      await t.tap(find.text(p.app.s.signWith(true)).last);
      await p.run(1);
      expect(p.app.cloud!.on, true);
      if (owner) fake.owners.add(p.app.online!.me);
      home
        ..back()
        ..show(SheetKind.settings);
      await p.run(1);
      expect(find.text('Control').evaluate().length, owner ? 1 : 0);
      if (owner) {
        await t.tap(find.text('Control').last);
        await p.run(0.8);
        expect(find.byType(WalkView), findsNWidgets(2), reason: 'without any code');
      }
      home.back();
      home.back();
      home.show(SheetKind.settings);
      await p.run(0.5);
      expect(fake.asked.where((a) => a.$1 == '/v1/admin').length, owner ? 2 : 1, reason: 'others are asked for once');
      await p.close();
    }
  });

  testWidgets('the page of the owner fits on every screen', (t) async {
    for (final size in const [Size(568, 320), Size(1024, 768), Size(390, 844), Size(320, 568)]) {
      for (final lang in ['ar', 'en']) {
        final fake = FakeLists()..code = 'A';
        final p = await Player.open(t, size: size, ratio: 1, online: fake.call, setup: (p) => p.lang = lang);
        t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.admin);
        await p.run(0.5);
        expect(t.takeException(), isNull, reason: '$size $lang door');
        await p.app.live!.manage(code: 'A');
        await p.run(0.5);
        expect(find.byType(WalkView), findsNWidgets(2));
        expect(t.takeException(), isNull, reason: '$size $lang');
        await p.close();
      }
    }
  });
}
