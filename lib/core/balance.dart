import 'dart:math' as math;

import 'art_data.g.dart';
import 'exact.dart' as exact;

/// Every number that decides how the game plays lives here.

const double stageW = 880, stageH = 440;
const double heroX = 110;

/// Where the second of two friends walks, a step behind the first.
const double mateX = 46;

/// An enemy this close to the hero has overrun him.
const double reach = 30;

/// How far right enemies appear (outside the widest phone screens).
const double spawnX = 960;

/// The hero's sash (the point his upper body turns around) above the ground.
const double waistY = 55;
const double walkSpeed = 30;

/// He takes his time: under his feet the ground goes by at this part of
/// [walkSpeed]. It must stay slower than the slowest enemy, or they would seem to
/// walk backwards.
const double groundPace = 0.4;

/// The same when he walks backwards, away from the enemies ([Sim.back]). They then have more ground to cover, never less, so
/// he may go faster.
const double backPace = 0.6;
const double enemySpeedScale = 1.6;
const double aimMin = -30 * math.pi / 180, aimMax = 40 * math.pi / 180;

/// How far down he can aim: so far that nobody slips through below his shots, however small and however close (before, he
/// could not reach six kinds of enemies any more just before they had him). Old duel links stay with [aimMin].
const double aimDeep = -60 * math.pi / 180;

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
    this.bounce = 0,
    this.sticky = 0,
    this.burst = 1,
    this.push = 1,
    this.ray = 0,
    this.price = 0,
    this.atLevel = 0,
    this.afterEra = -1,
    required this.power,
    this.raw = 1,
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

  /// How often a shot jumps on to the next enemy, and how long resin on a shot
  /// holds an enemy back, in seconds.
  final int bounce;
  final double sticky;

  /// Shots for one pull of the trigger, and how much harder it pushes back.
  final int burst;
  final double push;

  /// Every so many shots one is an arrow of light, which goes through everybody.
  final int ray;

  /// Gold it costs, or the weapon level that brings it, or the world whose boss
  /// had it.
  final int price, atLevel, afterEra;

  /// The number the player sees: every weapon is stronger than the one before it
  /// on this ladder. It is a promise about enemies: with 80 he beats enemies with
  /// twice the health that he beats with 40, as often as before.
  final int power;

  /// How strong the numbers above make it without any help, 1 is the first bow.
  /// The bots measure it (`dart run tool/balance.dart power`): the health at which
  /// they win half of the levels. Measure again after a change of those numbers.
  final double raw;

  /// What its damage is multiplied by, so that it keeps the promise of [power].
  /// Where everybody gets the same weapon it does not count, see [Loadout.lent].
  double get might => power / (weapons.first.power * raw);

  bool get isBow => kind == WeaponKind.bow;
}

/// How strong a weapon is, as the number on the screens: 40 for the first bow.
int weaponPower(int id) => weapons[id].power;

/// Balls or arrows that leave it with one pull of the trigger, each with the full
/// damage of the weapon.
int weaponShots(int id) => weapons[id].pellets * weapons[id].burst;

/// Whom a weapon is made for. It follows from the numbers of the weapon, so the
/// words on its card stay true when somebody changes them.
enum Foes { groups, big, near, far, fast, shields, all }

List<Foes> goodAgainst(WeaponDef w) {
  final list = [
    // one shot reaches more than one of them
    if (w.pierce > 0 || w.splash > 0 || w.bounce > 0 || w.ray > 0) Foes.groups,
    // much at once: nothing of it is wasted on somebody with much health
    if (w.damage * w.pellets * w.burst >= 1.6) Foes.big,
    // the balls fly apart on their way, or the shot throws him back
    if (w.pellets > 1 || w.push > 4) Foes.near,
    if (w.speed >= 2800) Foes.far,
    if (w.sticky > 0 || w.rate >= 1.4) Foes.fast,
    // a shield does not cover the head
    if (w.head > 0) Foes.shields,
  ];
  return list.isEmpty ? const [Foes.all] : list;
}

// The first caps (1.5 and 0.9) were reached at fire-rate level 3, which made
// levels 4-12 and Quick Hands worthless. These caps keep every level useful.
const weapons = [
  WeaponDef(0, WeaponKind.bow, damage: 1, rate: 1, cap: 3.2, speed: 1500, power: 40),
  WeaponDef(1, WeaponKind.bow, damage: 0.70, rate: 1.5, cap: 4.4, speed: 1650, atLevel: 5, power: 44, raw: 1.1),
  WeaponDef(2, WeaponKind.bow, damage: 0.95, rate: 1, cap: 3.2, speed: 1600, head: 0.6, atLevel: 10, power: 60, raw: 1.1),
  WeaponDef(3, WeaponKind.bow, damage: 1.6, rate: 0.6, cap: 2, speed: 1900, pierce: 1, atLevel: 15, power: 72, raw: 1.18),
  WeaponDef(4, WeaponKind.gun, damage: 5 / 3, rate: 0.6, cap: 1.9, speed: 2400, power: 48, raw: 0.91),
  WeaponDef(5, WeaponKind.gun, damage: 3, rate: 0.36, cap: 1.2, speed: 3000, pierce: 1, price: 600, power: 56, raw: 1.18),
  WeaponDef(6, WeaponKind.gun, damage: 0.68, rate: 0.6, cap: 1.9, speed: 2300, pellets: 3, price: 1200, power: 66, raw: 1.18),
  WeaponDef(7, WeaponKind.gun, damage: 1.5, rate: 0.6, cap: 1.9, speed: 2400, splash: 0.5, price: 3000, power: 80, raw: 0.99),
  WeaponDef(8, WeaponKind.bow, damage: 0.80, rate: 1, cap: 3.2, speed: 1700, bounce: 2, afterEra: 3, power: 86, raw: 1.34),
  WeaponDef(9, WeaponKind.bow, damage: 0.95, rate: 0.95, cap: 3, speed: 1600, sticky: 1.8, price: 5000, power: 102, raw: 1.26),
  WeaponDef(10, WeaponKind.gun, damage: 1.05, rate: 0.55, cap: 1.7, speed: 2500, burst: 2, price: 4000, power: 94, raw: 1.19),
  WeaponDef(11, WeaponKind.gun, damage: 1.9, rate: 0.5, cap: 1.6, speed: 2200, pierce: 2, push: 14, afterEra: 5, power: 112, raw: 1.57),
  WeaponDef(12, WeaponKind.bow, damage: 0.85, rate: 1, cap: 3.2, speed: 1800, ray: 5, afterEra: 6, power: 124, raw: 1.49),
];

/// The musket that comes with the second world.
const int firstGun = 4;
/// How far past the edge of the screen a shot is still drawn.
const double shotTail = 140;
const double splashRange = 60, pelletSpread = 0.045;

/// A shot that jumps on: how far, and what is left of its strength each time.
const double bounceRange = 330, bounceLeft = 0.7;

/// How much harder an arrow of light hits than the four before it.
const double rayPower = 2.5;

/// How fast an enemy with resin on it still goes, and the seconds between the
/// two shots of the double barrel.
const double stickySpeed = 0.5, burstGap = 0.14;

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
  HeroDef('hunter', price: 3500),
  HeroDef('tracker', afterEra: 4),
];
const int falconer = 1, nokhatha = 2, guard = 3, knight = 4, hunter = 5, tracker = 6;

const outfitPrices = [0, 150, 350];

