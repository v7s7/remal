// ignore_for_file: avoid_print, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:rimal/app/online.dart';
import 'package:rimal/app/store.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/ladder.dart';
import 'package:rimal/core/lands.dart';
import 'package:rimal/core/profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Many phones at once: about 180 made-up players with the real code of the
/// app (`Online`) and the real server on this computer (`server/dev.js`, which
/// it starts itself). They play twelve days over the end of a week and of a
/// month, on a bad connection: some letters are lost on the way, of others only
/// the answer. Every evening all lists of all of them are compared with a count
/// of its own, in plain Dart, that knows nothing of the server.
///
///     flutter test tool/many.dart               (SEED=2 for other players)
///
/// It never talks to a real server.
const _seed = int.fromEnvironment('SEED', defaultValue: 1), _port = 8797, _days = 12;
const _dayMs = 86400000, _zone = 3 * 3600000;

/// 25 January 2027, a Monday. The 31st is the last day of the month and the
/// first of a week.
final _first = DateTime.utc(2027, 1, 25).millisecondsSinceEpoch ~/ _dayMs;

/// So many of a country make it count (`TEAM` in server/world.js).
const _team = 20;
const _lands = {'sa': 38, 'bh': 31, 'kw': 24, 'ae': 22, 'om': 20, 'qa': 19, 'eg': 8, 'ye': 1, '': 12};

/// The clock of the server and of all phones, in milliseconds.
int now = 0;
int get today => (now + _zone) ~/ _dayMs;
void at(int day, int hour, [int minute = 0]) => now = day * _dayMs - _zone + hour * 3600000 + minute * 60000;

/// A connection like in a lift.
class _Lift extends http.BaseClient {
  _Lift(this.r);
  final Random r;
  final http.Client _real = http.Client();
  bool good = false;
  static int letters = 0, lost = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest q) async {
    letters++;
    final luck = good ? 1.0 : r.nextDouble();
    if (luck < 0.04) {
      lost++;
      throw const SocketException('never left the phone');
    }
    q.headers['x-now'] = '$now';
    final a = await _real.send(q);
    if (luck < 0.09) {
      lost++;
      await a.stream.drain<void>();
      throw const SocketException('the answer was lost');
    }
    return a;
  }

  @override
  void close() => _real.close();
}

/// Keeps everything in memory, one for each phone.
class _Own extends Store {
  _Own(super.prefs);
  Map<String, dynamic>? lists;
  @override
  Future<void> saveProfile(Profile p) async {}
  @override
  Map<String, dynamic>? loadLists() => lists;
  @override
  Future<void> saveLists(Map<String, dynamic>? j) async => lists = j;
}

class _Player {
  _Player(this.n, this.land, SharedPreferences prefs, Random r) : lift = _Lift(Random(_seed * 1000 + n)) {
    p
      ..name = '${const ['عزيز', 'بدر', 'سعود', 'نورة', 'فهد', 'مريم', 'Khalid', 'عبود'][n % 8]} $n'
      ..hero = n % 7
      ..face = 0
      ..allStars = r.nextInt(60)
      ..road = r.nextInt(3000);
    line = Online(profile: p, store: _Own(prefs), today: () => today, address: 'http://127.0.0.1:$_port', client: lift);
  }

  final int n;
  final String land;
  final Profile p = Profile();
  final _Lift lift;
  late final Online line;
  bool gone = false;

  // ---- what the count of this file knows about him ----

  /// Best points of each day, and metres of each month.
  final Map<int, int> points = {}, metres = {};

  /// His stars as the server should believe them, and at the start of a week.
  int counted = 0;
  final Map<int, int> atStart = {};
  final List<int> medals = [0, 0, 0];
  String get id => p.ladder.id;
  int week(int w) => weekScore([for (final MapEntry(:key, :value) in points.entries) if (weekOf(key) == w) value]);
  int fresh(int w) => atStart.containsKey(w) ? counted - atStart[w]! : 0;

  /// Tries until it has worked, as he would by opening the page again.
  Future<void> until(Future<bool> Function() what) async {
    for (var i = 0; i < 12; i++) {
      if (await what()) return;
      if (line.trouble != Trouble.offline && line.trouble != null) fail('$n: ${line.trouble}');
    }
    fail('$n: nothing arrives');
  }

  Future<void> send() => until(() async {
        await line.sync(now: true);
        return line.trouble == null;
      });
}

