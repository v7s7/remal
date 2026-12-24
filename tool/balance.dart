// ignore_for_file: avoid_print
import 'dart:isolate';
import 'dart:math' as math;

import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/bot.dart';
import 'package:rimal2/core/daily.dart';
import 'package:rimal2/core/profile.dart';
import 'package:rimal2/core/sim.dart';

/// How far bots of different skill get. All tables run at the same time.
///
/// dart run tool/balance.dart 0        world 1 (0, 1 or 2; nothing = all)
/// dart run tool/balance.dart weapons  every weapon in the middle of the game
/// dart run tool/balance.dart heroes   every hero in the middle of the game
/// dart run tool/balance.dart road     metres on the endless road
/// dart run tool/balance.dart daily    metres in every kind of daily challenge
/// dart run tool/balance.dart whole    the whole game: runs until each world is won
Future<void> main(List<String> args) async {
  final what = args.isEmpty ? 'all' : args.first;
  if (what == 'daily') {
    for (var i = 0; i < Daily.kinds; i += 6) {
      final lines = await Future.wait([for (var k = i; k < Daily.kinds && k < i + 6; k++) Isolate.run(() => _daily(k))]);
      lines.forEach(print);
    }
    return;
  }
  if (what == 'whole') {
    final lines = await Future.wait([for (final skill in [0.0, 0.3, 0.7, 1.0]) Isolate.run(() => _whole(skill))]);
    lines.forEach(print);
    return;
  }
  final jobs = <(String, int, Loadout, bool)>[
    if (what == 'weapons')
      for (final era in [0, 1, 2])
        for (final w in weapons) ('world ${era + 1} weapon ${w.id}', era, Loadout(weapon: 3 + 2 * era, rate: 3 + era, arm: w.id), false)
    else if (what == 'heroes')
      for (final era in [0, 1, 2])
        for (var h = 0; h < heroes.length; h++) ('world ${era + 1} ${heroes[h].id}', era, Loadout(weapon: 3 + 2 * era, rate: 3 + era, hero: h), false)
    else if (what == 'road')
      for (final (w, r) in [(2, 2), (6, 5), (10, 8), (15, 12), (22, 12)]) ('road weapon $w rate $r', 0, Loadout(weapon: w, rate: r), true)
    else
      for (final era in what == 'all' ? [0, 1, 2] : [int.parse(what)])
        for (final (w, r) in [(0, 0), (2, 2), (4, 3), (6, 5), (9, 7)]) ('world ${era + 1} weapon $w rate $r', era, Loadout(weapon: w, rate: r, arm: era == 1 ? firstGun : 0), false),
  ];
  for (var i = 0; i < jobs.length; i += 6) {
    final lines = await Future.wait([for (final j in jobs.skip(i).take(6)) Isolate.run(() => _table(j))]);
    lines.forEach(print);
  }
}

/// New players who spend their gold after every run: how many runs and minutes
/// each world takes, and how far they get on the endless road after that.
String _whole(double skill) {
  const players = 24;
  final runs = [for (final _ in eras) <int>[]], minutes = [for (final _ in eras) <double>[]], first = <int>[], tenth = <int>[], level = <int>[];
  for (var i = 0; i < players; i++) {
    final p = Profile(seed: i + 1);
    var seed = i * 977 + 11;
    Sim run({required int era, bool endless = false}) {
      final bow = [for (final w in weapons) if (w.isBow && w.atLevel <= p.level(Upgrade.weapon)) w.id].last;
      final s = playRun(era: era, seed: seed += 31, loadout: p.loadout(era).wearing(arm: bow, hero: 0, outfit: 0), skill: skill, endless: endless, maxTime: 1500);
      p.payRun(s);
      p.advance(MissionKind.kills, s.kills);
      p.advance(MissionKind.headshots, s.headshots);
      p.advance(MissionKind.streak, s.bestStreak);
      p.advance(MissionKind.bosses, s.bossKills);
      if (!endless) p.advance(MissionKind.distance, (s.distance * 100).floor());
      while (true) {
        final u = [for (final u in Upgrade.values) if (p.canBuy(u)) u]..sort((a, b) => p.cost(a).compareTo(p.cost(b)));
        if (u.isEmpty) return s;
        p.buy(u.first);
      }
    }

    for (var era = 0; era < eras.length; era++) {
      var n = 0, time = 0.0;
      while (p.wins[era] == 0 && n < 99) {
        time += run(era: era).time;
        n++;
      }
      runs[era].add(n);
      minutes[era].add(time / 60);
    }
    level.add(p.level(Upgrade.weapon));
    final road = [for (var k = 0; k < 10; k++) run(era: 0, endless: true).metres];
    first.add(road.first);
    tenth.add(road.reduce(math.max));
  }
  T mid<T extends num>(List<T> l) => (l..sort())[l.length ~/ 2];
  return 'skill $skill: ${[for (final (i, r) in runs.indexed) 'world ${i + 1} in ${mid(r)} runs (${r.first}-${r.last}), ${mid(minutes[i]).toStringAsFixed(0)} min'].join(' | ')}'
      ' | then weapon ${mid(level)}, road ${mid(first)} m, best of ten ${mid(tenth)} m';
}

/// Four players on some days with the same hero and weapon: how far a quarter,
/// half and three quarters of their runs get.
String _daily(int kind) {
  final line = StringBuffer('day $kind hero ${Daily(kind).hero} weapon ${Daily(kind).arm} world ${Daily(kind).era + 1}: ');
  for (final skill in [0.0, 0.3, 0.7, 1.0]) {
    final all = [
      for (var i = 0; i < 60; i++) runToEnd(Daily(kind + Daily.kinds * (1800 + i ~/ 3)).start(), Bot(skill, i * 31 + 5), 1500).metres,
    ]..sort();
    line.write('| skill $skill: ${all[15]} ${all[30]} ${all[45]} ');
  }
  return line.toString();
}

String _table((String, int, Loadout, bool) job) {
  final (name, era, loadout, endless) = job;
  final line = StringBuffer('$name: ');
  for (final skill in [0.0, 0.3, 0.7]) {
    const n = 150;
    var far = 0.0, wins = 0, cards = 0, gold = 0.0, stuck = 0;
    for (var i = 0; i < n; i++) {
      final s = playRun(era: era, seed: i * 31 + 5, skill: skill, loadout: loadout, endless: endless, maxTime: endless ? 1500 : 400);
      far += endless ? s.metres / 100 : s.distance;
      if (s.phase == Phase.won) wins++;
      if (s.phase == Phase.running) stuck++;
      cards += s.level;
      gold += s.gold;
    }
    line.write('| skill $skill: ${(far / n * 100).toStringAsFixed(0)}${endless ? ' m' : '% win ${(wins / n * 100).toStringAsFixed(0)}%'} cards ${(cards / n).toStringAsFixed(1)} gold ${(gold / n).toStringAsFixed(0)}${stuck > 0 ? ' STILL GOING $stuck' : ''} ');
  }
  return line.toString();
}
