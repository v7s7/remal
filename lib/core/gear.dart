import 'dart:math' as math;

import 'balance.dart';
import 'levels.dart';

/// Where a piece of gear is worn. His weapon has its own place.
enum Slot { quiver, boots, guard, skin, glass, vest }

/// The levels of every world that bring a piece, in the order of [Slot].
const gearLevels = [1, 2, 4, 5, 7, 9];

/// One of 42 pieces: six for each world. Every piece comes from one known
/// level, never by chance, and he owns each of them once.
class GearDef {
  const GearDef(this.id);

  final int id;

  int get world => id ~/ Slot.values.length;
  Slot get slot => Slot.values[id % Slot.values.length];

  /// The level whose first win brings it.
  int get from => world * levelsPerWorld + gearLevels[slot.index];

  /// What it gives at a step, as a share (0.12 = 12% more). Later worlds have
  /// stronger pieces.
  double power(int step) => step <= 0 ? 0 : _base[slot]! * (slot == Slot.vest ? _calm : _worth)[world] * (step + 2);

  /// Every set is better than the one before it, by less each time.
  static const _worth = [1.0, 1.6, 2.2, 2.7, 3.1, 3.4, 3.65];

  /// Nothing makes a boulder harmless, so the vests grow more slowly.
  static const _calm = [1.0, 1.6, 2.2, 2.32, 2.41, 2.49, 2.55];

  static const _base = {Slot.quiver: 0.03, Slot.boots: 0.03, Slot.guard: 0.015, Slot.skin: 0.04, Slot.glass: 0.04, Slot.vest: 0.03};
}

final gear = [for (var i = 0; i < eras.length * Slot.values.length; i++) GearDef(i)];

/// The piece a level brings, or null.
GearDef? gearFrom(int level) {
  for (final g in gear) {
    if (g.from == level) return g;
  }
  return null;
}

const int gearSteps = 10;

/// Colour of the frame, 0-4: white, green, blue, purple, gold.
int gearTier(int step) => (step - 1).clamp(0, gearSteps - 1) ~/ 2;

/// What the next step costs: gold, and the material of the piece's world.
(int gold, int stuff) gearCost(GearDef g, int step) => ((40 * (1 + g.world) * math.pow(1.42, step - 1)).round(), 1 + step);

/// What all steps up to [step] have cost: gold, and material.
(int gold, int stuff) gearSpent(GearDef g, int step) {
  var gold = 0, stuff = 0;
  for (var n = 1; n < step; n++) {
    final (a, b) = gearCost(g, n);
    gold += a;
    stuff += b;
  }
  return (gold, stuff);
}

/// Material for a win: the first time, every new star, and every other time.
const int stuffFirst = 4, stuffStar = 2, stuffAgain = 1, stuffMedal = 6, stuffHard = 2;

/// A vest from this step on lets him survive one more time.
const int vestWind = 5;

/// What everything he wears adds up to. Shares, 0 = nothing.
class Worn {
  const Worn({this.damage = 0, this.xp = 0, this.rate = 0, this.gold = 0, this.head = 0, this.calm = 0, this.winds = 0, this.cards = 0});

  /// [steps] has the step of every piece in [gear], [on] the pieces he wears.
  factory Worn.of(List<int> steps, Iterable<int> on) {
    double sum(Slot s) => on.where((i) => gear[i].slot == s).fold(0.0, (v, i) => v + gear[i].power(steps[i]));
    final sets = [for (var w = 0; w < gear.length ~/ Slot.values.length; w++) on.where((i) => gear[i].world == w).length];
    bool any(int n) => sets.any((c) => c >= n);
    return Worn(
      damage: sum(Slot.quiver) + (any(4) ? 0.15 : 0),
      xp: sum(Slot.boots),
      rate: sum(Slot.guard),
      gold: sum(Slot.skin) + (any(2) ? 0.10 : 0),
      head: sum(Slot.glass),
      calm: math.min(0.9, sum(Slot.vest)),
      winds: on.any((i) => gear[i].slot == Slot.vest && steps[i] >= vestWind) ? 1 : 0,
      cards: any(6) ? 1 : 0,
    );
  }

  /// Damage, experience, fire rate, gold, and what a headshot adds.
  final double damage, xp, rate, gold, head;

  /// Share of the dizzy time a boulder no longer costs him.
  final double calm;

  /// More Second Winds, and more powers to choose at the start.
  final int winds, cards;
}
