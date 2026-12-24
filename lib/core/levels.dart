import 'dart:math' as math;

import 'balance.dart';

/// One level of a world. A new enemy comes alone at first, then mixed with the
/// ones he already knows. Nothing here is left to chance except the order.
class LevelDef {
  const LevelDef(this.world, this.n, this.length, this.foes, {this.fresh, this.giant, this.heads = 5, this.near = 60, this.crowd = 1});

  /// Its world, and its place in it, 0-9.
  final int world, n;

  /// Seconds of walking before the last enemy.
  final double length;

  /// Who comes, and how often compared with the others.
  final Map<String, double> foes;

  /// Seen here for the first time: alone until [freshUntil] of the way.
  final String? fresh;

  /// A very big one that comes near the end.
  final String? giant;

  /// For the second star: this many headshots. For the third: nobody came
  /// closer than this many metres (tenths of the way to the edge are shown).
  final int heads, near;

  /// How close together they come, 1 is normal.
  final double crowd;

  int get index => world * levelsPerWorld + n;
  bool get last => n == levelsPerWorld - 1;
  String? get boss => last ? eras[world].boss : null;

  /// Health of its enemies, as a share of what stands in [enemies].
  double get tough => levelTough(index);

  int stars({required bool won, required int headshots, required double closest}) => !won ? 0 : 1 + (headshots >= heads ? 1 : 0) + (closest >= near ? 1 : 0);
}

const int levelsPerWorld = 10;
const double freshUntil = 0.32;

/// Rises level by level like a saw: after a giant or a boss it is a little
/// easier for a moment, so every new thing has room.
const _saw = [0.85, 0.96, 1.02, 0.95, 1.06, 0.94, 1.0, 1.04, 1.08, 1.05];
double levelTough(int i) {
  final w = i ~/ levelsPerWorld, n = i % levelsPerWorld;
  var t = eras[w].even * _saw[n] * math.pow(levelGrow[w], n);
  for (var k = 0; k < w; k++) {
    t *= math.pow(levelGrow[k], levelsPerWorld);
  }
  return t;
}

const allLevels = [
  // the desert: first the ground, then the air, then the jumpers
  LevelDef(0, 0, 26, {'scorpion': 1}, fresh: 'scorpion', heads: 10, near: 20, crowd: 0.8),
  LevelDef(0, 1, 30, {'scorpion': 1, 'hyena': 1}, fresh: 'hyena', heads: 15, near: 30, crowd: 1.15),
  LevelDef(0, 2, 32, {'scorpion': 1, 'hyena': 2}, heads: 20, near: 30, crowd: 1.25),
  LevelDef(0, 3, 34, {'scorpion': 1, 'hyena': 1, 'kite': 1.4}, fresh: 'kite', heads: 20, near: 30, crowd: 1.15),
  LevelDef(0, 4, 38, {'scorpion': 1, 'hyena': 2, 'kite': 0.6}, giant: 'big_ibex', heads: 35, near: 20),
  LevelDef(0, 5, 36, {'scorpion': 0.8, 'hyena': 0.8, 'locust': 1.6}, fresh: 'locust', heads: 20, near: 30),
  LevelDef(0, 6, 40, {'hyena': 1.4, 'kite': 1, 'locust': 1}, heads: 30, near: 30, crowd: 1.1),
  LevelDef(0, 7, 42, {'ibex': 1.1, 'scorpion': 0.8, 'hyena': 1, 'kite': 0.6}, fresh: 'ibex', heads: 50, near: 20),
  LevelDef(0, 8, 46, {'ibex': 0.9, 'hyena': 1.2, 'kite': 1, 'locust': 1.1}, heads: 45, near: 20, crowd: 1.15),
  LevelDef(0, 9, 48, {'ibex': 0.7, 'scorpion': 0.8, 'hyena': 1.2, 'kite': 0.8, 'locust': 0.8}, heads: 45, near: 20),
  // the coast: men who run, march and hide behind shields
  LevelDef(1, 0, 34, {'corsair': 1}, fresh: 'corsair', heads: 15, near: 40, crowd: 1.35),
  LevelDef(1, 1, 36, {'corsair': 1, 'marine': 1.3}, fresh: 'marine', heads: 20, near: 40, crowd: 1.25),
  LevelDef(1, 2, 38, {'corsair': 1, 'marine': 1, 'crow': 1.3}, fresh: 'crow', heads: 25, near: 30),
  LevelDef(1, 3, 40, {'corsair': 1, 'marine': 0.6, 'crab': 1.6}, fresh: 'crab', heads: 15, near: 30),
  LevelDef(1, 4, 42, {'corsair': 1.4, 'marine': 1, 'crow': 0.6}, giant: 'big_brute', heads: 50, near: 20, crowd: 1.1),
  LevelDef(1, 5, 42, {'corsair': 1, 'marine_s': 1.4, 'crow': 0.5}, fresh: 'marine_s', heads: 35, near: 30),
  LevelDef(1, 6, 44, {'crab': 1.2, 'crow': 1.2, 'marine': 1}, heads: 40, near: 15, crowd: 1.1),
  LevelDef(1, 7, 46, {'brute': 1.1, 'corsair': 1.2, 'marine_s': 0.8}, fresh: 'brute', heads: 60, near: 20),
  LevelDef(1, 8, 50, {'brute': 0.8, 'marine_s': 0.8, 'corsair': 0.8, 'crab': 1, 'crow': 0.9}, heads: 55, near: 15, crowd: 1.15),
  LevelDef(1, 9, 52, {'brute': 0.7, 'marine': 1, 'corsair': 1, 'crab': 0.7, 'crow': 0.8}, heads: 70, near: 10),
  // the mountains: packs, birds that dive, and everything he has learned
  LevelDef(2, 0, 38, {'jackal': 1}, fresh: 'jackal', heads: 25, near: 40, crowd: 1.6),
  LevelDef(2, 1, 40, {'jackal': 1, 'wolf': 1.4}, fresh: 'wolf', heads: 30, near: 40, crowd: 1.35),
  LevelDef(2, 2, 42, {'jackal': 1, 'wolf': 0.8, 'vulture': 1.5}, fresh: 'vulture', heads: 30, near: 10, crowd: 0.85),
  LevelDef(2, 3, 44, {'jackal': 0.8, 'wolf': 0.8, 'baboon': 1.6}, fresh: 'baboon', heads: 40, near: 15, crowd: 0.85),
  LevelDef(2, 4, 46, {'jackal': 1.2, 'wolf': 1.4, 'vulture': 0.7}, giant: 'big_bear', heads: 60, near: 15, crowd: 1.1),
  LevelDef(2, 5, 46, {'wolf': 1.6, 'jackal': 1.4, 'brute_s': 0.8}, fresh: 'brute_s', heads: 65, near: 15, crowd: 0.95),
  LevelDef(2, 6, 48, {'baboon': 1.3, 'vulture': 1.3, 'wolf': 1}, heads: 60, near: 10),
  LevelDef(2, 7, 50, {'bear': 1.1, 'jackal': 1, 'baboon': 0.9}, fresh: 'bear', heads: 95, near: 15),
  LevelDef(2, 8, 54, {'bear': 0.9, 'wolf': 1, 'vulture': 1, 'baboon': 1, 'brute_s': 0.6}, heads: 100, near: 10, crowd: 0.95),
  LevelDef(2, 9, 58, {'bear': 0.8, 'wolf': 1.2, 'jackal': 0.8, 'vulture': 0.8, 'baboon': 0.8}, heads: 110, near: 5, crowd: 0.9),
];
