// ignore_for_file: avoid_print
import 'dart:math' as math;

import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/bot.dart';
import 'package:rimal2/core/sim.dart';
import 'package:rimal2/core/team.dart';

import 'team_lab.dart';

/// Runs with a friend, played by two bots.
///
///     dart run tool/team.dart net 20 60,120     two phones and a slow connection: do both see the same?
///     dart run tool/team.dart weapons 20 0,1,2  how far two of equal skill come with these weapons
///     dart run tool/team.dart alone             how much more the enemies may take for two
void main(List<String> a) => switch (a.firstOrNull) {
      'weapons' => _weapons(int.parse(a.elementAtOrNull(1) ?? '24'), some(a, [for (var k = 0; k < teamKits.length; k++) k])),
      'alone' => _alone(int.parse(a.elementAtOrNull(1) ?? '40')),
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
Sim pairRun(int seed, double a, double b, {double most = 900}) {
  final hands = [Hand(), Hand()], s = teamSim(seed, const [Mate(), Mate()], hands), bots = [Bot(a, seed), Bot(b, seed + 9)], r = math.Random(seed);
  s.asked = (f) => aimStep(f.aim);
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

void _weapons(int games, List<int> which) {
  print('weapon        clumsy (0.4)             sharp (0.8)     metres, seconds');
  for (final k in which) {
    final row = StringBuffer('${teamKits[k]}'.padRight(12));
    for (final skill in [0.4, 0.8]) {
      final all = [for (var g = 0; g < games; g++) pairRun(k + teamKits.length * (40 + g * 7), skill, skill)]..sort((a, b) => a.metres - b.metres);
      row.write('${'${all[games ~/ 4].metres}'.padLeft(5)} ${'${all[games ~/ 2].metres}'.padLeft(5)} ${'${all[games * 3 ~/ 4].metres}'.padLeft(5)} ${_n(all.fold(0.0, (n, s) => n + s.tick * duelStep) / games).padLeft(4)}s  ');
    }
    print(row);
  }
}

void _alone(int games) {
  for (final k in const [0.3, 0.6, 0.9]) {
    final m = [
      for (var g = 0; g < games; g++)
        () {
          final (arm, weapon, rate) = teamKits[(5000 + g * 37) % teamKits.length];
          return runToEnd(Sim(era: eras[0], loadout: Loadout(weapon: weapon, rate: rate, arm: arm, lent: true), seed: 5000 + g * 37, endless: true, daily: 1), Bot(k, g), 900).metres;
        }(),
    ]..sort();
    print('alone, skill $k: ${m[games ~/ 4]} ${m[games ~/ 2]} ${m[games * 3 ~/ 4]} metres');
  }
  for (final (a, b) in [(0.3, 0.3), (0.6, 0.6), (0.9, 0.9), (0.8, 0.2)]) {
    final m = [for (var g = 0; g < games; g++) pairRun(5000 + g * 37, a, b).metres]..sort();
    print('two, skill $a and $b: ${m[games ~/ 4]} ${m[games ~/ 2]} ${m[games * 3 ~/ 4]} metres');
  }
}
