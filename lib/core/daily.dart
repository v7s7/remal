import 'balance.dart';
import 'sim.dart';

/// What everybody plays on one day: the same hero, weapon, strength, world and
/// enemies, so only skill decides. The goals and their gold are shown before
/// he starts, and nothing in it is left to chance.
class Daily {
  Daily(this.day) : _d = _days[day % (day < laterFrom ? _firstDays : (day < futureFrom ? _laterDays : _days.length))];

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

  Loadout loadout({required int best, required bool aimLine}) => Loadout(weapon: _d.$4, rate: _d.$5, bestRoad: best, aimLine: aimLine, arm: arm, hero: hero, outfit: outfit, lent: true);

  Sim start({int best = 0, bool aimLine = true}) => Sim(era: eras[era], loadout: loadout(best: best, aimLine: aimLine), seed: seed, endless: true, daily: day);

  static int get kinds => _days.length;

  /// The days in the later worlds joined on 27 December 2026. Before that day
  /// the first eleven took turns, so nobody's road changed in the middle of it.
  static const int laterFrom = 20814, _firstDays = 11;

  /// And the days in the Arab future on 3 January 2027.
  static const int futureFrom = 20821, _laterDays = 17;

  /// The goals come from `dart run tool/balance.dart daily`: most beginners get
  /// one star, half of the middling players two, a quarter of the good ones all.
  static const _days = [
    (0, 1, 1, 4, 4, 0, [200, 650, 950]),
    (1, 0, 4, 4, 4, 1, [200, 300, 500]),
    (3, 2, 2, 5, 4, 2, [250, 500, 950]),
    (2, 1, 6, 5, 4, 1, [300, 750, 900]),
    (4, 0, 3, 4, 4, 0, [300, 750, 900]),
    (0, 2, 7, 5, 4, 2, [200, 350, 600]),
    (1, 2, 0, 4, 4, 0, [250, 500, 850]),
    (3, 1, 5, 4, 4, 1, [350, 700, 1100]),
    (2, 2, 3, 5, 4, 2, [250, 450, 800]),
    (4, 1, 6, 4, 4, 0, [300, 650, 900]),
    (1, 1, 2, 5, 4, 2, [250, 350, 650]),
    (5, 0, 8, 6, 5, 3, [150, 600, 950]),
    (0, 0, 10, 6, 5, 4, [150, 300, 500]),
    (6, 0, 1, 6, 5, 5, [120, 250, 500]),
    (3, 0, 11, 6, 5, 3, [250, 750, 1300]),
    (5, 1, 9, 6, 5, 4, [120, 200, 400]),
    (6, 2, 7, 6, 5, 5, [100, 250, 350]),
    (4, 2, 12, 6, 5, 6, [150, 300, 400]),
    (1, 0, 9, 6, 5, 6, [100, 200, 250]),
  ];
}

/// Stars of one week (it begins on Sunday) that bring a prize, and the prizes:
/// gold, and material of his newest world. A beginner with a star a day gets
/// the first, a good player with two or three a day gets them all.
const weekGoals = [5, 10, 15];
/// [worth] is what a level costs him ([levelWorth]).
(int gold, int stuff) weekPrize(int step, int erasUnlocked, int worth) => (grownGold(const [80, 160, 320][step] * (1 + 0.5 * (erasUnlocked - 1)), const [0.3, 0.6, 1.2][step], worth), const [3, 6, 10][step]);

/// Gold for the first, second and third star. Each is paid once a day.
int dailyReward(int star, int erasUnlocked, int worth) => grownGold(const [30, 60, 120][star - 1] * (1 + 0.5 * (erasUnlocked - 1)), const [0.15, 0.25, 0.5][star - 1], worth);
