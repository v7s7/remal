// Makes the ten trainers of the duel: dart run tool/trainers.dart (or only some of them: dart run tool/trainers.dart 10)
// Run it again whenever `duelRules` changes.
import 'dart:io';
import 'dart:isolate';

import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/core/trainers.g.dart';

/// Points of each trainer. The first ones fall early, the last ones are a
/// lot of work for somebody good.
const _points = [380, 560, 740, 900, 1050, 1200, 1350, 1500, 1680, 1900];

/// The run closest to the points he should have, among many roads with his
/// weapon and his world. He must still stand at the end, or at least late.
(String, int) _find(int step) {
  final want = _points[step - 1], skill = 0.15 + 0.85 * (step - 1) / (trainers - 1), arms = duelArms;
  final found = <(int, String, int, int)>[];
  for (var i = 0; i < 120; i++) {
    // the weapons in turn, the worlds one after the other
    final seed = (step - 1) % arms + arms * (((step - 1) ~/ 4) % duelWorlds + duelWorlds * (i + 11 * step));
    final run = playDuel(skill, seed, hero: step % 5, outfit: step ~/ 2 % outfitPrices.length), r = Rival(run), points = r.finish();
    final off = (points - want).abs() + (r.sim.phase == Phase.won ? 0 : (step < 3 ? 40 : 300));
    found.add((off, run.code, points, seed));
  }
  found.sort((a, b) => a.$1.compareTo(b.$1));
  // the best a road can give is no goal for anybody: sharp players have to win there now and then,
  // but not nearly always against the last one
  final fair = found.take(30).where((f) => switch (_wins(f.$4, f.$3)) { final w => w >= 4 && (step < trainers || w <= 6) }).firstOrNull ?? found.first;
  return (fair.$2, fair.$3);
}

/// How many of twelve sharp players get more than [points] on this road.
int _wins(int seed, int points) => [for (var i = 0; i < 12; i++) if (Rival(playDuel(0.86 + i * 0.01, seed)).finish() > points) 1].length;

void main(List<String> only) async {
  final out = StringBuffer('// Made by tool/trainers.dart. Do not edit by hand.\n\nconst trainerCodes = [\n'), all = <(String, int)>[];
  for (var i = 1; i <= trainers; i += 5) {
    all.addAll(await Future.wait([for (var k = i; k < i + 5; k++) only.isEmpty || only.contains('$k') ? Isolate.run(() => _find(k)) : Future.value((trainerCodes[k - 1], trainerPoints[k - 1]))]));
  }
  for (final (i, (code, points)) in all.indexed) {
    final r = DuelRun.read(code)!;
    stdout.writeln('trainer ${i + 1}: $points points, weapon ${duelArm(r.seed)}, world ${duelEra(r.seed) + 1}, ${code.length} letters');
    out.writeln("  '$code',");
  }
  out.writeln('];\n\n/// What each of them gets.\nconst trainerPoints = [${all.map((r) => r.$2).join(', ')}];');
  File('lib/core/trainers.g.dart').writeAsStringSync(out.toString());
}