const double falconEvery = 7, falconFlight = 0.45, falconHit = 1.6;
/// The net of the Nokhatha falls on the closest one, and on whoever stands within [netWide] of him.
const double netEvery = 6, netFlight = 0.3, netRange = 380, netWide = 90, netHold = 2.8, netHoldBoss = 1;

/// The hunter's Saluki guards him. It stays at his side until somebody on the ground comes closer than
/// [houndNear], runs at him, bites and holds him where he stands, the longer the lighter he is ([houndHold] times
/// [Weight.moved]). It pushes nobody (the CEO, 29 December 2026). Then it needs a rest. Whom it takes after the first one
/// may be as far as [houndNext]. The tracker has read the tracks: his first hit on everybody is harder.
const double houndEvery = 4.5, houndSpeed = 640, houndHome = 460, houndNear = 240, houndNext = 380, houndHold = 3.2, houndHit = 1.8;

/// How far behind the hunter the dog walks, a second one behind the first, and how far its nose is
/// from the one it holds.
const double houndBehind = 56, houndApart = 50, houndNose = 14;

/// The dog as something that walks: only for drawing it.
const houndDef = EnemyDef('hound', Rank.medium, Motion.trot, hp: 1, speed: 40, gold: 0, head: (0.14, 0.2), headR: 8, box: (0.1, 0.1, 0.8, 0.96));

/// His falcon, net or dog can be trained for gold: five steps, and every one teaches it something ([Lesson]).
const int trainSteps = 5;

/// The falcon: how much harder it strikes, how much sooner it comes, and what everybody around the one it
/// struck feels of it.
const double talonsHit = 0.4, falconSooner = 1.5, wingsHit = 0.5, wingsWide = 85;

/// How fast a helper turns to the next one when the first is gone.
const double turnTime = 0.24, againTime = 0.32;

/// The net: how much sooner it is ready, how much longer it holds, how far it drags them back, and how long it
/// lies on the sand and whom it still catches there.
const double netSooner = 1.5, netLonger = 1, netDrag = 90, trapFor = 4, trapWide = 34, trapHold = 1.4;

/// The dog: whom its bark slows down and for how long, what a chest brings that it opens, how much less it
/// rests, how high it jumps for a stone, and how long before it can do that again.
const double barkWide = 330, barkSlow = 1.6, fetchGold = 0.5, restLess = 1, leapFor = 0.5, leapCatch = 0.22, leapEvery = 2.5;
const trainPrices = {falconer: [150, 300, 600, 1000, 1600], nokhatha: [250, 500, 900, 1500, 2300], hunter: [600, 1200, 2000, 3000, 4500]};

const double trackerFirst = 1.8;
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

/// Aiming far down he bends only so far (radians), a gun in both hands takes him further, and his arms go down the rest. Both lie
/// below [aimMin], so nothing changes above it.
double bendOf(WeaponDef weapon) => weapon.isBow ? 0.56 : 0.82;

/// Around these places his arms turn then, measured from the sash with y down: the arm with the bow, or both with a gun.
(double, double) hingeOf(WeaponDef weapon) => weapon.isBow ? (9, -20) : (-3, -23);

/// Where shots leave the weapon when his arms are lifted by [by] over the line of his body, in the frame of [muzzleOf].
(double, double) muzzleLifted(int hero, WeaponDef weapon, double by) {
  final (x, y) = muzzleOf(hero, weapon);
  final (hx, hy) = hingeOf(weapon);
  final a = axisOf(hero, weapon.isBow ? 'draw4' : 'musket1'), ca = exact.cos(a), sa = exact.sin(a);
  // the hinge in that frame: along the line of the shot, and above it
  final ox = hx * ca + hy * sa, oy = hx * sa - hy * ca, c = exact.cos(by), s = exact.sin(by);
  return (ox + (x - ox) * c - (y - oy) * s, oy + (x - ox) * s + (y - oy) * c);
}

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
  EraDef(
    id: 3,
    hpMul: 2,
    length: 75,
    weak: 'viper',
    medium: 'dhabb',
    tank: 'rider',
    flyer: 'owl',
    boss: 'king_dhabb',
    jumper: 'jerboa',
    shielded: 'raider',
    even: 0.8,
  ),
  EraDef(
    id: 4,
    hpMul: 2.3,
    length: 75,
    weak: 'mongoose',
    medium: 'slinger',
    tank: 'bull',
    flyer: 'stork',
    boss: 'king_leopard',
    jumper: 'caracal',
    shielded: 'bearer',
    even: 0.8,
  ),
  EraDef(
    id: 5,
    hpMul: 2.6,
    length: 80,
    weak: 'beetle',
    medium: 'porcupine',
    tank: 'oryx',
    flyer: 'eagle',
    boss: 'volcano',
    jumper: 'basalt',
    shielded: 'smith',
    even: 0.72,
  ),
  EraDef(
    id: 6,
    hpMul: 2.9,
    length: 80,
    weak: 'fennec',
    medium: 'fixer',
    tank: 'camel',
    flyer: 'lantern',
    boss: 'lion',
    jumper: 'gazelle',
    shielded: 'sentinel',
    even: 0.70,
  ),
];

/// Duels are played in the first three worlds, so a link also opens in an app
/// that does not know the later ones.
const int duelWorlds = 3;

// ---- the endless road: world after world until he is overrun ----

/// Later laps skip the quiet beginning. Every new world is harder than the one
/// before it, also when he comes back to a world he knows: more health, faster
/// feet, less time between enemies, and bosses who act more often.
const double lapStart = 0.3, lapHp = 1.5, lapHpOwn = 1.7;
double lapSpeed(int lap) => math.min(1.45, 1 + 0.04 * lap);
double lapGap(int lap) => math.max(0.6, exact.power(0.95, lap));

/// Enemies of the Endless Road and of the Daily Challenge have this many times the health of the first version, because he
/// has his big strike, jars and boulders to use there ([Strike]). Not on the road with a friend. It was 1.55 while every shot of
/// Twin Shot was whole ([twinShare]), and 1.37 while only the first of them could be a headshot.
const double roadHandy = 1.46;

/// Health of the enemies on the road, as a share of what stands in [enemies].
/// In the Daily Challenge the weapon is [lent] and stays the same. On his own road
/// he comes with a stronger one each time ([weaponPower]), so there it rises faster.
double roadHp(EraDef first, EraDef now, int lap, {required bool lent}) => first.hpMul / first.even * now.even * exact.power(lent ? lapHp : lapHpOwn, lap);

/// Nobody can be pushed back for ever any more ([Weight]), so fewer of them come: so many times the seconds from one to the next,
/// from the second world on and on every road. Each brings so much more gold and experience, so a run pays what it did.
const double calmFlow = 1.1;

/// A round of the road: from the second one on jumpers and men with shields join
/// in, and every sixth enemy is a strong one.
const int roundLaps = 3;
const double unitsPerMetre = 10;
int roadBonus(int metres) => 2 + metres ~/ 20;

/// Marks along the Endless Road: the metres where a flag stands, and the gold
/// it pays the first time he passes it. `dart run tool/balance.dart road`
/// shows how far players come: a new one about 250 m, the strongest about 1200.
const roadMarks = [(100, 30), (200, 50), (300, 80), (400, 110), (500, 150), (650, 200), (800, 260), (950, 330), (1100, 400), (1250, 500), (1400, 600), (1600, 750), (1800, 900), (2000, 1100)];

