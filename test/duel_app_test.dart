import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/share.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/ui/duel.dart';
import 'package:rimal/ui/home_screen.dart';
import 'package:rimal/ui/sheets.dart';

import 'support/harness.dart';

/// Watches the clipboard: what the game puts there, and what it finds there.
class Clip {
  Clip(WidgetTester t) {
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') text = (call.arguments as Map)['text'] as String;
      if (call.method == 'Clipboard.getData') return text == null ? null : {'text': text};
      return null;
    });
    addTearDown(() => m.setMockMethodCallHandler(SystemChannels.platform, null));
  }

  String? text;
}

DuelRun friend(double skill, int seed, {String name = 'Abood'}) {
  final r = playDuel(skill, seed, hero: 3, outfit: 1);
  return DuelRun(seed: seed, name: name, hero: 3, outfit: 1, frame: shalFrame, picks: r.picks, aims: r.aims);
}

void main() {
  testWidgets('a link in a tab where the game already runs', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en'), rival = friend(0.3, 7003);
    Future<void> address(String behind) async {
      final call = const JSONMethodCodec().encodeMethodCall(MethodCall('pushRouteInformation', {'location': behind, 'state': null}));
      await t.binding.defaultBinaryMessenger.handlePlatformMessage('flutter/navigation', call, (_) {});
      await p.run(1);
    }

    await address('/');
    expect(p.app.invite, isNull);
    await address('d=${rival.code}');
    expect(find.text('Abood challenges you'), findsWidgets);
    expect(p.app.invite!.points, rival.points);
    await p.close();
  });

  testWidgets('a link opens the duel; he wins and sends it back', (t) async {
    final clip = Clip(t);
    String? words;
    Uint8List? picture;
    final p = await Player.open(t, bot: 1, setup: (p) => p.lang = 'en', share: (png, text, _) async {
      picture = png;
      words = text;
    });
    final rival = friend(0, 7001);
    expect(p.app.openInvite('look at this ${duelLink(rival.code)} !'), true);
    await p.run(1);
    expect(find.text('Abood challenges you'), findsWidgets);
    expect(find.text('To beat: ${rival.points} points'), findsWidgets);
    await t.tap(find.text('Accept').last);
    await p.run(1);
    final sim = p.app.sim!;
    expect([sim.duel, sim.seed, p.app.invite], [true, 7001, null]);
    await p.run(100, until: () => p.game.ended);
    await p.run(5);
    expect(p.app.duel!.lead, greaterThan(0), reason: '${sim.points} against ${rival.points}');
    expect(find.byType(DuelResult), findsOneWidget);
    expect(find.text('YOU WIN!'), findsWidgets);
    expect([p.app.duel!.gold, p.app.profile.duelsWon, p.app.profile.duelsPlayed], [0, 1, 1], reason: 'a friend brings no gold');
    // what his screen showed is what comes out when the run is played again
    expect(p.app.myRun.points, sim.points);

    // his friends should know who it is: the name is asked once
    await t.tap(find.text('Send it back').last);
    await p.run(0.5);
    expect(words, isNull, reason: 'nothing leaves before he has seen the question');
    await t.enterText(find.byType(EditableText), 'Aziz');
    await p.run(0.2);
    await t.tap(find.text('Send').last);
    await p.run(0.6);
    expect(p.app.profile.name, 'Aziz');
    expect(picture, isNull, reason: 'a link goes alone, so that chat apps show its card');
    expect(words, contains('${sim.points} to ${rival.points}'));
    final back = DuelRun.read(words!)!;
    expect([back.name, back.seed, back.points], ['Aziz', 7001, sim.points]);
    expect(DuelRun.read(clip.text!)!.points, sim.points);
    expect(find.textContaining('copied'), findsWidgets);
    // no second question
    words = null;
    await t.tap(find.text('Send it back').last);
    await p.run(0.5);
    expect(words, isNotNull);
    await t.tap(find.text('Home').last);
    await p.run(1.5);
    expect([p.app.sim, p.app.duel], [null, null]);
    expect(find.byType(HomeScreen), findsOneWidget);
    await p.close();
  });

  testWidgets('he plays first and sends; a friend can answer the pasted text', (t) async {
    final clip = Clip(t);
    final p = await Player.open(t, bot: 0.5, setup: (p) => p
      ..lang = 'ar'
      ..name = 'عزيز');
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.duel);
    await p.run(1);
    await t.tap(find.text('وصلك رابط؟ الصقه هنا').last);
    await p.run(0.3);
    expect(find.text('انسخ الرابط أولًا، ثم اضغط هنا'), findsWidgets, reason: 'there is nothing to paste yet');
    await t.tap(find.text('العب وأرسل').last);
    await p.run(1);
    final sim = p.app.sim!;
    expect([sim.duel, p.app.duel!.rival], [true, null]);
    await p.run(100, until: () => p.game.ended);
    await p.run(5);
    expect(find.text('طريقك جاهز'), findsWidgets);
    await t.tap(find.text('أرسل لربعي').last);
    await p.run(0.5);
    expect(clip.text, allOf(contains('رمال'), contains('${sim.points}'), contains(gameLink)));
    await t.tap(find.text('الرئيسية').last);
    await p.run(1.5);
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.duel);
    await p.run(0.6);
    await t.tap(find.text('وصلك رابط؟ الصقه هنا').last);
    await p.run(1);
    expect(find.text('عزيز يتحداك'), findsWidgets);
    expect(p.app.invite!.points, sim.points);
    // Back closes only the invitation
    await t.binding.handlePopRoute();
    await p.run(0.6);
    expect(p.app.invite, isNull);
    expect(find.byType(HomeScreen), findsOneWidget);
    await p.close();
  });

  testWidgets('a duel leaves the run he had begun alone', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en');
    await t.tap(find.text('PLAY').last);
    await p.run(2);
    final first = p.app.sim!;
    p.app.leaveRun();
    await p.run(1.2);
    final saved = p.app.saved!;
    expect(saved.stage, same(first.stage));
    p.app.playDuel(step: 1);
    await p.run(2);
    expect(p.app.sim!.duel, true);
    p.app.restartRun();
    await p.run(1);
    expect([p.app.sim!.duel, p.app.duel!.step], [true, 1]);
    p.app.leaveRun();
    await p.run(1.2);
    expect(p.app.saved, same(saved));
    expect(p.app.store.loadRun(p.app.profile)?.duel, isNot(true));
    expect(p.app.profile.duelsPlayed, 0, reason: 'a duel he left does not count');
    await p.close();
  });

  testWidgets('the profile: what he reached, and how a locked frame is earned', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'en'
      ..road = 1240
      ..medals[0] = 1
      ..medals[12] = 1
      ..duelsWon = 4);
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.profile);
    await p.run(0.6);
    expect(find.text('1240 m'), findsWidgets);
    expect(find.text('2/70'), findsWidgets, reason: 'the medals of the hard levels');
    await t.tap(find.text('Frames').last);
    await p.run(0.4);
    await t.tap(find.bySemanticsLabel(RegExp('Arabic shal')).last);
    await p.run(0.3);
    expect(find.text('Beat trainer 10'), findsWidgets);
    expect(p.app.profile.frame, 0);
    await p.close();
  });

  testWidgets('a trainer pays once, and the frame goes on', (t) async {
    final p = await Player.open(t, bot: 1, setup: (p) => p
      ..lang = 'en'
      ..trainer = 4);
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.duel);
    await p.run(1);
    expect(find.textContaining('Computer player'), findsWidgets, reason: 'he is told that it is not a person');
    expect(find.text('+${trainerGold(5)}'), findsWidgets, reason: 'the prize is shown before');
    p.app.playDuel(step: 5);
    await p.run(1);
    await p.run(100, until: () => p.game.ended);
    await p.run(5);
    final d = p.app.duel!, won = d.lead > 0;
    expect(won, true, reason: '${d.mine} against ${d.theirs}');
    // missions are counted in a duel too, and they pay for themselves
    expect([d.gold, p.app.profile.trainer, p.app.profile.frame], [trainerGold(5), 5, shemaghFrame]);
    expect(p.app.profile.gold, greaterThanOrEqualTo(trainerGold(5)));
    expect(find.textContaining('A new frame!'), findsWidgets);
    await t.tap(find.text('Next trainer').last);
    await p.run(1);
    expect(p.app.duel!.step, 6);
    // the same trainer again brings nothing
    expect(p.app.profile.payDuel(won: true, step: 5), (0, null));
    await p.close();
  });

  testWidgets('a link from another version says so', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en');
    p.app.oldInvite = true;
    p.app.changed();
    await p.run(0.6);
    expect(find.textContaining('another version'), findsWidgets);
    await t.tap(find.text('Close').last);
    await p.run(0.6);
    expect(p.app.oldInvite, false);
    expect(p.app.openInvite('just some words'), false);
    await p.close();
  });

  testWidgets('a new player who comes from a link learns to aim first', (t) async {
    final p = await Player.open(t, setup: (p) => p
      ..lang = 'ar'
      ..tutorialDone = false);
    p.app.openInvite(duelLink(friend(0.3, 88, name: '').code));
    await p.run(1);
    expect(find.text('واحد من ربعك يتحداك'), findsWidgets);
    await t.tap(find.text('اقبل التحدي').last);
    await p.run(1);
    p.app.sim!.choose(p.app.sim!.offer.first);
    expect(await p.run(8, until: () => p.game.lesson), true);
    await p.shot('duel_lesson_ar');
    await p.close();
  });

  testWidgets('steps are the same on every screen', (t) async {
    // 60, 90, 120 and 144 pictures a second, and a slow phone
    final app = await Player.open(t, setup: (p) => p.lang = 'en');
    for (final fps in [60, 90, 120, 144, 41]) {
      app.app.playDuel(friend: friend(0.5, 31));
      await app.run(1);
      final sim = app.app.sim!;
      sim.choose(sim.offer.first);
      final from = sim.time;
      for (var i = 0; i < fps * 4; i++) {
        await t.pump(Duration(microseconds: 1000000 ~/ fps));
      }
      expect(sim.phase, Phase.running);
      expect(sim.time - from, closeTo(4, 0.08), reason: '$fps pictures a second');
      expect((sim.time / duelStep - (sim.time / duelStep).round()).abs(), lessThan(1e-3), reason: 'whole steps only');
      app.app.leaveRun();
      await app.run(1.2);
    }
    await app.close();
  });

  testWidgets('nothing overflows at any size, and the keyboard leaves the name free', (t) async {
    for (final size in const [Size(568, 320), Size(844, 390), Size(1024, 768), Size(390, 844), Size(320, 568)]) {
      for (final lang in ['ar', 'en']) {
        final p = await Player.open(t, size: size, ratio: 1, setup: (p) => p
          ..lang = lang
          ..trainer = lang == 'ar' ? 4 : 9
          ..giftStreak = 6
          ..giftDay = 20800
          ..gold = 1234567);
        final home = t.state<HomeScreenState>(find.byType(HomeScreen)), upright = size.height > size.width;
        for (final kind in [SheetKind.duel, SheetKind.gift, SheetKind.profile]) {
          home.show(kind);
          await p.run(0.7);
          expect(t.takeException(), isNull, reason: '$size $lang $kind');
          if (kind == SheetKind.profile) {
            await t.tap(find.bySemanticsLabel(p.app.s.yourName).last);
            await p.run(0.5);
            expect(t.takeException(), isNull, reason: '$size $lang name');
            // without a keyboard the window stands in the middle; one that takes a bit less than the lower half
            // of an upright phone sends it out of its way: the place where his twelve letters stand must be above it
            if (upright) {
              expect(t.getRect(find.byType(NameField)).center.dy, closeTo(size.height / 2, 90), reason: '$size $lang');
              t.view.viewInsets = FakeViewPadding(bottom: size.height * 0.45);
              await p.run(0.5);
            }
            final field = t.getRect(find.byType(NameField));
            expect((Offset.zero & size).contains(field.center), true);
            if (upright) expect(lang == 'ar' ? field.bottom : field.top + field.height * 0.6, lessThan(size.height * 0.55), reason: '$size $lang');
            t.view.resetViewInsets();
          }
          home.back();
          await p.run(0.4);
        }
        p.app.openInvite(friend(0.2, 77, name: 'WWWWWWWWWWWW').code);
        await p.run(0.8);
        expect(t.takeException(), isNull, reason: '$size $lang invitation');
        p.app.playDuel(friend: p.app.invite);
        await p.run(0.6);
        // straight to the end
        p.app.sim!
          ..choose(p.app.sim!.offer.first)
          ..time = duelTime - 0.5;
        await p.run(4, until: () => p.game.ended);
        await p.run(5);
        expect(find.byType(DuelResult), findsOneWidget, reason: '$size $lang');
        expect(t.takeException(), isNull, reason: '$size $lang result');
        p.app.closeResults();
        await p.run(1);
        await p.close();
      }
    }
  });

  testWidgets('his name: twelve letters, and it is kept', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'ar');
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.profile);
    await p.run(0.8);
    await t.tap(find.bySemanticsLabel(p.app.s.yourName).last);
    await p.run(0.5);
    await t.enterText(find.byType(EditableText), 'عبدالرحمن بن خالد');
    await p.run(0.3);
    expect(p.app.profile.name.runes.length, lessThanOrEqualTo(12));
    final again = p.app.store.loadProfile()!;
    expect(again.name, p.app.profile.name);
    expect(again.frames, {0});
    expect(maxRest, again.rest);
    await p.close();
  });
}
