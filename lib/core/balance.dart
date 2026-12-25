import 'dart:math' as math;

import 'art_data.g.dart';
import 'exact.dart' as exact;

/// Every number that decides how the game plays lives here.

const double stageW = 880, stageH = 440;
const double heroX = 110;

/// An enemy this close to the hero has overrun him.
const double reach = 30;

/// How far right enemies appear (outside the widest phone screens).
const double spawnX = 960;

/// The hero's sash (the point his upper body turns around) above the ground.
const double waistY = 55;
const double walkSpeed = 30;
const double enemySpeedScale = 1.6;
const double aimMin = -30 * math.pi / 180, aimMax = 40 * math.pi / 180;

// ---- weapons ----

enum WeaponKind { bow, gun }

/// Every weapon can be used by every hero in every world. The numbers are for
/// upgrade level 0. Around one normal hit a second is the yardstick.
class WeaponDef {
  const WeaponDef(
    this.id,
    this.kind, {
    required this.damage,
    required this.rate,
    required this.cap,
    required this.speed,
    this.pierce = 0,
    this.head = 0,
    this.pellets = 1,
    this.splash = 0,
    this.price = 0,
    this.atLevel = 0,
  });

  final int id;
  final WeaponKind kind;

  /// Damage of one hit, shots per second, and the most shots per second.
  final double damage, rate, cap;
  final double speed;

  /// Enemies a shot passes through, and what a headshot adds to the damage.
  final int pierce;
  final double head;
  final int pellets;

  /// Share of the damage that enemies close to the hit take.
  final double splash;

  /// Gold it costs, or the weapon level that brings it.
  final int price, atLevel;

  bool get isBow => kind == WeaponKind.bow;
}

// The first caps (1.5 and 0.9) were reached at fire-rate level 3, which made
// levels 4-12 and Quick Hands worthless. These caps keep every level useful.
const weapons = [
  WeaponDef(0, WeaponKind.bow, damage: 1, rate: 1, cap: 3.2, speed: 1500),
  WeaponDef(1, WeaponKind.bow, damage: 0.70, rate: 1.5, cap: 4.4, speed: 1650, atLevel: 5),
  WeaponDef(2, WeaponKind.bow, damage: 0.95, rate: 1, cap: 3.2, speed: 1600, head: 0.6, atLevel: 10),
  WeaponDef(3, WeaponKind.bow, damage: 1.6, rate: 0.6, cap: 2, speed: 1900, pierce: 1, atLevel: 15),
  WeaponDef(4, WeaponKind.gun, damage: 5 / 3, rate: 0.6, cap: 1.9, speed: 2400),
  WeaponDef(5, WeaponKind.gun, damage: 3, rate: 0.36, cap: 1.2, speed: 3000, pierce: 1, price: 600),
  WeaponDef(6, WeaponKind.gun, damage: 0.68, rate: 0.6, cap: 1.9, speed: 2300, pellets: 3, price: 1200),
  WeaponDef(7, WeaponKind.gun, damage: 1.5, rate: 0.6, cap: 1.9, speed: 2400, splash: 0.5, price: 3000),
];

/// The musket that comes with the second world.
const int firstGun = 4;
const double splashRange = 60, pelletSpread = 0.045;

/// How long the weapons are in his hands.
const double bowLength = 71, gunLength = 56;

// ---- heroes ----

class HeroDef {
  const HeroDef(this.id, {this.price = 0, this.afterEra = -1});

  final String id;
  final int price;

  /// Comes with the first win of this world.
  final int afterEra;
}

const heroes = [
  HeroDef('archer'),
  HeroDef('falconer', price: 300),
  HeroDef('nokhatha', price: 900),
  HeroDef('guard', afterEra: 2),
  HeroDef('knight', price: 2500),
];
const int falconer = 1, nokhatha = 2, guard = 3, knight = 4;

const outfitPrices = [0, 150, 350];

const double falconEvery = 7, falconFlight = 0.45, falconHit = 1.6;
const double netEvery = 9, netFlight = 0.3, netRange = 260, netHold = 2.2, netHoldBoss = 0.8;
const double nokhathaGold = 0.15, guardRate = 0.92, knightHead = 0.6;

