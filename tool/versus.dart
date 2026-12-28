// ignore_for_file: avoid_print
import 'dart:isolate';
import 'dart:math' as math;

import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/core/team.dart';
import 'package:rimal/core/versus.dart';

/// How a live duel is played, by two computer players without a line between them:
///   dart run tool/versus.dart            pairs of players from clumsy to sharp
///   dart run tool/versus.dart heroes     every hero against the archer, both as good
class Game {
  Game(int seed, List<double> skill, [List<int> hero = const [0, 0]]) {
    final two = [for (final h in hero) Mate(name: 'x', hero: h)];
    plays = [for (var i = 0; i < 2; i++) LiveDuel(seat: i, seed: seed, two: two)];
    bots = [for (var i = 0; i < 2; i++) Bot(skill[i], seed * 3 + i)];
    for (var i = 0; i < 2; i++) {
      plays[i].send = (m) => plays[1 - i].hear(m);
    }
  }

  late final List<LiveDuel> plays;
  late final List<Bot> bots;
  int none = 0, steps = 0, many = 0;
  final List<double> reached = [];
  int? leader60;

  void run() {
    const dt = 1 / 60;
    for (var f = 0; f < 60 * 240 && !plays.every((p) => p.ended); f++) {
      for (var i = 0; i < 2; i++) {
        final p = plays[i], s = p.now;
        if (p.choosing) p.choose(s.offer.first);
        if (s.phase == Phase.running && !p.hisTurn) bots[i].play(s, dt);
        p.advance((dt / duelStep).round(), dt);
        reached.addAll([for (final e in s.events) if (e.type == Ev.caught) s.time]);
        s.events.clear();
        if (!p.mine) {
          final n = s.foes.where((e) => !e.dead && e.front < stageW).length;
          steps++;
          many += n;
          if (n == 0) none++;
        }
        p.beat(dt);
      }
      if (leader60 == null && plays[0].now.time > 60) leader60 = (plays[0].mineNow - plays[0].hisNow).sign;
    }
  }
}

List<num> _sum(List<double> skill, List<int> hero, int games) {
  final r = List<num>.filled(18, 0);
  for (var g = 0; g < games; g++) {
    // both sit on both sides
    final swap = g.isOdd, k = swap ? 1 : 0, m = Game(4000 + g * 37, swap ? skill.reversed.toList() : skill, swap ? hero.reversed.toList() : hero)..run();
    final a = m.plays[k], b = m.plays[1 - k], lead = a.mineNow - a.hisNow;
    if (a.mineNow != b.hisNow || a.hisNow != b.mineNow || !a.ended || !b.ended) r[17]++;
    if (lead > 0) r[0]++;
    if (lead == 0) r[1]++;
    r[2] += a.mineNow;
    r[3] += b.mineNow;
    for (final (i, s) in [a.now, b.now].indexed) {
      r[4 + i] += s.falls;
      r[6 + i] += s.sends.length;
      r[8 + i] += s.returned;
      r[10 + i] += s.strikesDone;
    }
    r[16] += m.reached.where((t) => t < 45).length / 2;
    r[12] += m.none / m.steps;
    r[13] += m.many / m.steps;
    if (m.leader60 != null && m.leader60 != 0 && lead != 0 && (m.leader60! * (swap ? -1 : 1)) != lead.sign) r[14]++;
    r[15] += lead.abs() / math.max(1, math.max(a.mineNow, b.mineNow));
  }
  return [for (final v in r) v / games];
}

void _say(String name, List<num> r) => print('$name  wins ${(100 * r[0]).round()}% (draw ${(100 * r[1]).round()})  points ${r[2].round()} : ${r[3].round()}, apart ${(100 * r[15]).round()}%  '
    'reached ${r[4].toStringAsFixed(1)} : ${r[5].toStringAsFixed(1)}  sent ${r[6].toStringAsFixed(1)} (back ${r[8].toStringAsFixed(1)}) : ${r[7].toStringAsFixed(1)} (${r[9].toStringAsFixed(1)})  '
    'strikes ${r[10].toStringAsFixed(1)} : ${r[11].toStringAsFixed(1)}  before 45 s ${r[16].toStringAsFixed(1)}  nobody ${(100 * r[12]).toStringAsFixed(1)}%  at once ${r[13].toStringAsFixed(1)}  turned after 60 s ${(100 * r[14]).round()}%${r[17] > 0 ? '  NOT THE SAME ${r[17]}' : ''}');

Future<void> main(List<String> a) async {
  final games = a.length > 1 ? int.parse(a[1]) : 40;
  final jobs = a.isNotEmpty && a[0] == 'heroes'
      ? [for (var h = 1; h < 7; h++) ('hero $h : archer', [0.6, 0.6], [h, 0])]
      : [for (final (x, y) in [(0.2, 0.2), (0.5, 0.5), (0.9, 0.9), (0.5, 0.35), (0.7, 0.5), (0.9, 0.5), (0.9, 0.2)]) ('$x : $y', [x, y], [0, 0])];
  for (final (i, r) in (await Future.wait([for (final (_, s, h) in jobs) Isolate.run(() => _sum(s, h, games))])).indexed) {
    _say(jobs[i].$1, r);
  }
}
