import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/away.dart';
import 'package:rimal/app/cloud.dart';
import 'package:rimal/app/sign_in.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/ui/keep_page.dart';

import 'support/harness.dart';
import 'support/lists.dart';

/// Somebody who has come to level [level], with [gold].
Profile far(int level, int gold) => Profile(seed: 9)
  ..lang = 'en'
  ..name = 'Aziz'
  ..reach(level, step: 3)
  ..gold = gold;

/// His account already holds the progress of another phone.
void saved(FakeLists lists, Profile p, {String player = 'otherphone01'}) => lists.logins['a:aziz'] = (player: player, rev: 4, save: saveText(p));

Future<void> page(Player p) async {
  if (find.byType(KeepWindow).evaluate().isNotEmpty) await t(p, find.text(p.app.s.notNow));
  await t(p, find.bySemanticsLabel(p.app.s.profile));
  await t(p, find.text(p.app.cloud!.on ? p.app.s.kept : p.app.s.keepIt));
}

Future<void> t(Player p, Finder what) async {
  await p.t.tap(what.last);
  await p.run(0.6);
}

void main() {
  test('what goes to the server holds no secret and nothing of this phone', () {
    final p = far(12, 500)
      ..lang = 'ar'
      ..sound = false
      ..dev = true;
    p.ladder
      ..id = 'abcdefghijkl'
      ..key = 'very-secret';
    final text = saveText(p), j = jsonDecode(text) as Map<String, dynamic>;
    expect(text, isNot(contains('very-secret')));
    expect(text, isNot(contains('abcdefghijkl')));
    for (final k in ['lang', 'sound', 'vibration', 'aimLine', 'dev']) {
      expect(j.containsKey(k), isFalse, reason: k);
    }
    // on the other phone: his progress, but its own language and secret
    final here = Profile(seed: 1)..lang = 'en';
    here.ladder
      ..id = 'mnopqrstuvwx'
      ..key = 'other-secret';
    final got = readSave(text, here);
    expect((got.gold, got.starCount, got.name, got.lang, got.sound, got.dev), (500, p.starCount, 'Aziz', 'en', true, false));
    expect((got.ladder.id, got.ladder.key), ('mnopqrstuvwx', 'other-secret'));
    expect(saveText(got), text, reason: 'there and back is the same');
  });

  test('the biggest save still fits', () {
    final p = Profile(seed: 1)..reach(allLevels.length - 1, step: 10);
    for (final e in ['scorpion', 'hyena', 'kite', 'locust', 'ibex']) {
      p.felled[e] = 99999;
    }
    expect(saveText(p).length, lessThan(6000));
  });

  test('a save of a newer game is not cut down', () {
    final j = jsonDecode(saveText(far(5, 1))) as Map<String, dynamic>;
    (j['stars'] as List).addAll([1, 2, 3]);
    expect(() => readSave(jsonEncode(j), Profile(seed: 1)), throwsA(isA<NewerSave>()));
  });

  test('the web page: the question to Google and Apple asks for no name and no email', () {
    final g = Uri.parse(question(Way.google, id: 'web.apps', home: 'https://x.io/remal/', hash: 'h', state: 's')), a = question(Way.apple, id: 'game.web', home: 'https://x.io/remal/', hash: 'h', state: 's');
    expect((g.host, g.path), ('accounts.google.com', '/o/oauth2/v2/auth'));
    expect(g.queryParameters, {'client_id': 'web.apps', 'redirect_uri': 'https://x.io/remal/', 'response_type': 'id_token', 'scope': 'openid', 'prompt': 'select_account', 'state': 's', 'nonce': 'h'});
    expect(Uri.parse(a).queryParameters, {'client_id': 'game.web', 'redirect_uri': 'https://x.io/remal/', 'response_type': 'code id_token', 'response_mode': 'fragment', 'state': 's', 'nonce': 'h'});
    expect(a, contains('response_type=code%20id_token'));
  });

  test('the web page takes only the answer to its own question', () {
    final at = DateTime(2026, 12, 28, 18), kept = jsonEncode({'way': 'apple', 'nonce': 'n1', 'state': 's1', 'at': at.millisecondsSinceEpoch}), soon = at.add(const Duration(minutes: 2));
    final (way, pass) = readAnswer('#state=s1&code=c1&id_token=a.b.c', kept, soon)!;
    expect((way, pass!.token, pass.nonce, pass.code), (Way.apple, 'a.b.c', 'n1', 'c1'));
    // he tapped "Cancel" there
    expect(readAnswer('#error=user_cancelled_authorize&state=s1', kept, soon), (Way.apple, null));
    // a link that somebody has sent him, an old one, a broken one
    for (final (text, was, then) in [('#state=s2&id_token=a.b.c', kept, soon), ('#state=s1&id_token=a.b.c', null, soon), ('#state=s1&id_token=a.b.c', kept, at.add(const Duration(minutes: 16))), ('#state=s1&id_token=a.b.c', kept, at.subtract(const Duration(minutes: 1))), ('#state=s1&id_token=a.b.c', '{', soon), ('#id_token=a.b.c', kept, soon), ('#state=%', kept, soon)]) {
      expect(readAnswer(text, was, then), isNull, reason: '$text $then');
    }
  });

  test('the web page shows only what is switched on and works there', () {
    const both = {Way.google: 'g', Way.apple: 'a'}, safari = 'Mozilla/5.0 (iPhone; CPU iPhone OS 26_5 like Mac OS X) Version/26.5 Safari/604.1';
    expect(waysOnPage(appleFirst: true, agent: safari, ids: both), [Way.apple, Way.google]);
    expect(waysOnPage(appleFirst: false, agent: safari, ids: both), [Way.google, Way.apple]);
    expect(waysOnPage(appleFirst: false, agent: safari, ids: const {Way.google: 'g', Way.apple: ''}), [Way.google]);
    expect(waysOnPage(appleFirst: true, agent: '$safari Instagram 400.0', ids: both), [Way.apple], reason: 'Google lets nobody in there');
    expect(waysOnPage(appleFirst: true, agent: safari), isEmpty, reason: 'off without the ids in the build command');
  });

  for (final (what, level) in [('new here', 0), ('played here', 4)]) {
    testWidgets('back on the web page, $what: his account opens and he is signed in', (w) async {
      final lists = FakeLists();
      saved(lists, far(14, 800));
      Answer? answer = (Way.apple, const Pass('aziz', nonce: 'n'));
      final p = await Player.open(w, online: lists.call, cloud: (app) {
        app.answer = answer;
        answer = null;
        return lists.keep(app);
      }, setup: (p) {
        p.lang = 'en';
        if (level > 0) p.reach(level, step: 1);
      });
      await p.run(0.6);
      expect(lists.signed, isEmpty, reason: 'he is not asked a second time');
      if (level > 0) {
        expect(find.text(p.app.s.whichOne), findsWidgets);
        expect(p.app.next, isNull);
      } else {
        p.app = p.app.next!;
        await p.run(0.5);
        expect((p.app.profile.gold, p.app.cloud!.on), (800, true));
        expect(find.text('800'), findsWidgets);
      }
      await p.close();
    });
  }

  testWidgets('back on the web page without a letter: his account is open, and nothing has changed', (w) async {
    final lists = FakeLists();
    final p = await Player.open(w, online: lists.call, cloud: (app) => lists.keep(app..answer = (Way.google, null)), setup: (p) => p.lang = 'en');
    await p.run(0.6);
    expect(find.byType(LoginButton), findsNWidgets(2));
    expect((p.app.cloud!.on, p.app.cloud!.trouble, p.app.cloud!.busy), (false, null, false));
    expect(lists.asked, isEmpty);
    await p.close();
  });

  testWidgets('nobody is asked: without the settings nothing is there', (w) async {
    final p = await Player.open(w, online: FakeLists().call, setup: (p) => p.lang = 'en');
    expect(p.app.cloud, isNull, reason: 'a test runs on no phone that can sign in');
    await t(p, find.bySemanticsLabel(p.app.s.profile));
    expect(find.text(p.app.s.keepIt), findsNothing);
    await p.close();
  });

  testWidgets('sign in: his progress goes out, and again when he puts the phone away', (w) async {
    final lists = FakeLists(), p = await Player.open(w, online: lists.call, cloud: lists.keep, setup: (p) => p
      ..lang = 'en'
      ..gold = 70);
    expect(lists.asked, isEmpty, reason: 'who did not sign in sends nothing');
    await page(p);
    expect(find.byType(LoginButton), findsNWidgets(2));
    // he closes Apple's window: no error, nothing changed
    lists.person = null;
    await t(p, find.text(p.app.s.signWith(true)));
    expect((p.app.cloud!.on, p.app.cloud!.trouble), (false, null));
    lists.person = 'aziz';
    await t(p, find.text(p.app.s.signWith(true)));
    expect(find.text(p.app.s.keptWith(true)), findsWidgets);
    expect((jsonDecode(lists.logins['a:aziz']!.save!) as Map)['gold'], 70);
    // new gold is not sent at once, but at the latest when he leaves
    final asked = lists.asked.length;
    p.app.profile.gold = 90;
    p.app.changed();
    await p.run(1);
    expect(lists.asked.length, asked);
    w.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    w.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    w.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await p.run(0.5);
    expect((jsonDecode(lists.logins['a:aziz']!.save!) as Map)['gold'], 90);
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      w.binding.handleAppLifecycleStateChanged(s);
    }
    await p.run(0.5);
    // the secret goes in the header only
    expect('${lists.asked}', isNot(contains(p.app.profile.ladder.key)));
    await p.close();
  });

  testWidgets('a new phone: he signs in and everything is there', (w) async {
    final lists = FakeLists();
    saved(lists, far(14, 800));
    final p = await Player.open(w, online: lists.call, cloud: lists.keep, setup: (p) => p.lang = 'ar');
    await page(p);
    await t(p, find.text(p.app.s.signWith(true)));
    expect(p.app.next, isNotNull);
    p.app = p.app.next!;
    await p.run(0.5);
    final me = p.app.profile;
    expect((me.gold, me.name, me.starCount, me.lang, me.ladder.id), (800, 'Aziz', far(14, 0).starCount, 'ar', 'otherphone01'));
    expect(p.app.store.loadProfile()!.gold, 800, reason: 'also after a restart');
    expect(find.text('800'), findsWidgets);
    // he goes on with it, and it is saved
    p.app.profile.gold = 950;
    await p.app.cloud!.save();
    expect(lists.logins['a:aziz']!.rev, 5);
    expect((jsonDecode(lists.logins['a:aziz']!.save!) as Map)['gold'], 950);
    // the way into a level still works
    await t(p, find.text(p.app.s.play));
    expect(p.app.sim, isNotNull);
    await p.close();
  });

  for (final other in [true, false]) {
    testWidgets('two phones played: he sees both and takes ${other ? 'the saved one' : 'this one'}', (w) async {
      final lists = FakeLists();
      saved(lists, far(14, 800));
      final p = await Player.open(w, online: lists.call, cloud: lists.keep, setup: (p) => p
        ..lang = 'en'
        ..reach(4, step: 1)
        ..gold = 33);
      await page(p);
      await t(p, find.text(p.app.s.signWith(true)));
      expect(find.text(p.app.s.whichOne), findsWidgets);
      expect((p.app.next, p.app.profile.gold), (null, 33), reason: 'nothing changes without him');
      // he closes it: the sign on his picture stays, and nothing is sent
      await p.app.cloud!.save();
      expect(lists.logins['a:aziz']!.rev, 4);
      expect(p.app.cloud!.calls, isTrue);
      final button = find.text(p.app.s.goOnWithIt);
      await p.t.tap(other ? button.last : button.first);
      await p.run(0.3);
      expect(p.app.cloud!.other, isNotNull, reason: 'asks once more');
      await t(p, find.text(p.app.s.sure));
      if (other) {
        p.app = p.app.next!;
        expect(p.app.profile.gold, 800);
        expect(lists.logins['a:aziz']!.rev, 4);
      } else {
        expect(p.app.next, isNull);
        expect(lists.logins['a:aziz']!.rev, 5);
        expect((jsonDecode(lists.logins['a:aziz']!.save!) as Map)['gold'], 33);
      }
      expect(p.app.cloud!.other, isNull);
      await p.close();
    });
  }

  testWidgets('sign out keeps his progress, delete forgets him on the server', (w) async {
    final lists = FakeLists(), p = await Player.open(w, online: lists.call, cloud: lists.keep, setup: (p) => p
      ..lang = 'en'
      ..gold = 70);
    await page(p);
    await t(p, find.text(p.app.s.signWith(true)));
    // no internet: signing out would lose what is not saved yet
    p.app.profile.gold = 75;
    lists.down = true;
    await t(p, find.text(p.app.s.signOut));
    expect((p.app.cloud!.on, find.text(p.app.s.offline).evaluate().isNotEmpty), (true, true));
    lists.down = false;
    // nor while the server is busy: he hears when it works again
    lists.refuse = 'busy';
    await t(p, find.text(p.app.s.signOut));
    expect((p.app.cloud!.on, find.text('Many players right now. Try again in a minute').evaluate().isNotEmpty), (true, true));
    lists.refuse = null;
    expect(lists.phones.values.single, hasLength(1));
    await t(p, find.text(p.app.s.signOut));
    expect((p.app.cloud!.on, p.app.profile.gold, p.app.profile.ladder.id), (false, 75, ''));
    expect(lists.phones.values.single, isEmpty, reason: 'nobody gets in with the secret of this phone any more');
    expect((jsonDecode(lists.logins['a:aziz']!.save!) as Map)['gold'], 75);
    await t(p, find.text(p.app.s.signWith(true)));
    expect(p.app.cloud!.on, isTrue);
    await t(p, find.text(p.app.s.deleteAccount));
    expect(lists.logins, isNotEmpty, reason: 'asks once more');
    await t(p, find.text(p.app.s.sure));
    expect(lists.logins, isEmpty);
    expect(lists.asked.last.$2['apple'], 'c', reason: 'Apple hears it too');
    expect((p.app.cloud!.on, p.app.profile.gold), (false, 75));
    expect(find.byType(LoginButton), findsNWidgets(2));
    await p.close();
  });

  testWidgets('a lost phone: he signs it out from another one, and it goes on without a login', (w) async {
    final lists = FakeLists(), p = await Player.open(w, online: lists.call, cloud: lists.keep, setup: (p) => p
      ..lang = 'en'
      ..gold = 70);
    await page(p);
    await t(p, find.text(p.app.s.signWith(true)));
    final his = lists.phones.values.single, mine = p.app.profile.ladder.key;
    his.add('lost');
    await t(p, find.text(p.app.s.othersOut));
    expect(lists.phones.values.single, {mine, 'lost'}, reason: 'asks once more');
    await t(p, find.text(p.app.s.sure));
    expect(lists.phones.values.single, {mine});
    expect(p.app.cloud!.on, isTrue);
    expect(find.text('Done'), findsWidgets);
    // now it is this one that was signed out
    lists.phones.values.single.clear();
    p.app.profile.gold = 80;
    await p.app.cloud!.look();
    expect((p.app.cloud!.on, p.app.cloud!.trouble, p.app.profile.gold, p.app.profile.ladder.id), (false, null, 80, ''));
    expect((jsonDecode(lists.logins['a:aziz']!.save!) as Map)['gold'], 70, reason: 'and it saves nothing there any more');
    // and when he presses "sign out" just then, he is not made a new player for it
    await p.app.cloud!.signIn(Way.apple);
    lists.phones.values.single.clear();
    p.app.profile.gold = 90;
    await p.app.cloud!.signOut();
    expect((p.app.cloud!.on, p.app.profile.ladder.id), (false, ''));
    await p.close();
  });

  testWidgets('signing out works with a server from before too', (w) async {
    final lists = FakeLists()..before = true, p = await Player.open(w, online: lists.call, cloud: lists.keep, setup: (p) => p.lang = 'en');
    await p.app.cloud!.signIn(Way.google);
    expect(p.app.cloud!.on, isTrue);
    await p.app.cloud!.signOut();
    expect((p.app.cloud!.on, p.app.cloud!.trouble, p.app.profile.ladder.id), (false, null, ''));
    await p.close();
  });

  testWidgets('deleted on another phone: this one goes on without a login', (w) async {
    final lists = FakeLists(), p = await Player.open(w, online: lists.call, cloud: lists.keep, setup: (p) => p
      ..lang = 'en'
      ..gold = 70);
    await p.app.cloud!.signIn(Way.google);
    expect(p.app.cloud!.on, isTrue);
    lists.logins.clear();
    p.app.profile.gold = 80;
    await p.app.cloud!.save();
    expect((p.app.cloud!.on, p.app.cloud!.trouble, p.app.profile.gold), (false, null, 80));
    // the same when he only opens the game and nothing is new
    await p.app.cloud!.signIn(Way.google);
    lists.logins.clear();
    await p.app.cloud!.look();
    expect((p.app.cloud!.on, p.app.cloud!.trouble), (false, null), reason: 'never "saved" when nothing is');
    await p.close();
  });

  testWidgets('after his third level he is asked once, never at the door', (w) async {
    final lists = FakeLists(), p = await Player.open(w, online: lists.call, cloud: lists.keep, setup: (p) => p.lang = 'en');
    expect((p.app.cloud!.calls, find.byType(KeepWindow).evaluate().length), (false, 0));
    // two levels are not enough to ask
    p.app.profile.stars.setRange(0, 2, [3, 2]);
    p.app.changed();
    await p.run(0.5);
    expect((p.app.cloud!.calls, find.byType(KeepWindow).evaluate().length), (false, 0));
    p.app.profile.stars[2] = 1;
    p.app.changed();
    await p.run(0.5);
    expect(find.text(p.app.s.keepStars(6)), findsOneWidget, reason: 'it says what he would lose');
    expect((p.app.cloud!.calls, find.byType(KeepWindow).evaluate().length), (true, 1));
    await t(p, find.text('Later'));
    expect((p.app.cloud!.calls, find.byType(KeepWindow).evaluate().length), (false, 0));
    expect(lists.asked, isEmpty);
    // the page is still behind his picture
    await page(p);
    expect(find.byType(AccountPage), findsOneWidget);
    await p.close();
  });

  testWidgets('from the small window straight into the game', (w) async {
    final lists = FakeLists(), p = await Player.open(w, online: lists.call, cloud: lists.keep, setup: (p) => p
      ..lang = 'en'
      ..reach(10)
      ..gold = 70);
    expect(find.byType(KeepWindow), findsOneWidget);
    await t(p, find.text(p.app.s.signWith(true)));
    expect(p.app.cloud!.on, isTrue);
    expect(find.byType(KeepWindow), findsNothing);
    await t(p, find.text(p.app.s.play));
    expect(p.app.sim, isNotNull);
    await p.close();
  });

  testWidgets('it all fits on an upright phone too', (w) async {
    for (final lang in ['ar', 'en']) {
      final lists = FakeLists();
      saved(lists, far(69, 123456));
      final p = await Player.open(w, size: const Size(360, 640), online: lists.call, cloud: lists.keep, setup: (p) => p
        ..lang = lang
        ..reach(20, step: 9)
        ..gold = 98765);
      await page(p);
      await t(p, find.text(p.app.s.signWith(true)));
      expect(find.text(p.app.s.whichOne), findsWidgets);
      expect(w.takeException(), isNull);
      await p.close();
    }
  });
}