/// Where the hands are in a picture of a hero, measured from his sash, y down:
/// the hand on the string or trigger, and the hand under the arrow or barrel.
((double, double), (double, double)) handsOf(int hero, String pose) {
  final h = heroHands['${heroes[hero].id}_$pose']!;
  final bow = pose.startsWith('draw');
  return ((h.length > 6 ? h[6] : h[0] - 20, h.length > 6 ? h[7] : h[1] - 7), (h[0], h[1] - (bow ? 2.6 : 0)));
}

/// Angle of the arrow or barrel in a picture, y down.
double axisOf(int hero, String pose) {
  final (b, f) = handsOf(hero, pose);
  return exact.atan2(f.$2 - b.$2, f.$1 - b.$1);
}

/// Where shots leave the weapon at a level aim, measured from the sash, y up.
(double, double) muzzleOf(int hero, WeaponDef weapon) => _muzzles[hero * 2 + (weapon.isBow ? 0 : 1)];

final List<(double, double)> _muzzles = [
  for (var h = 0; h < heroes.length; h++)
    for (final bow in [true, false]) _muzzle(h, bow),
];

(double, double) _muzzle(int hero, bool bow) {
  final pose = bow ? 'draw4' : 'musket1', a = -axisOf(hero, pose);
  final (b, f) = handsOf(hero, pose);
  final x = b.$1 * exact.cos(a) - b.$2 * exact.sin(a), y = b.$1 * exact.sin(a) + b.$2 * exact.cos(a);
  final reach = math.sqrt((f.$1 - b.$1) * (f.$1 - b.$1) + (f.$2 - b.$2) * (f.$2 - b.$2));
  if (bow) return (x + reach + 7, -y);
  final g = weaponShape[firstGun];
  return (x + gunLength * 0.8, -y + (g[2] - g[3]) * gunLength / g[0]);
}

// ---- worlds ----

class EraDef {
  const EraDef({
    required this.id,
    required this.hpMul,
    required this.length,
    required this.weak,
    required this.medium,
    required this.tank,
    required this.flyer,
    required this.boss,
    required this.jumper,
    required this.shielded,
    this.even = 1,
  });

  final int id;
  final double hpMul, length;

  /// Makes the enemies of every world equally tough, for the endless road.
  final double even;
  final String weak, medium, tank, flyer, boss;

  /// They join on the endless road from the second round on.
  final String jumper, shielded;
}

const eras = [
  EraDef(
    id: 0,
    hpMul: 1,
    length: 55,
    weak: 'scorpion',
    medium: 'hyena',
    tank: 'ibex',
    flyer: 'kite',
    boss: 'golem',
    jumper: 'locust',
    shielded: 'marine_s',
  ),
  EraDef(
    id: 1,
    hpMul: 1.15,
    length: 65,
    weak: 'corsair',
    medium: 'marine',
    tank: 'brute',
    flyer: 'crow',
    boss: 'captain',
    jumper: 'crab',
    shielded: 'marine_s',
    even: 0.92,
  ),
  EraDef(
    id: 2,
    hpMul: 1.7,
    length: 75,
    weak: 'jackal',
    medium: 'wolf',
    tank: 'bear',
    flyer: 'vulture',
    boss: 'chief',
    jumper: 'baboon',
    shielded: 'brute_s',
    even: 0.85,
  ),
];

// ---- the endless road: world after world until he is overrun ----

/// Later laps skip the quiet beginning. Every new world is harder than the one
/// before it, also when he comes back to a world he knows: more health, faster
/// feet, less time between enemies, and bosses who act more often.
const double lapStart = 0.3, lapHp = 1.5;
double lapSpeed(int lap) => math.min(1.45, 1 + 0.04 * lap);
double lapGap(int lap) => math.max(0.6, exact.power(0.95, lap));

/// Health of the enemies on the road, as a share of what stands in [enemies].
double roadHp(EraDef first, EraDef now, int lap) => first.hpMul / first.even * now.even * exact.power(lapHp, lap);
const double unitsPerMetre = 10;
int roadBonus(int metres) => 2 + metres ~/ 20;

/// Marks along the Endless Road: the metres where a flag stands, and the gold
/// it pays the first time he passes it. `dart run tool/balance.dart road`
/// shows how far players come: a new one about 250 m, the strongest about 1200.
const roadMarks = [(100, 30), (200, 50), (300, 80), (400, 110), (500, 150), (650, 200), (800, 260), (950, 330), (1100, 400), (1250, 500), (1400, 600), (1600, 750), (1800, 900), (2000, 1100)];