/// The mark at place [i], and its gold. After the last one of the list there is one more every
/// 250 m, for ever, and each pays as much as a level costs him.
(int metres, int gold) roadMark(int i, int worth) {
  if (i < roadMarks.length) return roadMarks[i];
  final more = i - roadMarks.length + 1;
  return (roadMarks.last.$1 + 250 * more, grownGold(roadMarks.last.$2 + 200 * more, 1, worth));
}

// ---- bosses ----

/// Giants throw a boulder this often. He raises his arms first, and the boulder
/// can be shot down while it flies.
const double throwEvery = 6.5, windUp = 0.9, rockFlight = 2.0, rockGravity = 260, rockR = 19, rockHp = 2, stunTime = 1.2;

/// The captain calls two of his men this often.
const double callEvery = 8;

/// With half of its health gone a boss gets angry: it throws or calls sooner.
const double angryAt = 0.5, angryPace = 0.6;

/// Push-back of a normal hit, as a share of the full shove. A hit in the body also holds him up for [hitSlow] seconds.
const double shoveMul = 0.2, hitSlow = 0.12;

/// A shot that touches a paw first still counts as a headshot when the head is
/// this close behind it.
const double headGrace = 16;

/// Half as thick as a ball or an arrow is drawn: one whose edge touches the top of a head has hit it.
const double shotEdge = 2.5;

/// What thorns in the skin do per second for each level, as a share of a normal hit.
const double thornShare = 0.25;

/// How often each kind appears (tuned with tool/balance.dart so that a fresh
/// player gets about half way).
const double flyerChance = 0.24, tankChance = 0.50, mediumBase = 0.90, mediumGrow = 0.1;
double mediumChance(double p) => mediumBase + mediumGrow * p;

enum Motion { skitter, bound, trot, stomp, run, walk, fly, hover, hop, slither }

/// What an enemy of the later worlds can do besides walking.
enum Trick {
  none,

  /// Goes under the sand for a while: nothing hits it there.
  dig,

  /// Hangs in the air, gives a warning and dives at him.
  swoop,

  /// Stops and throws stones, which can be shot down.
  sling,

  /// Everybody walks faster while he holds his flag up.
  banner,

  /// Rolls up into a ball of quills: shots hardly hurt it until it opens.
  roll,

  /// Leaps far ahead after a warning. A headshot in time stops it.
  pounce,

  /// Stands still and mends the machine that is hurt most. A headshot in time
  /// stops him.
  mend,

  /// Carries a small one through the air and sets it down in front of him.
  carry,

  /// Two images of light run with it. The real one has a shadow.
  mirage,

  /// His shield of light fills up again when nobody hits him for a while.
  refill,

  /// Closes its mane like a shield, opens it and throws balls of light.
  mane,
}

enum Rank { weak, medium, tank, flyer, boss }

/// How heavy somebody is: what a hit, a shield, a net or a dog does to his way.
///
/// The CEO, 29 December 2026: "the push-back is too strong, he goes back faster than he comes". Every hit pushed and stopped him
/// as much as the first one, so with many shots even a boss walked backwards. Now a hit takes something from his way only as long
/// as he gives way ([Enemy.give]): at first [room] units, and [lost] of every step he makes comes back to it. So however many shots
/// there are, everybody comes on with the rest of his speed, and nobody is ever held where he is by shots alone.
/// Not in a duel by link and on the friends' road of the day, so old links stay good.
enum Weight {
  /// Small ones, whoever jumps or flies: one hit and he is off his feet.
  light(far: 9, stop: 0.3, lost: 0.62, room: 44, moved: 1.2),

  /// Men and animals of the size of a wolf.
  mid(far: 6, stop: 0.4, lost: 0.45, room: 30, moved: 1),

  /// Whoever is large, made of stone or behind bronze: he hardly feels it.
  heavy(far: 3, stop: 0.6, lost: 0.28, room: 14, moved: 0.6),

  /// On the screens a boss is a heavy one.
  boss(far: 1.2, stop: 0.7, lost: 0.2, room: 8, moved: 0.3);

  const Weight({required this.far, required this.stop, required this.lost, required this.room, required this.moved});

  /// The full shove of one hit, and the share of his speed that is left to him while it holds him up.
  final double far, stop;

  /// How much of his way hits can take from him, and how much at once.
  final double lost, room;

  /// How much he feels of everything big: the push of the shield, the spear, the net that drags, and the dog that holds him.
  final double moved;
}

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
    this.crown = 0,
    required this.box,
    this.pic,
    this.own = false,
    this.scale = 1,
    this.leap = 0,
    this.sway = 9,
    this.charges = false,
    this.shield = 0,
    this.trick = Trick.none,
    this.leaves = const [],
    this.small = false,
    this.heft,
  });

  final String id;

  /// The picture of another enemy, for giants and men with shields.
  final String? pic;

  /// He only has the shape of [pic]: his painting has colours of its own (`tool/art/giants.js`), so nobody takes him for the small one.
  final bool own;
  final double scale;

  /// How high it jumps, and how far a bird swings up and down.
  final double leap, sway;

  /// Stops, gives a warning and runs.
  final bool charges;

  /// What his shield takes before it breaks, as a share of his health.
  final double shield;
  final Trick trick;

  /// Who goes on when this one is beaten: the rider without his camel, and the
  /// two halves of a stone man.
  final List<String> leaves;

  /// One of those halves. It counts as the whole one in the enemy book.
  final bool small;
  String get page => small ? pic! : id;
  String get art => 'en_${own ? id : pic ?? id}';

  /// These wear their armour in the painting, and there is a second one of each with the armour broken.
  static const armoured = {'beetle', 'eagle', 'smith'};

  /// He holds a round shield. It is not in his painting, so whoever draws him has to draw it too.
  bool get buckler => shield > 0 && trick != Trick.refill && !armoured.contains(id);

  /// The middle of that shield, seen from between his feet, and its size.
  (double, double, double) get bucklerAt => (-w * 0.3, -h * 0.47, math.min(56, h * 0.5));
  final Rank rank;
  final Motion motion;
  final double hp, speed;
  final int gold;

  /// How heavy he is. Most are as heavy as their [rank] says; for the others it stands in [enemies].
  Weight get weight => heft ?? switch (rank) { Rank.weak || Rank.flyer => Weight.light, Rank.medium => Weight.mid, Rank.tank => Weight.heavy, Rank.boss => Weight.boss };
  final Weight? heft;

  /// Middle of the head, as a share of the picture (0,0 is the top left).
  final (double, double) head;

  /// Head radius in game units.
  final double headR;

  /// How far his painted head stands out above that circle, in game units: a helmet, ears, a crest. Not horns, wings or what
  /// he holds up. `flutter test tool/heads.dart` shows and measures it.
  final double crown;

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

  /// It is a machine: it breaks into bronze and light, not into feathers.
  bool get machine => const {'fennec', 'lantern', 'gazelle', 'camel', 'big_hawk', 'lion'}.contains(id);

  /// Giants throw boulders, and the one of the black fields a stone or two with
  /// each. The captain and the king of the lizards call others instead.
  bool get throws => id == 'golem' || id == 'chief' || id == 'volcano';
  int boulders({required bool angry}) => id == 'volcano' ? (angry ? 3 : 2) : 1;
}

