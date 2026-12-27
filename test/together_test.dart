import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/together.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/core/team.dart';
import 'package:rimal/ui/duel.dart' show LineField;
import 'package:rimal/ui/home_screen.dart';
import 'package:rimal/ui/sheets.dart';
import 'package:rimal/ui/together_page.dart';

import 'duel_app_test.dart' show Clip;
import 'support/harness.dart';
import 'support/rooms.dart';

/// The real app, and a friend with the same code behind a server in the test.
Future<(Player, Rooms)> open(WidgetTester t, {double? bot, String lang = 'en', String name = 'Aziz', Size size = const Size(844, 390), void Function(String)? sent, void Function(Profile)? setup}) async {
  final rooms = Rooms();
  Meeting.clock = () => t.binding.clock.now().microsecondsSinceEpoch / 1e6;
  final p = await Player.open(t, bot: bot, size: size, ratio: size.width == 844 ? 1.5 : 1, dial: rooms.dial('me'), share: (_, text, _) async => sent?.call(text), setup: (p) {
    p
      ..lang = lang
      ..name = name;
    setup?.call(p);
  });
  return (p, rooms);
}

/// Both in one room, both ready, and the run has begun.
Future<BotFriend> begin(Player p, Rooms rooms, {double skill = 0.7}) async {
  p.app.meet();
  await p.run(1);
  final f = BotFriend(rooms, code: p.app.meeting!.code, skill: skill);
  await p.run(1);
  p.app.meeting!.setReady(true);
  f.room.setReady(true);
  expect(await p.run(3, until: () => p.app.sim != null), true);
  await p.run(1);
  return f;
}

