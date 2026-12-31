// ignore_for_file: avoid_print
import 'dart:isolate';
import 'dart:math' as math;

import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/core/team.dart';
import 'package:rimal/core/versus.dart';

/// How a live duel is played, by two to four computer players:
///   dart run tool/versus.dart            pairs of players from clumsy to sharp
///   dart run tool/versus.dart heroes     every hero against the archer, both as good
///   dart run tool/versus.dart four 40    three and four, everybody for himself
///   dart run tool/versus.dart sides 40   two against two (`sides 40 heroes`: every hero in one of the pairs)
///   dart run tool/versus.dart phones 2   the same with a real [LiveDuel] on every phone: all have to count the same points
/// `dart run -DLEN=180 tool/versus.dart …`: the same with games of 3 minutes (90, 120 or 180 seconds; 120 without it).
/// Each run is played only once here, and what one does comes to the others [_late] seconds later, as over a line.
final double _time = const int.fromEnvironment('LEN', defaultValue: 120).toDouble();

class Game {
  Game(this.seed, List<double> skill, {List<int>? hero, List<int>? sides, this.shuffles = false}) : sides = sides ?? [for (var i = 0; i < skill.length; i++) i] {
    final two = [for (var i = 0; i < skill.length; i++) Mate(name: 'x', hero: hero?[i] ?? 0)];
    runs = [for (final (i, m) in two.indexed) duelSim(seed, hero: m.hero, outfit: 0, lineup: LiveDuel.lineupOf(i, seed, two, this.sides, _time))];
    bots = [for (final (i, s) in skill.indexed) Bot(s, seed * 3 + i)];
  }

  static const _late = 0.2;
  final int seed;
  final List<int> sides;

  /// They ask for other cards at their third choice.
  final bool shuffles;
  late final List<Sim> runs;
  late final List<Bot> bots;
  late final List<List<int>> _met = [for (final _ in runs) [for (final _ in runs) 0]];
  late final List<int> _aided = [for (final _ in runs) 0];
  int none = 0, steps = 0, many = 0;
  final List<double> reached = [];
  List<int>? at60;

  int pointsOf(int s) => [for (final (i, r) in runs.indexed) i == s ? r.points : r.gave[s]].fold(0, (a, b) => a + b);
  int sideOf(int side) => [for (final (i, v) in sides.indexed) if (v == side) pointsOf(i)].fold(0, (a, b) => a + b);
  int? _mateOf(int s) => [for (final (i, v) in sides.indexed) if (i != s && v == sides[s]) i].firstOrNull;

  void run() {
    const n = 6, dt = n * duelStep;
    while (runs.any((s) => s.phase != Phase.won)) {
      if (runs.any((s) => s.phase == Phase.choosing)) _choose();
      for (final (i, s) in runs.indexed) {
        if (s.phase != Phase.running) continue;
        bots[i].play(s, dt);
        for (var k = 0; k < n && s.phase == Phase.running; k++) {
          s.step(duelStep);
        }
        reached.addAll([for (final e in s.events) if (e.type == Ev.caught) s.time]);
        s.events.clear();
        final seen = s.foes.where((e) => !e.dead && e.front < stageW).length;
        steps++;
        many += seen;
        if (seen == 0) none++;
      }
      _pass();
      if (at60 == null && runs[0].time > 60) at60 = [for (var i = 0; i < runs.length; i++) pointsOf(i)];
    }
  }

  /// All at the same moment. Partners see the same three, each takes another one, and both work for both.
  void _choose() {
    final took = <Power>[];
    for (final (i, s) in runs.indexed) {
      if (shuffles && s.level == 3) s.shuffle();
      took.add(s.offer[_mateOf(i) == null ? 0 : math.min(s.offer.length - 1, i ~/ 2)]);
      s.choose(took.last);
    }
    for (final (i, s) in runs.indexed) {
      if (_mateOf(i) case final m?) s.gifts.add((s.tick + 1, took[m].index));
    }
  }

  /// What `LiveDuel._meets` does.
  void _pass() {
    const late = _late / duelStep;
    for (final (i, s) in runs.indexed) {
      for (final (from, o) in runs.indexed) {
        for (; from != i && _met[i][from] < o.sends.length; _met[i][from]++) {
          final (kind, to) = o.sends[_met[i][from]];
          if (to != i) continue;
          final soon = s.tick + (late + clashWarn / duelStep).round(), after = s.comes.isEmpty ? 0 : s.comes.last.$1 + (clashApart / duelStep).round();
          s.comes.add((math.max(soon, after), kind, from));
        }
      }
      if (_mateOf(i) case final m? when runs[m].strikesDone > _aided[i]) {
        _aided[i] = runs[m].strikesDone;
        if (runs[m].blow case final b?) s.aids.add((s.tick + late.round(), s.stepOf(b.aim)));
      }
    }
  }
}