/// A group as this file knows it.
class _Circle {
  _Circle(this.code, this.members);
  final String code;
  final List<_Player> members;

  /// Place in the last week and the last month.
  final Map<_Player, List<int>> last = {};
}

Map<_Player, int> _medalists(Map<_Player, int> score) {
  final played = {for (final MapEntry(:key, :value) in score.entries) if (value > 0) key: value};
  return {
    for (final MapEntry(:key, :value) in played.entries)
      if (1 + played.values.where((v) => v > value).length case final place when place <= min(3, played.length - 1)) key: place,
  };
}

int _average(Iterable<int> all) => (([...all]..sort((a, b) => b - a)).take(_team).fold(0, (a, b) => a + b) / _team).round();

/// All of them, so many at the same moment.
Future<void> _all<T>(Iterable<T> who, Future<void> Function(T) what, {int atOnce = 16}) async {
  final it = who.iterator;
  await Future.wait([
    for (var i = 0; i < atOnce; i++)
      () async {
        while (it.moveNext()) {
          await what(it.current);
        }
      }(),
  ]);
}

void main() {
  test('many phones, twelve days', timeout: const Timeout(Duration(minutes: 4)), () async {
    final server = await Process.start('node', ['server/dev.js', '$_port', 'on']);
    addTearDown(server.kill);
    server.stderr.transform(utf8.decoder).listen((t) => t.contains('ExperimentalWarning') || t.contains('trace-warnings') ? null : print('server: $t'));
    await server.stdout.transform(utf8.decoder).firstWhere((l) => l.contains('localhost'));

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance(), r = Random(_seed);
    final all = <_Player>[];
    for (final MapEntry(key: land, value: count) in _lands.entries) {
      for (var i = 0; i < count; i++) {
        all.add(_Player(all.length, land, prefs, r));
      }
    }
    // he says he has more stars than the game
    final cheat = all.firstWhere((p) => p.land == 'eg')..p.allStars = 5000;
    Iterable<_Player> here() => all.where((p) => !p.gone);

    // ---- the first day: countries and groups ----

    at(_first, 9);
    await _all(all, (p) async {
      if (p.land.isEmpty) return p.send();
      await p.line.playFor(p.land);
      await p.send();
    });
    for (final p in all) {
      p.counted = min(p.p.starTotal, 90);
      if (p.land.isNotEmpty) p.atStart[weekOf(_first)] = p.p.starTotal;
    }
    final circles = <_Circle>[];
    Future<_Circle> circle(_Player owner, String name, Iterable<_Player> others) async {
      await owner.until(() => owner.line.make(name));
      expect(owner.line.groups.where((g) => g.name == name).length, 1, reason: '$name is there once, also when an answer was lost');
      final c = _Circle(owner.line.groups.firstWhere((g) => g.name == name).code, [owner]);
      for (final p in others) {
        await p.until(() => p.line.join(c.code));
        c.members.add(p);
      }
      circles.add(c);
      return c;
    }

    // the last twelve have no country
    final free = all.sublist(all.length - 12), big = await circle(all[0], 'Thirty', all.sublist(1, 30));
    expect(await _tries(all[40], () => all[40].line.join(big.code)), Trouble.full, reason: 'nobody is the 31st');
    await circle(free[0], 'Friends', free.sublist(1, 8));
    await circle(all[40], 'Two', [free[9]]);
    await circle(all[41], 'Alone', const []);
    for (var i = 0; i < 4; i++) {
      await circle(all[50 + i], 'More $i', [all[1], for (var k = 0; k < 6; k++) all[60 + 7 * i + k]]);
    }
    expect(await _tries(all[1], () => all[1].line.make('Sixth')), Trouble.tooMany, reason: 'five groups are enough');
    all[1].line.calm();
    final (card, _) = await _good(free[11], () => free[11].line.peek(big.code));
    expect([card?.name, card?.owner, card?.count], ['Thirty', all[0].p.name, 30]);

    // ---- and then they play ----

    var checks = 0;
    for (var day = _first; day < _first + _days; day++) {
      // whoever opens his group first ends the week and the month, on the day after
      at(day, 5);
      final lastWeek = weekOf(day - 1) - 1, lastMonth = monthOf(day - 1) - 1;
      if (weekOf(day - 2) - 1 < lastWeek && day - 2 >= _first) {
        for (final c in circles) {
          for (final MapEntry(key: p, value: place) in _medalists({for (final p in c.members) p: p.week(lastWeek)}).entries) {
            p.medals[place - 1]++;
            c.last.putIfAbsent(p, () => [0, 0])[0] = place;
          }
        }
      }
      if (monthOf(day - 2) - 1 < lastMonth && day - 2 >= _first) {
        for (final c in circles) {
          for (final MapEntry(key: p, value: place) in _medalists({for (final p in c.members) p: p.metres[lastMonth] ?? 0}).entries) {
            p.medals[place - 1]++;
            c.last.putIfAbsent(p, () => [0, 0])[1] = place;
          }
        }
      }
      await _all(here(), (p) => p.send());

      at(day, 14);
      await _all([...here()]..shuffle(r), (p) async {
        final own = Random(_seed * 77 + p.n * 1000 + day);
        // some days he does not play, and some he only plays without internet
        if (own.nextDouble() < 0.25) return;
        final quiet = own.nextDouble() < 0.3;
        for (var i = 0; i <= own.nextInt(3); i++) {
          final got = 100 + own.nextInt(1500);
          p.p.ladder.begin(day);
          if (p.p.ladder.record(day, got, '${'r' * 40}$got')) p.points[day] = got;
          if (!quiet) await p.line.sync();
        }
        final to = 100 + own.nextInt(2500);
        if (p.p.ladder.walked(day, to)) p.metres[monthOf(day)] = max(to, p.metres[monthOf(day)] ?? 0);
        p.p.road = max(p.p.road, to);
        final more = own.nextInt(20);
        if (p == cheat || more == 0) return;
        p.atStart.putIfAbsent(weekOf(day), () => p.counted);
        p.p.allStars += more;
        p.counted = p.p.starTotal;
        if (!quiet) await p.line.sync();
      });
      if (day > _first) {
        // thirty levels a day are believed, and never more stars than there are
        cheat.atStart.putIfAbsent(weekOf(day), () => cheat.counted);
        cheat.counted = min(cheat.counted + 90, 280 + 3 * (day + 2 - 20812));
      }

      // ---- the evening: is everything as it should be? ----

      at(day, 21);
      await _all(here(), (p) => p.send());
      at(day, 22);
      final looker = free[10];
      await _good(looker, () async {
        await looker.line.look();
        return (null, looker.line.trouble);
      });
      at(day, 22, 2);
      await _all(here(), (p) => p.send());
      final w = weekOf(day), citizens = [for (final p in here()) if (p.land.isNotEmpty) p]..sort((a, b) => b.counted != a.counted ? b.counted - a.counted : a.id.compareTo(b.id));
      final of = {for (final l in _lands.keys) if (l.isNotEmpty) l: [for (final p in citizens) if (p.land == l) p]};
      final counts = [for (final MapEntry(key: l, value: who) in of.entries) if (who.length >= _team) (l, _average(who.map((p) => p.counted)), who.length)]
        ..sort((a, b) => b.$2 != a.$2 ? b.$2 - a.$2 : (b.$3 != a.$3 ? b.$3 - a.$3 : a.$1.compareTo(b.$1)));
      void top(Top t, List<_Player> who, _Player me, String why) {
        final above = who.where((p) => p.counted > me.counted).toList();
        expect([t.at, t.count], [above.length + 1, who.length], reason: '$why: place of ${me.n}');
        expect([for (final b in t.best) (b.id, b.stars)], [for (final p in who.take(10)) (p.id, p.counted)], reason: '$why: the first ten');
        for (final b in t.best) {
          final p = who.firstWhere((p) => p.id == b.id);
          expect([b.name, b.hero, b.land, b.road, b.medals], [p.p.name, p.p.hero, p.land, p.p.road, p.medals], reason: '$why: ${p.n} in the list');
        }
        if (above.isEmpty) {
          expect(t.next, isNull);
        } else {
          final next = above.last.counted;
          expect(t.next!.$2, next - me.counted + 1, reason: '$why: missing to the next one');
          expect([for (final p in above) if (p.counted == next) p.p.name], contains(t.next!.$1));
        }
        checks += 4;
      }

      // the same by the furthest metres: the first ten exactly, and behind them in steps of 25 m
      void far(Top t, List<_Player> who, _Player me, String why) {
        final list = [for (final p in who) if (p.p.road > 0) p]..sort((a, b) => b.p.road != a.p.road ? b.p.road - a.p.road : a.id.compareTo(b.id)), above = list.where((p) => p.p.road > me.p.road).length;
        expect(t.count, list.length, reason: why);
        expect([for (final b in t.best) (b.id, b.road)], [for (final p in list.take(10)) (p.id, p.p.road)], reason: '$why: the furthest ten');
        if (me.p.road == 0) {
          expect([t.at, t.next], [0, null], reason: why);
        } else if (above < 10) {
          expect(t.at, above + 1, reason: '$why: place of ${me.n}');
        } else {
          expect(t.at, inInclusiveRange(11, above + 1), reason: '$why: place of ${me.n}');
        }
        checks += 3;
      }

      for (final p in here()) {
        final x = p.line.world!;
        expect(p.p.ladder.unsent, isFalse);
        expect([for (final (l, s) in x.lands) (l, s)], [for (final (l, s, _) in counts) (l, s)], reason: 'day $day: the countries');
        checks++;
        if (p.land.isEmpty) {
          expect([x.land, x.mine, x.match, x.all.at, x.all.count], ['', null, null, 0, citizens.length]);
          continue;
        }
        expect([x.land, x.stars], [p.land, p.counted], reason: 'day $day: stars of ${p.n}');
        top(x.mine!, of[p.land]!, p, 'day $day, ${p.land}');
        top(x.all, citizens, p, 'day $day, world');
        far(x.roads!.mine!, of[p.land]!, p, 'day $day, ${p.land}, road');
        far(x.roads!.all, citizens, p, 'day $day, world, road');
        final enough = of[p.land]!.length >= _team;
        expect(x.need, enough ? 0 : _team);
        if (x.match case final m?) {
          expect([m.a, m.b == m.a, of[m.b]!.isNotEmpty, m.days], [p.land, false, true, weekEnds(day)]);
          int news(String l) => _average([for (final q in of[l]!) q.fresh(w)]);
          expect([m.x, m.y], [news(m.a), news(m.b)], reason: 'day $day: the match ${m.a} ${m.b}');
          final other = of[m.b]!.first.line.world!.match!;
          expect([other.b, other.x, other.y], [m.a, m.y, m.x], reason: 'both sides see the same');
          checks += 3;
        }
      }
      if (day < _first + 6) expect([for (final (l, _, _) in counts) if (of[l]!.first.line.world!.match == null) l].length, counts.length % 2, reason: 'day $day: with an odd number one country rests');
      for (final c in circles) {
        for (final p in c.members) {
          final g = p.line.groups.firstWhere((g) => g.code == c.code);
          expect({for (final f in g.friends) f.id}, {for (final m in c.members) m.id});
          for (final f in g.friends) {
            final m = c.members.firstWhere((m) => m.id == f.id);
            expect([f.name, f.week, f.today, f.metres, f.road, f.wins, f.medals, f.last], [m.p.name, m.week(w), m.points[day] ?? 0, m.metres[monthOf(day)] ?? 0, m.p.road, 0, m.medals, c.last[m] ?? [0, 0]], reason: 'day $day: ${m.n} in the group ${g.name}');
            expect(f.stars, m == cheat ? greaterThan(0) : m.p.starTotal);
            checks++;
          }
        }
      }
      // from now on only this week and month count as the last ones
      for (final c in circles) {
        if (weekOf(day + 1) != w) {
          for (final l in c.last.values) {
            l[0] = 0;
          }
        }
        if (monthOf(day + 1) != monthOf(day)) {
          for (final l in c.last.values) {
            l[1] = 0;
          }
        }
      }

      // ---- one special thing every night ----

      at(day, 23);
      switch (day - _first) {
        case 2:
          // another country on the third day: the server keeps the old one, and the phone shows it
          final p = all[45];
          p.p
            ..land = 'sa'
            ..landDay = 0;
          await p.send();
          expect([p.p.land, p.line.world!.land], [p.land, p.land]);
        case 3:
          // three people report a name: nobody sees it any more but himself
          final bad = of['bh']!.first, who = of['kw']!.take(3).toList();
          for (final (i, q) in who.indexed) {
            final shown = q.line.world!.all.best.where((b) => b.id == bad.id).firstOrNull ?? _asRanked(bad);
            expect((await _good(q, () async => (await q.line.report(shown), null))).$1, isTrue);
            expect(q.line.nameOf(shown), '');
            final seen = all[39];
            await seen.send();
            final there = seen.line.world!.mine!.best.firstWhere((b) => b.id == bad.id);
            expect(there.name, i < 2 ? bad.p.name : '', reason: 'after ${i + 1} reports');
          }
          await bad.send();
          expect(bad.line.world!.mine!.best.first.name, bad.p.name);
          // (his name for the comparisons of the next days)
          bad.p.name = '';
        case 5:
          // the owner takes somebody out, somebody goes, and the owner himself goes
          final c = circles[1], owner = c.members[0], thrown = c.members[3], leaver = c.members[5];
          await owner.until(() => owner.line.remove(owner.line.groups.firstWhere((g) => g.code == c.code), owner.line.groups.firstWhere((g) => g.code == c.code).friends.firstWhere((f) => f.id == thrown.id)));
          await leaver.until(() => leaver.line.leave(leaver.line.groups.firstWhere((g) => g.code == c.code)));
          await owner.until(() => owner.line.leave(owner.line.groups.firstWhere((g) => g.code == c.code)));
          c.members.removeWhere((m) => m == owner || m == thrown || m == leaver);
          await _all(here(), (p) => p.send());
          final now = c.members.first.line.groups.firstWhere((g) => g.code == c.code);
          expect([thrown.line.groups, leaver.line.groups, owner.line.groups], [isEmpty, isEmpty, isEmpty]);
          expect(c.members.map((m) => m.id), contains(now.owner), reason: 'the group has an owner again');
        case 6:
          // four delete everything: one from the largest group, one from the lists of countries, one alone, one at the top
          for (final p in [all[7], all.firstWhere((p) => p.land == 'om'), all[41], citizens.firstWhere((p) => p != cheat && p != all[7] && p.land != 'om')]) {
            final id = p.id;
            await p.until(() => p.line.forget());
            p.gone = true;
            for (final c in circles) {
              c.members.remove(p);
            }
            expect([p.id, p.line.groups, p.line.world, p.p.land], ['', isEmpty, null, '']);
            final q = all[2];
            await q.send();
            expect('${q.line.store.loadLists()}', isNot(contains(id)), reason: 'he is out of all lists at once');
          }
          circles.removeWhere((c) => c.members.isEmpty);
        case 8:
          // a friend who is ahead: his run comes and can be walked beside
          final friends = circles[1].members, b = friends.firstWhere((m) => (m.p.ladder.days[day]?.tries ?? 0) < 3);
          final a = ([...friends]..remove(b)..sort((x, y) => (y.points[day] ?? 0) - (x.points[day] ?? 0))).first;
          final run = playDuel(0.9, daySeed(day), hero: b.p.hero, outfit: 0);
          b.p.ladder.record(day, 5000, run.code);
          b.points[day] = 5000;
          await b.send();
          await a.send();
          expect(a.line.ahead?.id, b.id);
          await _good(a, () async {
            await a.line.fetchAhead();
            return (null, null);
          });
          expect(a.line.runOf(a.line.ahead!)!.aims, run.aims);
      }
    }
    final medals = here().fold(0, (n, p) => n + p.medals[0] + p.medals[1] + p.medals[2]);
    expect(medals, greaterThan(20));
    expect([for (final l in _lands.keys) if (l.isNotEmpty && !landOf.containsKey(l)) l], isEmpty);
    print('${all.length} phones, $_days days, ${_Lift.letters} letters (${_Lift.lost} lost), $checks comparisons, $medals medals: all the same');
    for (final p in all) {
      p.lift.close();
    }
  });
}

Ranked _asRanked(_Player p) => Ranked({'id': p.id, 'name': p.p.name, 'hero': 0, 'outfit': 0, 'frame': 0});

/// Something that has to be refused, on a bad connection.
Future<Trouble?> _tries(_Player p, Future<bool> Function() what) async {
  for (var i = 0; i < 12; i++) {
    if (await what()) return null;
    if (p.line.trouble != Trouble.offline) return p.line.trouble;
  }
  return Trouble.offline;
}

/// A question on a good connection.
Future<(T, Trouble?)> _good<T>(_Player p, Future<(T, Trouble?)> Function() what) async {
  p.lift.good = true;
  final a = await what();
  p.lift.good = false;
  expect(a.$2, isNull);
  return a;
}