const Map<String, EnemyDef> enemies = {
  'scorpion': EnemyDef('scorpion', Rank.weak, Motion.skitter,
      hp: 3, speed: 40, gold: 2, head: (0.42, 0.65), headR: 8, box: (0.10, 0.50, 0.86, 0.96)),
  'hyena': EnemyDef('hyena', Rank.medium, Motion.bound,
      hp: 11, speed: 35, gold: 5, head: (0.15, 0.4), headR: 12.5, crown: 2.5, box: (0.10, 0.14, 0.92, 0.96)),
  'ibex': EnemyDef('ibex', Rank.tank, Motion.trot,
      hp: 36, speed: 20, gold: 12, head: (0.17, 0.61), headR: 12, crown: 4, box: (0.16, 0.26, 0.94, 0.97), charges: true),
  'kite': EnemyDef('kite', Rank.flyer, Motion.fly,
      hp: 5, speed: 50, gold: 3, head: (0.283, 0.499), headR: 7.5, crown: 1, box: (0.26, 0.44, 0.72, 0.86), sway: 20),
  'golem': EnemyDef('golem', Rank.boss, Motion.stomp,
      hp: 195, speed: 10, gold: 60, head: (0.41, 0.165), headR: 13.5, box: (0.14, 0.12, 0.86, 1)),
  'corsair': EnemyDef('corsair', Rank.weak, Motion.run,
      hp: 5.25, speed: 35, gold: 2, head: (0.34, 0.125), headR: 9, box: (0.22, 0.12, 0.78, 1)),
  'marine': EnemyDef('marine', Rank.medium, Motion.walk,
      hp: 16, speed: 25, gold: 5, head: (0.44, 0.105), headR: 10, box: (0.10, 0.12, 0.86, 1)),
  'brute': EnemyDef('brute', Rank.tank, Motion.stomp,
      hp: 40, speed: 18, gold: 12, head: (0.458, 0.157), headR: 10, box: (0.18, 0.14, 0.88, 1)),
  'crow': EnemyDef('crow', Rank.flyer, Motion.fly,
      hp: 8, speed: 52, gold: 3, head: (0.191, 0.533), headR: 7.5, box: (0.14, 0.48, 0.72, 0.92), sway: 15),
  'captain': EnemyDef('captain', Rank.boss, Motion.stomp,
      hp: 220, speed: 11, gold: 80, head: (0.46, 0.165), headR: 13, box: (0.26, 0.12, 0.78, 1)),
  'jackal': EnemyDef('jackal', Rank.weak, Motion.bound,
      hp: 4, speed: 42, gold: 3, head: (0.114, 0.352), headR: 9.5, crown: 4, box: (0.10, 0.16, 0.86, 0.96)),
  'wolf': EnemyDef('wolf', Rank.medium, Motion.bound,
      hp: 13, speed: 36, gold: 6, head: (0.134, 0.361), headR: 13.5, crown: 2, box: (0.10, 0.12, 0.88, 0.96)),
  'bear': EnemyDef('bear', Rank.tank, Motion.trot,
      hp: 42, speed: 19, gold: 14, head: (0.149, 0.451), headR: 18.5, box: (0.10, 0.08, 0.95, 0.97), charges: true),
  'vulture': EnemyDef('vulture', Rank.flyer, Motion.fly,
      hp: 7, speed: 50, gold: 4, head: (0.09, 0.64), headR: 7.5, box: (0.10, 0.40, 0.70, 0.92), sway: 30),
  'chief': EnemyDef('chief', Rank.boss, Motion.stomp,
      hp: 235, speed: 10.5, gold: 100, head: (0.472, 0.246), headR: 12.5, box: (0.16, 0.18, 0.86, 1)),
  // they crouch and leap: hard to hit in the air
  'locust': EnemyDef('locust', Rank.medium, Motion.hop,
      hp: 6, speed: 38, gold: 4, head: (0.16, 0.43), headR: 8, box: (0.10, 0.28, 0.90, 0.80), leap: 110, heft: Weight.light),
  'crab': EnemyDef('crab', Rank.medium, Motion.hop,
      hp: 12, speed: 32, gold: 5, head: (0.441, 0.275), headR: 10, box: (0.05, 0.08, 0.92, 0.88), leap: 70),
  'baboon': EnemyDef('baboon', Rank.medium, Motion.hop,
      hp: 14, speed: 38, gold: 6, head: (0.262, 0.384), headR: 10, box: (0.12, 0.10, 0.88, 0.88), leap: 100),
  // men behind a shield: headshots go past it
  'marine_s': EnemyDef('marine_s', Rank.medium, Motion.walk,
      hp: 14, speed: 24, gold: 7, head: (0.44, 0.105), headR: 10, box: (0.10, 0.12, 0.86, 1), pic: 'marine', shield: 0.9),
  'brute_s': EnemyDef('brute_s', Rank.tank, Motion.stomp,
      hp: 34, speed: 18, gold: 15, head: (0.458, 0.157), headR: 10, box: (0.18, 0.14, 0.88, 1), pic: 'brute', shield: 0.7),
  // giants, in the middle of every world
  'big_ibex': EnemyDef('big_ibex', Rank.tank, Motion.trot,
      hp: 105, speed: 17, gold: 35, head: (0.171, 0.61), headR: 18.5, crown: 6.5, box: (0.16, 0.26, 0.94, 0.97), pic: 'ibex', own: true, scale: 1.6, charges: true),
  'big_brute': EnemyDef('big_brute', Rank.tank, Motion.stomp,
      hp: 125, speed: 15, gold: 45, head: (0.457, 0.158), headR: 14.5, box: (0.18, 0.14, 0.88, 1), pic: 'brute', own: true, scale: 1.4, shield: 0.4),
  'big_bear': EnemyDef('big_bear', Rank.tank, Motion.trot,
      hp: 140, speed: 16, gold: 55, head: (0.149, 0.45), headR: 27, crown: 2, box: (0.10, 0.08, 0.95, 0.97), pic: 'bear', own: true, scale: 1.5, charges: true),
  // the Empty Quarter by night
  'viper': EnemyDef('viper', Rank.weak, Motion.slither,
      hp: 4, speed: 42, gold: 3, head: (0.12, 0.39), headR: 9, crown: 3, box: (0.05, 0.26, 0.94, 1)),
  'jerboa': EnemyDef('jerboa', Rank.medium, Motion.hop,
      hp: 9, speed: 42, gold: 6, head: (0.13, 0.38), headR: 10, crown: 8, box: (0.08, 0.20, 0.62, 0.96), leap: 95, heft: Weight.light),
  'dhabb': EnemyDef('dhabb', Rank.medium, Motion.skitter,
      hp: 14, speed: 30, gold: 7, head: (0.116, 0.355), headR: 12, crown: 1, box: (0.05, 0.08, 0.92, 0.96), trick: Trick.dig),
  'owl': EnemyDef('owl', Rank.flyer, Motion.fly,
      hp: 7, speed: 46, gold: 5, head: (0.136, 0.652), headR: 7.5, crown: 1.5, box: (0.06, 0.42, 0.62, 0.94), sway: 9, trick: Trick.swoop),
  'rider': EnemyDef('rider', Rank.tank, Motion.trot,
      hp: 30, speed: 22, gold: 12, head: (0.599, 0.076), headR: 10, box: (0.06, 0.20, 0.90, 1), leaves: ['raider']),
  'raider': EnemyDef('raider', Rank.medium, Motion.run,
      hp: 11, speed: 40, gold: 6, head: (0.40, 0.11), headR: 9.5, box: (0.22, 0.12, 0.74, 1)),
  'big_viper': EnemyDef('big_viper', Rank.tank, Motion.slither,
      hp: 145, speed: 17, gold: 60, head: (0.12, 0.39), headR: 19, crown: 6, box: (0.05, 0.26, 0.94, 1), pic: 'viper', own: true, scale: 2.3, charges: true),
  'king_dhabb': EnemyDef('king_dhabb', Rank.boss, Motion.trot,
      hp: 215, speed: 10.5, gold: 120, head: (0.12, 0.34), headR: 18, box: (0.05, 0.20, 0.90, 1), trick: Trick.dig),
  // the rainy season in Dhofar
  'mongoose': EnemyDef('mongoose', Rank.weak, Motion.bound,
      hp: 3.6, speed: 46, gold: 3, head: (0.10, 0.36), headR: 9, crown: 2, box: (0.06, 0.10, 0.90, 0.96)),
  'slinger': EnemyDef('slinger', Rank.medium, Motion.walk,
      hp: 13, speed: 27, gold: 7, head: (0.47, 0.265), headR: 9.5, box: (0.12, 0.26, 0.92, 1), trick: Trick.sling),
  'stork': EnemyDef('stork', Rank.flyer, Motion.fly,
      hp: 7, speed: 48, gold: 5, head: (0.117, 0.62), headR: 7.5, box: (0.08, 0.44, 0.80, 0.86), sway: 40),
  'caracal': EnemyDef('caracal', Rank.medium, Motion.hop,
      hp: 10, speed: 36, gold: 7, head: (0.17, 0.46), headR: 10.5, crown: 7, box: (0.08, 0.26, 0.92, 0.95), leap: 120, heft: Weight.light),
  'bearer': EnemyDef('bearer', Rank.medium, Motion.walk,
      hp: 18, speed: 24, gold: 9, head: (0.38, 0.35), headR: 9, box: (0.14, 0.34, 0.80, 1), trick: Trick.banner),
  'bull': EnemyDef('bull', Rank.tank, Motion.trot,
      hp: 36, speed: 19, gold: 15, head: (0.15, 0.505), headR: 14, crown: 0.5, box: (0.10, 0.06, 0.94, 0.97), charges: true),
  'big_bull': EnemyDef('big_bull', Rank.tank, Motion.trot,
      hp: 130, speed: 16, gold: 65, head: (0.15, 0.506), headR: 20.5, crown: 0.5, box: (0.10, 0.06, 0.94, 0.97), pic: 'bull', own: true, scale: 1.45, charges: true),
  'king_leopard': EnemyDef('king_leopard', Rank.boss, Motion.trot,
      hp: 200, speed: 10, gold: 140, head: (0.116, 0.51), headR: 17, crown: 0.5, box: (0.06, 0.24, 0.90, 0.98), trick: Trick.pounce),
  // the black lava fields
  'beetle': EnemyDef('beetle', Rank.weak, Motion.skitter,
      hp: 3.6, speed: 38, gold: 3, head: (0.15, 0.45), headR: 10, box: (0.06, 0.05, 0.92, 0.95), shield: 0.5, heft: Weight.mid),
  'porcupine': EnemyDef('porcupine', Rank.medium, Motion.trot,
      hp: 14, speed: 30, gold: 8, head: (0.133, 0.605), headR: 11.5, crown: 1.5, box: (0.08, 0.18, 0.90, 0.96), trick: Trick.roll),
  'eagle': EnemyDef('eagle', Rank.flyer, Motion.fly,
      hp: 7, speed: 46, gold: 6, head: (0.146, 0.632), headR: 8.5, box: (0.08, 0.45, 0.68, 0.95), sway: 20, shield: 0.9, heft: Weight.mid),
  'basalt': EnemyDef('basalt', Rank.medium, Motion.stomp,
      hp: 15, speed: 24, gold: 6, head: (0.388, 0.166), headR: 15, box: (0.08, 0.12, 0.92, 1), leaves: ['basalt_s', 'basalt_s'], heft: Weight.heavy),
  'basalt_s': EnemyDef('basalt_s', Rank.weak, Motion.stomp,
      hp: 5, speed: 33, gold: 2, head: (0.391, 0.167), headR: 9.5, box: (0.08, 0.12, 0.92, 1), pic: 'basalt', scale: 0.58, small: true, heft: Weight.mid),
  'oryx': EnemyDef('oryx', Rank.tank, Motion.bound,
      hp: 32, speed: 20, gold: 16, head: (0.137, 0.502), headR: 13, crown: 1.5, box: (0.08, 0.40, 0.94, 1), charges: true),
  'smith': EnemyDef('smith', Rank.tank, Motion.stomp,
      hp: 25, speed: 17, gold: 18, head: (0.535, 0.092), headR: 10, box: (0.04, 0.14, 0.92, 1), shield: 0.9),
  'big_basalt': EnemyDef('big_basalt', Rank.tank, Motion.stomp,
      hp: 115, speed: 14, gold: 70, head: (0.386, 0.166), headR: 22, box: (0.08, 0.12, 0.92, 1), pic: 'basalt', own: true, scale: 1.55, leaves: ['basalt', 'basalt']),
  'volcano': EnemyDef('volcano', Rank.boss, Motion.stomp,
      hp: 165, speed: 9.5, gold: 160, head: (0.526, 0.264), headR: 13, box: (0.14, 0.25, 0.88, 1)),
  // the Arab future: machines that nobody steers any more
  'fennec': EnemyDef('fennec', Rank.weak, Motion.bound,
      hp: 3.8, speed: 46, gold: 3, head: (0.13, 0.49), headR: 9.5, crown: 9, box: (0.06, 0.36, 0.92, 0.97)),
  'fixer': EnemyDef('fixer', Rank.medium, Motion.walk,
      hp: 12, speed: 25, gold: 8, head: (0.46, 0.2), headR: 9, box: (0.18, 0.17, 0.86, 1), trick: Trick.mend),
  'lantern': EnemyDef('lantern', Rank.flyer, Motion.hover,
      hp: 9, speed: 42, gold: 6, head: (0.5, 0.436), headR: 11, box: (0.10, 0.12, 0.90, 0.80), sway: 8, trick: Trick.carry),
  'gazelle': EnemyDef('gazelle', Rank.medium, Motion.hop,
      hp: 11, speed: 36, gold: 8, head: (0.165, 0.33), headR: 10.5, crown: 1, box: (0.08, 0.42, 0.92, 0.95), leap: 105, trick: Trick.mirage, heft: Weight.light),
  'sentinel': EnemyDef('sentinel', Rank.medium, Motion.walk,
      hp: 17, speed: 24, gold: 9, head: (0.498, 0.155), headR: 10, crown: 5, box: (0.08, 0.28, 0.88, 1), shield: 0.7, trick: Trick.refill, heft: Weight.heavy),
  'camel': EnemyDef('camel', Rank.tank, Motion.trot,
      hp: 32, speed: 19, gold: 18, head: (0.11, 0.145), headR: 14, box: (0.14, 0.12, 0.97, 1), leaves: ['fennec', 'fennec']),
  'big_hawk': EnemyDef('big_hawk', Rank.flyer, Motion.fly,
      hp: 95, speed: 17, gold: 75, head: (0.133, 0.552), headR: 14.5, box: (0.08, 0.45, 0.78, 0.92), pic: 'hawk', scale: 1.2, sway: 12, trick: Trick.swoop, heft: Weight.heavy),
  'lion': EnemyDef('lion', Rank.boss, Motion.trot,
      hp: 150, speed: 9.5, gold: 180, head: (0.134, 0.337), headR: 18, box: (0.06, 0.20, 0.90, 1), trick: Trick.mane),
};

