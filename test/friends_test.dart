import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/app.dart';
import 'package:rimal/app/online.dart';
import 'package:rimal/app/sfx.dart';
import 'package:rimal/app/share.dart';
import 'package:rimal/app/store.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/ladder.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/ui/duel.dart';
import 'package:rimal/ui/friends.dart';
import 'package:rimal/ui/home_screen.dart';
import 'package:rimal/ui/medal.dart';
import 'package:rimal/ui/profile_page.dart';
import 'package:rimal/ui/sheets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';
import 'support/lists.dart';

/// The day of the tests, see [Player.open].
final int today = dayNumber(DateTime(2026, 12, 24));

String runCode(DuelRun r) => DuelRun(seed: r.seed, name: 'x', hero: 3, outfit: 1, picks: r.picks, aims: r.aims).code;

/// A phone that lets the game copy a link.
void phone(WidgetTester t) {
  final m = t.binding.defaultBinaryMessenger;
  m.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  addTearDown(() => m.setMockMethodCallHandler(SystemChannels.platform, null));
}

void main() {
  testWidgets('without a server nothing of the lists is there', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en');
    await t.tap(find.text('Duel a friend').last);
    await p.run(0.6);
    expect(find.byType(FriendsSheet), findsNothing);
    expect(p.app.openInvite('$gameLink#g=ABCD23'), isFalse);
    p.app.newRun(seed: 4);
    await p.run(0.5);
    expect(p.app.profile.ladder.id, '');
    await p.close();
  });

  testWidgets('add a friend: one button, his name, and the link goes out', (t) async {
    phone(t);
    final lists = FakeLists(), sent = <String>[];
    final p = await Player.open(t, setup: (p) => p.lang = 'en', online: lists.call, share: (_, text, _) async => sent.add(text));
    await t.tap(find.text('Leaders').last);
    await p.run(0.8);
    // he looks at the lists of the world, and says nothing about himself
    expect([for (final (path, body) in lists.asked) (path, body.length)], [('/v1/world', 0)]);
    expect(p.app.profile.ladder.id, '', reason: 'who is in no group is not on the server either');
    await t.tap(find.text('Add a friend').last);
    await p.run(0.8);
    await t.enterText(find.byKey(const ValueKey('name')), 'Aziz');
    await t.tap(find.text('Next').last);
    await p.run(0.8);
    expect(p.app.online!.group!.name, 'Team Aziz', reason: 'his list is there by itself');
    expect(sent, hasLength(1), reason: 'and the sheet of the phone opens at once');
    expect(groupIn(sent.single), p.app.online!.group!.code);
    expect(find.text(p.app.s.linkCopied), findsWidgets);
    // once more: the same list, no second one
    await t.tap(find.text('Add a friend').last);
    await p.run(0.6);
    expect(sent, hasLength(2));
    expect(p.app.online!.groups, hasLength(1));
    // from the tab where two play, too
    await t.tap(find.text('1 against 1').last);
    await p.run(0.4);
    await t.tap(find.text('Add a friend').last);
    await p.run(0.6);
    expect(sent, hasLength(3));
    expect(find.text('Team Aziz'), findsWidgets);
    await p.close();
  });

  testWidgets('add a friend without a connection: it says why, and nothing is sent', (t) async {
    phone(t);
    final lists = FakeLists()..down = true, sent = <String>[];
    final p = await Player.open(
        t,
        setup: (p) => p
          ..lang = 'en'
          ..name = 'Aziz',
        online: lists.call,
        share: (_, text, _) async => sent.add(text));
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.friends, add: true);
    await p.run(1.5);
    expect(sent, isEmpty);
    expect(find.text('No connection. Check your internet.'), findsWidgets);
    lists.down = false;
    await t.tap(find.text('Add a friend').last);
    await p.run(0.8);
    expect(sent, hasLength(1));
    await p.close();
  });

  testWidgets('a new group: its own name, the link for his friends, and out again', (t) async {
    phone(t);
    final lists = FakeLists();
    String? words;
    final p = await Player.open(t, setup: (p) => p.lang = 'en', online: lists.call, share: (_, text, _) async => words = text);
    await t.tap(find.text('Leaders').last);
    await p.run(0.8);
    await t.tap(find.text('Add a friend').last);
    await p.run(0.8);
    await t.tap(find.text('Next').last);
    await p.run(0.3);
    expect(p.app.online!.groups, isEmpty, reason: 'no name yet');
    await t.enterText(find.byType(EditableText), 'Aziz');
    await t.tap(find.text('Next').last);
    await p.run(0.8);
    await t.tap(find.bySemanticsLabel('Settings').last);
    await p.run(0.3);
    await t.tap(find.text('New group').last);
    await p.run(0.3);
    await t.enterText(find.byType(EditableText), 'Friday');
    await t.tap(find.text('Create').last);
    await p.run(0.6);
    expect(p.app.online!.group!.name, 'Friday');
    expect(find.textContaining('Nobody else is here yet'), findsWidgets);
    await t.tap(find.text('Add a friend').last);
    await p.run(0.4);
    expect(words, contains('Friday'));
    expect(groupIn(words!), p.app.online!.group!.code);
    // the secret goes in the header only
    expect('${lists.asked}', isNot(contains(p.app.profile.ladder.key)));
    // out again
    await t.tap(find.bySemanticsLabel('Settings').last);
    await p.run(0.3);
    await t.tap(find.text('Leave this group').last);
    await p.run(0.3);
    expect(p.app.online!.groups, hasLength(2), reason: 'asks once more');
    await t.tap(find.text('Sure? Tap again').last);
    await p.run(0.5);
    expect(p.app.online!.groups.single.name, 'Team Aziz');
    await t.tap(find.bySemanticsLabel('Settings').last);
    await p.run(0.3);
    await t.tap(find.text('Leave this group').last);
    await p.run(0.3);
    await t.tap(find.text('Sure? Tap again').last);
    await p.run(0.5);
    expect(p.app.online!.groups, isEmpty);
    expect(find.text('Compete with friends'), findsWidgets);
    await p.close();
  });

  testWidgets('a link to a group: who asks, join, and the list is there', (t) async {
    final lists = FakeLists()..group('ABCD23', 'Friday', [FakeLists.friend('a', 'Abood', face: 5, today: 900, week: 2400, metres: 500, medals: [2, 1, 0], road: 2310, stars: 58, wins: 7), FakeLists.friend('b', 'Saud', week: 1100)]);
    final p = await Player.open(t, online: lists.call, setup: (p) {
      p.lang = 'en';
      p.wins[0] = 1;
    });
    expect(p.app.openInvite('Join us ${groupLink('ABCD23')}'), isTrue);
    await p.run(0.6);
    expect(find.text('Abood invites you to a group'), findsWidgets);
    expect(find.text('2 players'), findsWidgets);
    expect(p.app.profile.ladder.id, '', reason: 'looking leaves nothing behind');
    await t.tap(find.text('Join').last);
    await p.run(0.4);
    expect(p.app.online!.groups, isEmpty, reason: 'he has no name yet');
    await t.enterText(find.byType(EditableText), 'Aziz');
    await t.tap(find.text('Join').last);
    await p.run(1);
    expect(p.app.groupInvite, isNull);
    expect(find.byType(FriendsSheet), findsOneWidget);
    expect(find.text('Abood'), findsWidgets);
    expect(find.text('1101 points to pass Saud'), findsWidgets);
    await t.tap(find.text('Month').last);
    await p.run(0.4);
    expect(find.text('501 m to pass Abood'), findsWidgets);
    // a tap on a friend shows what he has reached
    await t.tap(find.text('Abood').last);
    await p.run(0.4);
    expect(find.text('2310 m'), findsWidgets);
    expect(find.text('58'), findsWidgets);
    expect([for (final m in t.widgetList<Medal>(find.descendant(of: find.byType(OtherPage), matching: find.byType(Medal)))) m.count], [2, 1, 0]);
    expect(t.widgetList<Avatar>(find.descendant(of: find.byType(OtherPage), matching: find.byType(Avatar))).first.face, 5, reason: 'the picture he chose');
    // a server from before the pictures says nothing about them, and a newer game may have more
    expect([for (final n in [null, -1, 7, 40]) Ranked(FakeLists.friend('x', 'X', face: n)).face], [0, 0, 7, 0]);
    await t.tap(find.bySemanticsLabel('Back').last);
    await p.run(0.4);
    expect(find.text('Add a friend').hitTestable(), findsWidgets);
    await p.close();
  });

  testWidgets('a group that is gone, and no internet', (t) async {
    final lists = FakeLists();
    final p = await Player.open(t, online: lists.call, setup: (p) => p.lang = 'en');
    p.app.openInvite(groupLink('ABCD23'));
    await p.run(0.6);
    expect(find.text('This group does not exist any more'), findsWidgets);
    lists.down = true;
    await t.tap(find.text('Try again').last);
    await p.run(0.4);
    expect(find.text('No connection. Check your internet.'), findsWidgets);
    lists.down = false;
    lists.group('ABCD23', 'Friday', [FakeLists.friend('a', 'Abood')]);
    await t.tap(find.text('Try again').last);
    await p.run(0.4);
    expect(find.text('Abood invites you to a group'), findsWidgets);
    t.state<HomeScreenState>(find.byType(HomeScreen)).back();
    await p.run(0.4);
    expect(p.app.groupInvite, isNull);
    await p.close();
  });

  testWidgets('the road of the day: his friend walks along, the points reach the list', (t) async {
    final theirs = playDuel(0, daySeed(today)), lists = FakeLists()..group('ABCD23', 'Friday', [FakeLists.friend('a', 'Abood', hero: 3, today: theirs.points, week: 2000)]);
    lists.runs['a'] = lists.runs['b'] = runCode(theirs);
    final p = await Player.open(t, bot: 1, online: lists.call, setup: (p) {
      p.lang = 'en';
      p.name = 'Aziz';
    });
    await p.app.online!.join('ABCD23');
    await t.tap(find.text('Leaders').last);
    await p.run(0.6);
    await t.tap(find.text('Week and month').last);
    await p.run(1);
    await t.tap(find.text('Try 1 of 3').last);
    await p.run(1);
    final sim = p.app.sim!, d = p.app.duel!;
    expect([sim.seed, d.attempt, d.day, d.rival!.run.name, d.self], [daySeed(today), 1, today, 'Abood', false]);
    await p.run(100, until: () => p.game.ended);
    await p.run(5);
    expect(find.byType(DayResult), findsOneWidget);
    expect(sim.points, greaterThan(theirs.points));
    expect(find.text('YOUR BEST TODAY!'), findsWidgets);
    expect(find.text('You beat Abood today!'), findsWidgets);
    final sent = lists.asked.lastWhere((a) => (a.$2['days'] as List?)?.isNotEmpty ?? false).$2['days'] as List;
    expect([sent.single['day'], sent.single['points']], [today, sim.points]);
    // what is sent is worth exactly what the screen showed
    expect(DuelRun.read(sent.single['run'] as String)!.points, sim.points);
    expect(p.app.online!.group!.ranked(Board.week).last.$2.week, sim.points);
    expect([p.app.profile.duelsPlayed, p.app.profile.ladder.unsent], [0, false]);

    // somebody passed him meanwhile: his run is there when he comes home
    (lists.groups['ABCD23']!['members'] as List).add(FakeLists.friend('b', 'Saud', today: sim.points + 50, week: 9000));
    await p.app.online!.sync(now: true);
    await p.app.online!.fetchAhead();
    expect([p.app.online!.ahead!.name, p.app.online!.runOf(p.app.online!.ahead!)?.name], ['Saud', 'Saud']);
    (lists.groups['ABCD23']!['members'] as List).removeLast();
    await p.app.online!.sync(now: true);
    await p.run(0.2);

    // the second try: nobody is ahead, so he walks beside himself
    await t.tap(find.text('Try 2 of 3').last);
    await p.run(1);
    expect([p.app.duel!.attempt, p.app.duel!.self, p.app.duel!.rival!.run.points], [2, true, sim.points]);
    await p.run(3);
    await t.tap(find.bySemanticsLabel('Paused').first);
    await p.run(0.5);
    expect(find.textContaining('Try 2 of 3 counts'), findsWidgets);
    await t.tap(find.text('Home').last);
    await p.run(1);
    expect(p.app.saved, isNull);
    expect([p.app.profile.ladder.triesLeft(today), p.app.profile.ladder.pointsOn(today)], [1, sim.points], reason: 'leaving uses the try and brings nothing');
    await p.close();
  });

  testWidgets('when the tries are used he can only practise, and that counts nothing', (t) async {
    final lists = FakeLists()..group('ABCD23', 'Friday', [FakeLists.friend('a', 'Abood')]);
    final p = await Player.open(t, bot: 1, online: lists.call, setup: (p) {
      p.lang = 'en';
      p.ladder
        ..begin(today)
        ..begin(today)
        ..begin(today);
    });
    await p.app.online!.join('ABCD23');
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.friends);
    await p.run(0.8);
    expect(find.text('No tries left. A new road tomorrow'), findsWidgets);
    expect(find.textContaining('of 3'), findsNothing);
    await t.tap(find.text('Practice').last);
    await p.run(1);
    expect([p.app.duel!.attempt, p.app.duel!.rival], [0, null]);
    await p.run(100, until: () => p.game.ended);
    await p.run(5);
    expect(p.app.sim!.points, greaterThan(0));
    expect(p.app.profile.ladder.pointsOn(today), 0);
    expect(find.text('Practice'), findsWidgets);
    await p.close();
  });

  // ---- without a screen ----

  Future<App> open(FakeLists lists, {Profile? profile, Map<String, Object>? saved, DateTime? now}) async {
    SharedPreferences.setMockInitialValues(saved ?? {});
    final store = Store(await SharedPreferences.getInstance());
    return App(store: store, profile: profile ?? store.loadProfile() ?? (Profile(seed: 3)..name = 'Aziz'), sfx: Sfx(available: false), clock: () => now ?? DateTime(2026, 12, 24), online: lists.call);
  }

  test('without internet the last list stays, and his points go out later', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final lists = FakeLists()..group('ABCD23', 'Friday', [FakeLists.friend('a', 'Abood', week: 900)]);
    final app = await open(lists);
    await app.online!.join('ABCD23');
    lists.down = true;
    app.profile.ladder
      ..record(today, 700, 'r' * 40)
      ..walked(today, 420);
    await app.online!.sync(now: true);
    expect([app.online!.trouble, app.online!.groups.length, app.profile.ladder.unsent], [Trouble.offline, 1, true]);
    await app.store.saveProfile(app.profile);
    // the game was closed and is opened again, still without internet
    final prefs = await SharedPreferences.getInstance(), later = await open(lists, saved: {for (final k in prefs.getKeys()) k: prefs.get(k)!});
    expect(later.online!.group!.friends.map((f) => f.name), ['Abood', 'Aziz']);
    lists.down = false;
    await later.online!.sync(now: true);
    final me = later.online!.group!.friends.last;
    expect([me.today, me.metres, later.profile.ladder.unsent, later.online!.trouble], [700, 420, false, null]);
  });

  test('a group is made once, also when the answer was lost', () async {
    final lists = FakeLists(), app = await open(lists), o = app.online!;
    lists.mute = true;
    expect([await o.make('Friday'), o.trouble], [false, Trouble.offline]);
    expect([await o.make('Friday'), lists.groups.length], [false, 1], reason: 'he presses again, still in the lift');
    lists.mute = false;
    expect([await o.make('Friday'), lists.groups.length, o.group!.name], [true, 1, 'Friday']);
    // another one is another one
    expect([await o.make('Family'), lists.groups.length, o.group!.name], [true, 2, 'Family']);
  });

  test('a better run while the letter is on its way is sent too', () async {
    final lists = FakeLists()..group('ABCD23', 'Friday', []), app = await open(lists), l = app.profile.ladder;
    await app.online!.join('ABCD23');
    l.record(today, 300, 'r' * 40);
    final first = app.online!.sync(now: true);
    l.record(today, 500, 's' * 40);
    await app.online!.sync(now: true);
    await first;
    expect([l.unsent, app.online!.group!.friends.single.today], [false, 500]);
  });

  test('the Endless Road counts for the month, other runs do not', () async {
    final lists = FakeLists()..group('ABCD23', 'Friday', []), app = await open(lists), p = app.profile;
    await app.online!.join('ABCD23');
    p.wins[0] = 1;
    p.endless = true;
    app.newRun(seed: 5);
    final sim = app.sim!, bot = Bot(1, 5);
    while (sim.phase != Phase.lost && sim.time < 40) {
      bot.play(sim, 1 / 60);
      sim.step(1 / 60);
    }
    app.leaveRun();
    expect(p.ladder.metres, 0, reason: 'it goes on later');
    app.newRun(seed: 6);
    expect(p.ladder.metres, sim.metres, reason: 'a new run ends the old one');
    app.newDaily();
    final daily = app.sim!;
    while (daily.phase != Phase.lost && daily.time < 90) {
      bot.play(daily, 1 / 60);
      daily.step(1 / 60);
    }
    app.finishRunAfter(() {});
    expect(p.ladder.metres, sim.metres);
  });

  test('his data can be taken off the server', () async {
    final lists = FakeLists()..group('ABCD23', 'Friday', [FakeLists.friend('a', 'Abood')]), app = await open(lists);
    await app.online!.join('ABCD23');
    final id = app.profile.ladder.id;
    expect(await app.online!.forget(), isTrue);
    expect([app.profile.ladder.id, app.online!.groups, app.store.loadLists()], ['', isEmpty, null]);
    expect('${lists.groups}', isNot(contains(id)));
  });

  test('an answer nobody understands changes nothing', () async {
    final lists = FakeLists()..group('ABCD23', 'Friday', [FakeLists.friend('a', 'Abood', hero: 77, outfit: 9, frame: 50)]), app = await open(lists);
    await app.online!.join('ABCD23');
    final f = app.online!.group!.friends.first;
    expect([f.hero, f.outfit, f.frame], [0, 0, 0], reason: 'a hero of a newer game');
    lists.refuse = 'old';
    await app.online!.sync(now: true);
    expect([app.online!.trouble, app.online!.groups.length], [Trouble.old, 1]);
  });

  test('links', () {
    expect(groupIn(groupLink('ABCD23')), 'ABCD23');
    expect(groupIn('https://x/#g=ABCD2'), isNull);
    expect(groupIn('https://x/#g=ABCD234'), isNull);
    expect(DuelRun.read(groupLink('ABCD23')), isNull);
  });
}