// ---- bosses ----

/// Giants throw a boulder this often. He raises his arms first, and the boulder
/// can be shot down while it flies.
const double throwEvery = 6.5, windUp = 0.9, rockFlight = 2.0, rockGravity = 260, rockR = 19, rockHp = 2, stunTime = 1.2;

/// The captain calls two of his men this often.
const double callEvery = 8;

/// With half of its health gone a boss gets angry: it throws or calls sooner.
const double angryAt = 0.5, angryPace = 0.6;

/// Push-back of a normal hit, as a share of the full shove.
const double shoveMul = 0.2;

/// A shot that touches a paw first still counts as a headshot when the head is
/// this close behind it.
const double headGrace = 16;

/// What thorns in the skin do per second for each level, as a share of a normal hit.
const double thornShare = 0.25;

/// How often each kind appears (tuned with tool/balance.dart so that a fresh
/// player gets about half way).
const double flyerChance = 0.24, tankChance = 0.50, mediumBase = 0.90, mediumGrow = 0.1;
double mediumChance(double p) => mediumBase + mediumGrow * p;

enum Motion { skitter, bound, trot, stomp, run, walk, fly, hop }

enum Rank { weak, medium, tank, flyer, boss }

class EnemyDef {
  const EnemyDef(
    this.id,
    this.rank,
    this.motion, {
    required this.hp,
    required this.speed,
    required this.gold,
    required this.head,
    required this.headR,
    required this.box,
    this.pic,
    this.scale = 1,
    this.leap = 0,
    this.sway = 9,
    this.charges = false,
    this.shield = 0,
  });

  final String id;

  /// The picture of another enemy, for giants and men with shields.
  final String? pic;
  final double scale;

  /// How high it jumps, and how far a bird swings up and down.
  final double leap, sway;

  /// Stops, gives a warning and runs.
  final bool charges;

  /// What his shield takes before it breaks, as a share of his health.
  final double shield;
  String get art => 'en_${pic ?? id}';
  final Rank rank;
  final Motion motion;
  final double hp, speed;
  final int gold;

  /// Middle of the head, as a share of the picture (0,0 is the top left).
  final (double, double) head;

  /// Head radius in game units.
  final double headR;

  /// Solid part of the body as shares of the picture: left, top, right, bottom.
  final (double, double, double, double) box;

  double get w => spriteSize[art]!.$1 * scale;
  double get h => spriteSize[art]!.$2 * scale;
  bool get flies => rank == Rank.flyer;
  bool get isBoss => rank == Rank.boss;

  /// What he is worth in a duel, before a headshot or a row of them.
  int get points => id.startsWith('big_')
      ? 100
      : switch (rank) { Rank.weak => 10, Rank.medium => 20, Rank.flyer => 25, Rank.tank => 50, Rank.boss => 100 };

  /// Giants throw boulders; the captain calls his men instead.
  bool get throws => id == 'golem' || id == 'chief';
}