/// The middle and the size of these heads before 1 January 2027, when all were measured again on the paintings. A duel in a link and the
/// friends' road still count with them ([Sim.oldGround]), or old links would come out differently.
const Map<String, (double, double, double)> headsBefore = {
  'hyena': (0.14, 0.40, 11), 'ibex': (0.20, 0.61, 11), 'kite': (0.30, 0.58, 8), 'brute': (0.475, 0.135, 11), 'crow': (0.22, 0.60, 7.5), //
  'jackal': (0.14, 0.34, 9), 'wolf': (0.13, 0.35, 11), 'bear': (0.13, 0.41, 13), 'chief': (0.44, 0.24, 13), 'crab': (0.43, 0.37, 8.5), //
  'baboon': (0.25, 0.39, 9), 'big_ibex': (0.20, 0.61, 17), 'brute_s': (0.475, 0.135, 11), 'big_brute': (0.475, 0.135, 16), 'big_bear': (0.13, 0.41, 19), //
};

/// A jump: how long one takes, and how much of it he crouches on the ground.
const double hopEvery = 1.5, hopRest = 0.4, boundEvery = 0.62;

/// A charge: the warning, the run, how much faster, and the pause after it. A
/// headshot stops it.
const double chargeWarn = 0.8, chargeRun = 1.0, chargeSpeed = 5.5, chargeEvery = 4.5, chargeFrom = 620;

