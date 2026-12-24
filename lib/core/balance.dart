import 'dart:math' as math;

import 'art_data.g.dart';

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

enum Weapon { bow, musket }

class EraDef {
  const EraDef({
    required this.id,
    required this.weapon,
    required this.damage,
    required this.fireRate,
    required this.fireCap,
    required this.projectileSpeed,
    required this.hpMul,
    required this.length,
    required this.weak,
    required this.medium,
    required this.tank,
    required this.flyer,
    required this.boss,
    required this.muzzle,
  });

  final int id;
  final Weapon weapon;
  final double damage, fireRate, fireCap, projectileSpeed, hpMul, length;
  final String weak, medium, tank, flyer, boss;

  /// Where shots leave the weapon, measured from the sash at a level aim.
  final (double, double) muzzle;
}

// The original caps (1.5 and 0.9) were reached at fire-rate level 3, which made
// levels 4-12 and Quick Hands worthless. These caps keep every level useful.
const eras = [
  EraDef(
    id: 0,
    weapon: Weapon.bow,
    damage: 1,
    fireRate: 1,
    fireCap: 3.2,
    projectileSpeed: 1500,
    hpMul: 1,
    length: 55,
    weak: 'scorpion',
    medium: 'hyena',
    tank: 'ibex',
    flyer: 'kite',
    boss: 'golem',
    muzzle: (38, 25.9),
  ),
  EraDef(
    id: 1,
    weapon: Weapon.musket,
    damage: 3.5,
    fireRate: 0.6,
    fireCap: 1.9,
    projectileSpeed: 2400,
    hpMul: 2,
    length: 65,
    weak: 'corsair',
    medium: 'marine',
    tank: 'brute',
    flyer: 'crow',
    boss: 'captain',
    muzzle: (45, 29.9),
  ),
];

/// Push-back of a normal hit, as a share of the full shove.
const double shoveMul = 0.2;

/// A shot that touches a paw first still counts as a headshot when the head is
/// this close behind it.
const double headGrace = 16;

/// Fire damage per second for each level, as a share of a normal hit.
const double burnShare = 0.25;

/// How often each kind appears (tuned with tool/balance.dart so that a fresh
/// player gets about half way).
const double flyerChance = 0.24, tankChance = 0.50, mediumBase = 0.90, mediumGrow = 0.1;
double mediumChance(double p) => mediumBase + mediumGrow * p;

enum Motion { skitter, bound, trot, stomp, run, walk, fly }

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
  });

  final String id;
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

  double get w => spriteSize['en_$id']!.$1;
  double get h => spriteSize['en_$id']!.$2;
  bool get flies => rank == Rank.flyer;
  bool get isBoss => rank == Rank.boss;
}

const Map<String, EnemyDef> enemies = {
  'scorpion': EnemyDef('scorpion', Rank.weak, Motion.skitter,
      hp: 3, speed: 40, gold: 2, head: (0.42, 0.65), headR: 8, box: (0.10, 0.50, 0.86, 0.96)),
  'hyena': EnemyDef('hyena', Rank.medium, Motion.bound,
      hp: 11, speed: 35, gold: 5, head: (0.14, 0.40), headR: 11, box: (0.10, 0.14, 0.92, 0.96)),
  'ibex': EnemyDef('ibex', Rank.tank, Motion.trot,
      hp: 36, speed: 20, gold: 12, head: (0.20, 0.61), headR: 11, box: (0.16, 0.26, 0.94, 0.97)),
  'kite': EnemyDef('kite', Rank.flyer, Motion.fly,
      hp: 5, speed: 50, gold: 3, head: (0.30, 0.58), headR: 8, box: (0.26, 0.44, 0.72, 0.86)),
  'golem': EnemyDef('golem', Rank.boss, Motion.stomp,
      hp: 195, speed: 10, gold: 60, head: (0.41, 0.165), headR: 13.5, box: (0.14, 0.12, 0.86, 1)),
  'corsair': EnemyDef('corsair', Rank.weak, Motion.run,
      hp: 5.25, speed: 35, gold: 2, head: (0.34, 0.125), headR: 9, box: (0.22, 0.12, 0.78, 1)),
  'marine': EnemyDef('marine', Rank.medium, Motion.walk,
      hp: 16, speed: 25, gold: 5, head: (0.44, 0.105), headR: 10, box: (0.10, 0.12, 0.86, 1)),
  'brute': EnemyDef('brute', Rank.tank, Motion.stomp,
      hp: 40, speed: 18, gold: 12, head: (0.50, 0.155), headR: 11, box: (0.18, 0.14, 0.88, 1)),
  'crow': EnemyDef('crow', Rank.flyer, Motion.fly,
      hp: 8, speed: 52, gold: 3, head: (0.22, 0.60), headR: 7.5, box: (0.14, 0.48, 0.72, 0.92)),
  'captain': EnemyDef('captain', Rank.boss, Motion.stomp,
      hp: 220, speed: 11, gold: 80, head: (0.46, 0.165), headR: 13, box: (0.26, 0.12, 0.78, 1)),
};

/// Height of the rolling ground above its base line at a point of the map.
double hill(double worldX) => 9 * math.sin(worldX * 0.0071) + 5 * math.sin(worldX * 0.0173 + 1.3);

// ---- power-ups during a run ----

enum Power {
  twin(3),
  pierce(3),
  burn(3),
  crit(3),
  marksman(2),
  quick(3),
  sandstorm(3),
  heavy(2),
  luck(3),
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
int upgradeCost(int level) => (5 * math.pow(1.55, level)).round();
double weaponMul(int level) => 1 + 0.35 * level;
double rateMul(int level) => 1 + 1.6 * (1 - math.pow(0.84, level));
double incomeMul(int level) => 1 + 0.3 * level;

/// 0-3: the look of the weapon changes every five levels.
int weaponLook(int level) => math.min(3, level ~/ 5);

// ---- rewards ----

const giftDays = [20, 30, 45, 60, 80, 110, 160];
int giftAmount(int day, int erasUnlocked) => (giftDays[(day - 1) % 7] * (1 + 0.5 * (erasUnlocked - 1))).round();
int winBonus(int era) => 25 + 25 * era;
int lossBonus(double progress) => (2 + 10 * progress).round();
