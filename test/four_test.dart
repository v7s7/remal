import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/together.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/ui/duel.dart' show DuelResult;
import 'package:rimal/ui/home_screen.dart';
import 'package:rimal/ui/sheets.dart';

import 'support/harness.dart';
import 'support/lists.dart';
import 'support/rooms.dart';
import 'together_test.dart' show open;

const _names = ['Abood', 'Salem', 'Khalid'];

/// [n] friends in the room of the player, each on a line of his own.
Future<List<BotFriend>> _come(Player p, Rooms rooms, int n, {double skill = 0.6}) async {
  p.app.meet();
  await p.run(0.8);
  final all = [for (var i = 0; i < n; i++) BotFriend(rooms, code: p.app.meeting!.code, name: _names[i], id: '${i}bcdefabcdef', hero: i + 1, skill: skill, dial: rooms.dial('friend$i'))];
  await p.run(0.8);
  return all;
}

Future<void> _go(Player p, List<BotFriend> all) async {
  for (final f in all) {
    f.room.setReady(true);
  }
  p.app.meeting!.setReady(true);
  expect(await p.run(4, until: () => p.app.sim != null), true);
  await p.run(0.6);
}

void main() {
  testWidgets('a friend in the room becomes a friend in the lists: one tap, and he says yes', (t) async {
    final lists = FakeLists();
    final (p, rooms) = await open(t, bot: 0.8, online: lists.call);
    p.app.openTogether(mode: Play.team);
    await p.run(0.6);
    final f = (await _come(p, rooms, 1)).single, me = p.app.meeting!.seat!, him = f.room.seat!;
    expect(find.text('Add a friend'), findsWidgets);
    // without the server nobody is asked, he is told, and may try again
    lists.down = true;
    await t.tap(find.text('Add a friend').last);
    await p.run(0.6);
    expect([p.app.meeting!.guests[him]!.asked, find.text('It did not work. Try again later').evaluate().isNotEmpty], [false, true]);
    lists.down = false;
    await t.tap(find.text('Add a friend').last);
    await p.run(0.6);
    // his first list was made by it, and the friend is asked once
    final code = lists.groups.keys.single;
    expect([p.app.meeting!.guests[him]!.asked, f.room.guests[me]!.invites?.$1], [true, code]);
    expect([find.text('Asked').evaluate().isNotEmpty, find.text('Add a friend').evaluate().isEmpty], [true, true]);
    f.room.guests[me]!.invites = null;
    p.app.meeting!.askFriend(him, code, 'again');
    await p.run(0.4);
    expect(f.room.guests[me]!.invites, isNull, reason: 'nobody is asked twice');
    (lists.groups[code]!['members'] as List).add(FakeLists.friend('abcdefabcdef', 'Abood'));
    f.room.answerFriend(me, true);
    await p.run(1);
    expect(p.app.meeting!.guests[him]!.agreed, true);
    expect(p.app.online!.friends.map((r) => r.name), contains('Abood'));
    f.close();
    p.app.cancelRoom();
    await p.run(0.5);
    await p.close();
  });

  testWidgets('he is asked himself: later changes nothing, and yes brings him into the list', (t) async {
    final lists = FakeLists()..group('K7PQ2M', 'Team Abood', [FakeLists.friend('0bcdefabcdef', 'Abood')]);
    final (p, rooms) = await open(t, bot: 0.8, online: lists.call);
    p.app.openTogether(mode: Play.solo);
    await p.run(0.6);
    final all = await _come(p, rooms, 2), me = p.app.meeting!.seat!;
    all.last.room.askFriend(me, 'K7PQ2M', 'x');
    await p.run(0.5);
    await t.tap(find.text('Later').last);
    await p.run(0.5);
    expect([all.last.room.guests[me]!.agreed, lists.groups['K7PQ2M']!['members'].length], [false, 1]);
    all.first.room.askFriend(me, 'K7PQ2M', 'Team Abood');
    await p.run(0.5);
    expect(find.textContaining('Team Abood'), findsWidgets);
    await t.tap(find.text('Yes, add me').last);
    await p.run(1);
    expect([all.first.room.guests[me]!.agreed, p.app.online!.friends.any((r) => r.name == 'Abood')], [true, true]);
    for (final f in all) {
      f.close();
    }
    p.app.cancelRoom();
    await p.run(0.5);
    await p.close();
  });

  testWidgets('weapon and length: chosen by one, the same for all, also for who comes later', (t) async {
    final (p, rooms) = await open(t, bot: 0.8);
    p.app.openTogether(mode: Play.solo);
    await p.run(0.6);
    final f = (await _come(p, rooms, 1)).single;
    expect([f.room.arm, f.room.time], [null, clashUsual]);
    f.room.setReady(true);
    await p.run(0.4);
    await t.tap(find.byKey(const ValueKey('rules')));
    await p.run(0.5);
    await t.tap(find.byKey(const ValueKey('weapon 7')));
    await p.run(0.3);
    await t.tap(find.byKey(const ValueKey('time 180')));
    await p.run(0.4);
    await t.tap(find.text('Done').last);
    await p.run(0.4);
    expect([f.room.arm, f.room.time, f.room.ready], [7, 180, false], reason: 'who was ready says it again');
    final late = BotFriend(rooms, code: p.app.meeting!.code, name: 'Salem', id: '9bcdefabcdef', dial: rooms.dial('late'));
    await p.run(0.8);
    expect([late.room.arm, late.room.time], [7, 180]);
    await _go(p, [f, late]);
    final all = [p.game.live!, f.live, late.live];
    expect({for (final l in all) (l.seed, l.time, l.now.length, l.now.loadout.arm)}, {(all.first.seed, 180.0, 180.0, 7)});
    for (final o in [f, late]) {
      o.close();
    }
    await p.run(0.5);
    p.app.leaveRun();
    p.app.cancelRoom();
    await p.run(0.5);
    await p.close();
  });

  testWidgets('three for themselves: from the room to the places, and once more', (t) async {
    final (p, rooms) = await open(t, bot: 0.8);
    p.app.openTogether(mode: Play.solo);
    await p.run(0.6);
    final all = await _come(p, rooms, 2);
    expect(find.text('3 of 4'), findsWidgets);
    for (final n in _names.take(2)) {
      expect(find.text(n), findsWidgets);
    }
    // one road for the two is not possible with three, and he is told
    await t.tap(find.text('One team').last);
    await p.run(0.5);
    expect([p.app.mode, find.text(p.app.s.onlyTwo).evaluate().isNotEmpty], [Play.solo, true]);
    await _go(p, all);
    final live = p.game.live!, sim = p.app.sim!;
    expect([live.two.length, live.rival, live.pairs, sim.phase], [3, null, false, Phase.choosing]);
    // other cards, once
    final before = [...sim.offer];
    await t.tap(find.text('Shuffle').last);
    await p.run(1.4);
    expect([sim.offer.any(before.contains), sim.canShuffle()], [false, false]);
    expect(await p.run(170, until: () => find.byType(DuelResult).evaluate().isNotEmpty), true);
    await p.run(2);
    // all three have counted the same, and he is told his place
    final points = [for (var i = 0; i < 3; i++) live.pointsOf(i)];
    for (final f in all) {
      expect([for (var i = 0; i < 3; i++) f.live.pointsOf(i)], points);
    }
    final place = 1 + points.where((v) => v > points.first).length, best = points.reduce((a, b) => a > b ? a : b);
    expect(p.app.duel!.lead > 0, place == 1);
    expect(find.text(place == 1 ? p.app.s.duelWon : p.app.s.place(place)), findsWidgets);
    for (final n in ['Aziz', ..._names.take(2)]) {
      expect(find.text(n), findsWidgets);
    }
    await t.tap(find.text('Once more').last);
    await p.run(0.8);
    expect([p.app.inRoom, p.app.mode, p.app.meeting!.count], [true, Play.solo, 3]);
    expect([for (var i = 0; i < 3; i++) p.app.meeting!.winsAt(i)], [for (final v in points) v == best ? 1 : 0], reason: 'the room remembers who has won');
    for (final f in all) {
      f.close();
    }
    p.app.cancelRoom();
    await p.run(0.5);
    await p.close();
  });

  testWidgets('two against two: he taps his partner, a card works for both, and one who leaves does not stop the others', (t) async {
    final (p, rooms) = await open(t, bot: 0.8);
    p.app.openTogether(mode: Play.sides);
    await p.run(0.6);
    final all = await _come(p, rooms, 3), m = p.app.meeting!;
    expect(find.text('4 of 4'), findsWidgets);
    final first = m.partnerOf(m.seat!), other = m.guests.keys.firstWhere((s) => s != first);
    expect(find.text('Your team'), findsWidgets);
    await t.tapAt(t.getCenter(find.byKey(ValueKey('seat$other'))) + const Offset(0, 60));
    await p.run(0.6);
    expect(m.partnerOf(m.seat!), other);
    for (final f in all) {
      expect(f.room.partnerOf(m.seat!), other, reason: 'everybody sees the same teams');
    }
    final mate = all.firstWhere((f) => f.room.seat == other)..frozen = true;
    await _go(p, all);
    final live = p.game.live!, sim = p.app.sim!;
    expect([live.partner, live.pairs, live.two.length, find.text(p.app.s.bothGet).evaluate().isNotEmpty], [other, true, 4, true]);
    expect(mate.live.now.offer, sim.offer, reason: 'both see the same three');
    mate.frozen = false;
    expect(await p.run(20, until: () => sim.time > 2), true);
    expect([sim.gifts.length, mate.live.now.gifts.length, sim.me.powers], [1, 1, mate.live.now.me.powers]);
    // his big strike falls on both roads
    expect(await p.run(60, until: () => sim.aids.isNotEmpty && sim.time > sim.aids.first.$1 * duelStep + 0.5), true);
    // one of the others goes
    final gone = all.firstWhere((f) => f != mate), last = all.firstWhere((f) => f != mate && f != gone), seat = gone.room.seat!;
    gone.close();
    await p.run(1.5);
    expect([live.leftOf(seat), live.left, live.ended], [true, false, false]);
    expect(await p.run(170, until: () => find.byType(DuelResult).evaluate().isNotEmpty), true);
    await p.run(2);
    expect([p.app.duel!.mine, p.app.duel!.theirs], [mate.live.mineNow, mate.live.hisNow]);
    expect([last.live.mineNow, last.live.hisNow], [mate.live.hisNow, mate.live.mineNow]);
    expect([find.text('Your team').evaluate().isNotEmpty, find.text('Their team').evaluate().isNotEmpty], [true, true]);
    for (final f in all) {
      f.close();
    }
    p.app.leaveRun();
    await p.run(0.5);
    await p.close();
  });

  testWidgets('all others leave: he has won, and nothing goes on for nobody', (t) async {
    final (p, rooms) = await open(t, bot: 0.8);
    p.app.openTogether(mode: Play.solo);
    await p.run(0.6);
    final all = await _come(p, rooms, 2);
    await _go(p, all);
    expect(await p.run(30, until: () => p.app.sim!.time > 6), true);
    for (final f in all) {
      f.close();
    }
    expect(await p.run(8, until: () => find.byType(DuelResult).evaluate().isNotEmpty), true);
    await p.run(1.5);
    expect([p.game.live!.left, p.app.duel!.lead > 0, find.text(p.app.s.allLeft).evaluate().isNotEmpty], [true, true, true]);
    p.app.leaveRun();
    await p.run(0.5);
    await p.close();
  });

  testWidgets('a whole group meets in one room without a code', (t) async {
    expect([groupRoom('GROUP7') == groupRoom('GROUP7'), groupRoom('GROUP7') == groupRoom('GROUP8'), roomIn(groupRoom('GROUP7'))], [true, false, groupRoom('GROUP7')]);
    final rooms = Rooms(), code = groupRoom('GROUP7');
    Meeting.clock = () => t.binding.clock.now().microsecondsSinceEpoch / 1e6;
    final all = [for (var i = 0; i < 3; i++) BotFriend(rooms, code: code, pair: true, mode: Play.solo, name: _names[i], id: '${i}bcdefabcdef', dial: rooms.dial('friend$i'))];
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 2));
    expect([for (final f in all) f.room.count], [3, 3, 3]);
    expect({for (final f in all) f.room.seat}, {0, 1, 2});
    for (final f in all) {
      f.close();
    }
    await t.pump(const Duration(seconds: 3));
  });

  group('nothing overflows with four', () {
    for (final (what, size) in const [('small', Size(667, 375)), ('wide', Size(932, 430)), ('tablet', Size(1024, 768)), ('fold', Size(884, 800)), ('upright', Size(390, 844))]) {
      for (final lang in ['ar', 'en']) {
        testWidgets('$what $lang', (t) async {
          final (p, rooms) = await open(t, lang: lang, size: size, bot: 0.7, name: 'WWWWWWWWWWWW');
          final mode = lang == 'ar' ? Play.sides : Play.solo;
          t.state<HomeScreenState>(find.byType(HomeScreen)).show(SheetKind.duel);
          await p.run(0.6);
          for (final m in Play.values) {
            p.app.openTogether(mode: m);
            await p.run(0.5);
          }
          expect(t.takeException(), isNull, reason: 'the empty room');
          p.app.openTogether(mode: mode);
          final all = await _come(p, rooms, 3);
          p.app.setMode(mode == Play.solo ? Play.sides : Play.solo);
          await p.run(0.6);
          p.app.setMode(mode);
          await p.run(0.6);
          expect(t.takeException(), isNull, reason: 'the room');
          await _go(p, all);
          await p.run(1);
          expect(t.takeException(), isNull, reason: 'the cards');
          final sim = p.app.sim!;
          expect(await p.run(20, until: () => sim.time > 4), true);
          p.screen.pause();
          await p.run(0.5);
          p.screen.resume();
          expect(t.takeException(), isNull, reason: 'the run');
          for (final f in all) {
            f.room.quit();
          }
          expect(await p.run(8, until: () => find.byType(DuelResult).evaluate().isNotEmpty), true);
          await p.run(1.5);
          expect(t.takeException(), isNull, reason: 'the result');
          for (final f in all) {
            f.close();
          }
          p.app.leaveRun();
          await p.run(0.5);
          await p.close();
        });
      }
    }
  });

  group('the shuffle in a run of his own', () {
    testWidgets('once in a level: three others, and the phone may close the game after it', (t) async {
      final p = await Player.open(t, setup: (p) => p
        ..lang = 'en'
        ..reach(6));
      p.app.profile.endless = false;
      p.app.newRun();
      expect(await p.run(60, until: () => p.app.sim!.offer.isNotEmpty), true);
      await p.run(0.8);
      final sim = p.app.sim!, before = [...sim.offer];
      await t.tap(find.text('Shuffle').last);
      await p.run(0.2);
      // while the cards move no finger can take one of them
      await t.tapAt(const Offset(422, 230));
      await p.run(1.3);
      expect([sim.phase, sim.offer.length, sim.offer.any(before.contains), sim.canShuffle()], [Phase.choosing, 3, false, false]);
      final again = Sim.fromJson(sim.toJson(), sim.loadout);
      expect([again.offer, again.me.shuffles], [sim.offer, 0]);
      await t.tap(find.text(p.app.s.powerName(sim.offer[1])).last);
      await p.run(0.8);
      expect([sim.phase, sim.picked], [Phase.running, 1]);
      await p.close();
    });
  });
}