/// Nobody who runs stops dead: so long he slides on when his charge, dive or leap is over.
const double skidTime = 0.3;

// The tricks of the later worlds. All of them follow from [Enemy.clock], the
// seconds an enemy has been on the road, so everybody sees the same.

/// Digging: walking, going down, under the sand, coming up again, and how much
/// faster it is down there. Close to the hero it stays above.
const double digWalk = 2.4, digDown = 0.4, digUnder = 1.3, digUp = 0.4, digSpeed = 1.7, digNear = 300;

/// Diving: from here, the warning in the air, and how much faster it comes down.
const double swoopFrom = 600, swoopWarn = 0.9, swoopRun = 5, swoopSpeed = 2.2, swoopHigh = 205;

/// Slinging: how often, how long he swings the sling, how long a stone flies,
/// how much of a boulder's dizziness it brings, and how close he has to stay away.
const double slingEvery = 3.8, slingWind = 1.1, stoneFlight = 1.5, stoneR = 13, stoneStun = 0.45, slingFrom = 700, slingNear = 220;

/// How much faster everybody goes behind the flag.
const double bannerPace = 1.35;

/// Rolling: walking, rolled up, how much faster, and what a shot still does.
const double rollWalk = 2.5, rollBall = 1.9, rollSpeed = 1.75, rollHurt = 0.2, rollNear = 270;

/// Pouncing: the warning, the leap, how high and how much faster, and the pause.
const double pounceWarn = 0.9, pounceRun = 0.8, pounceLeap = 70, pounceSpeed = 7, pounceEvery = 4.6, pounceNear = 200;

/// Mending: how often, how long he stands with his lamp, how far it shines, and
/// what it gives back, as a share of the whole health (less for a giant). After
/// [mendMost] times his lamp is empty: a few of them mended each other for ever
/// when a weapon that throws back kept them away.
const int mendMost = 8;
const double mendEvery = 3.4, mendWind = 1.0, mendRange = 330, mendShare = 0.25, mendGiant = 0.05, mendNear = 180;

/// Carrying: where the lantern lets go, and how fast the small one falls.
const double carryTo = 440, fallSpeed = 250;

/// Mirages: where the two images appear, and how far beside the real one.
const double mirageAt = 650, mirageGap = 92;

/// A shield of light: seconds without a hit until it fills up, and how long that
/// takes.
const double refillAfter = 2.6, refillTime = 0.7;

/// The mane: how long it is open and shut, how much faster the lion walks behind
/// it, when it throws after opening, and how long the light gathers before.
const double maneOpen = 3.4, maneShut = 2.3, maneSpeed = 1.3, maneThrow = 1.7, maneWind = 1.1, maneAngry = 1.25, lightR = 15;

/// Strong ones on the endless road, from the second round on: every so many
/// enemies, with this much more health and gold.
const int strongEvery = 6;
const double strongHp = 2.5, strongGold = 3;

/// How much tougher every level is than the one before, in each world. He grows
/// fast at first and slower later, and so do they.
const levelGrow = [1.215, 1.10, 1.045, 1.02, 1.015, 1.015, 1.015];

/// After every loss in a row the enemies of a level have this much less
/// health, but never less than [easeLeast].
const double easeStep = 0.06, easeLeast = 0.4;

// ---- duels ----

/// Seconds of a duel, and the length of one step of it. The steps are always the
/// same, so a run comes out the same on a slow phone, a fast one and a page.
/// 1/360 fits the screens of 60, 90 and 120 pictures a second without a rest.
const double duelTime = 90, duelStep = 1 / 360;

/// A live duel ([Sim.clash]): so many headshots in a row send an enemy to the other one, who sees him coming [clashWarn] seconds before.
/// Whoever is reached is stunned for [clashStun] seconds, and the other one gets [clashFall] points. In the last [clashLast] seconds
/// every point counts double. Whoever is beaten with a headshot brings [clashHead] times his points, so that aiming decides it.
/// Four and no longer three since 31 December 2026: every shot of a pull can be the headshot now, and with three twice as many were sent.
const int clashEvery = 4, clashFall = 150, clashHead = 3;

/// How long a live duel takes: the friends choose one of these in their room, and without a word of theirs it is [clashUsual].
/// It gets harder by the share that has gone by, so a long one begins as easily as a short one.
const List<double> clashTimes = [90, 120, 180];
const double clashUsual = 120;

/// The seconds at which everybody in a live duel chooses a power, all at the same moment. The first one comes before it begins.
/// A longer one brings more of them.
const List<double> clashPicks = [11, 25, 41, 58];
List<double> clashPicksOf(double time) => time <= 90 ? clashPicks : (time <= 120 ? const [11, 25, 42, 61, 82] : const [11, 25, 42, 61, 82, 106, 134]);

/// Two against two: what one partner takes works for both, and so does his big strike. So their enemies take so many times more.
const double pairTough = 2.3;
const double clashWarn = 1.6, clashApart = 0.7, clashStun = 1.4, clashLast = 30;

/// An enemy that was sent has more health than the others of his kind, and brings no points.
const double clashTough = 1.4;

/// Health of the enemies there, [p] is 0-1 through it: more than in a duel by link, because of the big strike.
double clashHp(double p) => 3.0 + 2.0 * p;

/// Seconds from one enemy to the next.
double clashGap(double p) => 2.8 - 1.2 * p;

/// How much more the enemies take when two friends walk one road, and how often the two get up again at
/// the start. Measured with `tool/team.dart alone`.
const double teamHp = 3;
const int teamWinds = 1;

/// With a friend each walks with his own weapon and his own upgrades. Nobody is weaker than with these levels, and the weaker of
/// the two is lifted to this share of the other one's strength: whoever began yesterday still beats somebody himself.
const int teamLeast = 4;
const double teamLift = 0.5;

/// Two big strikes that begin within [joinTime] seconds fall together, and each of them hurts [joinMore] more.
const double joinTime = 1.5, joinMore = 0.6;

