// ignore_for_file: avoid_print
import 'dart:math' as math;

import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/core/team.dart';

import 'team_lab.dart';

/// Runs with a friend, played by two bots.
///
///     dart run tool/team.dart net 20 60,120     two phones and a slow connection: do both see the same?
///     dart run tool/team.dart pairs 20          how far two come, equally strong or not, and how many each of them beats
///     dart run tool/team.dart speed 6           does the run go as fast as the clock on both phones, also when one of them is slow?
///     dart run tool/team.dart alone 10 new      how much more the enemies may take for two ([teamHp]); the names stand in [kits]
void main(List<String> a) => switch (a.firstOrNull) {
      'speed' => _speed(int.parse(a.elementAtOrNull(1) ?? '6')),
      'pairs' => _pairs(int.parse(a.elementAtOrNull(1) ?? '24')),
      'alone' => a.length > 2 ? _alone(int.parse(a[1]), a.sublist(2)) : _alone(int.parse(a.elementAtOrNull(1) ?? '20')),
      _ => _net(int.parse(a.elementAtOrNull(1) ?? '20'), some(a, const [30, 60, 120, 200, 300])),
    };

List<int> some(List<String> a, List<int> all) => a.length < 3 ? all : [for (final x in a[2].split(',')) int.parse(x)];
String _n(num v, [int d = 0]) => v.toStringAsFixed(d);

void _net(int games, List<int> delays) {
  print('one way   games same  metres  returns/s  steps again (avg)  kills taken back  shots shown  words/s each');
  for (final ms in delays) {
    var same = 0, metres = 0, returns = 0, again = 0, risen = 0, kills = 0, words = 0, shown = 0, shots = 0;
    var secs = 0.0;
    for (var g = 0; g < games; g++) {
      final l = Lab(1000 + g * 37, delay: ms / 1000, a: 0.4 + 0.1 * (g % 5), b: 0.8 - 0.1 * (g % 5), hzB: g.isOdd ? 120 : 60)..play();
      final t = l.truth();
      if (l.over && l.phones.every((p) => p.play.sure.print == t.print && !p.play.broken)) same++;
      metres += t.metres;
      secs += l.t;
      words += l.words;
      for (final p in l.phones) {
        returns += p.play.returns;
        again += p.play.again;
        risen += p.risen;
        kills += p.kills;
        shown += p.shotsShown;
      }
      shots += 2 * l.shotsTrue;
    }
    print('${'$ms ms'.padLeft(6)}    $games $same     ${_n(metres / games)}     ${_n(returns / 2 / secs, 1)}        ${_n(again / math.max(1, returns), 1)}               $risen of $kills          ${_n(100 * shown / shots, 1)}%      ${_n(words / 2 / secs, 1)}');
  }
}

/// Two bots on one road, without a connection.
Sim pairRun(int seed, double a, double b, {double most = 900, List<Mate> two = const [Mate(), Mate()]}) {
  final hands = [Hand(), Hand()], s = teamSim(seed, two, hands), bots = [Bot(a, seed), Bot(b, seed + 9)], r = math.Random(seed);
  s.asked = (f) => s.stepOf(f.aim);
  for (var i = 0; s.phase != Phase.lost && s.time + 60 * s.lap < most * 4 && s.tick < most / duelStep; i++) {
    if (s.phase == Phase.choosing) {
      for (final (w, f) in s.fighters.indexed) {
        if (f.offer.isNotEmpty) hands[w].picks.add(f.offer[r.nextInt(f.offer.length)].index);
      }
    } else if (i % 6 == 0) {
      for (var w = 0; w < 2; w++) {
        s.seat = w;
        bots[w].play(s, duelStep * 6);
      }
    }
    s.step(duelStep);
    s.events.clear();
  }
  return s;
}

/// Players from the first day to a long time later: weapon, its level and the level of the fire rate.
const kits = {'new': (0, 0, 0), 'world 3': (2, 12, 11), 'world 7': (8, 22, 22), 'level 100': (12, 100, 100), 'level 1000': (12, 1000, 1000)};
Mate _kit(String k, [int hero = 0]) => Mate(arm: kits[k]!.$1, weapon: kits[k]!.$2, rate: kits[k]!.$3, hero: hero);

List<int> _metres(Iterable<Sim> all) => [for (final s in all) s.metres]..sort();
String _mid(List<int> m) => '${m[m.length ~/ 4]} ${m[m.length ~/ 2]} ${m[m.length * 3 ~/ 4]}'.padRight(18);

