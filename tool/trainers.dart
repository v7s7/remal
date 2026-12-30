// Makes the ten trainers of the duel: dart run tool/trainers.dart
// Run it again whenever `duelRules` changes.
import 'dart:io';
import 'dart:isolate';

import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/sim.dart';

/// Points of each trainer. The first ones fall early, the last ones are a
/// lot of work for somebody good.
const _points = [380, 560, 740, 900, 1050, 1200, 1350, 1500, 1680, 1900];

/// The run closest to the points he should have, among many roads with his
/// weapon and his world. He must still stand at the end, or at least late.
(String, int) _find(int step) {
  final want = _points[step - 1], skill = 0.15 + 0.85 * (step - 1) / (trainers - 1), arms = duelArms;
  (int, String, int)? best;
  for (var i = 0; i < 120; i++) {
    // the weapons in turn, the worlds one after the other
    final seed = (step - 1) % arms + arms * (((step - 1) ~/ 4) % duelWorlds + duelWorlds * (i + 11 * step));
    final run = playDuel(skill, seed, hero: step % 5, outfit: step ~/ 2 % outfitPrices.length), r = Rival(run), points = r.finish();
    final off = (points - want).abs() + (r.sim.phase == Phase.won ? 0 : (step < 3 ? 40 : 300));
    if (best == null || off < best.$1) best = (off, run.code, points);
  }
  return (best!.$2, best.$3);
}

void main() async {
  final out = StringBuffer('// Made by tool/trainers.dart. Do not edit by hand.\n\nconst trainerCodes = [\n'), all = <(String, int)>[];
  for (var i = 1; i <= trainers; i += 5) {
    all.addAll(await Future.wait([for (var k = i; k < i + 5; k++) Isolate.run(() => _find(k))]));
  }
  for (final (i, (code, points)) in all.indexed) {
    final r = DuelRun.read(code)!;
    stdout.writeln('trainer ${i + 1}: $points points, weapon ${duelArm(r.seed)}, world ${duelEra(r.seed) + 1}, ${code.length} letters');
    out.writeln("  '$code',");
  }
  out.writeln('];\n\n/// What each of them gets.\nconst trainerPoints = [${all.map((r) => r.$2).join(', ')}];');
  File('lib/core/trainers.g.dart').writeAsStringSync(out.toString());
}
