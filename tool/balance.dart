// ignore_for_file: avoid_print
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/bot.dart';
import 'package:rimal2/core/sim.dart';

/// dart run tool/balance.dart : how far bots of different skill get.
void main(List<String> args) {
  for (final era in args.isEmpty ? [0, 1] : [int.parse(args.first)]) {
    for (final (w, r) in [(0, 0), (2, 2), (4, 3), (6, 5), (9, 7)]) {
      final line = StringBuffer('era ${era + 1} weapon $w rate $r: ');
      for (final skill in [0.0, 0.3, 0.7]) {
        const n = 200;
        var d = 0.0, wins = 0, lv = 0, gold = 0.0, stuck = 0;
        for (var i = 0; i < n; i++) {
          final s = playRun(era: era, seed: i * 31 + 5, skill: skill, loadout: Loadout(weapon: w, rate: r));
          d += s.distance;
          if (s.phase == Phase.won) wins++;
          if (s.phase == Phase.running) stuck++;
          lv += s.level;
          gold += s.gold;
        }
        line.write('| skill $skill: ${(d / n * 100).toStringAsFixed(0)}% win ${(wins / n * 100).toStringAsFixed(0)}% cards ${(lv / n).toStringAsFixed(1)} gold ${(gold / n).toStringAsFixed(0)}${stuck > 0 ? ' STUCK $stuck' : ''} ');
      }
      print(line);
    }
  }
  print('fire cap check: bow ${eras[0].fireRate * rateMul(12)} x1.54, musket ${eras[1].fireRate * rateMul(12)} x1.54');
}
