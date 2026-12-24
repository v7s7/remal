import 'balance.dart';
import 'levels.dart';

/// The enemy book: everybody he can meet, in the order he meets them, a page
/// for every world.
final List<List<String>> book = [
  for (var w = 0; w < eras.length; w++)
    [
      for (final l in allLevels.where((l) => l.world == w))
        for (final id in [?l.fresh, ?l.giant, ?l.boss]) id,
    ],
];

/// The level where he meets one for the first time.
int firstMet(String id) => allLevels.firstWhere((l) => l.fresh == id || l.giant == id || l.boss == id).index;

bool isGiant(String id) => enemies[id]!.isBoss || enemies[id]!.scale > 1;

/// How many he has to beat for the three prizes of a page.
List<int> bookGoals(String id) => isGiant(id)
    ? const [1, 5, 20]
    : switch (enemies[id]!.rank) {
        Rank.tank => const [10, 50, 150],
        Rank.medium => const [20, 100, 350],
        _ => const [30, 150, 500],
      };

/// The gold for one of them. Shown before, always the same.
int bookGold(String id, int step) => ((isGiant(id) ? const [40, 150, 500] : const [20, 80, 250])[step] * (1 + 0.5 * (firstMet(id) ~/ levelsPerWorld))).round();

/// Stars of one world, and what they bring: gold and the material of the world.
const starGoals = [10, 20, 30];
(int gold, int stuff) starPrize(int world, int step) => (const [60, 180, 500][step] * (1 + world), const [4, 8, 14][step]);
