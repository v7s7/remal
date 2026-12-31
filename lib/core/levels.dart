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

  /// For the second star: this many beaten with a headshot (not the number of
  /// headshots, because strong shots need fewer). For the third: nobody came
  /// closer than this many metres. `tool/balance.dart stars` checks both.
  final int heads, near;

  /// How close together they come, 1 is normal.
  final double crowd;

  int get index => world * levelsPerWorld + n;
  bool get last => n == levelsPerWorld - 1;
  String? get boss => last ? eras[world].boss : null;

  /// Health of its enemies, as a share of what stands in [enemies].
  double get tough => levelTough(index);

  /// How many times that on hard.
  double get hard => hardHp[world].$1 * math.pow(hardHp[world].$2 / hardHp[world].$1, n / (levelsPerWorld - 1));

  int stars({required bool won, required int heads, required double closest}) => !won ? 0 : 1 + (heads >= this.heads ? 1 : 0) + (closest >= near ? 1 : 0);
}

const int levelsPerWorld = 10;
const double freshUntil = 0.32;

/// Rises level by level like a saw: after a giant or a boss it is a little
/// easier for a moment, so every new thing has room.
const _saw = [0.85, 0.96, 1.02, 0.95, 1.06, 0.94, 1.0, 1.04, 1.08, 1.05];
double levelTough(int i) {
  final w = i ~/ levelsPerWorld, n = i % levelsPerWorld;
  var t = _armed(i) * _handy[w == 0 ? 0 : 1][n] * _fairer[w] * eras[w].even * _saw[n] * math.pow(levelGrow[w], n);
  for (var k = 0; k < w; k++) {
    t *= math.pow(levelGrow[k], levelsPerWorld);
  }
  return t;
}

/// He has his big strike, jars and boulders to use since the version of December 2026, so his enemies have more health: how
/// many times, by the place of a level in its world, in the first world and in the others. A strike is worth most where many
/// small ones come, so the first level of a world got the most. Measured so that a player wins as often as before.
const _handy = [
  [0.36, 1.1, 1.4, 1.15, 1.0, 1.1, 1.17, 1.28, 1.44, 1.87],
  [2.1, 1.65, 1.55, 1.8, 1.55, 1.7, 1.65, 1.5, 1.6, 1.7],
];

/// The extra shots of Twin Shot and those that have gone through somebody are weaker since the end of December 2026
/// ([twinShare]), and his enemies run on when they are hit, so they have a little less health: how many times, by world.
/// Measured with `tool/balance.dart whole`, so that a player wins as often as before. On 31 December 2026 they got about 6% of it
/// back, from level 6 on, because every shot of a pull can be the headshot and a head is as high as it is painted.
const _fairer = [1.0, 0.985, 0.905, 0.89, 0.865, 0.815, 0.835];

/// His weapons climb the ladder of [weaponPower], and the enemies climb with them:
/// how many times their health at some levels (counted from 0), evenly in between.
/// The first ones stay as they are, for a beginner with one of the first bows.
/// `tool/balance.dart whole` shows who has which weapon where.
const _ladder = [(0, 1.0), (6, 1.0), (9, 1.3), (14, 1.35), (19, 1.7), (24, 2.05), (34, 2.3), (59, 2.85), (62, 2.9), (69, 3.0)];
double _armed(int i) {
  var k = 1;
  while (_ladder[k].$1 < i) {
    k++;
  }
  final ((a, from), (b, to)) = (_ladder[k - 1], _ladder[k]);
  return from * math.pow(to / from, (i - a) / (b - a));
}

