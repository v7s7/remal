import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/strings.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/faces.dart';
import 'package:rimal/ui/home_screen.dart';
import 'package:rimal/ui/level_map.dart';
import 'package:rimal/ui/pages.dart';
import 'package:rimal/ui/sheets.dart';
import 'package:rimal/ui/trainers.dart';

import 'support/harness.dart';
import 'support/lists.dart';
import 'support/rooms.dart';

HomeScreenState homeOf(WidgetTester t) => t.state<HomeScreenState>(find.byType(HomeScreen));

/// Every button that leads to a prize shows all its words: the number stands at the end of them.
void expectWhole(WidgetTester t, String reason) {
  for (final e in find.descendant(of: find.byType(WayButton), matching: find.byType(RichText)).evaluate()) {
    final r = e.renderObject! as RenderParagraph;
    expect(r.didExceedMaxLines, false, reason: '$reason: "${r.text.toPlainText()}" is cut off');
  }
}

void main() {
  test('the points on the screen are those of the run', () {
    for (var k = 1; k <= trainers; k++) {
      expect(trainerScore(k), Rival(trainerRun(k)).finish(), reason: 'trainer $k. Run tool/trainers.dart again');
    }
  });

  test('every frame and picture that names a trainer is really his', () {
    const s = S(false);
    for (var f = 1; f < frameNames.length; f++) {
      final k = trainerOfFrame(f);
      expect(s.frameHow(f).contains('trainer'), k > 0, reason: s.frameName(f));
      if (k > 0) expect([s.frameHow(f), trainerFrame(k)], ['Beat trainer $k', f]);
    }
    for (final (i, f) in faces.indexed) {
      if (f.deed == Deed.trainer) expect(trainerFace(f.need), i + 1);
    }
    expect([for (var k = 1; k <= trainers; k++) if (trainerFace(k) > 0) k], [8, 10]);
  });

  testWidgets('from the friends to the trainers, and into the duel', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en');
    homeOf(t).show(SheetKind.duel);
    await p.run(0.8);
    expect(find.text('Trainers'), findsOneWidget);
    await t.tap(find.text('PLAY').last);
    await p.run(0.8);
    expect(find.byType(TrainersSheet), findsOneWidget);
    expect(find.text('Trainer 1: Salem'), findsOneWidget);
    expect(find.text('Get more than ${trainerScore(1)} points in 90 seconds'), findsOneWidget);
    // a later one shows who comes first, and cannot be played yet
    await t.tap(find.bySemanticsLabel(RegExp('^Trainer 5: ')).last);
    await p.run(0.5);
    expect(find.text('Beat trainer 1 first'), findsOneWidget);
    expect(find.descendant(of: find.byType(TrainersSheet), matching: find.text('PLAY')), findsNothing);
    await t.tap(find.bySemanticsLabel(RegExp('^Trainer 1: ')).last);
    await p.run(0.5);
    await t.tap(find.descendant(of: find.byType(TrainersSheet), matching: find.text('PLAY')).last);
    await p.run(1);
    expect(p.app.duel!.step, 1);
    await p.close();
  });

  testWidgets('a locked frame leads to its trainer, and back again', (t) async {
    for (final lang in ['ar', 'en']) {
      final p = await Player.open(t, setup: (p) => p
        ..lang = lang
        ..trainer = 2);
      final s = p.app.s;
      homeOf(t).show(SheetKind.profile);
      await p.run(0.6);
      await t.tap(find.text(s.frames).last);
      await p.run(0.5);
      expectWhole(t, 'frames $lang');
      await t.tap(find.text(s.frameHow(shalFrame)).last);
      await p.run(0.8);
      expect(find.text(s.trainerGoal(10, '${s.frameName(shalFrame)}${lang == 'ar' ? ' و' : ' and '}${s.faceName(faceOf(trainerFace(10))!)}')), findsOneWidget);
      expect(find.text(s.trainerIs(3, s.trainerName(3))), findsOneWidget, reason: 'the next one is ready to be played');
      homeOf(t).back();
      await p.run(0.6);
      expect(find.byType(TrainersSheet), findsNothing);
      expect(find.text(s.frameHow(shalFrame)), findsOneWidget, reason: 'the frames are still open behind it');
      // the frame of the gifts leads to the gift
      await t.tap(find.text(s.frameHow(2)).last);
      await p.run(0.8);
      expect(find.text(s.giftTitle), findsWidgets);
      await p.close();
    }
  });

  testWidgets('every locked picture leads to where it is earned', (t) async {
    for (final lang in ['ar', 'en']) {
      for (final deed in Deed.values) {
        final p = await Player.open(t, safe: const EdgeInsets.fromLTRB(47, 0, 47, 21), setup: (p) => p
          ..lang = lang
          ..reach(6));
        final s = p.app.s, f = faces.firstWhere((f) => f.deed == deed);
        homeOf(t).show(SheetKind.shop);
        await p.run(0.5);
        await t.tap(find.text(s.faces).last);
        await p.run(0.4);
        await t.scrollUntilVisible(find.text(s.faceHow(f)), 160, scrollable: find.descendant(of: find.byType(GridView), matching: find.byType(Scrollable)).last);
        await p.run(0.4);
        expectWhole(t, 'shop $lang');
        await t.ensureVisible(find.text(s.faceHow(f)));
        await p.run(0.4);
        await t.tap(find.text(s.faceHow(f)));
        await p.run(1);
        expect(t.takeException(), isNull, reason: '$deed');
        switch (deed) {
          case Deed.trainer:
            expect(find.byType(TrainersSheet), findsOneWidget);
          case Deed.boss || Deed.stars:
            expect(find.byType(LevelMap), findsOneWidget);
          case Deed.road:
            expect(find.byType(GridView), findsNothing, reason: 'the shop is closed');
            expect(find.text(s.road), findsWidgets);
        }
        await p.close();
      }
    }
  });

  testWidgets('the picture of a trainer is told once, on the page of the win', (t) async {
    final p = await Player.open(t, bot: 1, setup: (p) => p
      ..lang = 'en'
      ..trainer = 7);
    p.app.playDuel(step: 8);
    await p.run(1);
    await p.run(100, until: () => p.game.ended);
    await p.run(5);
    final d = p.app.duel!, wolf = faces.indexWhere((f) => f.id == 'wolf') + 1;
    expect(d.lead, greaterThan(0));
    expect([d.face, p.app.profile.ownsFace(wolf)], [wolf, true]);
    expect(find.textContaining('A new picture! Wolf'), findsOneWidget);
    // once more brings nothing
    p.app.playDuel(step: 8);
    await p.run(1);
    await p.run(100, until: () => p.game.ended);
    expect([p.app.duel!.face, p.app.duel!.gold], [0, 0]);
    await p.close();
  });

  testWidgets('nothing overflows at any size', (t) async {
    for (final size in const [Size(568, 320), Size(844, 390), Size(1024, 768), Size(390, 844), Size(320, 568), Size(720, 748)]) {
      for (final lang in ['ar', 'en']) {
        final p = await Player.open(t, size: size, ratio: 1, online: FakeLists().call, dial: Rooms().dial('me'), setup: (p) => p
          ..lang = lang
          ..trainer = 9);
        for (final kind in [SheetKind.duel, SheetKind.trainers, SheetKind.profile]) {
          homeOf(t).show(kind);
          await p.run(0.7);
          expect(t.takeException(), isNull, reason: '$size $lang $kind');
          if (kind != SheetKind.duel) continue;
          for (final n in [0, 4, 7, 10]) {
            p.app.profile.trainer = n;
            p.app.changed();
            await p.run(0.1);
            expect(t.takeException(), isNull, reason: '$size $lang menu after trainer $n');
          }
        }
        await t.tap(find.text(p.app.s.frames).last);
        await p.run(0.5);
        expect(t.takeException(), isNull, reason: '$size $lang frames');
        expectWhole(t, '$size $lang');
        await p.close();
      }
    }
  });
}