/// Two friends who hit the same enemy within [pairTime] seconds of each other: the second hit hurts [pairMore] more.
/// Then this enemy has peace from it for [pairRest] seconds: once for a small one, now and then for a boss, so that it stays
/// something to aim for.
const double pairTime = 0.35, pairMore = 0.6, pairRest = 6;

/// Health of the enemies in a duel, [p] is 0-1 through it.
double duelHp(double p) => 1.3 + 2.8 * p * p;

/// An aim as a whole number, 0 to 1023: a fourteenth of a degree apart, finer
/// than a thumb can feel.
/// [low] is the lowest aim of this kind of run (`Sim.aimLow`).
int aimStep(double a, double low) => ((a - low) / (aimMax - low) * 1023).round().clamp(0, 1023);
double stepAim(int s, double low) => low + s / 1023 * (aimMax - low);

/// Seconds an enemy lights up after a hit.
const double hitFlash = 0.12;

/// How fast the ground comes toward him, below 0 when he walks back.
double groundRun(bool back) => back ? -walkSpeed * backPace : walkSpeed * groundPace;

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
  wind(2),

  /// Two for his falcon, his net or his dog, only for a hero who has one. New powers
  /// go to the end: a duel writes them down by number.
  claw(3),
  call(3);

  const Power(this.max);
  final int max;

  /// It makes his helper stronger, not himself.
  bool get helps => this == claw || this == call;
}

/// "Shuffle" in a row of chosen powers: three other cards instead of a power. He has [shuffleFirst] in a run, and on the Endless Road
/// one more with every new world, at most [shuffleMost]. Free and the same for everybody.
final int shuffled = Power.values.length;
const int shuffleFirst = 1, shuffleMost = 3;

/// Two powers that do something more when he has both, from the first step of each.
/// The card says so before he chooses. Not in a duel: there the rules stay as they are.
enum Combo {
  volley(Power.twin, Power.pierce),
  thicket(Power.twin, Power.thorns),
  briar(Power.thorns, Power.sandstorm),
  steady(Power.crit, Power.marksman),
  hammer(Power.quick, Power.heavy),
  prize(Power.trade, Power.marksman),
  pair(Power.claw, Power.call),
  marked(Power.claw, Power.marksman);

  const Combo(this.a, this.b);
  final Power a, b;

  bool has(Power p) => a == p || b == p;
  Power other(Power p) => a == p ? b : a;
}

/// What a step of these two brings is different for each of them. The falcon strikes harder (clawHit) and comes
/// back in this share of the time (callShare). In the net there are thorns: so much damage a second (netThorns),
/// and it gets wider (netWider). The dog bites harder and holds him longer (leapHit, leapHold), and takes
/// one more before it rests.
const double clawHit = 1.2, callShare = 1 / 1.5, netThorns = 0.65, netWider = 60, leapHit = 0.8, leapHold = 0.3;

/// How strong every shot of Twin Shot is: the one he aims, and the first, second and third extra one. And how strong a shot
/// still is after the first, second and third enemy that Piercing takes it through; what a weapon goes through by itself
/// costs it nothing. Before the end of December 2026 all of them were whole, and one step of Twin Shot was worth 1.74 times
/// the health of the enemies where most powers are worth 1.1 to 1.2 (`tool/balance.dart cards`). In duels and on the
/// friends' road they still are, so old links stay good.
const twinShare = [1.0, 0.75, 0.75, 0.5], pierceShare = [1.0, 0.75, 0.66, 0.5];

/// How far the extra shots of Twin Shot fan out, and close together (volley).
const double twinFan = 0.085, volleyFan = 0.045;

/// The other combos: how far thorns jump to the next one (thicket), what they take
/// from his pace (briar), which headshot is a huge one (steady), which shot throws
/// back and how much more (hammer), gold for a headshot (prize), and how much more
/// his shots hurt somebody his helper has touched, and for how long (marked).
///
/// Heavy Shot hits harder and makes everybody give way more: so much more of [Weight.lost] and [Weight.room] with each step.
const double heavyHit = 0.12, heavyGrip = 0.2, thicketRange = 280, briarSlow = 0.25, hammerPush = 4, prizeGold = 0.5, markedMore = 0.5, markedTime = 3;
const int steadyEvery = 4, hammerEvery = 5;
const double critHit = 2.2;

const double firstLevelXp = 6;
double nextLevelXp(double last) => last * 1.6 + 5;
const double bossXp = 12;

// ---- what he does himself, besides aiming ----
//
// The owner: "don't make him just wait till he wins". Each of these gives him something to decide, and they join in one after
// the other. Never in a duel, so that old links stay good.

/// The first level (counted from 0) with each of them: the big strike, a rush of small ones, the thief and the spice jars.
const int strikeFrom = 1, rushFrom = 2, thiefFrom = 4, jarFrom = 6;

/// He is told about each of them once. The numbers stand in his save: new ones only go to the end.
abstract final class Told {
  static const int strike = 1, rush = 2, thief = 4, jar = 8;
}

/// Nobody is to be seen: he hurries on, and the road goes by this much faster until somebody comes.
const double hurryPace = 5;

/// He hurries when he would have to walk longer than this until he sees somebody, and slows down over the seconds after it.
const double hurryFrom = 0.3, hurryEase = 1.0;

/// How long somebody who has just come needs until he can be seen, about; and how long the very first one of a run does
/// (in a level three times that, because there the time goes by faster).
const double comesIn = 0.8, firstIn = 0.4;

/// The steps of the clock of the road, in seconds.
const double clockStep = 1 / 120;

/// The big strike of every hero, by the place of the hero in [heroes].
enum Strike {
  rain(2.3, 0.88),
  falcons(1.9),
  net(1.4, 0.54),
  push(1.1, 0.54),
  spear(1.3, 0.54),
  pack(2.4),
  focus(6.5);

  const Strike(this.time, [this.busy = 0]);

  /// Seconds until it is over, and how long his own hand is busy with it: nothing is thrown that no hand has thrown, and
  /// nobody shoots with a hand that throws.
  final double time, busy;
}

/// It fills with time, with everybody he beats, and most of all with headshots: so much a second, for each enemy, and for a
/// second of headshots. However fast his weapon is, headshots never bring more than that. He begins with a part of it.
const double chargeTime = 1 / 60, chargeKill = 0.04, chargeHead = 0.035, chargeStart = 0.4;

/// What it does to everybody it reaches, in seconds of his own shooting ([Loadout.strength]). A bundle of the rain of arrows,
/// each falcon, the big net, the push of the shield, the spear, and the dogs.
const double rainHit = 1.8, rainEvery = 0.22, swarmHit = 1.3, swarmBird = 1.6, seineHit = 2, pushHit = 1.8, spearHit = 8, packHit = 4.2;
const int rainWaves = 3, swarm = 3, pack = 4;

/// In a live duel the rain does a third more. There it was the weakest of the seven: equal players with any other hero won 62 of 100 games
/// against the archer, and he is the hero everybody begins with. Now it is about 50 (`tool/versus.dart heroes 72`).
const double clashRain = 2.4;

/// When the first arrows of the rain leave his string, and how steep; when he lets go of the spear and of the net, and pushes with the shield.
const double rainGo = 0.44, rainUp = 1.28, spearAt = 0.34, seineGo = 0.34, pushAt = 0.32;