void _pairs(int games) {
  print('who                        metres             lifted   beaten by the first, the second   strikes  minutes');
  for (final (a, b) in [('new', 'new'), ('world 3', 'world 3'), ('world 7', 'world 7'), ('level 100', 'level 100'), ('new', 'world 3'), ('new', 'world 7'), ('world 3', 'level 100'), ('new', 'level 1000')]) {
    final two = [_kit(a), _kit(b, 4)], all = [for (var g = 0; g < games; g++) pairRun(6000 + g * 41, 0.6, 0.6, two: two, most: 1500)];
    int sum(int Function(Sim s) of) => all.fold(0, (n, s) => n + of(s));
    final (x, y) = (sum((s) => s.fighters[0].kills), sum((s) => s.fighters[1].kills));
    final row = '${'$a + $b'.padRight(26)} ${_mid(_metres(all))} x${_n(teamLoadouts(two)[0].lift, 1).padRight(6)} ${_n(100 * x / (x + y))}% ${_n(100 * y / (x + y))}%';
    print('${row.padRight(90)}${_n(sum((s) => s.fighters.fold(0, (n, f) => n + f.strikesDone)) / games, 1)}   ${_n(all.fold(0.0, (n, s) => n + s.tick * duelStep) / games / 60, 1)}');
  }
}

/// The same player on his own road and with a friend who is as strong and as good: the two should come a little further.
void _alone(int games, [List<String> who = const ['new', 'world 3', 'world 7', 'level 100']]) {
  for (final k in who) {
    for (final skill in const [0.3, 0.6, 0.9]) {
      final own = [for (var g = 0; g < games; g++) runToEnd(Sim(era: eras[0], loadout: _kit(k).loadout(), seed: 5000 + g * 37, endless: true), Bot(skill, g), 1500)];
      print('${k.padRight(10)} skill $skill   alone ${_mid(_metres(own))}  two ${_mid(_metres([for (var g = 0; g < games; g++) pairRun(5000 + g * 37, skill, skill, two: [_kit(k), _kit(k)], most: 1500)]))}');
    }
  }
}

/// How fast the run goes on each phone while both walk, as a share of real time: on average, in its slowest second, and how much of the
/// time it is seen to be slow (below 90%) or stands still.
void _speed(int games) {
  print('line, pictures a second          average      slowest second   seconds below 90%   stands still   apart (ms)');
  for (final (what, ms, jitter, lost, fa, fb) in const [
    ('good line, 60 and 60', 65, 0.25, 0.01, 60, 60),
    ('good line, 60 and 120', 65, 0.25, 0.01, 60, 120),
    ('shaky line, 60 and 60', 90, 1.5, 0.05, 60, 60),
    ('good line, 60 and 30', 65, 0.25, 0.01, 60, 30),
    ('good line, 60 and 18', 65, 0.25, 0.01, 60, 18),
    ('good line, 60 and 12', 65, 0.25, 0.01, 60, 12),
  ]) {
    final speeds = [<double>[], <double>[]], still = [0.0, 0.0], time = [0.0, 0.0];
    var apart = 0.0, looks = 0;
    for (var g = 0; g < games; g++) {
      final l = Lab(1000 + g * 37, delay: ms / 1000, jitter: jitter, lost: lost, hz: fa, hzB: fb);
      final from = [0, 0], at = [0.0, 0.0], tick = [0, 0];
      while (!l.over && l.t < 150) {
        l.go();
        for (final (i, p) in l.phones.indexed) {
          final n = p.play.now;
          // the time in which both choose is no time of the run
          if (n.phase != Phase.running || p.play.ended) {
            at[i] = l.t;
            from[i] = tick[i] = n.tick;
            continue;
          }
          if (n.tick != tick[i]) tick[i] = n.tick;
          if (l.t - at[i] < 1) continue;
          speeds[i].add((n.tick - from[i]) * duelStep / (l.t - at[i]));
          time[i] += l.t - at[i];
          if (p.play.waiting) still[i]++;
          at[i] = l.t;
          from[i] = n.tick;
          if (i == 0) {
            apart += (n.tick - l.phones[1].play.now.tick).abs() * duelStep;
            looks++;
          }
        }
      }
    }
    String both(String Function(int i) of) => '${of(0)} ${of(1)}';
    print('${what.padRight(30)} ${both((i) => '${_n(100 * speeds[i].fold(0.0, (a, b) => a + b) / speeds[i].length)}%').padRight(14)} ${both((i) => '${_n(100 * speeds[i].reduce(math.min))}%').padRight(16)} '
        '${both((i) => '${_n(100 * speeds[i].where((v) => v < 0.9).length / speeds[i].length)}%').padRight(19)} ${both((i) => '${_n(100 * still[i] / speeds[i].length)}%').padRight(14)} ${_n(1000 * apart / math.max(1, looks))}');
  }
}