/// The same with a phone for each of them. Returns whether all of them counted the same.
bool phones(int seed, List<double> skill, List<int>? sides) {
  final n = skill.length, two = [for (var i = 0; i < n; i++) Mate(name: 'x', hero: i)];
  final plays = [for (var i = 0; i < n; i++) LiveDuel(seat: i, seed: seed, two: two, sides: sides, time: _time)], bots = [for (var i = 0; i < n; i++) Bot(skill[i], seed * 3 + i)];
  for (var i = 0; i < n; i++) {
    plays[i].send = (m) {
      for (var o = 0; o < n; o++) {
        if (o != i) plays[o].hear(m, i);
      }
    };
  }
  for (var f = 0; f < 60 * 400 && !plays.every((p) => p.ended); f++) {
    for (final (i, p) in plays.indexed) {
      if (p.choosing) {
        if (p.now.level == 2 + i) p.shuffle();
        p.choose(p.now.offer[i % p.now.offer.length]);
      }
      if (p.now.phase == Phase.running && !p.hisTurn) bots[i].play(p.now, 1 / 60);
      p
        ..advance(6, 1 / 60)
        ..now.events.clear()
        ..beat(1 / 60);
    }
  }
  final all = [for (final p in plays) [for (var i = 0; i < n; i++) p.pointsOf(i)].join(' : ')];
  print('$seed ${sides ?? 'alone'}  ${all.toSet().join('  NOT THE SAME  ')}');
  return plays.every((p) => p.ended) && all.toSet().length == 1;
}

List<num> _sum(List<double> skill, List<int> hero, int games) {
  final r = List<num>.filled(17, 0);
  for (var g = 0; g < games; g++) {
    // both sit on both sides
    final swap = g.isOdd, k = swap ? 1 : 0, m = Game(4000 + g * 37, swap ? skill.reversed.toList() : skill, hero: swap ? hero.reversed.toList() : hero)..run();
    final a = m.runs[k], b = m.runs[1 - k], mine = m.pointsOf(k), his = m.pointsOf(1 - k), lead = mine - his, before = m.at60 == null ? 0 : m.at60![k] - m.at60![1 - k];
    if (lead > 0) r[0]++;
    if (lead == 0) r[1]++;
    r[2] += mine;
    r[3] += his;
    for (final (i, s) in [a, b].indexed) {
      r[4 + i] += s.falls;
      r[6 + i] += s.sends.length;
      r[8 + i] += s.returned;
      r[10 + i] += s.strikesDone;
    }
    r[16] += m.reached.where((t) => t < 45).length / 2;
    r[12] += m.none / m.steps;
    r[13] += m.many / m.steps;
    if (before != 0 && lead != 0 && before.sign != lead.sign) r[14]++;
    r[15] += lead.abs() / math.max(1, math.max(mine, his));
  }
  return [for (final v in r) v / games];
}

/// Three or four, or two pairs: for each player how often he (or his pair) wins, his points, how often he was reached, how many he sent and got.
/// Everybody sits on every seat once.
List<List<num>> _many(List<double> skill, List<int> hero, List<int>? sides, int games, bool shuffles) {
  final n = skill.length, r = [for (var i = 0; i < n; i++) List<num>.filled(8, 0)], all = List<num>.filled(4, 0);
  for (var g = 0; g < games; g++) {
    // for pairs the seats of a pair stay together: 0 and 2 against 1 and 3
    final by = sides == null ? g % n : (g.isOdd ? 1 : 0);
    int who(int seat) => (seat + by) % n;
    final m = Game(4000 + g * 37, [for (var i = 0; i < n; i++) skill[who(i)]], hero: [for (var i = 0; i < n; i++) hero[who(i)]], sides: sides, shuffles: shuffles)..run();
    final sums = [for (var i = 0; i < n; i++) m.sideOf(m.sides[i])], best = sums.reduce(math.max);
    for (var i = 0; i < n; i++) {
      final s = m.runs[i], o = r[who(i)];
      if (sums[i] == best) o[0] += 100;
      o[1] += m.pointsOf(i);
      o[2] += s.falls;
      o[3] += s.sends.length;
      o[4] += s.comes.length;
      o[5] += s.strikesDone;
      o[6] += s.kills;
    }
    all[1] += 100 * m.none / m.steps;
    all[2] += m.many / m.steps;
    final low = sums.reduce(math.min);
    all[3] += 100 * (best - low) / math.max(1, best);
  }
  return [for (final l in [...r, all]) [for (final v in l) v / games]];
}

