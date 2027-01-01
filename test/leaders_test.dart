import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rimal/app/online.dart';
import 'package:rimal/app/share.dart';
import 'package:rimal/core/lands.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/ui/home_screen.dart';
import 'package:rimal/ui/land_page.dart';
import 'package:rimal/ui/leaders.dart';
import 'package:rimal/ui/pages.dart';
import 'package:rimal/ui/profile_page.dart';
import 'package:rimal/ui/sheets.dart';

import 'support/harness.dart';
import 'support/lists.dart';

/// Five from Bahrain, four from Saudi Arabia, two from Oman.
FakeLists world() => FakeLists()
  ..people = [
    for (final (i, (land, stars)) in const [('bh', 90), ('bh', 80), ('bh', 70), ('bh', 60), ('bh', 50), ('sa', 95), ('sa', 85), ('sa', 75), ('sa', 20), ('om', 40), ('om', 30)].indexed)
      FakeLists.citizen('p$i', 'Player$i', land, stars, hero: i % 7),
  ];

void main() {
  testWidgets('he looks, chooses his country once a month, and stands in its list', (t) async {
    final lists = world(), p = await Player.open(t, online: lists.call, setup: (p) => p
      ..lang = 'en'
      ..name = 'Aziz'
      ..reach(12, step: 1)
      ..grant(face: 3));
    Future<void> tap(String text) async {
      await t.tap(find.text(text).last);
      await p.run(0.5);
    }

    await tap('Leaders');
    expect(p.app.profile.ladder.id, '', reason: 'looking tells the server nothing about him');
    expect(find.text('Player5'), findsWidgets, reason: 'the first of the world on his step');
    await tap('My country');
    await tap('Choose your country');
    expect(find.byType(LandPage), findsOneWidget);
    expect(p.app.profile.land, '', reason: 'nothing is chosen for him');
    await t.tap(find.text('Arab countries').last);
    await p.run(0.3);
    await t.tap(find.bySemanticsLabel('Oman').last);
    await p.run(0.2);
    await tap('Choose');
    await p.run(0.5);
    expect((p.app.profile.land, find.byType(LandPage).evaluate().length), ('om', 0));
    final me = p.app.online!.me, sent = lists.asked.last.$2['me'] as Map;
    expect((sent['land'], sent['stars'], sent['face']), ('om', p.app.profile.starTotal, p.app.profile.face));
    // he and the two others from Oman stand on the steps
    expect(find.text('Aziz'), findsWidgets);
    expect(find.text('Player9'), findsWidgets);
    expect(p.app.online!.world!.mine!.count, 3);
    // now he has to wait before he may change it
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.land);
    await p.run(0.5);
    await t.tap(find.bySemanticsLabel('Kuwait').last);
    await p.run(0.2);
    expect(find.textContaining('You can change it in'), findsWidgets);
    await t.tap(find.text('Choose').last);
    await p.run(0.3);
    expect(p.app.profile.land, 'om');
    // kept, also after a restart
    expect(p.app.store.loadProfile()!.land, 'om');
    expect(p.app.online!.me, me);
    // and he can take himself out again, without a group or a login
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.settings);
    await p.run(0.5);
    await t.tap(find.text(p.app.s.forgetMe).last);
    await p.run(0.2);
    expect(p.app.profile.land, 'om', reason: 'asks once more');
    await t.tap(find.text(p.app.s.sure).last);
    await p.run(0.5);
    expect(lists.asked.map((a) => a.$1), contains('/v1/delete'));
    expect((p.app.profile.land, p.app.online!.takesPart, find.text(p.app.s.forgetMe).evaluate().length), ('', false, 0));
    await p.close();
  });

  testWidgets('countries, a match, a stranger, and a name he does not want to see', (t) async {
    final lists = world(), p = await Player.open(t, online: lists.call, setup: (p) => p
      ..lang = 'en'
      ..name = 'Aziz'
      ..reach(12, step: 1));
    lists.match = {'a': 'bh', 'b': 'sa', 'x': 30, 'y': 29, 'days': 4, 'best': [lists.people!.take(3).toList(), lists.people!.skip(5).take(3).toList()]};
    await p.app.online!.playFor('bh');
    final home = t.state<HomeScreenState>(find.byType(HomeScreen));
    home.show(SheetKind.leaders);
    await p.run(0.6);
    // one list from the first to the last, all of it to be seen at once, with him and what is missing to the next
    for (final (i, f) in p.app.online!.world!.mine!.best.indexed) {
      if (i < 5) expect(find.text(f.name).hitTestable(), findsWidgets, reason: '${i + 1}: ${f.name}');
    }
    final top = p.app.online!.world!.mine!;
    expect((top.at, top.count, top.next), (6, 6, ('Player4', 50 - p.app.profile.starTotal + 1)));
    expect(find.textContaining('to pass Player4'), findsWidgets);
    // his own line opens his own page
    await t.tap(find.text('Aziz').last);
    await p.run(0.5);
    expect(find.byType(ProfilePage), findsOneWidget);
    home.back();
    await p.run(0.4);
    await t.tap(find.text('Countries').last);
    await p.run(0.4);
    expect(p.app.online!.world!.lands.map((l) => l.$1), ['sa', 'bh'], reason: 'two players are no country yet');
    expect([find.text('Saudi Arabia').hitTestable().evaluate().length, find.text('Bahrain').hitTestable().evaluate().length], everyElement(greaterThan(0)), reason: 'both stand in the list, from the first on');
    await t.tap(find.text('Bahrain against Saudi Arabia').last);
    await p.run(0.5);
    expect(find.byType(MatchPage), findsOneWidget);
    expect(find.text('Ends in 4 days'), findsWidgets);
    home.back();
    await p.run(0.4);
    expect(find.text('Average stars of the 20 best players of each country').hitTestable(), findsWidgets, reason: 'back to the same list');
    await t.tap(find.text('World').last);
    await p.run(0.4);
    await t.tap(find.text('Player5').last);
    await p.run(0.5);
    expect(find.byType(OtherPage), findsOneWidget);
    expect(find.text('Challenge'), findsNothing, reason: 'a stranger has no duel button');
    await t.tap(find.text('Report').last);
    await p.run(0.3);
    expect(p.app.profile.hidden, isEmpty, reason: 'asks once more');
    await t.tap(find.text(p.app.s.reportSure).last);
    await p.run(0.5);
    final (path, body) = lists.asked.last;
    expect((path, body['who'], body['why']), ('/v1/report', 'p5', 'name'));
    expect([p.app.profile.hidden, p.app.store.loadProfile()!.hidden], [['p5'], ['p5']]);
    home.back();
    await p.run(0.4);
    expect(find.text('Player5'), findsNothing);
    await p.close();
  });

  testWidgets('the same lists by the furthest metres on the Endless Road', (t) async {
    final lists = world();
    for (final (i, f) in lists.people!.indexed) {
      f['road'] = i == 3 ? 0 : 300 + 100 * i;
    }
    lists.group('ABCD23', 'Friday', [FakeLists.friend('a', 'Abood', stars: 58, road: 700), FakeLists.friend('b', 'Saud', stars: 7, road: 1900), FakeLists.friend('c', 'Bader', stars: 3)]);
    final p = await Player.open(t, online: lists.call, setup: (p) => p
      ..lang = 'en'
      ..name = 'Aziz'
      ..reach(12, step: 1)
      ..road = 850);
    Future<void> tap(String text) async {
      await t.tap(find.text(text).last);
      await p.run(0.4);
    }

    await p.app.online!.playFor('bh');
    await p.app.online!.join('ABCD23');
    final home = t.state<HomeScreenState>(find.byType(HomeScreen))..show(SheetKind.leaders);
    await p.run(0.6);
    expect(find.text('850 m'), findsNothing, reason: 'it opens with the stars, as always');
    final road = p.app.s.roadShort;
    await tap(road);
    expect([find.text('850 m').evaluate().length, find.text('700 m').evaluate().length], everyElement(greaterThan(0)), reason: 'he and Player4');
    expect(find.text('Player3'), findsNothing, reason: 'has never walked it');
    expect(find.text('You are first. Keep your place!'), findsWidgets);
    await tap('World');
    expect(p.app.online!.world!.roads!.all.next, ('Player6', 51));
    expect(find.textContaining('51 m to pass Player6'), findsWidgets);
    await tap('My friends');
    expect(t.getTopLeft(find.text('Saud').last).dy, lessThan(t.getTopLeft(find.text('Aziz').last).dy));
    expect([find.text('Bader').evaluate().length, find.text('0 m').evaluate().length], [1, 0], reason: 'a friend who has never walked it');
    await tap(p.app.s.starsLabel);
    expect(t.getTopLeft(find.text('Saud').last).dy, greaterThan(t.getTopLeft(find.text('Aziz').last).dy), reason: 'by stars he is the last');
    await tap('Countries');
    expect(find.text(road).hitTestable(), findsNothing, reason: 'countries have only stars');
    while (home.back()) {}

    // a server from before: no second list, and the stars as ever
    lists.roads = false;
    await p.app.online!.sync(now: true);
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.leaders);
    await p.run(0.6);
    await tap('World');
    expect([p.app.online!.world!.roads, find.text(road).hitTestable().evaluate().length], [null, 0]);
    expect(find.text('Player5'), findsWidgets);
    await p.close();
  });

  testWidgets('a server without the lists of the world: only his friends', (t) async {
    final lists = FakeLists()..group('ABCD23', 'Friday', [FakeLists.friend('a', 'Abood', stars: 58), FakeLists.friend('b', 'Saud', stars: 70)]);
    final p = await Player.open(t, online: lists.call, setup: (p) => p
      ..lang = 'en'
      ..name = 'Aziz');
    await p.app.online!.join('ABCD23');
    await t.tap(find.text('Leaders').last);
    await p.run(0.6);
    expect(find.text('Countries'), findsNothing);
    expect([for (final f in p.app.online!.friends) f.name], ['Saud', 'Abood', 'Aziz']);
    expect(find.text('Week and month'), findsWidgets);
    t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.settings);
    await p.run(0.5);
    expect(find.text('My country'), findsNothing);
    await p.close();
  });

  testWidgets('a server that does not know the question: no trouble, only his friends', (t) async {
    final p = await Player.open(t, online: (app) => Online(profile: app.profile, store: app.store, today: () => app.today, address: 'http://old', client: MockClient((_) async => http.Response('{"error":"key"}', 401))), setup: (p) => p.lang = 'en');
    await t.tap(find.text('Leaders').last);
    await p.run(0.6);
    expect((p.app.online!.trouble, p.app.online!.world, find.text('Countries').evaluate().length), (null, null, 0));
    await p.close();
  });

  testWidgets('who only looks can hide a name, and the server hears nothing', (t) async {
    final lists = world(), p = await Player.open(t, online: lists.call, setup: (p) => p.lang = 'en');
    await t.tap(find.text('Leaders').last);
    await p.run(0.6);
    await t.tap(find.text('Player5').last);
    await p.run(0.5);
    await t.tap(find.text('Report').last);
    await p.run(0.3);
    await t.tap(find.text(p.app.s.reportSure).last);
    await p.run(0.5);
    expect(find.text('Hidden on this phone'), findsOneWidget);
    expect(find.text('Player5'), findsNothing);
    expect(lists.asked.map((a) => a.$1), isNot(contains('/v1/report')));
    await p.close();
  });

  test('every country has its flag, once, with a name in both languages', () {
    expect(landOf.length, lands.length);
    expect(lands.take(arabLands).map((l) => l.code), containsAll(['bh', 'sa', 'kw', 'ae', 'qa', 'om', 'ps']));
    for (final l in lands) {
      expect(l.ar.trim(), isNotEmpty);
      expect(l.en.trim(), isNotEmpty);
    }
  });

  testWidgets('every flag can be loaded', (t) async {
    final p = await Player.open(t, setup: (p) => p.lang = 'en');
    await t.runAsync(() async {
      for (final l in lands) {
        await precacheImage(Flag.picture(l.code), Player.key.currentContext!, onError: (e, _) => fail('${l.code}: $e'));
      }
    });
    await p.close();
  });

  test('a country stays for thirty days, and a new phone knows it', () {
    final p = Profile(seed: 1)..chooseLand('bh', 100);
    expect([p.landWait(100), p.landWait(129), p.landWait(130)], [30, 1, 0]);
    final again = Profile.fromJson(p.toJson());
    expect((again.land, again.landWait(110)), ('bh', 20));
    // a phone whose clock was once ahead does not lock it; the server counts too
    expect(p.landWait(40), 0);
  });

  test('the links in the settings', () {
    expect(Uri.parse(privacyLink).host, 'v7s7.github.io');
    expect(Uri.parse(mailLink).scheme, 'mailto');
  });
}