const Map<String, EnemyDef> enemies = {
  'scorpion': EnemyDef('scorpion', Rank.weak, Motion.skitter,
      hp: 3, speed: 40, gold: 2, head: (0.42, 0.65), headR: 8, box: (0.10, 0.50, 0.86, 0.96)),
  'hyena': EnemyDef('hyena', Rank.medium, Motion.bound,
      hp: 11, speed: 35, gold: 5, head: (0.14, 0.40), headR: 11, box: (0.10, 0.14, 0.92, 0.96)),
  'ibex': EnemyDef('ibex', Rank.tank, Motion.trot,
      hp: 36, speed: 20, gold: 12, head: (0.20, 0.61), headR: 11, box: (0.16, 0.26, 0.94, 0.97), charges: true),
  'kite': EnemyDef('kite', Rank.flyer, Motion.fly,
      hp: 5, speed: 50, gold: 3, head: (0.30, 0.58), headR: 8, box: (0.26, 0.44, 0.72, 0.86), sway: 20),
  'golem': EnemyDef('golem', Rank.boss, Motion.stomp,
      hp: 195, speed: 10, gold: 60, head: (0.41, 0.165), headR: 13.5, box: (0.14, 0.12, 0.86, 1)),
  'corsair': EnemyDef('corsair', Rank.weak, Motion.run,
      hp: 5.25, speed: 35, gold: 2, head: (0.34, 0.125), headR: 9, box: (0.22, 0.12, 0.78, 1)),
  'marine': EnemyDef('marine', Rank.medium, Motion.walk,
      hp: 16, speed: 25, gold: 5, head: (0.44, 0.105), headR: 10, box: (0.10, 0.12, 0.86, 1)),
  'brute': EnemyDef('brute', Rank.tank, Motion.stomp,
      hp: 40, speed: 18, gold: 12, head: (0.475, 0.135), headR: 11, box: (0.18, 0.14, 0.88, 1)),
  'crow': EnemyDef('crow', Rank.flyer, Motion.fly,
      hp: 8, speed: 52, gold: 3, head: (0.22, 0.60), headR: 7.5, box: (0.14, 0.48, 0.72, 0.92), sway: 15),
  'captain': EnemyDef('captain', Rank.boss, Motion.stomp,
      hp: 220, speed: 11, gold: 80, head: (0.46, 0.165), headR: 13, box: (0.26, 0.12, 0.78, 1)),
  'jackal': EnemyDef('jackal', Rank.weak, Motion.bound,
      hp: 4, speed: 42, gold: 3, head: (0.14, 0.34), headR: 9, box: (0.10, 0.16, 0.86, 0.96)),
  'wolf': EnemyDef('wolf', Rank.medium, Motion.bound,
      hp: 13, speed: 36, gold: 6, head: (0.13, 0.35), headR: 11, box: (0.10, 0.12, 0.88, 0.96)),
  'bear': EnemyDef('bear', Rank.tank, Motion.trot,
      hp: 42, speed: 19, gold: 14, head: (0.13, 0.41), headR: 13, box: (0.10, 0.08, 0.95, 0.97), charges: true),
  'vulture': EnemyDef('vulture', Rank.flyer, Motion.fly,
      hp: 7, speed: 50, gold: 4, head: (0.09, 0.64), headR: 7.5, box: (0.10, 0.40, 0.70, 0.92), sway: 30),
  'chief': EnemyDef('chief', Rank.boss, Motion.stomp,
      hp: 235, speed: 10.5, gold: 100, head: (0.44, 0.24), headR: 13, box: (0.16, 0.18, 0.86, 1)),
  // they crouch and leap: hard to hit in the air
  'locust': EnemyDef('locust', Rank.medium, Motion.hop,
      hp: 6, speed: 38, gold: 4, head: (0.16, 0.43), headR: 8, box: (0.10, 0.28, 0.90, 0.80), leap: 110),
  'crab': EnemyDef('crab', Rank.medium, Motion.hop,
      hp: 12, speed: 32, gold: 5, head: (0.43, 0.37), headR: 8.5, box: (0.05, 0.08, 0.92, 0.88), leap: 70),
  'baboon': EnemyDef('baboon', Rank.medium, Motion.hop,
      hp: 14, speed: 38, gold: 6, head: (0.25, 0.39), headR: 9, box: (0.12, 0.10, 0.88, 0.88), leap: 100),
  // men behind a shield: headshots go past it
  'marine_s': EnemyDef('marine_s', Rank.medium, Motion.walk,
      hp: 14, speed: 24, gold: 7, head: (0.44, 0.105), headR: 10, box: (0.10, 0.12, 0.86, 1), pic: 'marine', shield: 0.9),
  'brute_s': EnemyDef('brute_s', Rank.tank, Motion.stomp,
      hp: 34, speed: 18, gold: 15, head: (0.475, 0.135), headR: 11, box: (0.18, 0.14, 0.88, 1), pic: 'brute', shield: 0.7),
  // giants, in the middle of every world
  'big_ibex': EnemyDef('big_ibex', Rank.tank, Motion.trot,
      hp: 105, speed: 17, gold: 35, head: (0.20, 0.61), headR: 17, box: (0.16, 0.26, 0.94, 0.97), pic: 'ibex', scale: 1.6, charges: true),
  'big_brute': EnemyDef('big_brute', Rank.tank, Motion.stomp,
      hp: 125, speed: 15, gold: 45, head: (0.475, 0.135), headR: 16, box: (0.18, 0.14, 0.88, 1), pic: 'brute', scale: 1.4, shield: 0.4),
  'big_bear': EnemyDef('big_bear', Rank.tank, Motion.trot,
      hp: 140, speed: 16, gold: 55, head: (0.13, 0.41), headR: 19, box: (0.10, 0.08, 0.95, 0.97), pic: 'bear', scale: 1.5, charges: true),
};