void _sayMany(String name, List<List<num>> r) {
  final all = r.last;
  print('$name  nobody ${all[1].toStringAsFixed(1)}%  at once ${all[2].toStringAsFixed(1)}  first and last apart ${all[3].round()}%');
  for (final (i, p) in r.take(r.length - 1).indexed) {
    print('   $i  wins ${p[0].round()}%  points ${p[1].round()}  reached ${p[2].toStringAsFixed(1)}  sent ${p[3].toStringAsFixed(1)}  got ${p[4].toStringAsFixed(1)}  strikes ${p[5].toStringAsFixed(1)}  beaten ${p[6].toStringAsFixed(1)}');
  }
}

void _say(String name, List<num> r) => print('$name  wins ${(100 * r[0]).round()}% (draw ${(100 * r[1]).round()})  points ${r[2].round()} : ${r[3].round()}, apart ${(100 * r[15]).round()}%  '
    'reached ${r[4].toStringAsFixed(1)} : ${r[5].toStringAsFixed(1)}  sent ${r[6].toStringAsFixed(1)} (back ${r[8].toStringAsFixed(1)}) : ${r[7].toStringAsFixed(1)} (${r[9].toStringAsFixed(1)})  '
    'strikes ${r[10].toStringAsFixed(1)} : ${r[11].toStringAsFixed(1)}  before 45 s ${r[16].toStringAsFixed(1)}  nobody ${(100 * r[12]).toStringAsFixed(1)}%  at once ${r[13].toStringAsFixed(1)}  turned after 60 s ${(100 * r[14]).round()}%');

Future<void> main(List<String> a) async {
  final games = a.length > 1 ? int.parse(a[1]) : 40, what = a.isEmpty ? 'all' : a[0];
  if (what == 'phones') {
    final all = await Future.wait([
      for (var g = 0; g < games; g++)
        for (final (skill, sides) in [([0.8, 0.6], null), ([0.8, 0.6, 0.4], null), ([0.8, 0.6, 0.4, 0.9], null), ([0.8, 0.6, 0.4, 0.9], [0, 1, 0, 1]), ([0.8, 0.6, 0.4, 0.9], [0, 0, 1, 1])]) Isolate.run(() => phones(70 + g, skill, sides)),
    ]);
    return print(all.every((v) => v) ? 'all the same' : 'NOT THE SAME');
  }
  if (what == 'four' || what == 'sides') {
    const pair = [0, 1, 0, 1];
    final shuffles = a.contains('shuffle');
    final jobs = what == 'four'
        ? [for (final s in [[0.5, 0.5, 0.5], [0.9, 0.5, 0.2], [0.5, 0.5, 0.5, 0.5], [0.2, 0.2, 0.2, 0.2], [0.9, 0.7, 0.5, 0.2]]) (s.join(' : '), s, [0, 0, 0, 0], null as List<int>?)]
        : a.contains('heroes')
            ? [for (var h = 1; h < 7; h++) ('hero $h and archer : two archers', [0.6, 0.6, 0.6, 0.6], [h, 0, 0, 0], pair)]
            : [for (final s in [[0.5, 0.5, 0.5, 0.5], [0.2, 0.2, 0.2, 0.2], [0.9, 0.9, 0.9, 0.9], [0.9, 0.5, 0.2, 0.5], [0.7, 0.5, 0.7, 0.5]]) ('${s[0]} + ${s[2]} : ${s[1]} + ${s[3]}', s, [0, 0, 0, 0], pair)];
    for (final (i, r) in (await Future.wait([for (final (_, s, h, side) in jobs) Isolate.run(() => _many(s, h, side, games, shuffles))])).indexed) {
      _sayMany(jobs[i].$1, r);
    }
    return;
  }
  final jobs = what == 'heroes'
      ? [for (var h = 1; h < 7; h++) ('hero $h : archer', [0.6, 0.6], [h, 0])]
      : [for (final (x, y) in [(0.2, 0.2), (0.5, 0.5), (0.9, 0.9), (0.5, 0.35), (0.7, 0.5), (0.9, 0.5), (0.9, 0.2)]) ('$x : $y', [x, y], [0, 0])];
  for (final (i, r) in (await Future.wait([for (final (_, s, h) in jobs) Isolate.run(() => _sum(s, h, games))])).indexed) {
    _say(jobs[i].$1, r);
  }
}