void main() {
  test('a code in a link, in a message, or alone', () {
    expect(roomIn('https://v7s7.github.io/remal/#t=K7PQ2M'), 'K7PQ2M');
    expect(roomIn('come and play:\nhttps://v7s7.github.io/remal/#t=K7PQ2M thanks'), 'K7PQ2M');
    expect([roomIn('k7pq2m'), roomIn(' K7P-Q2M ')], ['K7PQ2M', 'K7PQ2M']);
    expect([roomIn('hello'), roomIn('#t=K7PQ2'), roomIn('#g=K7PQ2M'), roomIn('K7PQ2MA'), roomIn('K0PQ2M')], everyElement(isNull));
  });

  testWidgets('without a server for the rooms nobody sees it', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en');
    expect(p.app.canMeet, false);
    expect(find.text('My friends'), findsNothing);
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.duel);
    await p.run(0.8);
    expect(find.text('Play together'), findsNothing);
    expect(p.app.openInvite('#t=K7PQ2M'), false);
    await p.close();
  });

  testWidgets('from the menu to a room, the friend comes, and they walk and see the result', (t) async {
    String? sent;
    Clip(t);
    final (p, rooms) = await open(t, bot: 0.1, sent: (s) => sent = s);
    await t.tap(find.text('My friends').last);
    await p.run(0.8);
    await t.tap(find.text('Play together').last);
    await p.run(0.8);
    expect(find.byType(TogetherPage), findsOneWidget);
    // one tap makes the room and asks whom to send it to
    await t.tap(find.text('Invite').last);
    await p.run(1);
    final code = p.app.meeting!.code!;
    expect(find.text('Waiting for your friend'), findsWidgets);
    expect(sent, contains('#t=$code'));
    sent = null;
    await t.tap(find.text('Send the invite').last);
    await p.run(0.6);
    expect(sent, contains('#t=$code'));
    expect(sent, contains('code $code'));

    final f = BotFriend(rooms, code: roomIn(sent!), skill: 0.1);
    await p.run(1);
    expect(find.text('Abood'), findsWidgets);
    await t.tap(find.text('Ready').last);
    await p.run(0.5);
    expect(find.text('Waiting for Abood'), findsWidgets);
    expect(p.app.sim, isNull);
    f.room.setReady(true);
    expect(await p.run(3, until: () => p.app.sim != null), true);
    await p.run(1);
    final sim = p.app.sim!, mine = p.app.meeting!.play!;
    expect([sim.team, sim.seat, sim.paid], [true, 0, false]);
    expect(await p.run(4, until: () => sim.phase == Phase.running), true, reason: 'both have chosen');
    // the road is another one every time, and that hit may bring the cards: the button is back after them
    final call = find.bySemanticsLabel('Call to your friend');
    expect(await p.run(200, until: () => sim.fighters.every((f) => f.kills > 0) && call.evaluate().isNotEmpty || p.game.ended), true, reason: 'both hit something');
    if (!p.game.ended) {
      // what one calls is heard on both phones, and nobody can call all the time
      await t.tap(call);
      await p.run(0.2);
      await t.tap(find.text("Let's go!").last);
      await p.run(0.4);
      expect(find.text("Let's go!"), findsNothing, reason: 'the words are gone again');
      expect([mine.signIn > 0, f.run!.said], [true, [(0, 1)]]);
      mine.sign(0);
      f.run!
        ..sign(3)
        ..sign(2);
      await p.run(0.4);
      expect([f.run!.said, mine.said], [[(0, 1), (1, 3)], isEmpty], reason: 'one from each');
    }
    if (!p.game.ended) expect((mine.now.tick - f.run!.now.tick).abs(), lessThan(150), reason: 'the two phones are at the same moment');
    expect(p.app.saved, isNull);

    expect(await p.run(900, until: () => p.game.ended), true);
    await p.run(5);
    expect(await p.run(3, until: () => f.run!.ended), true);
    expect(f.run!.sure.print, mine.sure.print, reason: 'the same run on both phones');
    expect(find.byType(TeamResult), findsOneWidget);
    expect(find.text('${sim.metres} m'), findsWidgets);
    expect(p.app.profile.pairs, {'abcdefabcdef': sim.metres});
    expect([p.app.profile.road, p.app.profile.stars.every((s) => s == 0)], [0, true], reason: 'nothing for his own road');

    // once more
    await t.tap(find.text('Try again').last);
    await p.run(1);
    expect([p.app.sim, p.app.meeting!.ready], [null, true]);
    f.room.setReady(true);
    expect(await p.run(3, until: () => p.app.sim != null), true);
    expect([p.app.sim!.seed == sim.seed, p.app.sim!.loadout.bestRoad], [false, sim.metres]);
    p.app.leaveRun();
    await p.run(1);
    expect([p.app.sim, p.app.meeting, f.room.left], [null, null, true]);
    f.close();
    await p.close();
  });

  testWidgets('he chooses with his finger, and sees that the friend still chooses', (t) async {
    final (p, rooms) = await open(t);
    final f = await begin(p, rooms);
    f.frozen = true;
    // he has not chosen yet
    final sim = p.app.sim!, name = p.app.s.powerName(sim.offer[1], null), chosen = sim.offer[1];
    expect(p.app.meeting!.play!.choosing, true);
    await t.tap(find.text(name).last);
    await p.run(0.7);
    if (sim.phase == Phase.choosing) expect(find.text('Abood is choosing'), findsWidgets);
    f.frozen = false;
    expect(await p.run(8, until: () => sim.phase == Phase.running), true);
    expect(sim.power(chosen), 1);
    f.close();
    p.app.leaveRun();
    await p.run(0.5);
    await p.close();
  });

  testWidgets('the friend is gone for a while, and comes back', (t) async {
    final (p, rooms) = await open(t, bot: 0.9);
    final f = await begin(p, rooms, skill: 0.9), mine = p.app.meeting!.play!;
    await p.run(12);
    // a boss may say his name in the same moment: so everything that was said, not what stands there now
    final said = <String>[];
    p.game.banner.addListener(() => said.add(p.game.banner.value!.text));
    rooms.cut('friend');
    expect(await p.run(8, until: () => find.text('Waiting for Abood').evaluate().isNotEmpty), true);
    expect(await p.run(teamPatience, until: () => mine.alone), true);
    final at = mine.now.tick;
    await p.run(1);
    expect(said, contains('Abood is offline'));
    await p.run(3);
    expect(mine.now.tick, greaterThan(at + 700), reason: 'he goes on alone');
    rooms.mend('friend');
    expect(await p.run(12, until: () => !mine.alone), true);
    await p.run(1);
    expect(said, contains('Abood is back!'));
    expect([f.run!.outside, f.run!.broken, mine.broken], [false, false, false]);
    f.close();
    // he has left for good: nobody waits for him. Only his own cards may take a moment
    expect(await p.run(4, until: () => mine.alone), true);
    p.app.leaveRun();
    await p.run(0.5);
    await p.close();
  });

  testWidgets('his own connection breaks: he is told, and is back in the run after it', (t) async {
    final (p, rooms) = await open(t, bot: 0.9);
    final f = await begin(p, rooms, skill: 0.9), mine = p.app.meeting!.play!;
    await p.run(10);
    rooms.cut('me');
    expect(await p.run(8, until: () => find.text('No connection. Trying again').evaluate().isNotEmpty), true);
    expect(await p.run(teamPatience, until: () => f.run!.alone), true);
    await p.run(3);
    rooms.mend('me');
    expect(await p.run(14, until: () => mine.now.fighters[1].gone == 0 && f.run!.now.fighters[0].gone == 1 && !mine.outside), true);
    await p.run(3);
    expect((mine.now.tick - f.run!.now.tick).abs(), lessThan(400));
    expect([mine.broken, f.run!.broken], [false, false]);
    f.close();
    p.app.leaveRun();
    await p.run(0.5);
    await p.close();
  });

  testWidgets('pause: the friend waits, and is told', (t) async {
    final (p, rooms) = await open(t, bot: 0.9);
    final f = await begin(p, rooms, skill: 0.9), mine = p.app.meeting!.play!;
    await p.run(6);
    p.screen.pause();
    await p.run(4);
    expect(find.textContaining('Abood is waiting for you'), findsWidgets);
    expect(find.text('Restart'), findsNothing);
    expect([f.run!.hisPause, f.run!.waiting, f.run!.alone], [true, true, false]);
    await p.run(teamPatience);
    expect(f.run!.alone, false, reason: 'a pause may last longer than a dead line');
    p.screen.resume();
    await p.run(3);
    expect([f.run!.waiting, mine.waiting], [false, false]);
    // and the other way round
    f.run!.paused = true;
    f.frozen = true;
    await p.run(4);
    expect(find.text('Abood has paused'), findsWidgets);
    f.close();
    p.app.leaveRun();
    await p.run(0.5);
    await p.close();
  });

  testWidgets('a link opens the room of the friend; a room that is gone, full or of another version says so', (t) async {
    final (p, rooms) = await open(t);
    final f = BotFriend(rooms);
    await p.run(0.5);
    expect(p.app.openInvite('come: https://v7s7.github.io/remal/#t=${f.room.code}'), true);
    await p.run(1);
    expect([p.app.meeting!.seat, f.room.mate!.name, f.room.there], [1, 'Aziz', true]);
    expect(find.text('Abood'), findsWidgets);
    final third = BotFriend(rooms, code: f.room.code);
    await p.run(0.5);
    expect(third.room.trouble, NoRoom.full);
    f.close();
    await p.run(0.5);
    expect(find.text('Abood has left'), findsWidgets);
    expect(p.app.openInvite('#t=ZZZZZZ'), true);
    await p.run(1);
    expect(p.app.meeting!.trouble, NoRoom.none);
    expect(find.textContaining('This room is gone'), findsWidgets);
    await t.tap(find.text('Close').last);
    await p.run(0.6);
    expect([p.app.together, p.app.meeting], [false, null]);
    third.close();
    await p.close();
  });

  // more of them with --dart-define=TIMES=10: every run is another road
  for (var i = 0; i < const int.fromEnvironment('TIMES', defaultValue: 1); i++) {
    testWidgets('a slow line: whatever is played again, the picture bears it ($i)', (t) async {
      final (p, rooms) = await open(t, bot: 0.8);
      final f = await begin(p, rooms, skill: 0.8), mine = p.app.meeting!.play!;
      rooms.delay = Duration(milliseconds: 40 + 35 * (i % 4));
      for (var k = 0; k < 4 && !p.game.ended; k++) {
        await p.run(60, until: () => p.game.ended);
        expect(t.takeException(), isNull, reason: 'road ${mine.seed}');
        if (k == 1) rooms.cut('friend');
        await p.run(2);
        if (k == 1) rooms.mend('friend');
      }
      expect([mine.broken, f.run!.broken, mine.returns > 0], [false, false, true], reason: 'road ${mine.seed}');
      f.close();
      p.app.leaveRun();
      await p.run(0.5);
      await p.close();
    });
  }

  testWidgets('nothing overflows at any size, and the keyboard leaves the code free', (t) async {
    for (final size in const [Size(568, 320), Size(844, 390), Size(1024, 768), Size(390, 844), Size(320, 568)]) {
      for (final lang in ['ar', 'en']) {
        final (p, rooms) = await open(t, size: size, lang: lang, name: lang == 'ar' ? 'WWWWWWWWWWWW' : '');
        final what = '$size $lang', upright = size.height > size.width;
        t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.duel);
        await p.run(0.7);
        expect(t.takeException(), isNull, reason: '$what menu');
        p.app.openTogether();
        await p.run(0.7);
        expect(t.takeException(), isNull, reason: '$what start');
        // on an upright phone the keyboard takes a bit less than the lower half
        await t.tap(find.text(p.app.s.haveCode).last);
        await p.run(0.5);
        expect(t.takeException(), isNull, reason: '$what code');
        final hint = t.getRect(find.widgetWithText(LineField, p.app.s.codeHint));
        if (upright) expect(lang == 'ar' ? hint.bottom : hint.center.dy, lessThan(size.height * 0.55), reason: '$what $hint');
        final f = await begin(p, rooms);
        expect(t.takeException(), isNull, reason: '$what run');
        p.screen.pause();
        await p.run(0.6);
        expect(t.takeException(), isNull, reason: '$what pause');
        p.screen.resume();
        // straight to the end, by a defeat that both phones play
        final play = p.app.meeting!.play!;
        await p.run(8, until: () => p.app.sim!.phase == Phase.running);
        await p.run(400, until: () {
          p.app.sim!.aim = f.run!.now.aim = 1.2;
          return p.game.ended;
        });
        expect(play.ended, true, reason: what);
        await p.run(5);
        expect(find.byType(TeamResult), findsOneWidget, reason: what);
        expect(t.takeException(), isNull, reason: '$what result');
        f.close();
        p.app.leaveRun();
        await p.run(0.5);
        await p.close();
      }
    }
  });
}