/// The rain is one real flight: he sends [rainWaves] bundles into the sky, one every [rainEvery] seconds, and the same arrows come down
/// after [rainFly] seconds, on the same curve on which they went up. That is so long that the last ones are out of the picture before
/// the first ones come back into it (the height of the curve follows the screen, `_Sky` in lib/game/action.dart).
const double rainFly = 1.12, rainFirst = rainGo + rainFly;

/// How fast the falcons, the push, the spear and the dogs go over the road, and how wide the spear is.
const double swarmSpeed = 1350, swarmApart = 0.34, pushSpeed = 1500, spearSpeed = 1500, spearWide = 34, packSpeed = 640, packApart = 64;

/// How long the big net and the dogs hold somebody, and a boss, and how far the shield, the spear and the rain throw him back
/// (times [Weight.moved], the dogs too).
const double seineAt = 0.74, seineHold = 4.2, seineHoldBoss = 2, pushFar = 300, spearFar = 70, rainFar = 20, packHold = 3;

/// The tracker sees everything: the enemies go at this share of their speed, and every hit of his is a headshot and does this
/// many times as much.
const double focusSlow = 0.38, focusHit = 1.8;

/// Many small ones at once: where in a level, how many, how close together, and how much of their health they have.
const rushAt = [0.44, 0.84];
const double rushGap = 40, rushHp = 0.6;
int rushMany(int level) => math.min(8, 5 + level ~/ 15);

/// The magpie with the purse: where in a level and in a world of the Endless Road it comes, how fast and how high it flies, how
/// large the purse is for a shot, and what is in it.
const double thiefAt = 0.6, thiefSpeed = 105, thiefHigh = 246, thiefPurse = 34, purseR = 17, purseGold = 30;

/// A spice jar hangs on a post over the road: how high, how large it is, how far its powder goes, how long whoever stands in
/// it is dizzy (and a boss), and how hard it hits. The next post is this far away.
const double jarHigh = 167, jarR = 19, jarFall = 0.26, jarWide = 145, jarDizzy = 2.6, jarDizzyBoss = 1.2, jarHit = 4.5, jarAt = 590;

/// A boss who lifts a boulder: whoever hits it before he throws lets it fall on his own head. He lifts it this much slower
/// than in the first version, so that there is time for it.
const double liftPace = 0.6, bonkHit = 7, bonkDizzy = 2.6, bonkR = 24;

// ---- permanent upgrades ----

enum Upgrade { weapon, rate, income }

/// The three upgrades on Home have no last level (the owner's wish). A saved game
/// with a higher level than this is broken: nobody can play that long.
const int brokenLevel = 1000000000;

/// Up to [steepLevel] every level costs 55% more than the one before it, which
/// goes with the 70 levels of the game. After that the price rises exactly as his
/// income does, level by level, for ever: a good run of the Endless Road always buys two
/// levels or more. It has three digits that count, so "1.23M" is all of it.
///
/// The three belong together. Every level of the weapon, of the fire rate and of the
/// income adds the same share of what he has, so who buys all three evenly comes
/// furthest, and leaving one out never pays. After a change of these numbers:
/// `dart run tool/balance.dart endless` and `spend`.
const int steepLevel = 22;
int upgradeCost(int level) => level <= steepLevel ? (5 * exact.power(1.55, level)).round() : _tidy(5 * exact.power(1.55, steepLevel) * level / steepLevel);

int _tidy(double v) {
  var unit = 1;
  while (v / unit >= 1000) {
    unit *= 10;
  }
  return (v / unit).round() * unit;
}

double weaponMul(int level) => 1 + 0.35 * level;

/// Up to [handLevel] his hand gets faster. After that every level adds
/// [swiftStep] in more shots, which fly right behind the first one: at most
/// [swiftShots] for one pull of the trigger, and what is more than that makes each of
/// them stronger. The screens say it like that too (`Loadout.fireRate` and `damage`).
const int handLevel = 12, swiftShots = 3;
const double swiftStep = 0.03;
double rateMul(int level) => 1 + 1.6 * (1 - exact.power(0.84, math.min(level, handLevel)));
double swiftMul(int level) => 1 + swiftStep * math.max(0, level - handLevel);
double incomeMul(int level) => 1 + 0.3 * level;

// ---- rewards ----

/// What one more level costs him, once his three upgrades are past [steepLevel] on
/// average, and nothing before that. The prizes of every day are a fixed number of gold on
/// his way through the levels, and later a [share] of this: else a gift of 100 would be
/// nothing to somebody who pays 100,000 for a level.
int levelWorth(int weapon, int rate, int income) {
  final level = (weapon + rate + income) ~/ 3;
  return level < steepLevel ? 0 : upgradeCost(level);
}

int grownGold(num fixed, double share, int worth) => math.max(fixed.round(), _tidy(share * worth));

const giftDays = [(20, 0.1), (30, 0.15), (45, 0.2), (60, 0.25), (80, 0.3), (110, 0.4), (160, 1.0)];
int giftAmount(int day, int erasUnlocked, int worth) => grownGold(giftDays[(day - 1) % 7].$1 * (1 + 0.5 * (erasUnlocked - 1)), giftDays[(day - 1) % 7].$2, worth);
/// The games with a friend, live, that pay on one day: the first one double. Both
/// get theirs whoever wins, so nobody gains by losing, and three a day are the
/// end of it, so two phones of one player are no gold mine.
const onlinePrizes = [(100, 0.5), (50, 0.25), (50, 0.25)];
const double onlineLeast = 30;
int onlineGold(int game, int erasUnlocked, int worth) => grownGold(onlinePrizes[game - 1].$1 * (1 + 0.5 * (erasUnlocked - 1)), onlinePrizes[game - 1].$2, worth);

/// His caravan gathers gold while he is away, and is full after so many hours.
const int caravanHours = 8;
int caravanLoad(int erasUnlocked, int worth) => grownGold(40 * (1 + 0.5 * (erasUnlocked - 1)), 0.35, worth);

/// The chest of the day: his gift, the challenge, a few runs and headshots. He sees
/// what is in it before.
enum DayGoal { gift, daily, runs, heads }

const int dayRuns = 3, dayHeads = 25;
int chestOfDay(int erasUnlocked, int worth) => grownGold(80 * (1 + 0.5 * (erasUnlocked - 1)), 0.4, worth);

/// New levels won one after the other: how full his big strike is when the next new
/// one begins. A loss there, or beginning again, ends the row.
const rowCharge = [chargeStart, 0.6, 0.8, 1.0];
int winBonus(int era) => 25 + 25 * era;
int levelGold(int level, {required bool first}) => ((first ? 20 : 6) * (1 + 0.18 * level)).round();

/// Hard levels: open when the boss of their world is beaten. More health, a
/// strong one among every [strongEvery], and they come a little closer together.
/// The health is this many times the normal one in the first and in the last
/// level of a world: he hardly gets stronger on the way, so it rises slowly.
const hardHp = [(9.0, 2.6), (3.6, 1.55), (1.8, 1.2), (1.45, 1.1), (1.3, 1.17), (2.7, 2.3), (2.2, 2.0)];
const double hardCrowd = 1.1;

/// The first win brings a medal and this, every other win twice what the
/// normal level brings.
int medalGold(int level, int worth) => grownGold(levelGold(level, first: true) * 3, 0.2, worth);

/// Treasure is earned, never left to chance: every tenth enemy drops a chest,
/// and ten headshots in a row bring a golden one.
const int chestEvery = 10, streakForTreasure = 10;
const double chestGold = 15, treasureGold = 40;
int lossBonus(double progress) => (2 + 10 * progress).round();