/// A jump: how long one takes, and how much of it he crouches on the ground.
const double hopEvery = 1.5, hopRest = 0.4;

/// A charge: the warning, the run, how much faster, and the pause after it. A
/// headshot stops it.
const double chargeWarn = 0.8, chargeRun = 1.0, chargeSpeed = 5.5, chargeEvery = 4.5, chargeFrom = 620;

/// Strong ones on the endless road, from the second round on: every so many
/// enemies, with this much more health and gold.
const int strongEvery = 6;
const double strongHp = 2.5, strongGold = 3;

/// How much tougher every level is than the one before, in each world. He grows
/// fast at first and slower later, and so do they.
const levelGrow = [1.215, 1.10, 1.045];

/// After every loss in a row the enemies of a level have this much less
/// health, but never less than [easeLeast].
const double easeStep = 0.06, easeLeast = 0.58;

// ---- duels ----

/// Seconds of a duel, and the length of one step of it. The steps are always the
/// same, so a run comes out the same on a slow phone, a fast one and a page.
/// 1/360 fits the screens of 60, 90 and 120 pictures a second without a rest.
const double duelTime = 90, duelStep = 1 / 360;

/// Health of the enemies in a duel, [p] is 0-1 through it.
double duelHp(double p) => 1.3 + 2.8 * p * p;

/// An aim as a whole number, 0 to 1023: a fourteenth of a degree apart, finer
/// than a thumb can feel.
int aimStep(double a) => ((a - aimMin) / (aimMax - aimMin) * 1023).round().clamp(0, 1023);
double stepAim(int s) => aimMin + s / 1023 * (aimMax - aimMin);

/// Seconds an enemy lights up after a hit.
const double hitFlash = 0.12;

/// Height of the rolling ground above its base line at a point of the map.
double hill(double worldX) => 9 * exact.sin(worldX * 0.0071) + 5 * exact.sin(worldX * 0.0173 + 1.3);

// ---- power-ups during a run ----

enum Power {
  twin(3),
  pierce(3),
  thorns(3),
  crit(3),
  marksman(2),
  quick(3),
  sandstorm(3),
  heavy(2),
  trade(3),
  eagle(3),
  wind(2);

  const Power(this.max);
  final int max;
}

const double firstLevelXp = 6;
double nextLevelXp(double last) => last * 1.6 + 5;
const double bossXp = 12;

// ---- permanent upgrades ----

enum Upgrade { weapon, rate, income }

const int maxRateLevel = 12;
int upgradeCost(int level) => (5 * exact.power(1.55, level)).round();
double weaponMul(int level) => 1 + 0.35 * level;
double rateMul(int level) => 1 + 1.6 * (1 - exact.power(0.84, level));
double incomeMul(int level) => 1 + 0.3 * level;

/// The weapon level that brings the next bow, or null when he has them all.
int? nextBowLevel(int level) {
  for (final w in weapons) {
    if (w.atLevel > level) return w.atLevel;
  }
  return null;
}

// ---- rewards ----

const giftDays = [20, 30, 45, 60, 80, 110, 160];
int giftAmount(int day, int erasUnlocked) => (giftDays[(day - 1) % 7] * (1 + 0.5 * (erasUnlocked - 1))).round();
int winBonus(int era) => 25 + 25 * era;
int levelGold(int level, {required bool first}) => ((first ? 20 : 6) * (1 + 0.18 * level)).round();

/// Hard levels: open when the boss of their world is beaten. More health, a
/// strong one among every [strongEvery], and they come a little closer together.
/// The health is this many times the normal one in the first and in the last
/// level of a world: he hardly gets stronger on the way, so it rises slowly.
const hardHp = [(6.5, 2.0), (2.7, 1.35), (1.6, 1.15)];
const double hardCrowd = 1.1;

/// The first win brings a medal and this, every other win twice what the
/// normal level brings.
int medalGold(int level) => levelGold(level, first: true) * 3;

/// Treasure is earned, never left to chance: every tenth enemy drops a chest,
/// and ten headshots in a row bring a golden one.
const int chestEvery = 10, streakForTreasure = 10;
const double chestGold = 15, treasureGold = 40;
int lossBonus(double progress) => (2 + 10 * progress).round();
