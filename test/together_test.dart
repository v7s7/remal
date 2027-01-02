import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/app.dart';
import 'package:rimal/app/online.dart';
import 'package:rimal/app/together.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/core/team.dart';
import 'package:rimal/ui/duel.dart' show DuelResult, LineField;
import 'package:rimal/ui/home_screen.dart';
import 'package:rimal/ui/sheets.dart';
import 'package:rimal/ui/together_page.dart';

import 'duel_app_test.dart' show Clip;
import 'support/harness.dart';
import 'support/rooms.dart';

/// The real app, and a friend with the same code behind a server in the test.
Future<(Player, Rooms)> open(WidgetTester t, {double? bot, String lang = 'en', String name = 'Aziz', Size size = const Size(844, 390), void Function(String)? sent, void Function(Profile)? setup, Online Function(App)? online}) async {
  final rooms = Rooms();
  Meeting.clock = () => t.binding.clock.now().microsecondsSinceEpoch / 1e6;
  final p = await Player.open(t, bot: bot, size: size, ratio: size.width == 844 ? 1.5 : 1, dial: rooms.dial('me'), online: online, share: (_, text, _) async => sent?.call(text), setup: (p) {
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
    expect(find.textContaining('Waiting for your friend'), findsWidgets);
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
    final sim = p.app.sim!, mine = p.app.meeting!.team!;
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
    expect(f.team.sure.print, mine.sure.print, reason: 'the same run on both phones');
    expect(find.byType(TeamResult), findsOneWidget);
    expect(find.text('${sim.metres} m'), findsWidgets);
    expect(p.app.profile.pairs, {'abcdefabcdef': sim.metres});
    expect([p.app.profile.road, p.app.profile.stars.every((s) => s == 0)], [0, true], reason: 'nothing for his own road');
    // the road pays nothing, but playing with a friend does, the first time of a day double
    expect(p.app.profile.onlineOn(p.app.today), sim.time >= onlineLeast ? 1 : 0);
    expect(find.text(sim.time >= onlineLeast ? 'First online game today' : 'The online prize needs 30 seconds of play'), findsOneWidget);

    // once more
    await t.tap(find.text('Once more').last);
    await p.run(1);
    expect([p.app.sim, p.app.meeting!.ready], [null, true]);
    f.room.setReady(true);
    expect(await p.run(3, until: () => p.app.sim != null), true);
    expect([p.app.sim!.seed == sim.seed, p.app.sim!.loadout.bestRoad], [false, sim.metres]);
    // he leaves the run and is back in the same room, and his friend sees him there
    p.app.leaveRun();
    await p.run(1);
    expect([p.app.sim, p.app.inRoom, p.app.meeting!.code, f.room.left, f.room.there], [null, true, code, false, true]);
    await t.tap(find.text('Close room').last);
    await p.run(1);
    expect([p.app.meeting, f.room.left], [null, true]);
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
    final f = await begin(p, rooms, skill: 0.9), mine = p.app.meeting!.team!;
    await p.run(12);
    // a boss may say his name in the same moment: so everything that was said, not what stands there now
    final said = <String>[];
    p.game.banner.addListener(() => said.add(p.game.banner.value!.text));
    rooms.cut('friend');
    expect(await p.run(8, until: () => find.text('We cannot hear Abood').evaluate().isNotEmpty), true);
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
    expect([f.team.outside, f.team.broken, mine.broken], [false, false, false]);
    f.close();
    // he has left for good: nobody waits for him. Only his own cards may take a moment
    expect(await p.run(4, until: () => mine.alone), true);
    p.app.leaveRun();
    await p.run(0.5);
    await p.close();
  });

  testWidgets('his own connection breaks: he is told, and is back in the run after it', (t) async {
    final (p, rooms) = await open(t, bot: 0.9);
    final f = await begin(p, rooms, skill: 0.9), mine = p.app.meeting!.team!;
    await p.run(10);
    rooms.cut('me');
    expect(await p.run(8, until: () => find.text('No connection. Trying again').evaluate().isNotEmpty), true);
    expect(await p.run(teamPatience, until: () => f.run!.alone), true);
    await p.run(3);
    rooms.mend('me');
    expect(await p.run(14, until: () => mine.now.fighters[1].gone == 0 && f.team.now.fighters[0].gone == 1 && !mine.outside), true);
    await p.run(3);
    expect((mine.now.tick - f.run!.now.tick).abs(), lessThan(400));
    expect([mine.broken, f.team.broken], [false, false]);
    f.close();
    p.app.leaveRun();
    await p.run(0.5);
    await p.close();
  });

  testWidgets('pause: the friend waits, and is told', (t) async {
    final (p, rooms) = await open(t, bot: 0.9);
    final f = await begin(p, rooms, skill: 0.9), mine = p.app.meeting!.team!;
    // the road is another one every time: soon enough that nobody can be choosing a power in the pause
    await p.run(3);
    p.screen.pause();
    await p.run(4);
    expect(find.textContaining('Abood is waiting for you. After a minute'), findsWidgets);
    expect(find.text('Restart'), findsNothing);
    expect([f.run!.hisPause, f.team.waiting, f.run!.alone], [true, true, false]);
    await p.run(teamPatience);
    expect(f.run!.alone, false, reason: 'a pause may last longer than a dead line');
    p.screen.resume();
    await p.run(3);
    expect([f.team.waiting, mine.waiting], [false, false]);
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
    // four chairs, and nobody more
    final more = [for (final n in ['three', 'four', 'five']) BotFriend(rooms, code: f.room.code, name: n, id: '${n}aaaaaaaaaaaa'.substring(0, 12), dial: rooms.dial(n))];
    await p.run(0.5);
    expect([for (final m in more) m.room.trouble], [null, null, NoRoom.full]);
    expect([f.room.count, p.app.meeting!.count], [4, 4]);
    for (final m in more) {
      m.close();
    }
    f.close();
    await p.run(0.5);
    expect(find.text('Abood has left'), findsWidgets);
    expect(p.app.openInvite('#t=ZZZZZZ'), true);
    await p.run(1);
    expect(p.app.meeting!.trouble, NoRoom.none);
    expect(find.textContaining('This room is gone'), findsWidgets);
    await t.tap(find.text('Close').last);
    await p.run(0.6);
    expect([p.app.together, p.app.meeting], [true, null], reason: 'he can make a room of his own at once');
    await p.close();
  });

  testWidgets('the room stays: he looks at his gear, the friend comes, and one tap brings him back', (t) async {
    final (p, rooms) = await open(t, setup: (p) => p
      ..reach(6)
      ..gold = 50000);
    p.app.meet();
    await p.run(1);
    final room = p.app.meeting!, code = room.code!;
    await t.tap(find.text('My gear').last);
    await p.run(0.8);
    expect([p.app.together, identical(p.app.meeting, room), room.count], [false, true, 1]);
    expect(find.text('1 of 2'), findsWidgets, reason: 'above the page');
    final f = BotFriend(rooms, code: code);
    await p.run(1);
    expect(find.text('2 of 2'), findsWidgets);
    // what he puts on now is what his friend sees
    p.app.profile.buy(Upgrade.weapon);
    p.app.changed();
    await p.run(0.5);
    expect(f.room.mate!.weapon, p.app.profile.level(Upgrade.weapon));
    // to Home and to a road of his own, and the friend says that he is ready
    p.app.profile.endless = false;
    p.app.newRun();
    await p.run(1);
    f.room.setReady(true);
    await p.run(0.5);
    expect(find.text('Abood is ready and waits for you'), findsWidgets);
    expect(p.app.sharing, false);
    p.screen.pause();
    await p.run(0.6);
    await t.tap(find.text('2 of 2').last);
    await p.run(0.8);
    expect([p.app.inRoom, p.app.meeting!.code, p.app.saved != null], [true, code, true]);
    // the link of the same room changes nothing, and Back leaves it open too
    expect(p.app.openInvite('#t=$code'), true);
    expect(identical(p.app.meeting, room), true);
    t.state<HomeScreenState>(find.byType(HomeScreen)).back();
    await p.run(0.6);
    expect([p.app.inRoom, f.room.there], [false, true]);
    await t.tap(find.text('2 of 2').last);
    await p.run(0.8);
    await t.tap(find.text('Ready').last);
    expect(await p.run(3, until: () => p.app.sim != null), true);
    p.app.leaveRun();
    await p.run(0.5);
    await t.tap(find.text('Close room').last);
    await p.run(0.6);
    expect([p.app.meeting, find.text('2 of 2').evaluate().length, f.room.left], [null, 0, true]);
    f.close();
    await p.close();
  });

  testWidgets('the phone closes the game while he sends the code: he comes back into the same room, on his own chair', (t) async {
    final (p, rooms) = await open(t);
    p.app.meet();
    await p.run(1);
    final code = p.app.meeting!.code!;
    p.app.meeting!.hang();
    final again = App(store: p.app.store, profile: p.app.profile, sfx: p.app.sfx, clock: () => DateTime(2026, 12, 24), dial: rooms.dial('me'));
    await p.run(1);
    expect([again.meeting?.code, again.meeting?.seat, again.together], [code, 0, true]);
    // hours later nobody waits there any more
    final late = App(store: p.app.store, profile: p.app.profile, sfx: p.app.sfx, clock: () => DateTime(2026, 12, 24, 9), dial: rooms.dial('me'));
    expect(late.meeting, isNull);
    again.cancelRoom();
    await p.close();
  });

  testWidgets('two of one group find each other without a code, whoever is first', (t) async {
    final a = pairRoom('GROUP7', 'aaaaaaaaaaaa', 'bbbbbbbbbbbb'), b = pairRoom('GROUP7', 'bbbbbbbbbbbb', 'aaaaaaaaaaaa');
    expect([a == b, roomIn(a) == a, a == pairRoom('GROUP8', 'aaaaaaaaaaaa', 'bbbbbbbbbbbb')], [true, true, false]);
    final (p, rooms) = await open(t);
    final one = BotFriend(rooms, code: a, pair: true, id: 'aaaaaaaaaaaa'), two = BotFriend(rooms, code: b, pair: true, id: 'bbbbbbbbbbbb', dial: rooms.dial('two'));
    await p.run(1);
    expect([one.room.there, two.room.there, {one.room.seat, two.room.seat}], [true, true, {0, 1}]);
    // one gives it up and comes again
    one.close();
    await p.run(0.5);
    final back = BotFriend(rooms, code: a, pair: true, id: 'aaaaaaaaaaaa', dial: rooms.dial('three'));
    await p.run(1);
    expect(back.room.trouble ?? back.room.there, isNotNull);
    two.close();
    back.close();
    await p.close();
  });

  testWidgets('1 against 1, live: the same room, both choose it, and one of them wins', (t) async {
    final (p, rooms) = await open(t, bot: 0.8, setup: (p) => p..levels[Upgrade.weapon] = 40);
    await t.tap(find.text('My friends').last);
    await p.run(0.8);
    await t.tap(find.text('Play now').last);
    await p.run(0.8);
    expect([p.app.together, p.app.mode], [true, Play.solo]);
    await t.tap(find.text('Invite').last);
    await p.run(1);
    final f = BotFriend(rooms, code: p.app.meeting!.code, skill: 0.5);
    await p.run(1);
    expect(f.room.mode, Play.solo, reason: 'the room says what they play');
    // a tap on the other tab counts for both, and so does the one back
    await t.tap(find.text('One team').last);
    await p.run(0.5);
    expect([f.room.mode, p.app.mode], [Play.team, Play.team]);
    f.room.setMode(Play.solo);
    await p.run(0.5);
    expect(p.app.mode, Play.solo);
    f.room.setReady(true);
    await t.tap(find.text('Ready').last);
    expect(await p.run(3, until: () => p.app.sim != null), true);
    await p.run(0.5);
    final sim = p.app.sim!, mine = p.app.duel!.live!;
    expect([sim.duel, sim.loadout.weapon, f.live.now.loadout.damage], [true, isNot(40), sim.loadout.damage], reason: 'his own strength does not count here');
    // the phone of the friend stands still for a moment, so he is through later
    expect(await p.run(170, until: () => sim.time > sim.length - 5 && sim.phase == Phase.running), true);
    f.frozen = true;
    await p.run(3);
    f.frozen = false;
    expect(await p.run(10, until: () => p.game.waitsForHim), true);
    await p.run(0.5);
    expect(find.text('Abood is still playing'), findsWidgets);
    expect(await p.run(100, until: () => f.live.ended && mine.ended), true);
    await p.run(5);
    expect(find.byType(DuelResult), findsOneWidget);
    final d = p.app.duel!;
    expect([d.mine, d.theirs, d.cut], [sim.points + mine.rival!.sim.given, mine.rival!.sim.points + sim.given, false]);
    if (mine.rival!.over && f.live.rival!.over) expect([d.mine, d.theirs], [f.live.hisNow, f.live.mineNow], reason: 'both see the same result');
    // the first game of the day with a friend pays, whoever has won, and he is told
    expect([p.app.profile.onlineOn(p.app.today), find.text('First online game today').evaluate().isNotEmpty], [1, true]);
    // and once more, in the same room
    await t.tap(find.text('Once more').last);
    await p.run(0.5);
    expect([p.app.inRoom, p.app.meeting!.ready, p.app.mode], [true, true, Play.solo]);
    f.room.setReady(true);
    expect(await p.run(3, until: () => p.app.sim != null), true);
    expect(p.app.sim!.seed == sim.seed, false);
    // the friend leaves this one: it is won
    await p.run(6);
    f.room.quit();
    await p.run(0.5);
    expect(p.app.duel!.live!.left, true);
    p.app.leaveRun();
    expect(p.app.profile.onlineOn(p.app.today), 1, reason: 'who leaves gets nothing');
    f.close();
    await p.run(0.5);
    await p.close();
  });

  // more of them with --dart-define=TIMES=10: every run is another road
  for (var i = 0; i < const int.fromEnvironment('TIMES', defaultValue: 1); i++) {
    testWidgets('a slow line: whatever is played again, the picture bears it ($i)', (t) async {
      final (p, rooms) = await open(t, bot: 0.8);
      final f = await begin(p, rooms, skill: 0.8), mine = p.app.meeting!.team!;
      rooms.delay = Duration(milliseconds: 40 + 35 * (i % 4));
      // the big strikes of both are seen once each and at once, also when the moment was played again
      // (but one the friend began and ended while his line was gone is over when the word of it comes: nothing is left to see)
      final odd = <String>[];
      var unheard = 0;
      bool look() {
        final done = [for (final f in mine.now.fighters) f.strikesDone];
        if (!p.game.ended && odd.isEmpty && '$done' != '${p.game.strikesShown}' && '$done' != '${[p.game.strikesShown[0], p.game.strikesShown[1] + unheard]}') odd.add('${mine.now.time}: $done, seen ${p.game.strikesShown}, away ${mine.now.fighters[1].away}, ${mine.now.fighters.map((f) => f.blow?.kind)}, returns ${mine.returns}');
        return p.game.ended;
      }

      for (var k = 0; k < 4 && !p.game.ended; k++) {
        await p.run(60, until: look);
        expect(t.takeException(), isNull, reason: 'road ${mine.seed}');
        final before = f.team.now.fighters[1].strikesDone;
        if (k == 1) rooms.cut('friend');
        await p.run(2);
        if (k == 1) {
          rooms.mend('friend');
          unheard = f.team.now.fighters[1].strikesDone - before;
        }
      }
      expect([mine.broken, f.team.broken, mine.returns > 0], [false, false, true], reason: 'road ${mine.seed}');
      expect(odd, isEmpty, reason: 'road ${mine.seed}');
      expect(p.game.strikesShown.every((n) => n > 1), isTrue, reason: '${p.game.strikesShown}');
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
