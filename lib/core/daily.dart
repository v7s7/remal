import 'balance.dart';
import 'sim.dart';

/// What everybody plays on one day: the same hero, weapon, strength, world and
/// enemies, so only skill decides. The goals and their gold are shown before
/// he starts, and nothing in it is left to chance.
class Daily {
  Daily(this.day) : _d = _days[day % _days.length];

  /// See [dayNumber].
  final int day;
  final (int hero, int outfit, int arm, int weapon, int rate, int era, List<int> goals) _d;

  int get hero => _d.$1;
  int get outfit => _d.$2;
  int get arm => _d.$3;
  int get era => _d.$6;

  /// Metres for one, two and three stars.
  List<int> get goals => _d.$7;

  /// Other enemies every day, but the same ones for everybody.
  int get seed => 7919 * day + 13;

  int stars(int metres) => goals.where((g) => metres >= g).length;

  Loadout loadout({required int best, required bool aimLine}) => Loadout(weapon: _d.$4, rate: _d.$5, bestRoad: best, aimLine: aimLine, arm: arm, hero: hero, outfit: outfit);

  Sim start({int best = 0, bool aimLine = true}) => Sim(era: eras[era], loadout: loadout(best: best, aimLine: aimLine), seed: seed, endless: true, daily: day);

  static int get kinds => _days.length;

  /// The goals come from `dart run tool/balance.dart daily`: most beginners get
  /// one star, half of the middling players two, a quarter of the good ones all.
  static const _days = [
    (0, 1, 1, 4, 4, 0, [200, 500, 800]),
    (1, 0, 4, 4, 4, 1, [200, 350, 600]),
    (3, 2, 2, 5, 4, 2, [250, 400, 900]),
    (2, 1, 6, 5, 4, 1, [300, 500, 900]),
    (4, 0, 3, 4, 4, 0, [250, 650, 850]),
    (0, 2, 7, 5, 4, 2, [200, 350, 800]),
    (1, 2, 0, 4, 4, 0, [200, 500, 700]),
    (3, 1, 5, 4, 4, 1, [300, 600, 1000]),
    (2, 2, 3, 5, 4, 2, [250, 600, 950]),
    (4, 1, 6, 4, 4, 0, [300, 550, 850]),
    (1, 1, 2, 5, 4, 2, [250, 350, 900]),
  ];
}

/// Gold for the first, second and third star. Each is paid once a day.
int dailyReward(int star, int erasUnlocked) => (const [30, 60, 120][star - 1] * (1 + 0.5 * (erasUnlocked - 1))).round();