// The big ones of level 8 in worlds 3 to 6 are fewer than in the first worlds: most
// players come there with the resin bow, which is slow with them.
const allLevels = [
  // the desert: first the ground, then the air, then the jumpers
  LevelDef(0, 0, 26, {'scorpion': 1}, fresh: 'scorpion', heads: 3, near: 10, crowd: 0.75),
  LevelDef(0, 1, 30, {'scorpion': 1, 'hyena': 1}, fresh: 'hyena', heads: 5, near: 5, crowd: 1.15),
  LevelDef(0, 2, 32, {'scorpion': 1, 'hyena': 2}, heads: 6, near: 5, crowd: 1.25),
  LevelDef(0, 3, 34, {'scorpion': 1, 'hyena': 1, 'kite': 1.4}, fresh: 'kite', heads: 8, near: 5, crowd: 1.15),
  LevelDef(0, 4, 38, {'scorpion': 1, 'hyena': 2, 'kite': 0.6}, giant: 'big_ibex', heads: 9, near: 5),
  LevelDef(0, 5, 36, {'scorpion': 0.8, 'hyena': 0.8, 'locust': 1.6}, fresh: 'locust', heads: 9, near: 5),
  LevelDef(0, 6, 40, {'hyena': 1.4, 'kite': 1, 'locust': 1}, heads: 9, near: 5, crowd: 1.1),
  LevelDef(0, 7, 42, {'ibex': 1.1, 'scorpion': 0.8, 'hyena': 1, 'kite': 0.6}, fresh: 'ibex', heads: 12, near: 5),
  LevelDef(0, 8, 46, {'ibex': 0.9, 'hyena': 1.2, 'kite': 1, 'locust': 1.1}, heads: 12, near: 5, crowd: 1.15),
  LevelDef(0, 9, 48, {'ibex': 0.7, 'scorpion': 0.8, 'hyena': 1.2, 'kite': 0.8, 'locust': 0.8}, heads: 14, near: 5),
  // the coast: men who run, march and hide behind shields
  LevelDef(1, 0, 34, {'corsair': 1}, fresh: 'corsair', heads: 12, near: 30, crowd: 1.35),
  LevelDef(1, 1, 36, {'corsair': 1, 'marine': 1.3}, fresh: 'marine', heads: 13, near: 20, crowd: 1.25),
  LevelDef(1, 2, 38, {'corsair': 1, 'marine': 1, 'crow': 1.3}, fresh: 'crow', heads: 12, near: 15),
  LevelDef(1, 3, 40, {'corsair': 1, 'marine': 0.6, 'crab': 1.6}, fresh: 'crab', heads: 9, near: 15),
  LevelDef(1, 4, 42, {'corsair': 1.4, 'marine': 1, 'crow': 0.6}, giant: 'big_brute', heads: 16, near: 15, crowd: 1.1),
  LevelDef(1, 5, 42, {'corsair': 1, 'marine_s': 1.4, 'crow': 0.5}, fresh: 'marine_s', heads: 15, near: 15),
  LevelDef(1, 6, 44, {'crab': 1.2, 'crow': 1.2, 'marine': 1}, heads: 13, near: 10, crowd: 1.1),
  LevelDef(1, 7, 46, {'brute': 1.1, 'corsair': 1.2, 'marine_s': 0.8}, fresh: 'brute', heads: 16, near: 20),
  LevelDef(1, 8, 50, {'brute': 0.8, 'marine_s': 0.8, 'corsair': 0.8, 'crab': 1, 'crow': 0.9}, heads: 18, near: 15, crowd: 1.15),
  LevelDef(1, 9, 52, {'brute': 0.7, 'marine': 1, 'corsair': 1, 'crab': 0.7, 'crow': 0.8}, heads: 20, near: 10),
  // the mountains: packs, birds that dive, and everything he has learned
  LevelDef(2, 0, 38, {'jackal': 1}, fresh: 'jackal', heads: 26, near: 30, crowd: 1.6),
  LevelDef(2, 1, 40, {'jackal': 1, 'wolf': 1.4}, fresh: 'wolf', heads: 23, near: 25, crowd: 1.35),
  LevelDef(2, 2, 42, {'jackal': 1, 'wolf': 0.8, 'vulture': 1.5}, fresh: 'vulture', heads: 14, near: 10, crowd: 0.85),
  LevelDef(2, 3, 44, {'jackal': 0.8, 'wolf': 0.8, 'baboon': 1.6}, fresh: 'baboon', heads: 13, near: 10, crowd: 0.85),
  LevelDef(2, 4, 46, {'jackal': 1.2, 'wolf': 1.4, 'vulture': 0.7}, giant: 'big_bear', heads: 20, near: 15, crowd: 1.1),
  LevelDef(2, 5, 46, {'wolf': 1.6, 'jackal': 1.4, 'brute_s': 0.8}, fresh: 'brute_s', heads: 18, near: 15, crowd: 0.9),
  LevelDef(2, 6, 48, {'baboon': 1.3, 'vulture': 1.3, 'wolf': 1}, heads: 14, near: 10),
  LevelDef(2, 7, 50, {'bear': 0.55, 'jackal': 1.1, 'baboon': 0.8}, fresh: 'bear', heads: 16, near: 15, crowd: 0.8),
  LevelDef(2, 8, 54, {'bear': 0.9, 'wolf': 1, 'vulture': 1, 'baboon': 1, 'brute_s': 0.6}, heads: 16, near: 10, crowd: 0.95),
  LevelDef(2, 9, 58, {'bear': 0.8, 'wolf': 1.2, 'jackal': 0.8, 'vulture': 0.8, 'baboon': 0.8}, heads: 25, near: 5, crowd: 0.9),
  // the Empty Quarter by night: what hides under the sand, and riders
  LevelDef(3, 0, 40, {'viper': 1}, fresh: 'viper', heads: 25, near: 30, crowd: 1.5),
  LevelDef(3, 1, 42, {'viper': 1, 'dhabb': 1.4}, fresh: 'dhabb', heads: 20, near: 15, crowd: 1.1),
  LevelDef(3, 2, 44, {'viper': 1, 'dhabb': 0.7, 'owl': 1.4}, fresh: 'owl', heads: 15, near: 10, crowd: 0.9),
  LevelDef(3, 3, 44, {'viper': 0.8, 'dhabb': 0.8, 'jerboa': 1.6}, fresh: 'jerboa', heads: 14, near: 15, crowd: 0.95),
  LevelDef(3, 4, 46, {'viper': 1.2, 'dhabb': 1.2, 'owl': 0.7}, giant: 'big_viper', heads: 18, near: 10),
  LevelDef(3, 5, 48, {'raider': 1.6, 'viper': 1, 'jerboa': 0.6}, fresh: 'raider', heads: 20, near: 15, crowd: 1.1),
  LevelDef(3, 6, 50, {'jerboa': 1.2, 'owl': 1.2, 'raider': 1}, heads: 16, near: 10),
  LevelDef(3, 7, 52, {'rider': 0.6, 'viper': 1.05, 'dhabb': 0.9}, fresh: 'rider', heads: 20, near: 10, crowd: 0.85),
  LevelDef(3, 8, 56, {'rider': 0.8, 'dhabb': 1, 'owl': 1, 'jerboa': 1, 'raider': 0.6}, heads: 18, near: 5, crowd: 0.95),
  LevelDef(3, 9, 60, {'rider': 0.6, 'viper': 1, 'dhabb': 0.8, 'owl': 0.8, 'jerboa': 0.8}, heads: 22, near: 5, crowd: 0.9),
  // the rains of Dhofar: packs, stones, a flag, and the longest leaps
  LevelDef(4, 0, 40, {'mongoose': 1}, fresh: 'mongoose', heads: 26, near: 25, crowd: 1.6),
  LevelDef(4, 1, 42, {'mongoose': 1, 'slinger': 1.3}, fresh: 'slinger', heads: 18, near: 20),
  LevelDef(4, 2, 44, {'mongoose': 1, 'slinger': 0.7, 'stork': 1.4}, fresh: 'stork', heads: 14, near: 10, crowd: 0.9),
  LevelDef(4, 3, 46, {'mongoose': 0.8, 'slinger': 0.6, 'caracal': 1.6}, fresh: 'caracal', heads: 13, near: 10, crowd: 0.9),
  LevelDef(4, 4, 48, {'mongoose': 1.2, 'slinger': 1, 'stork': 0.7}, giant: 'big_bull', heads: 18, near: 10),
  LevelDef(4, 5, 48, {'bearer': 0.9, 'mongoose': 1.4, 'slinger': 0.6}, fresh: 'bearer', heads: 20, near: 10),
  LevelDef(4, 6, 50, {'caracal': 1.2, 'stork': 1.2, 'slinger': 1}, heads: 14, near: 5, crowd: 0.95),
  LevelDef(4, 7, 52, {'bull': 0.68, 'mongoose': 1, 'bearer': 0.7}, fresh: 'bull', heads: 18, near: 10, crowd: 0.85),
  LevelDef(4, 8, 56, {'bull': 0.6, 'slinger': 0.9, 'stork': 1, 'caracal': 0.8, 'bearer': 0.5, 'mongoose': 0.6}, heads: 16, near: 5, crowd: 0.85),
  LevelDef(4, 9, 60, {'bull': 0.6, 'mongoose': 1.2, 'slinger': 0.8, 'stork': 0.8, 'caracal': 0.7}, heads: 22, near: 5, crowd: 0.9),
  // the black lava fields: everything is armoured, and stones break in two
  LevelDef(5, 0, 42, {'beetle': 1}, fresh: 'beetle', heads: 28, near: 30, crowd: 1.45),
  LevelDef(5, 1, 44, {'beetle': 1, 'porcupine': 1.3}, fresh: 'porcupine', heads: 18, near: 15),
  LevelDef(5, 2, 46, {'beetle': 1, 'porcupine': 0.7, 'eagle': 1.4}, fresh: 'eagle', heads: 15, near: 10, crowd: 0.9),
  LevelDef(5, 3, 46, {'beetle': 0.8, 'eagle': 0.5, 'basalt': 1.5}, fresh: 'basalt', heads: 20, near: 10, crowd: 0.85),
  LevelDef(5, 4, 48, {'beetle': 1.2, 'porcupine': 1, 'eagle': 0.7}, giant: 'big_basalt', heads: 18, near: 10),
  LevelDef(5, 5, 50, {'smith': 0.9, 'beetle': 1.4, 'porcupine': 0.8}, fresh: 'smith', heads: 18, near: 10, crowd: 0.85),
  LevelDef(5, 6, 52, {'basalt': 1, 'eagle': 1.2, 'porcupine': 1}, heads: 18, near: 5, crowd: 0.9),
  LevelDef(5, 7, 54, {'oryx': 0.85, 'beetle': 1, 'basalt': 0.7}, fresh: 'oryx', heads: 18, near: 10, crowd: 0.84),
  LevelDef(5, 8, 58, {'oryx': 0.8, 'smith': 0.6, 'eagle': 1, 'porcupine': 1, 'basalt': 0.8, 'beetle': 0.6}, heads: 18, near: 5, crowd: 0.82),
  LevelDef(5, 9, 60, {'oryx': 0.3, 'smith': 0.3, 'beetle': 1.4, 'porcupine': 0.6, 'eagle': 0.8, 'basalt': 0.6}, heads: 20, near: 5, crowd: 0.62),
  // the Arab future: machines that carry, mend, deceive and shield each other
  LevelDef(6, 0, 42, {'fennec': 1}, fresh: 'fennec', heads: 30, near: 30, crowd: 1.4),
  LevelDef(6, 1, 44, {'fennec': 1.3, 'fixer': 1}, fresh: 'fixer', heads: 18, near: 15),
  LevelDef(6, 2, 46, {'fennec': 0.8, 'fixer': 0.6, 'lantern': 1.4}, fresh: 'lantern', heads: 14, near: 10, crowd: 0.9),
  LevelDef(6, 3, 46, {'fennec': 1, 'lantern': 0.5, 'gazelle': 1.4}, fresh: 'gazelle', heads: 15, near: 10, crowd: 0.9),
  LevelDef(6, 4, 48, {'fennec': 1.2, 'fixer': 0.8, 'gazelle': 0.8}, giant: 'big_hawk', heads: 18, near: 10, crowd: 0.95),
  LevelDef(6, 5, 50, {'sentinel': 1.1, 'fennec': 1.2, 'fixer': 0.8}, fresh: 'sentinel', heads: 18, near: 10, crowd: 0.9),
  LevelDef(6, 6, 52, {'gazelle': 1, 'lantern': 1.1, 'fixer': 0.8, 'fennec': 0.6}, heads: 15, near: 5, crowd: 0.9),
  LevelDef(6, 7, 54, {'camel': 1, 'fennec': 1, 'sentinel': 0.8}, fresh: 'camel', heads: 29, near: 10, crowd: 0.84),
  LevelDef(6, 8, 58, {'camel': 0.6, 'sentinel': 0.8, 'lantern': 0.9, 'gazelle': 0.9, 'fixer': 0.8, 'fennec': 0.6}, heads: 18, near: 5, crowd: 0.82),
  LevelDef(6, 9, 60, {'camel': 0.3, 'sentinel': 0.5, 'lantern': 0.7, 'gazelle': 0.7, 'fixer': 0.6, 'fennec': 1.2}, heads: 18, near: 5, crowd: 0.65),
];
