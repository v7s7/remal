import 'dart:math' as math;

import 'balance.dart';
import 'exact.dart' as exact;
import 'gear.dart';
import 'levels.dart';
import 'rng.dart';

part 'action.dart';

/// What just happened, for the drawing and sound layers.
enum Ev {
  quiver,
  nock,
  shot,
  hit,
  kill,
  stomp,
  chestDrop,
  chestOpen,
  boss,
  levelUp,

  /// Two of his powers go together from now on.
  combo,

  /// Thorns jump on to the next enemy.
  thorn,
  streak,
  secondWind,
  newBest,
  mark,
  stuck,
  splash,
  falcon,
  net,
  windUp,
  rock,
  rockBreak,
  rockLand,
  call,
  warn,
  charge,
  clang,
  shieldBreak,

  /// A boss gets angry.
  angry,

  /// A jumper is back on the ground.
  land,

  /// Somebody goes under the sand or comes up again.
  dig,

  /// A porcupine rolls up, or opens again.
  roll,

  /// A slinger begins to swing his sling.
  sling,

  /// One goes on where another was beaten.
  leave,

  /// A shot jumps on to the next enemy.
  bounce,

  /// One machine has mended another.
  mend,

  /// Two images of light appear beside a gazelle, and one of them is gone.
  mirage,
  pop,

  /// A shield of light fills up again.
  refill,

  /// The lion shuts his mane (1), or opens it (0).
  mane,
  hound,

  /// His falcon or his net turns to somebody else, because the first one is gone: [SimEvent.value] is the uid of that one.
  turn,

  /// The dog barks, opens a chest, jumps for a stone, or saves him.
  bark,
  fetch,
  leap,
  rescue,

  /// The net lies on the sand.
  trap,
  fresh,
  lap,
  win,
  lose,

  /// Both friends have hit the same enemy within a moment.
  pair,

  /// His big strike is full, it begins, and a wave of arrows comes down.
  ready,
  strike,
  rain,

  /// Many small ones come at once.
  rush,

  /// The magpie with the purse comes, he shoots the purse, and it gets away with it.
  thief,
  purse,
  gone,

  /// A spice jar falls from its post, and bursts.
  jar,
  burst,

  /// The boulder falls on the head of the boss who lifted it.
  bonk,

  /// Somebody who ran is stopped, and stumbles.
  trip,

  /// The big strikes of two friends fall together.
  joined,

  /// A live duel: he sends an enemy to the other one ([SimEvent.n] is 1 when it goes back), one from the other comes onto his road,
  /// an enemy has reached him, and the last seconds begin.
  /// [SimEvent.who] is the seat it goes to or comes from, or -1.
  sends,
  sent,
  caught,
  last,

  /// Two against two: his partner has taken a power, and it works for him too.
  gift,
}

class SimEvent {
  const SimEvent(this.type, {this.x = 0, this.y = 0, this.value = 0, this.id = '', this.head = false, this.crit = false, this.angle = 0, this.foe, this.who = 0, this.n = 0});

  final Ev type;
  final double x, y, value, angle;
  final String id;
  final bool head, crit;

  /// The enemy this happened to. A dead one has already left [Sim.foes].
  final Enemy? foe;

  /// Whose shot it was ([Fighter.who]), and which one ([Shot.n]). For a stone its number.
  final int who, n;
}

enum Phase { choosing, countdown, running, won, lost }

class Enemy {
  Enemy(this.def, this.x, this.alt, this.hp, this.maxHp, this.uid, this.seed);

  final EnemyDef def;
  final int uid;

  /// 0-1, makes every animal move a little differently.
  final double seed;

  /// Middle of the picture; [alt] is how high it flies.
  double x, alt, hp, maxHp;
  double slow = 0, sting = 0, stingDps = 0, shove = 0, step = 0, flash = 0;

  /// How far hits can still throw him back or hold him up. It grows again with every step he makes ([Weight]).
  late double give = def.weight.room;

  /// Seconds he still hangs in the net, and a boss's time to his next attack.
  double net = 0, act = 4;

  /// In a live duel: which kind the other player sent, or -1 for everybody who comes by himself.
  int sent = -1;

  /// The seat of who sent him, or -1.
  int from = -1;

  /// Seconds he is still dizzy, from spice powder or his own boulder.
  double dizzy = 0;

  /// He cannot go on, whatever holds him.
  bool get held => net > 0 || dizzy > 0;

  /// What his shield still takes, and what it took when it was whole.
  double shield = 0, maxShield = 0;

  /// Seconds left of a charge, a dive or a pounce: first the warning, then the
  /// run.
  double rush = 0;
  double get runTime => switch (def.trick) { Trick.swoop => swoopRun, Trick.pounce => pounceRun, _ => chargeRun };
  double get warnTime => switch (def.trick) { Trick.swoop => swoopWarn, Trick.pounce => pounceWarn, _ => chargeWarn };
  bool get warning => rush > runTime;

  /// Seconds left in which he slides on after that.
  double skid = 0;

  /// He runs or jumps, and a hit in the body does not break his stride.
  bool get runs => rush > 0 && !warning || skid > 0 || const {Motion.run, Motion.bound, Motion.hop}.contains(def.motion);

  /// Seconds on the road, for those who dig, roll or shut their mane. For a
  /// shield of light: seconds since the last hit.
  double clock = 0;

  /// 0-1: how far it is under the sand. Below a half nothing hits it.
  double get deep {
    if (def.trick != Trick.dig) return 0;
    final t = clock % (digWalk + digDown + digUnder + digUp) - digWalk;
    if (t <= 0) return 0;
    if (t < digDown) return t / digDown;
    return t < digDown + digUnder ? 1 : 1 - (t - digDown - digUnder) / digUp;
  }

  bool get hidden => deep > 0.5;

  /// It is a ball of quills now, or behind its shut mane.
  bool get rolled => switch (def.trick) {
        Trick.roll => clock % (rollWalk + rollBall) >= rollWalk,
        Trick.mane => clock % (maneOpen + maneShut) >= maneOpen,
        _ => false,
      };

  /// 0-1 while the lion gathers the light it is about to throw.
  double get gathering {
    if (def.trick != Trick.mane) return 0;
    final t = (clock % (maneOpen + maneShut) - maneThrow) / maneWind + 1;
    return t > 0 && t < 1 ? t : 0;
  }

  /// How often he has mended another machine, and 0-1 while he stands and does it.
  int mended = 0;
  double get mending => def.trick == Trick.mend && act < mendWind ? 1 - act / mendWind : 0;

  /// It still carries a small one.
  bool get loaded => def.trick == Trick.carry && act > 0;

  /// An image of light: the uid of the real one, or 0. A hit makes it vanish, and
  /// it brings nothing and does nothing.
  int of = 0;
  bool get fake => of > 0;

  /// He stands and swings his sling, 0-1.
  double get swinging => def.trick == Trick.sling && act < slingWind ? 1 - act / slingWind : 0;

  /// Seconds the resin of the frankincense bow still holds it back.
  double sticky = 0;

  /// It is the hunter's dog that holds it, not a net.
  bool hound = false;

  /// Whose shot hurt it last ([Fighter.who]).
  int by = 0;

  /// Seconds his shots still hurt it more, because his helper has touched it.
  double marked = 0;

  /// Which of two friends hit it last, 2 right after both did, and when that was.
  int pairBy = -1;
  double pairAt = 0;

  /// The tracker's first hit has found it.
  bool known = false;

  /// A strong one of the endless road, and a boss with little health left.
  bool strong = false, angry = false;

  /// 0-1 while a giant lifts a boulder over his head.
  double get lifting => def.throws && act < windUp ? 1 - act / windUp : 0;
  bool dead = false;

  double get left => x - def.w / 2;

  void _take(Enemy o) {
    x = o.x;
    alt = o.alt;
    hp = o.hp;
    maxHp = o.maxHp;
    slow = o.slow;
    sting = o.sting;
    stingDps = o.stingDps;
    shove = o.shove;
    give = o.give;
    step = o.step;
    flash = o.flash;
    net = o.net;
    dizzy = o.dizzy;
    act = o.act;
    shield = o.shield;
    maxShield = o.maxShield;
    rush = o.rush;
    skid = o.skid;
    clock = o.clock;
    mended = o.mended;
    of = o.of;
    sticky = o.sticky;
    hound = o.hound;
    by = o.by;
    marked = o.marked;
    pairBy = o.pairBy;
    pairAt = o.pairAt;
    known = o.known;
    strong = o.strong;
    angry = o.angry;
    dead = o.dead;
  }

  /// The edge that reaches the hero first.
  double get front => left + def.box.$1 * def.w;

  Map<String, dynamic> toJson() => {
        'd': def.id, 'x': x, 'a': alt, 'h': hp, 'm': maxHp, 'u': uid, 's': seed,
        'b': sting, 'bd': stingDps, 'st': step, 'n': net, 'ac': act,
        if (maxShield > 0) 'sh': [shield, maxShield],
        if (rush > 0) 'r': rush,
        if (def.trick != Trick.none) 'c': clock,
        if (sticky > 0) 'sy': sticky,
        if (hound) 'hd': true,
        if (dizzy > 0) 'dz': dizzy,
        if (marked > 0) 'mk': marked,
        if (known) 'k': true,
        if (mended > 0) 'md': mended,
        if (strong) 'big': true,
        if (angry) 'an': true,
        if (fake) 'of': of,
      };

  static Enemy fromJson(Map<String, dynamic> j) => Enemy(enemies[j['d']]!, _d(j['x']), _d(j['a']), _d(j['h']), _d(j['m']), j['u'] as int, _d(j['s']))
    ..sting = _d(j['b'])
    ..stingDps = _d(j['bd'])
    ..step = _d(j['st'])
    ..net = _d(j['n'] ?? 0)
    ..act = _d(j['ac'] ?? 4)
    ..shield = _d((j['sh'] as List?)?[0] ?? 0)
    ..maxShield = _d((j['sh'] as List?)?[1] ?? 0)
    ..rush = _d(j['r'] ?? 0)
    ..clock = _d(j['c'] ?? 0)
    ..sticky = _d(j['sy'] ?? 0)
    ..hound = j['hd'] as bool? ?? false
    ..dizzy = _d(j['dz'] ?? 0)
    ..marked = _d(j['mk'] ?? 0)
    ..known = j['k'] as bool? ?? false
    ..mended = j['md'] as int? ?? 0
    ..strong = j['big'] as bool? ?? false
    ..angry = j['an'] as bool? ?? false
    ..of = j['of'] as int? ?? 0;
}

double _d(Object? v) => (v as num).toDouble();

class Shot {
  Shot(this.x, this.y, this.vx, this.vy, this.pierce, {this.side = false, this.extra = false, this.bounce = 0, this.light = false, this.hammer = false}) : power = light ? rayPower : 1;

  double x, y, vx, vy;
  int pierce;

  /// It has gone through an enemy, or another shot of the same pull has already hit a head: it hurts, but it neither makes nor
  /// breaks a headshot streak.
  bool side;

  /// An extra shot of Twin Shot, or one of the outer balls of a scatter gun. A head it hits counts for the whole pull, like that
  /// of the first shot. A body it hits breaks nothing, because only the first one goes where he aims.
  final bool extra;

  /// How many enemies it has gone through.
  int through = 0;

  /// Who shot it ([Fighter.who]), and a number that no other shot of his has.
  int who = 0, n = 0;

  /// How often it may still jump on, and what is left of its strength.
  int bounce;
  double power;

  /// An arrow of light, and a shot that throws back (Combo.hammer).
  final bool light, hammer;

  /// It has just changed its way and stands where it struck.
  bool turned = false;
  final Set<int> hit = {};
  bool gone = false;
}

class Chest {
  Chest(this.x, this.t, {this.golden = false});

  double x, t;
  final bool golden;

  /// The dog has opened it: there is more in it.
  bool fetched = false;
}

/// A net that lies on the sand and catches whoever steps on it.
class Trap {
  Trap(this.x);

  double x, t = trapFor;
  final Set<int> caught = {};
}

/// A boulder on its way to the hero, or something small: the stone of a slinger
/// or a ball of [light].
class Rock {
  Rock(this.x, this.y, this.vx, this.vy, {this.small = false, this.light = false}) : hp = small ? 0.5 : rockHp;

  final bool small, light;

  /// Who it flies at ([Fighter.who]), and its number in this run.
  int who = 0, n = 0;
  double x, y, vx, vy, hp, t = 0;
  double get r => light ? lightR : (small ? stoneR : rockR);
}

/// Who comes to his help: every hero has at most one of them.
enum Helper { falcon, net, hound }

/// What it learns, one lesson for every step of its training, in this order.
enum Lesson {
  again(Helper.falcon),
  shield(Helper.falcon),
  talons(Helper.falcon),
  sooner(Helper.falcon),
  wings(Helper.falcon),
  birds(Helper.net),
  ready(Helper.net),
  drag(Helper.net),
  longer(Helper.net),
  trap(Helper.net),
  bark(Helper.hound),
  fetch(Helper.hound),
  rest(Helper.hound),
  stones(Helper.hound),
  rescue(Helper.hound);

  const Lesson(this.helper);
  final Helper helper;

  /// The step that teaches it, from 1.
  int get step => index % trainSteps + 1;
  static List<Lesson> of(Helper h) => values.sublist(h.index * trainSteps, (h.index + 1) * trainSteps);
}

/// What a dog does now: it walks beside him, runs to somebody, holds him, runs home, or runs to a chest.
enum Dog { beside, out, holds, home, fetch }

/// A dog of the hunter. The first one walks behind him, the second (Two Salukis) behind the first.
class Hound {
  Hound(this.lane) : x = heroX - houndBehind - houndApart * lane;

  final int lane;
  double get place => heroX - houndBehind - houndApart * lane;

  /// The middle of the dog.
  double x;
  Dog does = Dog.beside;

  /// Whom it is after, and how many more it takes before it goes home.
  int uid = -1, left = 0;
  bool get busy => does == Dog.out || does == Dog.holds;

  /// It has touched somebody since it left him.
  bool bit = false;
  Chest? chest;

  /// Seconds of its jump for a stone that are left, that stone, and how long until it can jump again.
  double leap = 0, tired = 0;
  Rock? stone;
}

/// Something his falcon or his net will do in a moment.
class _Soon {
  _Soon(this.t, this.uid, this.helper);

  double t;
  int uid;
  final Helper helper;

  /// It is on its way to a second one, after it has beaten the first.
  bool again = false;
}

/// Who or what a hero has with him.
Helper? helperOf(int hero) => switch (hero) { falconer => Helper.falcon, nokhatha => Helper.net, hunter => Helper.hound, _ => null };

/// Everything one run needs to know about the player's permanent progress.
class Loadout {
  const Loadout({this.weapon = 0, this.rate = 0, this.income = 0, this.best = 0, this.bestRoad = 0, this.marks = 0, this.aimLine = true, this.invincible = false, this.arm = 0, this.hero = 0, this.outfit = 0, this.worn = const Worn(), this.trained = const [], this.fair = false, this.lent = false, this.band = false, this.lift = 1});

  /// Upgrade levels.
  final int weapon, rate, income;

  /// Best distance so far in this era, 0-1, and in metres on the endless road.
  final double best;
  final int bestRoad;

  /// How many marks of the endless road he has already been paid for.
  final int marks;
  final bool aimLine, invincible;

  /// Places in [weapons], [heroes] and the hero's outfits.
  final int arm, hero, outfit;

  /// What his gear gives him.
  final Worn worn;

  /// How far the helper of every hero is trained, by the place in [heroes].
  final List<int> trained;

  /// In a duel every hero is equally strong: his looks count, his gift does not.
  final bool fair;

  /// With a friend on one road: his own weapon and his own strength count, and his big strike, but not his falcon, net or dog.
  final bool band;

  /// With a friend who is much stronger he is lifted up to this many times his own strength ([teamLift]).
  final double lift;
  bool _is(int h) => !fair && !band && hero == h;

  /// The weapon is not his own: in the Daily Challenge everybody gets the same one.
  /// There, and in a duel, its power on the ladder does not count, so goals, old
  /// links and the trainers stay as they are.
  final bool lent;
  bool get _ladder => !fair && !lent;

  /// The animal or the net of his hero.
  Helper? get helper => fair || band ? null : helperOf(hero);

  Loadout wearing({required int arm, required int hero, required int outfit}) =>
      Loadout(weapon: weapon, rate: rate, income: income, best: best, bestRoad: bestRoad, marks: marks, aimLine: aimLine, invincible: invincible, arm: arm, hero: hero, outfit: outfit, worn: worn, trained: trained, fair: fair, lent: lent, band: band, lift: lift);

  /// The same hero with other upgrade levels or other gear, for "what would
  /// this change" on the screens.
  Loadout having({int? weapon, int? rate, int? income, Worn? worn, List<int>? trained}) => Loadout(
      weapon: weapon ?? this.weapon, rate: rate ?? this.rate, income: income ?? this.income, best: best, bestRoad: bestRoad, marks: marks, aimLine: aimLine, invincible: invincible, arm: arm, hero: hero, outfit: outfit, worn: worn ?? this.worn, trained: trained ?? this.trained, fair: fair, lent: lent, band: band, lift: lift);

  // The numbers of a run. The screens show the same ones, so what the player
  // reads is what he gets.

  /// Damage of one hit, before a headshot.
  double get damage => weapons[arm].damage * (_ladder ? weapons[arm].might : 1) * weaponMul(weapon) * (1 + worn.damage) * _force * lift;

  /// How strong he is, whatever weapon he holds: the damage of a second of plain hits. His big strike, the jars and the boulder
  /// count with it, so they stay as good as his weapon from the first level to the last.
  double get strength => weapons[0].damage * weapons[0].rate * weaponMul(weapon) * (1 + worn.damage) * rateMul(rate) * (1 + worn.rate) * (_ladder ? weaponPower(arm) / weaponPower(0) * swiftMul(rate) : weapons[arm].raw) * lift;

  /// The training of the helper he has with him. It does not count where everybody gets the same.
  int get training => helper == null || lent || hero >= trained.length ? 0 : trained[hero];

  /// It has learned this.
  bool knows(Lesson l) => helper == l.helper && training >= l.step;

  /// What his falcon or his dog does in one hit, and thorns in a net in a second. They get stronger with his weapon.
  double get helpDamage => switch (helper) { Helper.falcon => falconHit * (knows(Lesson.talons) ? 1 + talonsHit : 1), Helper.hound => houndHit, Helper.net => netThorns, _ => 0.0 } * weaponMul(weapon) * _force * (_ladder ? weaponPower(arm) / weaponPower(0) : 1);

  /// How long his net or his dog holds somebody, and a boss.
  double helpHold({bool boss = false}) => switch (helper) { Helper.net => boss ? netHoldBoss : netHold + (knows(Lesson.longer) ? netLonger : 0), Helper.hound => houndHold, _ => 0.0 };

  /// Seconds from one visit of his falcon or net to the next, and how long his dog rests.
  double get helpEvery => switch (helper) { Helper.net => netEvery - (knows(Lesson.ready) ? netSooner : 0), Helper.hound => houndEvery - (knows(Lesson.rest) ? restLess : 0), _ => falconEvery - (knows(Lesson.sooner) ? falconSooner : 0) };

  /// Shots a second, with those that follow the first one. [quick] is the level of Quick Hands in the run.
  double fireRate([int quick = 0]) => handRate(quick) * sent;

  /// How many shots he has earned for one pull of the trigger, on average: from the fire-rate
  /// levels after [handLevel], and from what his levels and his gear give above the highest
  /// speed of the weapon. So no level is ever paid for nothing. Not where everybody gets the same.
  double get swift => _ladder ? swiftMul(rate) * math.max(1, _hand / weapons[arm].cap) : 1;

  /// How many of them really fly. All that is more makes every one stronger ([damage]).
  double get sent => math.min(swift, swiftShots.toDouble());
  double get _force => swift / sent;

  /// How often his hand shoots in a second.
  double handRate([int quick = 0]) => math.min(weapons[arm].cap, _hand * (1 + 0.18 * quick)) * (_is(guard) ? guardRate : 1);
  double get _hand => weapons[arm].rate * rateMul(rate) * (1 + worn.rate);

  /// A mark of the endless road for him: its metres and its gold.
  (int, int) mark(int i) => roadMark(i, levelWorth(weapon, rate, income));

  /// What a headshot multiplies the damage by. [marksman] is the level of that power.
  double headMul([int marksman = 0]) => 2 + 0.5 * marksman + weapons[arm].head + worn.head + (_is(knight) ? knightHead : 0);

  /// What gold on the way is multiplied by. [trade] is the level of that power.
  double goldMul([int trade = 0]) => incomeMul(income) * (1 + worn.gold) * (1 + 0.3 * trade) * (_is(nokhatha) ? 1 + nokhathaGold : 1);
}

/// What one of two friends did in a run: the aim of every shot and every power he chose.
/// Both phones have the same two lists, so both play the same run (`team.dart`).
class Hand {
  final List<int> aims = [], picks = [];

  /// When he calls his big strike: the [Sim.tick], and where he aims then.
  final List<(int, int)> calls = [];

  /// Up to this [Sim.tick] all his calls are known. Without a connection they always are.
  int known = 9007199254740991;

  /// The times he was away.
  final List<Gap> gaps = [];
}

/// He was gone from his shot [shot] and his choice [pick] on, until the other one's shot [back] (below 0: not known yet).
/// Of his big strikes the first [call] had been called.
class Gap {
  Gap(this.shot, this.pick, this.call, [this.back = -1]);

  final int shot, pick, call;
  int back;
}

/// Who else plays in a live duel, seen from one of them. A seat is his number among all who play, 0 to 3.
class Lineup {
  const Lineup({required this.rivals, this.mate, this.time = duelTime});

  /// The seconds it takes.
  final double time;

  /// The seats of his opponents, in the order in which his attacks go to them.
  final List<int> rivals;

  /// His partner, when two play against two: who strikes on this road too.
  final Loadout? mate;
  bool get pair => mate != null;
}

/// One who shoots, with his own weapon arm, powers and aim. Alone there is one of them, in a run with a friend two.
class Fighter {
  Fighter(this.who, this.loadout, this.cards, [this.hand]);

  /// 0 walks in front, 1 behind him. It is the same on both phones.
  final int who;
  final Loadout loadout;

  /// The powers he may choose from.
  final Rng cards;

  /// Set in a run with a friend: his shots and choices come from here.
  final Hand? hand;

  /// Where he stands. A number that is the same on every phone, never "me" and "you".
  double get x => who == 0 ? heroX : mateX;
  double aim = 0;

  /// 0-1: how far the current draw or reload has got.
  double reload = 0;
  double sinceShot = 9;

  /// Seconds he is still dizzy from a boulder.
  double stun = 0;

  /// 0-1: how full his big strike is, the one that goes on now, and how many there were.
  double charge = chargeStart;
  Blow? blow;
  int strikesDone = 0;
  double _filledAt = -9;
  int fired = 0, landed = 0, headshots = 0, streak = 0, bestStreak = 0;

  /// How many he beat himself, and how many of them with a headshot. Only in a run with a friend.
  int kills = 0, headKills = 0;
  final Map<Power, int> powers = {};
  List<Power> offer = [];

  /// The aim of every shot and every power he chose in a duel.
  final List<int> aims = [], picks = [];

  /// His big strikes in a live duel: the step of each and where he aimed, and once more when a spear or a net left his hand.
  final List<(int, int)> calls = [];

  /// Powers he may still choose at once, and how often he may still ask for other cards.
  int _more = 0, shuffles = shuffleFirst;

  /// How often he has shot with a bow that sends an arrow of light now and then.
  int _volley = 0;

  /// Shots and headshots, for the combos that count them.
  int _blows = 0, _heads = 0;

  /// Shots that still follow the first one: the double barrel's, then those of a
  /// high fire rate ([Loadout.sent]). [_owed] is the part of one that waits for the next pull.
  int _again = 0, _sent = 0;
  double _againIn = 0, _gap = burstGap, _owed = 0;

  // ---- with a friend ----

  /// How many shots and choices of his [hand] have been used, and how many of its gaps are over.
  int pulls = 0, chosen = 0, called = 0, _gaps = 0;

  /// The aim of the shot that is in the air first, for those that follow it.
  double _held = 0;

  /// His phone is gone: he neither shoots nor chooses.
  bool away = false;

  /// How many of its gaps are over.
  int get gone => _gaps;

  int power(Power p) => powers[p] ?? 0;
  WeaponDef get arm => weapons[loadout.arm];
  double get fireRate => loadout.handRate(power(Power.quick));

  // ---- for the picture of his hands; nothing in the rules asks for these ----

  /// Of the shots that follow the last pull: how many still wait, how many there were in all, and seconds from one to the next.
  int get waiting => _again;
  int get followers => _again + _sent;
  double get gap => _gap;

  /// How many will follow the next pull.
  int get nextFollowers => (_owed + loadout.sent - 1 + 1e-9).floor();

  /// Seconds since the last of them left.
  double sinceOut(int burst) => math.max(0, sinceShot - math.max(0, _sent - burst + 1) * _gap);

  /// The next gap in his hand begins with this shot, or with this choice.
  bool get _leavesNow => hand!.gaps.length > _gaps && pulls >= hand!.gaps[_gaps].shot;
  bool get _leavesCards => hand!.gaps.length > _gaps && chosen >= hand!.gaps[_gaps].pick;

  /// He shoots in the next step.
  bool get _pullsNext => !away && stun <= 0 && !(blow?.busy ?? false) && reload + fireRate * duelStep >= 1;

  void _take(Fighter o) {
    aim = o.aim;
    reload = o.reload;
    sinceShot = o.sinceShot;
    stun = o.stun;
    charge = o.charge;
    strikesDone = o.strikesDone;
    _filledAt = o._filledAt;
    called = o.called;
    // the same strike stays the same one, so whoever draws it goes on with it
    final b = o.blow;
    blow = b == null ? null : ((b.n == blow?.n ? blow! : Blow(b.kind, b.aim, b.x, b.y, from: b.from, n: b.n)).._take(b));
    fired = o.fired;
    landed = o.landed;
    headshots = o.headshots;
    streak = o.streak;
    bestStreak = o.bestStreak;
    kills = o.kills;
    headKills = o.headKills;
    powers
      ..clear()
      ..addAll(o.powers);
    offer = [...o.offer];
    cards.state = o.cards.state;
    _more = o._more;
    shuffles = o.shuffles;
    _volley = o._volley;
    _blows = o._blows;
    _heads = o._heads;
    _again = o._again;
    _sent = o._sent;
    _againIn = o._againIn;
    _gap = o._gap;
    _owed = o._owed;
    pulls = o.pulls;
    chosen = o.chosen;
    _gaps = o._gaps;
    _held = o._held;
    away = o.away;
  }
}

/// The rules of one run. It knows nothing about pictures, sound or screens, so
/// a bot can play thousands of runs in a test.
class Sim {
  Sim({required this.era, required Loadout loadout, required this.seed, this.endless = false, this.daily, this.stage, this.ease = 1, this.hard = false, this.duel = false, this.lineup, this.tape, int? first})
      : rng = Rng.row(seed, 0),
        fighters = [Fighter(0, loadout, Rng.row(seed, 1))],
        hitRng = Rng.row(seed, 2),
        _first = first ?? era.id {
    secondWinds = (duel && !clash || loadout._is(guard) && !clash ? 1 : 0) + loadout.worn.winds;
    me._more = loadout.worn.cards;
    if (!armed) me.shuffles = 0;
    _offer(me);
  }

  /// Two friends on one endless road. What each of them does comes from his [Hand].
  Sim.team(List<Loadout> two, List<Hand> hands, {required this.seed, this.seat = 0, int from = 0})
      : era = eras[from],
        _first = from,
        endless = true,
        daily = null,
        stage = null,
        ease = 1,
        hard = false,
        duel = false,
        lineup = null,
        tape = null,
        rng = Rng.row(seed, 0),
        fighters = [Fighter(0, two[0], Rng.row(seed, 1), hands[0]), Fighter(1, two[1], Rng.row(seed, 9001), hands[1])],
        hitRng = Rng.row(seed, 2) {
    secondWinds = teamWinds;
    for (final f in fighters) {
      secondWinds += f.loadout.worn.winds;
      f._more = f.loadout.worn.cards;
    }
    _offerAll();
  }

  /// Those who shoot: he alone, or two friends.
  final List<Fighter> fighters;

  /// Which of them plays on this phone. **Only for the screens**: when a rule asks for it, the two
  /// phones play two different runs. `test/team_test.dart` watches over that.
  int seat = 0;
  Fighter get me => fighters[seat];
  bool get team => fighters.length > 1;

  /// How many steps of [duelStep] a run with a friend has gone.
  int tick = 0;

  // his own side, for the screens and for a run alone
  Loadout get loadout => me.loadout;
  double get aim => me.aim;
  set aim(double v) => me.aim = v;
  double get reload => me.reload;
  set reload(double v) => me.reload = v;
  double get sinceShot => me.sinceShot;
  set sinceShot(double v) => me.sinceShot = v;
  double get stun => me.stun;
  set stun(double v) => me.stun = v;
  int get fired => me.fired;
  int get landed => me.landed;
  int get headshots => me.headshots;
  int get streak => me.streak;
  set streak(int v) => me.streak = v;
  int get bestStreak => me.bestStreak;
  Map<Power, int> get powers => me.powers;

  /// How many powers he has chosen in this run. Two choices can come right after each other (six pieces of a set), and then
  /// only this tells the first from the second.
  int get picked => powers.values.fold(0, (a, b) => a + b);
  List<Power> get offer => me.offer;
  set offer(List<Power> v) => me.offer = v;
  List<int> get aims => me.aims;
  List<int> get picks => me.picks;
  Rng get cardRng => me.cards;

  /// A level of a world.
  factory Sim.level(LevelDef l, {required Loadout loadout, required int seed, double ease = 1, bool hard = false}) => Sim(era: eras[l.world], loadout: loadout, seed: seed, stage: l, ease: ease, hard: hard);

  /// Changes on the endless road.
  EraDef era;
  final bool endless;

  /// The day of the daily challenge, or null for every other run. It earns no
  /// gold on the way, only stars: his own strength plays no part in it.
  final int? daily;

  /// The level he plays, or null on the endless road and in a daily challenge.
  final LevelDef? stage;

  /// Below 1 the enemies of a level are weaker, after he lost it a few times.
  final double ease;

  /// A level played once more with stronger enemies, for a medal.
  final bool hard;

  /// Seconds of walking until the boss or the last enemy.
  double get length => duel ? lineup?.time ?? duelTime : stage?.length ?? era.length;

  /// The closest anybody came to him, in game units.
  double closest = stageW;
  int get stars => stage?.stars(won: phase == Phase.won, heads: headKills, closest: closest / unitsPerMetre) ?? 0;

  bool _freshSeen = false, _giantOut = false;
  int _came = 0;

  /// With a friend: those a boss called and the stones that were thrown so far. Their numbers must
  /// not depend on when a shot arrived.
  int _called = 0, _thrown = 0;

  /// The world an endless road began in.
  final int _first;

  /// Three rows of random numbers: one for the enemies, one for the powers he may
  /// choose from and one for critical hits. With a single row every hit changed
  /// who came next, and two players on the same road met other enemies.
  final int seed;
  final Rng rng, hitRng;

  // ---- a duel ----

  /// Two players, the same road and the same strength, [duelTime] seconds. The
  /// one with more points wins.
  final bool duel;
  int points = 0;

  /// A duel that both play at the same moment (`versus.dart`). Good shots send enemies to the other one, nobody falls for good, and he
  /// has his big strike. A duel by link knows nothing of it, so old links stay good.
  final Lineup? lineup;
  bool get clash => lineup != null;

  /// The enemies he sent, in their order: the kind of each and the seat it goes to. And how many of them only went back to where
  /// they came from.
  final List<(int, int)> sends = [];
  int returned = 0;

  // What comes onto his road from the others. His own phone decides at which [tick] and writes it down here (`versus.dart`), and
  // every phone that plays his run again reads it from the same rows.

  /// Enemies: the tick, the kind and who sent it.
  final List<(int, int, int)> comes = [];

  /// Powers that his partner took: the tick and the number of the power.
  final List<(int, int)> gifts = [];

  /// Big strikes of his partner: the tick and where he aimed.
  final List<(int, int)> aids = [];

  /// Opponents who left: the tick from which no attack goes to them any more, and the seat.
  final List<(int, int)> outs = [];
  int came = 0, gifted = 0, aided = 0;

  /// His partner as he strikes on this road. He does nothing else here: his own shots fly on his own road.
  late final Fighter? mate = lineup?.mate == null ? null : (Fighter(1, lineup!.mate!, Rng(1))..shuffles = 0);
  Fighter _of(int who) => who < fighters.length ? fighters[who] : mate!;

  /// What each of the others got because enemies reached him, by seat, and how often they did.
  final List<int> gave = [0, 0, 0, 0];
  int get given => gave.fold(0, (a, b) => a + b);
  int falls = 0;
  bool get lastPart => clash && time >= length - clashLast;

  /// The moments in which all choose their powers.
  late final List<double> clashAt = clashPicksOf(length);
  int get _twice => lastPart ? 2 : 1;

  /// The five kinds that can be sent, from the smallest to the biggest.
  static String sentKind(EraDef era, int kind) => [era.weak, era.medium, era.jumper, era.shielded, era.tank][kind.clamp(0, 4)];

  /// Which one the next [clashEvery] headshots in a row send.
  int get nextKind => lastPart ? 4 : (time < length / 3 ? 1 : 2 + (sends.length.isEven ? 1 : 0));
  void _send(int kind, {Enemy? back, required double x, required double y}) {
    // in turn to each of them. Who was sent goes back to the one who sent him
    final all = lineup!.rivals, here = [for (final r in all) if (!outs.any((o) => o.$2 == r && o.$1 <= tick)) r], open = here.isEmpty ? all : here;
    final to = back?.from ?? open[(sends.length - returned) % open.length];
    sends.add((kind, to));
    if (back != null) returned++;
    events.add(SimEvent(Ev.sends, x: x, y: y, id: sentKind(era, kind), value: kind.toDouble(), who: to, n: back == null ? 0 : 1));
  }

  double _clashHp(double p) => clashHp(p) * (lineup!.pair ? pairTough : 1);

  void _takeSent() {
    while (came < comes.length && comes[came].$1 <= tick) {
      final (_, kind, from) = comes[came++];
      final e = _add(enemies[sentKind(era, kind)]!, spawnX, called: true, tough: clashTough)
        ..sent = kind
        ..from = from
        ..strong = true;
      events.add(SimEvent(Ev.sent, x: e.x, id: e.def.id, foe: e, who: from));
    }
  }

  /// What his partner took works for him too, and his strike falls here as well.
  void _takeHelp() {
    while (gifted < gifts.length && gifts[gifted].$1 <= tick) {
      final p = Power.values[gifts[gifted++].$2];
      if (me.power(p) >= p.max) continue;
      _gains(me, p);
      events.add(SimEvent(Ev.gift, id: p.name, x: me.x, y: groundAt(me.x) + waistY));
    }
    while (aided < aids.length && aids[aided].$1 <= tick) {
      final aim = aimOf(aids[aided++].$2);
      if (mate!.blow == null) _begins(mate!, aim);
    }
  }

  /// An enemy has reached him: in a live duel that costs him points and a moment, and the road is pushed back.
  void _caught(Enemy by) {
    final pay = clashFall * _twice;
    falls++;
    if (by.from >= 0) {
      gave[by.from] += pay;
    } else {
      for (final o in lineup!.rivals) {
        gave[o] += pay ~/ lineup!.rivals.length;
      }
    }
    streak = 0;
    stun = clashStun;
    events.add(SimEvent(Ev.caught, x: heroX, y: groundAt(heroX) + waistY, value: (by.from >= 0 ? pay : pay ~/ lineup!.rivals.length).toDouble(), id: by.def.id, foe: by, who: by.from));
  }

  /// When set, the shots of this run follow another one: its aims.
  final List<int>? tape;

  Phase phase = Phase.choosing;
  double time = 0, scroll = 0, countdown = 0;

  /// How far the ground has gone by under him, and how fast he walks, 0-1: in a
  /// level he stands still while a boss is there.
  double ground = 0, pace = 1;

  /// He walks backwards, away from the enemies, and not toward them. The owner chooses it for everybody (`App.back`), so it
  /// may change in the middle of a run: he slows down, stands, and goes the other way.
  bool get back => _back;
  bool _back = false;
  set back(bool v) {
    if (v == _back) return;
    _back = v;
    // before the first step there is nothing to slow down from
    if (time == 0) pace = v ? -1 : 1;
  }

  /// How fast the ground comes toward him, below 0 when it goes away from him.
  double get groundSpeed => _old ? -walkSpeed : _comes;

  /// The same at his full speed.
  double get fullSpeed => _old ? -walkSpeed : groundRun(_back) * (calmRoad ? 1 : 1 + (hurryPace - 1) * haste);

  /// In a level his steps never change: when nobody is to be seen, only the next one comes sooner.
  bool get calmRoad => stage != null;

  double spawnIn = 0.8, freeze = 0;

  /// Seconds until his falcon or net.
  double helpIn = 3;

  /// Bosses beaten on the endless road, and how often he has been in this world.
  int lap = 0;
  int get round => lap ~/ roundLaps + 1;
  double gold = 0, xp = 0, xpNeed = firstLevelXp;
  int level = 1, kills = 0, headKills = 0, bossKills = 0, secondWinds = 0;

  /// How often two friends have hit the same enemy together.
  int pairs = 0;

  /// How many marks of the road are behind him, with those of earlier runs.
  late int marks = loadout.marks;
  int _uid = 1;
  bool bossOut = false, passedBest = false;

  /// How many of each he beat in this run, for the enemy book.
  final Map<String, int> felled = {};
  final List<Enemy> foes = [];
  final List<Shot> shots = [];
  final List<Chest> chests = [];
  final List<Trap> traps = [];

  /// The dog has saved him in this run.
  bool rescued = false;
  final List<Rock> rocks = [];
  final List<_Soon> _soon = [];

  // ---- what he does himself, see action.dart ----

  double get charge => me.charge;
  set charge(double v) => me.charge = v;
  Blow? get blow => me.blow;
  set blow(Blow? v) => me.blow = v;
  int get strikesDone => me.strikesDone;
  set strikesDone(int v) => me.strikesDone = v;

  /// Time that has gone by on the road, but is less than one step of its clock ([Action._clock]).
  double _due = 0;

  /// 0-1: how much faster the time of the road goes by, because nobody is there ([hurryPace]).
  double haste = 0;
  final List<Jar> jars = [];
  Thief? thief;
  bool _jarred = false;
  int _rushes = 0, _thieves = 0, _jarsSet = 0;

  /// The dogs of the hunter. They are beside him again when a saved run goes on.
  late final List<Hound> hounds = [if (loadout.helper == Helper.hound) Hound(0)];
  final List<SimEvent> events = [];

  /// A daily challenge, a duel and a run with a friend bring no gold on the way.
  bool get paid => daily == null && !duel && !team;
  int power(Power p) => me.power(p);

  /// A power that works for both: the steps of the two together.
  int _both(Power p) => team ? math.min(p.max, fighters[0].power(p) + fighters[1].power(p)) : me.power(p);

  /// Whether two of his powers go together. Never in a duel.
  bool has(Combo c, [Fighter? f]) => !duel && (f ?? me).power(c.a) > 0 && (f ?? me).power(c.b) > 0;

  /// Whether one of them has it, for what it does to an enemy.
  bool _any(Combo c) => fighters.any((f) => has(c, f));

  /// Whether one more step of Quick Hands still makes him faster. Every weapon has a
  /// highest speed, and a card without any use is no choice.
  bool _quicker(Fighter f) => f.loadout.handRate(f.power(Power.quick) + 1) > f.loadout.handRate(f.power(Power.quick)) * 1.05;

  /// The combos that this power would bring now.
  List<Combo> brings(Power p, [Fighter? f]) => [for (final c in Combo.values) if (c.has(p) && !duel && (f ?? me).power(p) == 0 && (f ?? me).power(c.other(p)) > 0) c];

  /// Seconds between two visits of his helper.
  double get helpEvery => loadout.helpEvery * (loadout.helper == Helper.falcon ? exact.power(callShare, power(Power.call)) : 1);
  double get progress => math.min(bossOut || time >= length ? 0.99 : 1, time / length);

  /// 0-1 for screens: a won run counts as the whole way.
  double get distance => phase == Phase.won ? 1 : progress;
  int get metres => scroll ~/ unitsPerMetre;
  WeaponDef get arm => weapons[loadout.arm];
  double get damage => loadout.damage;
  double get fireRate => me.fireRate;
  double get goldMul => loadout.goldMul(power(Power.trade));
  double get streakMul => math.min(2, 1 + 0.1 * streak);

  /// The way the ground goes and where a shot stops counting, as in the first version: old links
  /// need it. A run with a friend has no old links.
  bool get _old => loadout.fair && !team;
  bool get oldGround => _old;
  bool get _oldHits => _old && !clash;
  Enemy? get boss {
    for (final e in foes) {
      if (e.def.isBoss) return e;
    }
    return null;
  }

  /// Height of the ground. He walks to the right, so it comes toward him. Where
  /// everybody has to meet exactly the same (duels, the friends' road) it stays as
  /// it was in the first version, so that old links are still good.
  double groundAt(double x) => hill(x - slid);

  double get _comes => walkSpeed * pace * (pace < 0 ? backPace : groundPace);

  /// How far the ground has gone to the right since the start. It is below 0 when
  /// he walks forward.
  double get slid => _old ? scroll : -ground;
  double enemyBase(Enemy e) => groundAt(e.x) + e.alt + lift(e);

  /// How high a leap, bob or wing beat carries an enemy right now. The drawing
  /// uses the same number, so the head is always exactly where it looks.
  static double lift(Enemy e) {
    var up = stepLift(e);
    if (e.def.trick == Trick.dig) up -= e.deep * e.def.h * 1.02;
    if (e.def.trick == Trick.pounce && e.rush > 0 && !e.warning) up += pounceLeap * 4 * (e.rush / pounceRun) * (1 - e.rush / pounceRun);
    return up;
  }

  static double stepLift(Enemy e) => switch (e.def.motion) {
        Motion.bound => 15 * exact.sin(math.pi * ((e.step / boundEvery + e.seed) % 1)),
        Motion.trot => 3.5 * exact.sin(math.pi * ((e.step / 0.42 + e.seed) % 1)),
        Motion.run => 6 * exact.sin(math.pi * ((e.step / 0.36 + e.seed) % 1)),
        Motion.walk => 3 * exact.sin(math.pi * ((e.step / 0.5 + e.seed) % 1)),
        Motion.fly || Motion.hover => e.def.sway * exact.sin((e.step / (e.def.sway > 9 ? 2.1 : 1.15) + e.seed) * 2 * math.pi),
        Motion.hop => () {
            final t = (hopAt(e) - hopRest) / (1 - hopRest);
            return t <= 0 ? 0.0 : e.def.leap * 4 * t * (1 - t);
          }(),
        Motion.stomp => e.def.isBoss ? 0 : 3 * exact.sin(math.pi * ((e.step / stompEvery(e)) % 1)),
        Motion.skitter || Motion.slither => 0,
      };

  /// 0-1 through one jump: first he crouches, then he is in the air.
  static double hopAt(Enemy e) => (e.step / hopEvery + e.seed) % 1;

  /// He comes on in leaps, so there are moments when no foot is on the sand.
  static bool leaps(Enemy e) => e.def.motion == Motion.bound || e.def.motion == Motion.hop;

  /// Whoever is caught in the middle of a leap comes down first, and then he stands. Nobody hangs in the air while he is held.
  static double _lands(Enemy e, double dt) {
    final every = e.def.motion == Motion.hop ? hopEvery : boundEvery, at = (e.step / every + e.seed) % 1;
    return at < 0.02 || e.def.motion == Motion.hop && at < hopRest ? 0 : math.min(dt, (1.01 - at) * every);
  }

  /// Where a shot starts for an aim, in stage units with y up from the ground line.
  (double, double) muzzle(double a, [Fighter? by]) {
    final f = by ?? me;
    // he bends so far, and his arms go down the rest
    final bend = math.max(a, -bendOf(f.arm));
    final (mx, my) = bend > a ? muzzleLifted(f.loadout.hero, f.arm, a - bend) : muzzleOf(f.loadout.hero, f.arm);
    final c = exact.cos(bend), s = exact.sin(bend);
    return (f.x + mx * c - my * s, groundAt(f.x) + waistY + mx * s + my * c);
  }

  /// These take the steps their own speed asks for, so the drawing leaves out [stepLift] and lets their legs carry them.
  static const strides = {Motion.walk, Motion.run, Motion.trot, Motion.stomp, Motion.skitter};

  /// Rocking of his whole painting about the point between his feet, in radians: nose up before he falls on somebody, nose down on the
  /// way. The drawing takes it from here.
  static double rock(Enemy e) {
    if (e.def.trick == Trick.swoop) {
      // nose up while it waits in the air, nose down on its way to him
      if (e.warning) return 0.16 * _soft((swoopWarn + swoopRun - e.rush) / 0.25);
      if (e.rush <= 0) return 0;
      final k = _soft((swoopRun - e.rush) / 0.3);
      return 0.16 * (1 - k) - 0.42 * k * _soft((e.alt - 46) / 70);
    }
    if (e.def.trick == Trick.pounce && e.rush > 0 && !e.warning) return 0.24 * _wave((1 - e.rush / pounceRun) * 0.98);
    if (e.def.trick == Trick.sling) return 0.05 * exact.sin(e.swinging * math.pi * 6) * _soft(e.swinging * 5);
    return switch (e.def.motion) {
      // nose up on the way up, nose down on the way down, level on the ground
      Motion.bound => 0.05 * _wave(e.step / 0.62 + e.seed),
      Motion.hop => () {
          final t = (hopAt(e) - hopRest) / (1 - hopRest);
          return t <= 0 ? 0.0 : 0.26 * _wave(t);
        }(),
      // he leans into his run; the small wobble of each step is the drawing's own
      Motion.run => -0.05,
      _ => 0,
    };
  }

  /// How much he is pressed together: before a jump, after one, and while he gathers his strength for a charge.
  static double press(Enemy e) {
    if (e.warning) {
      final left = e.rush - e.runTime, t = math.min((e.warnTime - left) / 0.2, left / 0.14);
      return _soft(t) * (0.08 + 0.012 * exact.sin(e.rush * 38));
    }
    if (e.def.motion != Motion.hop) return 0;
    final t = hopAt(e) / hopRest;
    return t >= 1 ? 0 : 0.17 * exact.sin(math.pi * t);
  }

  static double _wave(double t) => exact.sin(2 * math.pi * t);
  static double _soft(double t) => t <= 0 ? 0 : (t >= 1 ? 1 : t * t * (3 - 2 * t));

  /// The middle of his head, where it is painted right now: it goes along when he leaps, dives, crouches or lifts his boulder. Before
  /// 1 January 2027 it stayed where it is in the still picture, up to two heads away from the painted one. Old links keep that.
  (double, double) headOf(Enemy e) {
    final d = e.def;
    if (_oldHits) {
      final (u, v, _) = headsBefore[d.id] ?? (d.head.$1, d.head.$2, 0);
      return (e.left + u * d.w, enemyBase(e) + (1 - v) * d.h);
    }
    final x = (d.head.$1 - 0.5) * d.w, y = (1 - d.head.$2) * d.h;
    // the sand giant moves his own arms and legs, and his head stays
    final puppet = d.id == 'golem', p = puppet ? 0.0 : press(e), turn = puppet ? 0.0 : rock(e) + 0.05 * e.lifting, steps = strides.contains(d.motion);
    // on the sand he is drawn two units deep, and his own steps carry him up again
    final base = enemyBase(e) - (steps ? stepLift(e) + 0.7 : (d.flies ? 0 : 2));
    final px = x * (1 + 0.6 * p), py = y * (1 - p);
    if (turn == 0) return (e.x + px, base + py);
    final c = exact.cos(turn), s = exact.sin(turn);
    return (e.x + px * c + py * s, base + py * c - px * s);
  }

  // ---- choices ----

  void _offer(Fighter f, {List<Power> seen = const []}) {
    // in a live duel the cards follow from the seed and the moment alone: two partners see the same three, whoever has shuffled before
    if (clash && seen.isEmpty) f.cards.state = Rng.row(seed, 7000 + level).state;
    final pool = [
      for (final p in Power.values)
        if (!seen.contains(p) && f.power(p) < p.max && !(p.helps && (lineup?.pair ?? false)) && (p != Power.sandstorm || _both(p) < p.max) && (p != Power.eagle || f.loadout.aimLine && !duel) && (p != Power.trade || paid) && (p != Power.quick || duel || _quicker(f)) && (!p.helps || f.loadout.helper != null)) p,
    ];
    final offer = <Power>[];
    while (offer.length < 3 && pool.isNotEmpty) {
      offer.add(pool.removeAt(f.cards.below(pool.length)));
    }
    // so much he has learned already that there are not three others
    for (final p in seen) {
      if (offer.length < 3) offer.add(p);
    }
    // whoever walks with a falcon or a dog finds something for it every second time
    final his = [for (final p in pool) if (p.helps) p];
    if (level.isOdd && his.isNotEmpty && !offer.any((p) => p.helps)) offer[f.cards.below(offer.length)] = his[f.cards.below(his.length)];
    f.offer = offer;
    phase = offer.isEmpty ? Phase.running : Phase.choosing;
  }

  /// He may ask for three other cards.
  bool canShuffle([Fighter? f]) => phase == Phase.choosing && (f ?? me).offer.isNotEmpty && (f ?? me).shuffles > 0;

  /// Three other cards, never one of those he sees now. With a friend it goes into his [Hand], as a choice does.
  void shuffle() => team ? null : _shuffle(me);
  void _shuffle(Fighter f) {
    if (!canShuffle(f)) return;
    f.shuffles--;
    if (duel) f.picks.add(shuffled);
    _offer(f, seen: f.offer);
  }

  /// Both friends choose at the same moment, each from his own cards, and the run waits for them.
  void _offerAll() {
    fighters.forEach(_offer);
    phase = fighters.every((f) => f.offer.isEmpty) ? Phase.running : Phase.choosing;
  }

  /// With a friend the choice goes into his [Hand] (`TeamPlay.choose`), so that both phones know it.
  void choose(Power p) => team ? null : _choose(me, p);

  void _choose(Fighter f, Power p) {
    if (phase != Phase.choosing || !f.offer.contains(p)) return;
    if (duel) f.picks.add(p.index);
    _gains(f, p);
    f.offer = [];
    if (f._more > 0) {
      f._more--;
      return _offer(f);
    }
    if (fighters.any((o) => o.offer.isNotEmpty)) return;
    phase = Phase.running;
    _checkLevel();
  }

  /// One step more of this power.
  void _gains(Fighter f, Power p) {
    final fresh = brings(p, f);
    f.powers[p] = f.power(p) + 1;
    // he sees at once what he has chosen for it
    if (p.helps) helpIn = math.min(helpIn, 1);
    for (final c in fresh) {
      events.add(SimEvent(Ev.combo, id: c.name, x: f.x, y: groundAt(f.x) + waistY, who: f.who));
    }
    if (p == Power.wind) secondWinds++;
  }

  /// The powers the two friends chose, as far as they are known. For one who is away it is the first card.
  void _takePicks() {
    for (final f in fighters) {
      if (phase != Phase.choosing) return;
      if (f.offer.isEmpty) continue;
      final hand = f.hand!;
      if (!f.away && f._leavesCards) _leave(f);
      if (f.away) {
        _choose(f, f.offer.first);
      } else if (f.chosen < hand.picks.length) {
        final n = hand.picks[f.chosen++];
        if (n == shuffled) {
          _shuffle(f);
          continue;
        }
        final p = Power.values[n];
        _choose(f, f.offer.contains(p) ? p : f.offer.first);
      }
    }
  }

  /// His phone is gone. The other one is alone from now on, so the enemies are only as strong as for one.
  void _leave(Fighter f) {
    f
      ..away = true
      ..stun = 0
      ..blow = null
      // what he called for later never happens
      ..called = math.max(f.called, f.hand!.gaps[f._gaps].call);
    for (final e in foes) {
      e
        ..hp /= _crowdHp
        ..maxHp /= _crowdHp
        ..shield /= _crowdHp
        ..maxShield /= _crowdHp;
    }
  }

  /// Somebody shoots in the next step or has to choose now, and what he does is not known yet. The run
  /// that is sure waits here (`team.dart`).
  bool get waits => switch (phase) {
        Phase.choosing => fighters.any((f) => f.offer.isNotEmpty && !f.away && f.chosen >= f.hand!.picks.length && !f._leavesCards),
        Phase.running => fighters.any((f) => !f._leavesNow && (f._pullsNext && !_throwsNext(f) || _letsGoFirst(f)) && f.pulls >= f.hand!.aims.length || !f.away && f.hand!.gaps.length == f._gaps && tick >= f.hand!.known),
        _ => false,
      };

  /// He calls his big strike in the next step.
  bool _callsNext(Fighter f) => !f.away && f.called < f.hand!.calls.length && f.hand!.calls[f.called].$1 <= tick + 1;

  /// His string is nearly drawn when he calls it, so that arrow flies before.
  bool _letsGoFirst(Fighter f) => _throwsNext(f) && _nearly(f);
  bool _throwsNext(Fighter f) => _callsNext(f) && _ready(f) && strikeOf(f).busy > 0;

  /// The road of a level is walked and nobody is left on it: only the treasure
  /// lies there, and the level is won when he has it.
  bool get roundOver => stage != null && stage!.boss == null && time >= stage!.length && foes.isEmpty;

  void _checkLevel() {
    if (clash) {
      // everybody chooses at the same moment, and has as many powers as the others
      if (phase != Phase.running || level > clashAt.length || time < clashAt[level - 1]) return;
      level++;
      events.add(SimEvent(Ev.levelUp, value: level.toDouble()));
      return _offer(me);
    }
    // a new power would be of no use when the round is over
    if (phase != Phase.running || xp < xpNeed || roundOver) return;
    xp -= xpNeed;
    xpNeed = nextLevelXp(xpNeed);
    level++;
    events.add(SimEvent(Ev.levelUp, value: level.toDouble()));
    team ? _offerAll() : _offer(me);
  }

  /// How far he is on the way to his next power, 0-1.
  double get nextPower {
    if (!clash) return xp / xpNeed;
    if (level > clashAt.length) return 1;
    final from = level == 1 ? 0.0 : clashAt[level - 2];
    return ((time - from) / (clashAt[level - 1] - from)).clamp(0.0, 1.0);
  }

  // ---- time ----

  void step(double dt) {
    switch (phase) {
      case Phase.choosing:
        if (team) _takePicks();
        return;
      case Phase.countdown:
        countdown -= dt;
        if (countdown <= 0) phase = Phase.running;
        return;
      case Phase.won || Phase.lost:
        _afterEnd(dt);
        return;
      case Phase.running:
    }
    if (freeze > 0) {
      freeze -= dt;
      return;
    }
    if (lively && time == 0) _begin();
    // he hurries while the road is empty, and with the tracker's eyes everybody else is slow
    final fast = _hurry(dt), slow = focused ? dt * focusSlow : dt;
    if (!lively) time += fast;
    tick++;
    if (duel && time >= length) {
      phase = Phase.won;
      events.add(const SimEvent(Ev.win));
      return;
    }
    scroll += walkSpeed * fast;
    final stands = stage != null && foes.any((e) => e.def.isBoss && e.x < stageW);
    pace += ((stands ? 0 : (_back ? -1 : 1)) - pace) * math.min(1, 3 * dt);
    ground += _comes * (calmRoad ? dt : fast);
    if (team) _takeCalls();
    for (final f in fighters) {
      _reload(f, dt);
    }
    lively ? _clock(fast) : _spawn(fast);
    if (clash) {
      _takeHelp();
      _takeSent();
      if (lastPart && time - fast < length - clashLast) events.add(const SimEvent(Ev.last));
    }
    _moveShots(dt);
    _moveFoes(focused ? slow : fast);
    if (phase == Phase.running) {
      _bossActs(slow);
      _moveRocks(slow);
      _help(dt);
    }
    if (armed && phase == Phase.running) {
      for (final f in fighters) {
        if (!f.away) _fill(f, chargeTime * dt);
        _strikeOn(f, dt);
        if (phase != Phase.running) break;
      }
      if (mate case final m? when phase == Phase.running) _strikeOn(m, dt);
    }
    if (lively && phase == Phase.running) {
      _moveJars(fast);
      _moveThief(dt);
    }
    _bringBorn();
    _moveChests(dt);
    final beaten = endless ? loadout.bestRoad > 20 && metres > loadout.bestRoad : stage == null && loadout.best > 0.02 && progress > loadout.best;
    if (!passedBest && beaten) {
      passedBest = true;
      events.add(const SimEvent(Ev.newBest));
    }
    // the marks along the endless road: each pays once, as he passes it
    while (endless && paid) {
      final (at, pay) = loadout.mark(marks);
      if (metres < at) break;
      gold += pay;
      events.add(SimEvent(Ev.mark, value: pay.toDouble()));
      marks++;
    }
    _checkLevel();
  }

  void _afterEnd(double dt) {
    _moveShots(dt);
    for (final e in foes) {
      if (phase == Phase.won) e.x += e.def.speed * enemySpeedScale * 3.2 * dt;
      e.step += dt;
    }
  }

  void _reload(Fighter f, double dt) {
    final before = f.reload;
    f.sinceShot += dt;
    if (f.stun > 0) {
      f.stun -= dt;
      return;
    }
    // both his hands are needed for the big strike
    if (f.blow?.busy ?? false) return;
    if (f.away) {
      // he comes back with a shot of the other one, so both phones agree on the moment
      final g = f.hand!.gaps[f._gaps];
      if (g.back < 0 || fighters[1 - f.who].pulls < g.back) return;
      f
        ..away = false
        ..reload = 0
        .._gaps += 1;
      return;
    }
    if (f._again > 0 && (f._againIn -= dt) <= 0) {
      f._again--;
      f._againIn += f._gap;
      _fire(f, more: true, extra: ++f._sent >= f.arm.burst);
    }
    final fireRate = f.fireRate;
    f.reload += fireRate * dt;
    bool passed(double t) => before < t && f.reload >= t;
    if (f.arm.isBow) {
      if (passed(0.20)) events.add(SimEvent(Ev.quiver, who: f.who));
      if (passed(0.45)) events.add(SimEvent(Ev.nock, who: f.who));
    } else {
      final t = 0.5 * fireRate.clamp(0.1, 1.6); // the pump takes about half a second
      if (passed(t * 0.35)) events.add(SimEvent(Ev.quiver, who: f.who));
      if (passed(t * 0.85)) events.add(SimEvent(Ev.nock, who: f.who));
    }
    if (f.reload >= 1) {
      f.reload -= 1;
      team ? _pull(f) : _fire(f);
    }
  }

  /// Set on the phone that plays: asked for the aim of a shot that nobody knows yet. Null means it is
  /// not known, and then this shot does not fly.
  int? Function(Fighter f)? asked;

  /// Set on the phone that plays: the [tick] for which he calls his big strike now.
  int? Function()? calling;

  /// The next shot of one of two friends: its aim is in his [Hand], or it is made now.
  void _pull(Fighter f) {
    final aims = f.hand!.aims;
    if (f._leavesNow) return _leave(f);
    if (f.pulls >= aims.length) {
      final now = asked?.call(f);
      if (now == null) {
        f.pulls++;
        return;
      }
      aims.add(now);
    }
    f._held = aimOf(aims[f.pulls++]);
    _fire(f);
  }

  bool get rayNext => arm.ray > 0 && (me._volley + 1) % arm.ray == 0;

  /// How many arrows or bullets fly when he shoots once, and with so many [more] steps of Twin Shot.
  int volley([int more = 0]) => (1 + power(Power.twin) + more) * arm.pellets * arm.burst;

  /// How strong all of them are together, with so many [more] steps of Twin Shot, and what is left of a shot behind the first,
  /// second and third enemy that Piercing takes it through. 1 is one whole shot.
  double volleyShare([int more = 0]) {
    final n = math.min(power(Power.twin) + more, Power.twin.max) + 1;
    return armed ? twinShare.take(n).reduce((a, b) => a + b) : n.toDouble();
  }

  List<double> get piercing => [for (var i = 1; i <= power(Power.pierce) && i < pierceShare.length; i++) pierceShare[i]];

  /// How every arrow of one shot is turned away from his aim: the first goes exactly there, the others fan out.
  List<double> fanOf(Fighter f) {
    final fan = has(Combo.volley, f) ? volleyFan : twinFan;
    return [for (var i = 0; i <= f.power(Power.twin); i++) (i.isOdd ? 1 : -1) * ((i + 1) ~/ 2) * fan];
  }

  void _fire(Fighter f, {bool more = false, bool extra = false}) {
    // his hand is only busy with the shots of the weapon itself
    if (!extra) f.sinceShot = 0;
    if (!more) {
      f._owed += f.loadout.sent - 1;
      final extras = (f._owed + 1e-9).floor();
      f._owed -= extras;
      f._again = f.arm.burst * (1 + extras) - 1;
      f._sent = 0;
      // all of them are out before the next pull
      f._againIn = f._gap = extras == 0 ? burstGap : math.min(burstGap, 0.8 / f.fireRate / (f._again + 1));
    }
    if (duel) {
      final t = tape, n = f.aims.length, step = t == null || t.isEmpty ? stepOf(f.aim) : t[math.min(n, t.length - 1)];
      f.aims.add(step);
      f.aim = aimOf(step);
    }
    // with a friend only the aim of the pull is known on both phones, so the shots that follow keep it
    final aim = team ? f._held : f.aim;
    final n = 1 + f.power(Power.twin), w = f.arm, light = w.ray > 0 && (f._volley + 1) % w.ray == 0;
    if (w.ray > 0) f._volley++;
    final fan = has(Combo.volley, f) ? volleyFan : twinFan, blow = !more && ++f._blows % hammerEvery == 0 && has(Combo.hammer, f);
    f.fired += n;
    final (x, y) = muzzle(aim, f);
    // alone nobody counts his pulls, but every shot still needs a number of its own
    final first = (team ? f.pulls * 8 + (more ? f._sent : 0) : f.fired) * 64;
    for (var i = 0; i < n; i++) {
      // the first shot always goes exactly where he aims, extras fan out
      final mid = aim + (i.isOdd ? 1 : -1) * ((i + 1) ~/ 2) * fan;
      for (var k = 0; k < w.pellets; k++) {
        final a = mid + (k == 0 ? 0 : (k.isOdd ? 1 : -1) * ((k + 1) ~/ 2) * pelletSpread);
        final shot = Shot(x, y, exact.cos(a) * w.speed, exact.sin(a) * w.speed, light ? 99 : w.pierce + f.power(Power.pierce), side: !armed && k > 0, extra: armed && (i > 0 || k > 0), bounce: w.bounce, light: light, hammer: blow);
        if (armed) shot.power *= twinShare[i];
        shots.add(shot
          ..who = f.who
          ..n = first + i * 8 + k);
      }
    }
    events.add(SimEvent(Ev.shot, x: x, y: y, angle: aim, value: light ? 1 : (blow ? 2 : (extra ? 3 : 0)), who: f.who, n: first));
  }

  // ---- enemies ----

  /// [called] by a boss: when he does that depends on the player, so those take
  /// nothing from the row of the enemies.
  Enemy _add(EnemyDef def, double x, {bool called = false, double tough = 1}) {
    final rng = !called ? this.rng : (team ? Rng.row(seed, 77000 + _called) : hitRng);
    final strong = (hard || endless && round > 1) && !def.isBoss && ++_came % strongEvery == 0;
    final hp = def.hp * ((stage == null ? null : stage!.tough * ease * (hard ? stage!.hard : 1)) ?? (duel ? (clash ? _clashHp : duelHp)(time / length) * era.even : (endless ? roadHp(eras[_first], era, lap, lent: loadout.lent) * _crowd : era.hpMul) * (lively ? roadHandy : 1))) * (strong ? strongHp : 1) * tough;
    final e = Enemy(def, x, def.flies ? rng.range(120, 175) : 0, hp, hp, called && team ? 500000 + _called++ : _uid++, rng.next())
      ..shield = def.shield * hp
      ..maxShield = def.shield * hp
      ..strong = strong;
    if (def.charges) e.act = 0.8;
    if (def.trick == Trick.sling) e.act = slingWind + 0.9;
    if (def.trick == Trick.pounce) e.act = 2.4;
    if (def.trick == Trick.swoop) e.act = 0;
    if (def.trick == Trick.mend) e.act = mendWind + 1.6;
    // not all of them dig or roll at the same moment
    e.clock = e.seed * 1.4;
    foes.add(e);
    return e;
  }

  /// Two friends hit twice as often, so the enemies of their road take more, as long as both are there.
  double get _crowd => team && !fighters.any((f) => f.away) ? _crowdHp : 1;

  /// Beside somebody much stronger they take less than for two who are equal: nobody comes less far for walking with a beginner.
  late final double _crowdHp = () {
    final [a, b] = [for (final f in fighters) f.loadout.strength];
    return teamHp * (a + b) / (2 * math.max(a, b));
  }();

  /// The number of somebody who comes out of [from], or beside him. With a friend it follows from the
  /// number of [from], so that it is the same on both phones at every moment.
  int _uidFrom(Enemy from, int i) => team ? 1000000 + from.uid * 8 + i : _uid++;

  /// Those who go on where another one was beaten.
  final List<(EnemyDef, Enemy)> _born = [];

  /// The images of light that appear in this step.
  final List<Enemy> _images = [];

  void _bringBorn() {
    foes.addAll(_images);
    _images.clear();
    if (_born.isEmpty) return;
    for (final (i, (def, from)) in _born.indexed) {
      final hp = def.hp * from.maxHp / from.def.hp / (from.strong ? strongHp : 1), two = from.def.leaves.length > 1;
      final e = Enemy(def, from.x + (two ? (i.isEven ? -0.24 : 0.3) * from.def.w : 0), 0, hp, hp, _uidFrom(from, i), team ? Rng.row(from.uid, i).next() : hitRng.next())
        ..shield = def.shield * hp
        ..maxShield = def.shield * hp
        ..slow = 0.45
        ..shove = two ? 16 : 26;
      // the lantern lets go high up
      if (from.def.trick == Trick.carry) {
        e
          ..alt = math.max(0, hangs(from) - groundAt(e.x))
          ..shove = 0;
      }
      foes.add(e);
      events.add(SimEvent(Ev.leave, x: e.x, y: enemyBase(e), id: def.id, foe: e));
    }
    _born.clear();
  }

  /// How much further apart they come than in the first version ([calmFlow]). The first world is for beginners: nothing changes there.
  double get _flow => duel || stage?.world == 0 ? 1 : calmFlow;

  /// The enemies of a level: a new one alone at first, then all of them, near
  /// the end a giant or the boss.
  void _spawnLevel(LevelDef l, double dt) {
    final p = time / l.length;
    if (l.boss != null && !bossOut && p >= 0.75) {
      bossOut = true;
      _add(enemies[l.boss]!, spawnX + 30);
      events.add(SimEvent(Ev.boss, id: l.boss!));
      spawnIn = 3.4;
    }
    if (l.giant != null && !_giantOut && p >= 0.7) {
      _giantOut = true;
      _add(enemies[l.giant]!, spawnX + 40);
      events.add(SimEvent(Ev.boss, id: l.giant!));
      spawnIn = 2.6;
    }
    if (l.boss == null && p >= 1) {
      // the road is walked: only those who are still here, and their treasure
      if (foes.isNotEmpty || chests.isNotEmpty) return;
      phase = Phase.won;
      events.add(const SimEvent(Ev.win));
      return;
    }
    spawnIn -= dt;
    if (spawnIn > 0) return;
    final gap = (bossOut ? 3.4 : math.max(1.25, 3.6 - 2.3 * p)) / l.crowd / (hard ? hardCrowd : 1) * _flow;
    spawnIn = gap * rng.range(0.8, 1.2);
    if (l.fresh != null && p < freshUntil) {
      if (!_freshSeen) events.add(SimEvent(Ev.fresh, id: l.fresh!));
      _freshSeen = true;
      _add(enemies[l.fresh]!, spawnX);
      return;
    }
    var at = rng.next() * l.foes.values.fold(0.0, (a, b) => a + b);
    var id = l.foes.keys.last;
    for (final f in l.foes.entries) {
      at -= f.value;
      if (at > 0) continue;
      id = f.key;
      break;
    }
    _add(enemies[id]!, spawnX);
    // small ones come in pairs later on
    if (p > 0.45 && enemies[id]!.rank == Rank.weak) _add(enemies[id]!, spawnX + 62);
  }

  /// A duel has no boss: more and more enemies, all kinds of this world, and one
  /// very big one.
  void _spawnDuel(double dt) {
    final p = time / length;
    if (!_giantOut && p >= 0.62) {
      _giantOut = true;
      final id = const ['big_ibex', 'big_brute', 'big_bear'][era.id];
      _add(enemies[id]!, spawnX + 40);
      events.add(SimEvent(Ev.boss, id: id));
      spawnIn = 2.2;
    }
    spawnIn -= dt;
    if (spawnIn > 0) return;
    spawnIn = math.max(1.0, clash ? clashGap(p) : 3.1 - 2.3 * p) * rng.range(0.8, 1.2);
    final n = rng.next();
    final id = switch (n) {
      _ when p > 0.45 && n < 0.13 => era.tank,
      _ when p > 0.30 && n < 0.27 => era.shielded,
      _ when p > 0.18 && n < 0.42 => era.flyer,
      _ when p > 0.10 && n < 0.58 => era.jumper,
      _ when p > 0.04 && n < 0.78 => era.medium,
      _ => era.weak,
    };
    _add(enemies[id]!, spawnX);
    if (p > 0.4 && enemies[id]!.rank == Rank.weak) _add(enemies[id]!, spawnX + 62);
  }

  void _spawn(double dt) {
    if (duel) return _spawnDuel(dt);
    if (stage != null) return _spawnLevel(stage!, dt);
    final p = time / era.length;
    if (!bossOut && p >= 0.8) {
      bossOut = true;
      _add(enemies[era.boss]!, spawnX + 30);
      events.add(SimEvent(Ev.boss, id: era.boss));
      spawnIn = 3.6;
    }
    spawnIn -= dt;
    if (spawnIn > 0) return;
    final gap = (bossOut ? 3.6 : math.max(1.3, 4.6 - 3.6 * p)) * lapGap(lap) * _flow;
    spawnIn = gap * rng.range(0.75, 1.25);
    String id;
    // from the second round on the jumpers and the men with shields join in
    if (endless && round > 1 && rng.chance(0.24)) {
      id = round > 2 && rng.chance(0.5) ? era.shielded : era.jumper;
    } else if (p > 0.35 && rng.chance(flyerChance)) {
      id = era.flyer;
    } else if (p > 0.5 && rng.chance(tankChance)) {
      id = era.tank;
    } else if (p > 0.15 && rng.chance(mediumChance(p))) {
      id = era.medium;
    } else {
      id = era.weak;
    }
    _add(enemies[id]!, spawnX);
    if (p > 0.3 && rng.chance(0.10)) _add(enemies[era.weak]!, spawnX + 70);
  }

  void _moveFoes(double dt) {
    final storm = 1 - 0.12 * _both(Power.sandstorm), briar = _any(Combo.briar), grip = 1 + heavyGrip * _both(Power.heavy);
    final led = foes.any((e) => e.def.trick == Trick.banner && e.x < stageW);
    for (final e in foes) {
      var v = e.def.speed * enemySpeedScale * storm * lapSpeed(lap);
      if (led && !e.def.isBoss && e.def.trick != Trick.banner) v *= bannerPace;
      if (e.sticky > 0) {
        e.sticky -= dt;
        v *= stickySpeed;
      }
      if (e.marked > 0) e.marked -= dt;
      if (briar && e.sting > 0) v *= 1 - briarSlow;
      if (e.slow > 0) {
        final hit = armed && e.slow <= hitSlow;
        e.slow -= dt;
        if (hit) {
          // only as long as he still gives way
          final less = math.min(e.give / dt, v * (1 - e.def.weight.stop));
          e.give -= less * dt;
          v -= less;
        } else {
          v *= 0.3;
        }
      }
      if (e.net > 0) {
        e.net -= dt;
        v = 0;
        if (e.net <= 0) e.hound = false;
      } else if (e.dizzy > 0) {
        e.dizzy -= dt;
        v = 0;
      } else if (e.def.trick != Trick.none) {
        v *= _trick(e, dt);
      }
      if (e.def.charges && (stage != null || round > 1)) v *= _charge(e, dt);
      if (e.skid > 0) {
        final k = e.skid / skidTime;
        v *= 1 + ((e.def.trick == Trick.pounce ? pounceSpeed : (e.def.trick == Trick.swoop ? swoopSpeed : chargeSpeed)) - 1) * k * k;
        e.skid -= dt;
      }
      if (e.def.motion == Motion.hop && !e.held) v *= hopAt(e) < hopRest ? 0.15 : 1.55;
      if (e.flash > 0) e.flash -= dt;
      final stepBefore = e.step;
      e.step += armed && e.held && leaps(e) ? _lands(e, dt) : dt * (e.held ? 0.15 : (e.slow > 0 ? 0.3 : 1));
      if (e.def.motion == Motion.hop && (stepBefore / hopEvery + e.seed).floor() != (e.step / hopEvery + e.seed).floor()) events.add(SimEvent(Ev.land, x: e.x, id: e.def.id, foe: e));
      if (e.def.motion == Motion.stomp && (stepBefore / stompEvery(e)).floor() != (e.step / stompEvery(e)).floor()) {
        events.add(SimEvent(Ev.stomp, x: e.x, y: groundAt(e.x), value: e.def.isBoss ? 1 : 0.45, id: 'step'));
      }
      e.x -= v * dt;
      if (armed) e.give = math.min(e.def.weight.room * grip, e.give + math.max(0, v) * dt * math.min(0.8, e.def.weight.lost * grip));
      if (e.shove > 0) {
        final d = math.min(e.shove, 420 * dt);
        e.x += d;
        e.shove -= d;
      }
      if (e.alt > 0 && !e.def.flies) {
        // out of a leap he falls slowly at first, and then faster
        e.alt = math.max(0, e.alt - fallSpeed * (e.skid > 0 ? 1.6 - 1.3 * e.skid / skidTime : 1) * dt);
        if (e.alt == 0) events.add(SimEvent(Ev.land, x: e.x, id: e.def.id, foe: e));
      }
      if (e.def.flies && e.net > 0 && loadout.knows(Lesson.birds)) {
        // the net is heavy: the bird comes down with it
        e.alt = math.max(0, e.alt - fallSpeed * 1.3 * dt);
      } else if (e.def.flies) {
        final near = ((e.x - 170) / 620).clamp(0.0, 1.0);
        final high = e.def.trick == Trick.swoop && (e.warning || e.rush <= 0 && e.x > swoopFrom);
        final target = high ? swoopHigh + 20 * e.seed - math.max(0, e.def.h - 60) * 0.6 : math.max(34, e.def.sway + 4) + (e.def.h < 42 ? 4 : 0) + (120 + 55 * e.seed) * near * near;
        e.alt += (target - e.alt) * math.min(1, dt * (e.def.trick == Trick.swoop && e.rush > 0 ? 2.6 : 1.6));
      }
      if (e.sting > 0) {
        e.sting -= dt;
        _hurt(e, e.stingDps * dt);
      }
    }
    foes.removeWhere((e) => e.dead);
    if (phase != Phase.running) return;
    for (final e in foes) {
      if (e.fake) {
        // an image is gone before it could touch him
        if (e.front < heroX + reach + 70) _pop(e);
        continue;
      }
      closest = math.min(closest, math.max(0, e.front - heroX - reach));
      if (e.front > heroX + reach) continue;
      if (loadout.invincible) {
        e.x += 260;
        continue;
      }
      if (clash || secondWinds > 0 || loadout.knows(Lesson.rescue) && !rescued) {
        final saved = loadout.knows(Lesson.rescue) && !rescued, falls = clash && secondWinds == 0;
        saved ? rescued = true : (falls ? _caught(e) : secondWinds--);
        for (final f in foes) {
          f.x = math.min(spawnX, math.max(f.x + 160, heroX + 330 + f.def.w / 2 + (falls ? 210 : 60) * f.seed));
          f.slow = 1;
        }
        if (!falls) events.add(SimEvent(saved ? Ev.rescue : Ev.secondWind, x: heroX));
        return;
      }
      phase = Phase.lost;
      events.add(SimEvent(Ev.lose, id: e.def.id));
      return;
    }
  }

  /// How fast a charging animal walks now, as a share of its own speed.
  double _charge(Enemy e, double dt) {
    if (e.held) return 1;
    if (e.rush > 0) {
      final warned = e.warning;
      e.rush -= dt;
      if (warned && !e.warning) events.add(SimEvent(Ev.charge, x: e.x, id: e.def.id, foe: e));
      if (e.rush <= 0) {
        e.act = chargeEvery;
        if (lively) e.skid = skidTime;
      }
      return e.warning ? 0 : chargeSpeed;
    }
    if (e.x > chargeFrom || e.front < heroX + 150) return 1;
    e.act -= dt;
    if (e.act <= 0) {
      e.rush = chargeWarn + chargeRun;
      events.add(SimEvent(Ev.warn, x: e.x, y: enemyBase(e) + e.def.h, id: e.def.id, foe: e));
    }
    return 1;
  }

  /// A headshot, a net or a dog ends his charge, his dive or his leap. He stumbles and slides on for a moment, and out of a leap
  /// he comes down to the ground.
  void _halt(Enemy e) {
    final ran = lively && e.rush > 0 && !e.warning, up = lift(e);
    e.rush = 0;
    if (!ran) return;
    if (!e.def.flies) e.alt += up - lift(e);
    e.skid = skidTime;
    events.add(SimEvent(Ev.trip, x: e.x, y: groundAt(e.x), id: e.def.id, foe: e));
  }

  /// Whom somebody with a lamp mends next: the machine that is hurt most.
  Enemy? mends(Enemy by) {
    Enemy? worst;
    for (final e in foes) {
      if (e == by || e.dead || e.fake || e.def.isBoss || e.x > stageW - 10 || (e.x - by.x).abs() > mendRange || e.hp > e.maxHp * 0.97) continue;
      if (worst == null || e.hp / e.maxHp < worst.hp / worst.maxHp) worst = e;
    }
    return worst;
  }

  /// How high the feet of the small one hang that a lantern carries.
  double hangs(Enemy e) => enemyBase(e) + e.def.h * 0.16 - enemies['fennec']!.h * 0.62;

  void _pop(Enemy e) {
    e.dead = true;
    events.add(SimEvent(Ev.pop, x: e.x, y: enemyBase(e) + e.def.h * 0.55, id: e.def.id, foe: e));
  }

  /// What the enemies of the later worlds do on their way, and how fast they walk
  /// meanwhile, as a share of their own speed.
  double _trick(Enemy e, double dt) {
    if (e.x > stageW - 20) return 1;
    switch (e.def.trick) {
      case Trick.dig:
        final before = e.hidden;
        // close to him it stays on the sand
        if (e.deep > 0 || e.front > heroX + digNear) e.clock += dt;
        if (e.hidden != before) events.add(SimEvent(Ev.dig, x: e.x, y: groundAt(e.x), value: e.hidden ? 1 : 0, id: e.def.id, foe: e));
        return e.hidden ? digSpeed : 1;
      case Trick.roll:
        final before = e.rolled;
        if (before || e.front > heroX + rollNear) e.clock += dt;
        if (e.rolled != before) events.add(SimEvent(Ev.roll, x: e.x, y: groundAt(e.x), value: e.rolled ? 1 : 0, id: e.def.id, foe: e));
        return e.rolled ? rollSpeed : 1;
      case Trick.swoop:
        if (e.rush > 0) {
          final warned = e.warning;
          e.rush -= dt;
          if (warned && !e.warning) events.add(SimEvent(Ev.charge, x: e.x, id: e.def.id, foe: e));
          if (e.rush <= 0 && e.def.scale > 1) e.act = 1.5; // a giant climbs again
          return e.warning ? 0.12 : swoopSpeed;
        }
        e.act -= dt;
        if (e.x > swoopFrom || e.act > 0 || e.front < heroX + 220) return 1;
        e.rush = swoopWarn + swoopRun;
        events.add(SimEvent(Ev.warn, x: e.x, y: enemyBase(e) + e.def.h, id: e.def.id, foe: e));
        return 0.12;
      case Trick.pounce:
        if (e.rush > 0) {
          final warned = e.warning;
          e.rush -= dt;
          if (warned && !e.warning) events.add(SimEvent(Ev.charge, x: e.x, id: e.def.id, foe: e));
          if (e.rush <= 0) {
            e.act = pounceEvery * (e.angry ? angryPace : 1) * lapGap(lap);
            events.add(SimEvent(Ev.stomp, x: e.x, y: groundAt(e.x), value: 1));
          }
          return e.warning ? 0 : pounceSpeed;
        }
        e.act -= dt;
        if (e.act > 0 || e.front < heroX + pounceNear) return 1;
        e.rush = pounceWarn + pounceRun;
        events.add(SimEvent(Ev.warn, x: e.x, y: enemyBase(e) + e.def.h, id: e.def.id, foe: e));
        return 0;
      case Trick.sling:
        if (e.x > slingFrom) return 1;
        if (e.front < heroX + slingNear) {
          e.act = slingWind + 0.1; // too close for the sling: he only walks
          return 1;
        }
        final before = e.act;
        e.act -= dt;
        if (before >= slingWind && e.act < slingWind) events.add(SimEvent(Ev.sling, x: e.x, y: enemyBase(e) + e.def.h, id: e.def.id, foe: e));
        if (e.act <= 0) {
          e.act = slingEvery;
          _throw(e.x - e.def.w * 0.1, enemyBase(e) + e.def.h * 0.95, stoneFlight, small: true, id: e.def.id);
        }
        return before < slingWind ? 0 : 1;
      case Trick.mend:
        if (e.act < mendWind) {
          e.act -= dt;
          if (e.act > 0) return 0;
          e.act = mendEvery;
          final to = mends(e);
          if (to == null) return 0;
          e.mended++;
          to.hp = math.min(to.maxHp, to.hp + to.maxHp * (to.def.scale > 1 ? mendGiant : mendShare));
          events.add(SimEvent(Ev.mend, x: to.x, y: enemyBase(to) + to.def.h * 0.6, id: e.def.id, foe: to));
          return 0;
        }
        // he only stops when somebody needs him, and while his lamp has light
        if (e.mended >= mendMost) return 1;
        e.act = math.max(mendWind, e.act - dt);
        if (e.act > mendWind || e.front < heroX + mendNear || mends(e) == null) return 1;
        e.act = mendWind - dt;
        return 0;
      case Trick.carry:
        if (e.act > 0 && e.x < carryTo) {
          e.act = 0;
          _born.add((enemies['fennec']!, e));
        }
        return e.act > 0 ? 1 : 1.2;
      case Trick.mirage:
        if (e.fake || e.act <= 0 || e.x > mirageAt) return 1;
        e.act = 0;
        // the real one is in front, in the middle or behind them
        for (final n in const [[1, 2], [-1, 1], [-2, -1]][(e.seed * 3).floor().clamp(0, 2)]) {
          _images.add(Enemy(e.def, e.x + n * mirageGap, 0, 1, 1, _uidFrom(e, n + 4), e.seed)
            ..step = e.step
            ..act = 0
            ..of = e.uid);
        }
        events.add(SimEvent(Ev.mirage, x: e.x, y: enemyBase(e) + e.def.h * 0.5, id: e.def.id, foe: e));
        return 1;
      case Trick.refill:
        final before = e.clock;
        e.clock += dt;
        if (e.clock <= refillAfter || e.shield >= e.maxShield) return 1;
        if (before <= refillAfter) events.add(SimEvent(Ev.refill, x: e.x, y: enemyBase(e) + e.def.h * 0.5, id: e.def.id, foe: e));
        e.shield = math.min(e.maxShield, math.max(0, e.shield) + e.maxShield * dt / refillTime);
        return 1;
      case Trick.mane:
        const all = maneOpen + maneShut;
        final shut = e.rolled, from = e.clock % all;
        e.clock += dt * (e.angry ? maneAngry : 1) / lapGap(lap);
        final to = e.clock % all;
        if (e.rolled != shut) events.add(SimEvent(Ev.mane, x: e.x, y: enemyBase(e) + e.def.h * 0.6, value: shut ? 0 : 1, id: e.def.id, foe: e));
        if (e.front < heroX + 210) return e.rolled ? maneSpeed : 1; // too close to throw
        if (from < maneThrow - maneWind && to >= maneThrow - maneWind) events.add(SimEvent(Ev.windUp, x: e.x, y: enemyBase(e) + e.def.h, id: e.def.id));
        if (from < maneThrow && to >= maneThrow) {
          final (x, y) = lightAt(e);
          for (var i = 0; i < (e.angry ? 3 : 2); i++) {
            _throw(x, y, stoneFlight + 0.5 * i, small: true, light: true, id: e.def.id);
          }
        }
        return e.rolled ? maneSpeed : (e.gathering > 0 ? 0.3 : 1);
      case Trick.banner || Trick.none:
        return 1;
    }
  }

  /// Where the lion gathers its balls of light: above its head.
  (double, double) lightAt(Enemy e) => (e.left + e.def.w * 0.20, enemyBase(e) + e.def.h * 1.02);

  void _throw(double x, double y, double time, {bool small = false, bool light = false, required String id}) {
    // with a friend they take turns
    final n = _thrown++, at = !team ? me : (fighters[n % 2].away ? fighters[1 - n % 2] : fighters[n % 2]), ty = groundAt(at.x) + 45;
    rocks.add(Rock(x, y, (at.x + 8 - x) / time, (ty - y) / time + rockGravity * time / 2, small: small, light: light)
      ..who = at.who
      ..n = n);
    events.add(SimEvent(Ev.rock, x: x, y: y, id: id, n: n));
  }

  // ---- bosses ----

  void _bossActs(double dt) {
    final b = boss;
    if (b == null || b.held || b.x > stageW - 40) return;
    if (!b.angry && b.hp <= b.maxHp * angryAt) {
      b.angry = true;
      b.act = math.min(b.act, 1.5);
      events.add(SimEvent(Ev.angry, x: b.x, y: enemyBase(b) + b.def.h, id: b.def.id, foe: b));
    }
    if (b.def.trick == Trick.pounce || b.def.trick == Trick.mane) return; // see [_trick]
    final before = b.act, pace = b.angry ? angryPace : 1.0;
    b.act -= dt * (lively && b.def.throws && b.act < windUp ? liftPace : 1);
    if (!b.def.throws) {
      if (b.act > 0) return;
      b.act = callEvery * lapGap(lap) * pace;
      if (foes.length > 7) return;
      events.add(SimEvent(Ev.call, x: b.x, id: b.def.id));
      _add(enemies[era.weak]!, spawnX, called: true);
      _add(enemies[era.weak]!, spawnX + 70, called: true);
      return;
    }
    if (b.front < heroX + 210) {
      b.act = math.max(b.act, windUp + 0.1); // too close to throw
      return;
    }
    if (before >= windUp && b.act < windUp) events.add(SimEvent(Ev.windUp, x: b.x, y: enemyBase(b) + b.def.h, id: b.def.id));
    if (b.act > 0) return;
    b.act = throwEvery * lapGap(lap) * pace;
    final (x, y) = rockAt(b);
    // the smaller stones come down after the boulder, so he can shoot them all
    for (var i = 0; i < b.def.boulders(angry: b.angry); i++) {
      _throw(x, y, rockFlight + 0.55 * i, small: i > 0, id: b.def.id);
    }
  }

  /// Where a giant holds his boulder.
  (double, double) rockAt(Enemy b) => (b.x - b.def.w * 0.02, enemyBase(b) + b.def.h * (b.def.id == 'golem' ? 1.02 : 0.95));

  void _moveRocks(double dt) {
    for (final r in rocks) {
      r.t += dt;
      r.vy -= rockGravity * dt;
      r.x += r.vx * dt;
      r.y += r.vy * dt;
      final f = fighters[r.who];
      if (r.x > f.x + 14 && r.y > groundAt(r.x)) continue;
      r.hp = 0;
      if (!loadout.invincible) {
        f.stun = math.max(f.stun, stunTime * (r.small ? stoneStun : 1) * (1 - f.loadout.worn.calm));
        if (!r.small) f.reload = 0;
      }
      events.add(SimEvent(Ev.rockLand, x: r.x, y: r.y, value: r.small ? 0 : 1, id: r.light ? 'light' : '', who: r.who, n: r.n));
    }
    rocks.removeWhere((r) => r.hp <= 0);
  }

  // ---- his falcon and his net ----

  void _help(double dt) {
    final add = <_Soon>[];
    for (final h in _soon) {
      h.t -= dt;
      var at = foes.where((e) => e.uid == h.uid && !e.dead && !e.hidden).firstOrNull;
      if (at == null) {
        // whom it came for is gone: it turns to the closest one who is still there
        at = _prey(h.helper, {for (final o in _soon) o.uid}, next: true);
        if (at == null) {
          // nobody: it comes back as soon as there is somebody
          h.t = -1;
          helpIn = math.min(helpIn, 0.4);
          continue;
        }
        events.add(SimEvent(Ev.turn, x: at.x, y: enemyBase(at) + at.def.h * 0.6, value: h.uid.toDouble(), foe: at));
        h
          ..uid = at.uid
          ..t = math.max(h.t, turnTime);
      }
      if (h.t > 0) continue;
      _touch(at, h.helper);
      if (h.helper == Helper.net) {
        final wide = netWide + netWider * power(Power.call);
        for (final e in foes) {
          if (e != at && !e.dead && !e.hidden && !e.fake && e.net <= 0 && (e.x - at.x).abs() <= wide) _touch(e, h.helper);
        }
        if (loadout.knows(Lesson.trap)) {
          traps.add(Trap(at.x)..caught.addAll([for (final e in foes) if (e.net > 0) e.uid]));
          events.add(SimEvent(Ev.trap, x: at.x, y: groundAt(at.x)));
        }
      } else {
        if (loadout.knows(Lesson.wings)) {
          for (final e in foes) {
            if (e == at || e.dead || e.hidden || e.fake || (e.x - at.x).abs() > wingsWide + e.def.w / 2) continue;
            e
              ..flash = hitFlash
              ..slow = math.max(e.slow, 0.5);
            _hurt(e, loadout.helpDamage * (1 + clawHit * power(Power.claw)) * wingsHit);
          }
        }
        if (at.dead && !h.again && loadout.knows(Lesson.again)) {
          final to = _prey(h.helper, {for (final o in _soon) o.uid}, next: true);
          if (to != null) {
            events.add(SimEvent(Ev.turn, x: to.x, y: enemyBase(to) + to.def.h * 0.6, value: at.uid.toDouble(), foe: to));
            add.add(_Soon(againTime, to.uid, h.helper)..again = true);
          }
        }
      }
      if (phase != Phase.running) return;
    }
    _soon
      ..removeWhere((h) => h.t <= 0)
      ..addAll(add);
    foes.removeWhere((e) => e.dead);
    final helper = loadout.helper;
    if (helper == null) return;
    _spring(dt);
    helpIn -= dt;
    // with a second falcon, net or dog the next one is taken too
    final two = has(Combo.pair) ? 2 : 1, taken = <int>{};
    if (helper == Helper.hound) return _hunt(dt, two);
    if (helpIn > 0) return;
    final net = helper == Helper.net;
    for (var n = two; n > 0; n--) {
      final best = _prey(helper, taken);
      if (best == null) break;
      taken.add(best.uid);
      _soon.add(_Soon(net ? netFlight : falconFlight, best.uid, helper));
      events.add(SimEvent(net ? Ev.net : Ev.falcon, x: best.x, y: enemyBase(best) + best.def.h * 0.6, foe: best));
    }
    if (taken.isNotEmpty) helpIn = helpEvery;
  }

  /// The nets on the sand: whoever steps on one is caught, once.
  void _spring(double dt) {
    for (final n in traps) {
      n
        ..t -= dt
        ..x -= _comes * dt;
      for (final e in foes) {
        if (e.dead || e.hidden || e.fake || e.net > 0 || e.def.flies || (e.x - n.x).abs() > trapWide || !n.caught.add(e.uid)) continue;
        e
          ..net = e.def.isBoss ? trapHold / 3 : trapHold
          ..hound = false;
      }
    }
    traps.removeWhere((n) => n.t <= 0);
  }

  /// His helper has reached somebody.
  void _touch(Enemy e, Helper by) {
    final claw = power(Power.claw), boss = e.def.isBoss;
    if (has(Combo.marked)) e.marked = markedTime;
    if (by != Helper.falcon) {
      e
        ..net = by == Helper.hound ? loadout.helpHold() * e.def.weight.moved * (1 + leapHold * claw) : loadout.helpHold(boss: boss)
        ..hound = by == Helper.hound;
    }
    if (by == Helper.net) {
      if (loadout.knows(Lesson.drag)) e.shove = math.max(e.shove, netDrag * e.def.weight.moved);
      if (claw > 0) {
        e
          ..sting = math.max(e.sting, e.net)
          ..stingDps = math.max(e.stingDps, loadout.helpDamage * claw);
      }
      return;
    }
    if (by == Helper.hound) {
      _halt(e);
      if (loadout.knows(Lesson.bark)) {
        for (final o in foes) {
          if (o != e && !o.dead && !o.fake && !o.def.isBoss && o.front < heroX + barkWide) o.slow = math.max(o.slow, barkSlow);
        }
        events.add(SimEvent(Ev.bark, x: e.front, y: groundAt(e.front) + 26));
      }
    } else {
      e.slow = 0.5;
      if (e.shield > 0 && loadout.knows(Lesson.shield)) {
        e
          ..shield = 0
          ..clock = e.def.trick == Trick.refill ? 0 : e.clock;
        events.add(SimEvent(Ev.shieldBreak, x: e.x, y: enemyBase(e) + e.def.h * 0.5, foe: e));
      }
    }
    final hurt = loadout.helpDamage * (1 + (by == Helper.hound ? leapHit : clawHit) * claw);
    e.flash = hitFlash;
    events.add(SimEvent(Ev.hit, x: e.x, y: enemyBase(e) + e.def.h * 0.7, value: hurt, id: by.name, foe: e));
    _hurt(e, hurt);
  }

  /// Whom his helper takes next. [next]: it has already left him, so a falcon does not look for birds first and a
  /// dog goes further.
  Enemy? _prey(Helper by, Set<int> not, {bool next = false}) {
    final net = by == Helper.net, dog = by == Helper.hound;
    Enemy? best;
    for (final e in foes) {
      if (not.contains(e.uid) || e.dead || e.x > stageW - 60 || e.hidden || e.fake || (net && (e.front > heroX + netRange || e.net > 0)) || (dog && (e.def.flies || e.front > heroX + (next ? houndNext : houndNear) || e.net > 0))) continue;
      // the falcon likes birds best, then whoever is closest
      bool first(Enemy a, Enemy b) => by == Helper.falcon && !next && a.def.flies != b.def.flies ? a.def.flies : a.front < b.front;
      if (best == null || first(e, best)) best = e;
    }
    return best;
  }

  /// The dogs of the hunter: beside him, on the way to somebody, holding him, or on the way home.
  /// Some take the next one before they come home.
  void _hunt(double dt, int many) {
    while (hounds.length < many) {
      // the second one comes running from behind
      hounds.add(Hound(hounds.length)
        ..x = -160
        ..does = Dog.home);
    }
    Enemy? of(Hound h) {
      for (final e in foes) {
        if (e.uid == h.uid && !e.dead && !e.hidden) return e;
      }
      return null;
    }

    // a dog on its way home turns round when it is time again
    var sent = false;
    bool send(Hound h, {bool next = false}) {
      final e = _prey(Helper.hound, {for (final o in hounds) if (o != h && o.busy) o.uid}, next: next);
      if (e == null) return false;
      h
        ..uid = e.uid
        ..chest = null
        ..does = Dog.out;
      events.add(SimEvent(Ev.hound, x: e.x, y: enemyBase(e) + e.def.h * 0.6, foe: e));
      return true;
    }

    for (final h in hounds) {
      if (helpIn > 0 || h.busy || h.leap > 0 || !send(h)) continue;
      h
        ..left = power(Power.call)
        ..bit = false;
      sent = true;
    }
    if (sent) helpIn = helpEvery;
    for (final h in hounds) {
      _leap(h, dt);
      switch (h.does) {
        case Dog.beside:
          if (!loadout.knows(Lesson.fetch) || h.leap > 0) break;
          final c = chests.where((c) => !hounds.any((o) => o.chest == c)).firstOrNull;
          if (c == null) break;
          h
            ..chest = c
            ..does = Dog.fetch;
        case Dog.fetch:
          final c = h.chest;
          if (c == null || !chests.contains(c)) {
            h
              ..chest = null
              ..does = Dog.home;
            break;
          }
          final to = c.x - 26, way = houndSpeed * dt;
          h.x += (to - h.x).clamp(-way, way);
          if ((to - h.x).abs() > 1) break;
          c
            ..fetched = true
            ..t = 0;
          events.add(SimEvent(Ev.fetch, x: c.x, y: groundAt(c.x)));
          h
            ..chest = null
            ..does = Dog.home;
        case Dog.out:
          final e = of(h);
          if (e == null) {
            // he is gone: the closest one who is still there, or home, ready to go again
            if (send(h, next: true)) break;
            h.does = Dog.home;
            if (!h.bit) helpIn = math.min(helpIn, 0.3);
            break;
          }
          final to = e.front - houndNose, way = houndSpeed * dt;
          h.x += (to - h.x).clamp(-way, way);
          if ((to - h.x).abs() > 1) break;
          h
            ..does = Dog.holds
            ..bit = true;
          _touch(e, Helper.hound);
          if (phase != Phase.running) return;
        case Dog.holds:
          final e = of(h);
          if (e != null && e.net > 0) {
            h.x = e.front - houndNose;
          } else if (h.left > 0 && send(h, next: true)) {
            h.left--;
          } else {
            h.does = Dog.home;
          }
        case Dog.home:
          h.x += (h.place - h.x).clamp(-houndHome * dt, houndHome * dt);
          if (h.x == h.place) h.does = Dog.beside;
      }
    }
    foes.removeWhere((e) => e.dead);
  }

  /// At his side it jumps for a stone that would hit him, and catches it.
  void _leap(Hound h, double dt) {
    h.tired -= dt;
    if (h.leap > 0) {
      final before = h.leap;
      h.leap = math.max(0, h.leap - dt);
      final r = h.stone;
      if (r != null && before > leapFor - leapCatch && h.leap <= leapFor - leapCatch) {
        h.stone = null;
        if (rocks.remove(r)) events.add(SimEvent(Ev.rockBreak, x: r.x, y: r.y, id: r.light ? 'light' : ''));
      }
      return;
    }
    if (h.does != Dog.beside || h.tired > 0 || !loadout.knows(Lesson.stones)) return;
    for (final r in rocks) {
      // where it will be when his jaws are up there
      final x = r.x + r.vx * leapCatch, y = r.y + r.vy * leapCatch - rockGravity * leapCatch * leapCatch / 2;
      if (x > heroX + 62 || y < groundAt(heroX) + 20 || hounds.any((o) => o.stone == r)) continue;
      h
        ..leap = leapFor
        ..tired = leapEvery
        ..stone = r;
      events.add(SimEvent(Ev.leap, x: h.x, y: groundAt(h.x)));
      return;
    }
  }

  static double stompEvery(Enemy e) => e.def.isBoss ? 0.95 : 0.62;

  /// Nearest danger, 0 (far) to 1 (touching the hero).
  double get danger {
    var d = 0.0;
    for (final e in foes) {
      if (e.fake) continue;
      d = math.max(d, 1 - (e.front - heroX - reach) / 120);
    }
    return d.clamp(0, 1);
  }

  // ---- shots ----

  void _moveShots(double dt) {
    for (final s in shots) {
      final nx = s.x + s.vx * dt, ny = s.y + s.vy * dt;
      // never past the edge of the screen: no unseen kills
      final edge = _oldHits ? double.infinity : stageW;
      if (phase == Phase.running && s.x < stageW) {
        final cut = nx > edge ? (edge - s.x) / (nx - s.x) : 1.0;
        _sweep(s, s.x + (nx - s.x) * cut, s.y + (ny - s.y) * cut);
      }
      if (s.gone) continue;
      if (s.turned) {
        s.turned = false;
        continue;
      }
      s.x = nx;
      s.y = ny;
      final g = groundAt(s.x);
      if (s.x >= stageW) {
        // it is seen until its tail has left the screen, but hurts nobody any more
        s.gone = s.x > stageW + shotTail;
      } else if (s.y < g) {
        s.gone = true;
        events.add(SimEvent(Ev.stuck, x: s.x, y: g, angle: exact.atan2(s.vy, s.vx), who: s.who, n: s.n));
      } else if (s.y > 700 || s.x < heroX - (team ? 140 : 60)) {
        s.gone = true;
      }
    }
    shots.removeWhere((s) => s.gone);
  }

  void _sweep(Shot s, double nx, double ny) {
    if (_things(s, nx, ny)) return;
    for (final r in rocks) {
      if (r.hp <= 0 || _circle(s.x, s.y, nx, ny, r.x, r.y, r.r) == null) continue;
      final w = fighters[s.who].arm;
      r.hp -= w.pellets > 1 ? 0.7 : (w.damage > 1.4 ? 2 : 1);
      s.gone = true;
      if (r.hp > 0) {
        events.add(SimEvent(Ev.hit, x: r.x, y: r.y, id: 'rock', who: s.who, n: s.n));
      } else {
        final earned = !paid ? 0.0 : ((r.small ? 1 : 3) * goldMul).roundToDouble();
        gold += earned;
        events.add(SimEvent(Ev.rockBreak, x: r.x, y: r.y, value: earned, id: r.light ? 'light' : '', who: s.who, n: r.n));
      }
      return;
    }
    final found = <(double, Enemy, bool)>[];
    for (final e in foes) {
      if (e.dead || e.hidden || s.hit.contains(e.uid) || e.left > nx + 5) continue;
      final (hx, hy) = headOf(e);
      // not on the screen yet: in a duel that means his head, else all of him
      if (_oldHits ? hx > stageW - 12 : e.left + e.def.box.$1 * e.def.w > stageW) continue;
      final ball = e.rolled, head = ball ? null : _headOn(e, s.x, s.y, nx, ny);
      final base = enemyBase(e), b = e.def.box, w = e.def.w, h = e.def.h;
      // whoever hits the small one under a lantern hits the lantern
      final low = e.loaded ? hangs(e) + 6 : base + (1 - b.$4) * h;
      final body = _box(s.x, s.y, nx, ny, e.left + b.$1 * w, low, e.left + b.$3 * w, _shoulders(e));
      if (head == null && body == null) continue;
      // The shot may touch a paw just before the head: look along its line so
      // a well aimed shot still counts as a headshot.
      final far = headGrace, len = math.sqrt((nx - s.x) * (nx - s.x) + (ny - s.y) * (ny - s.y));
      final ux = (nx - s.x) / len, uy = (ny - s.y) / len;
      final t0 = body ?? head!;
      final px = s.x + (nx - s.x) * t0, py = s.y + (ny - s.y) * t0;
      final onHead = !ball && (_oldHits || hx - e.def.headR < stageW) && (_sees(fighters[s.who]) || head != null || _headOn(e, px, py, px + ux * far, py + uy * far) != null);
      found.add((math.min(head ?? 9, body ?? 9), e, onHead));
    }
    found.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (t, e, head) in found) {
      _strike(s, e, head, s.x + (nx - s.x) * t, s.y + (ny - s.y) * t);
      if (s.pierce <= 0) {
        s.gone = !_bounce(s, e, s.x + (nx - s.x) * t, s.y + (ny - s.y) * t);
        return;
      }
      s.pierce--;
      if (armed) _weaker(s);
    }
  }

  /// When a shot on this way first touches his head, 0-1 along it: the round middle, or what he wears and has above it
  /// ([EnemyDef.crown]). A ball that only brushes the top of it has hit him too: he sees it touch.
  double? _headOn(Enemy e, double x0, double y0, double x1, double y1) {
    final (hx, hy) = headOf(e);
    final r = _oldHits ? headsBefore[e.def.id]?.$3 ?? e.def.headR : e.def.headR, a = _circle(x0, y0, x1, y1, hx, hy, r);
    if (_oldHits) return a;
    final b = _circle(x0, y0, x1, y1, hx, hy + e.def.crown + shotEdge, r);
    return a == null || b != null && b < a ? b : a;
  }

  /// Where his body ends above. It reaches up to his head, so that no shot flies through his neck.
  double _shoulders(Enemy e) {
    final top = enemyBase(e) + (1 - e.def.box.$2) * e.def.h;
    return _oldHits ? top : math.max(top, headOf(e).$2 - e.def.headR);
  }

  /// The other shots of the same pull that are still on their way and have not counted yet.
  Iterable<Shot> _withIt(Shot s) => shots.where((o) => !identical(o, s) && !o.gone && !o.side && o.who == s.who && o.n ~/ 64 == s.n ~/ 64);

  /// This one will hit the head of [e] in a moment.
  bool _onItsWay(Shot s, Enemy e) {
    if (e.rolled || s.vx <= 0 || s.hit.contains(e.uid)) return false;
    final b = e.def.box, w = e.def.w, t = math.max(0.0, e.left + w - s.x) / s.vx, nx = s.x + s.vx * t, ny = s.y + s.vy * t;
    final head = _headOn(e, s.x, s.y, nx, ny);
    if (head == null) return false;
    final body = _box(s.x, s.y, nx, ny, e.left + b.$1 * w, enemyBase(e) + (1 - b.$4) * e.def.h, e.left + b.$3 * w, _shoulders(e));
    return body == null || (head - body) * (nx - s.x) <= headGrace;
  }

  /// It has gone through somebody. What comes after was not aimed at, so it leaves the row of headshots alone.
  void _weaker(Shot s) {
    s.side = true;
    final n = math.min(++s.through - fighters[s.who].arm.pierce, pierceShare.length - 1);
    if (n > 0 && !s.light) s.power *= pierceShare[n] / pierceShare[n - 1];
  }

  /// A shot of the star bow jumps on to the closest enemy it has not hit yet.
  /// Such a hit neither makes nor breaks a headshot streak.
  bool _bounce(Shot s, Enemy from, double x, double y) {
    if (s.bounce <= 0) return false;
    Enemy? best;
    double far(Enemy e) => (e.x - x) * (e.x - x) + (enemyBase(e) + e.def.h / 2 - y) * (enemyBase(e) + e.def.h / 2 - y);
    for (final e in foes) {
      if (e.dead || e.hidden || e.fake || s.hit.contains(e.uid) || e.x > stageW - 20 || far(e) > bounceRange * bounceRange) continue;
      if (best == null || far(e) < far(best)) best = e;
    }
    if (best == null) return false;
    final a = exact.atan2(enemyBase(best) + best.def.h * 0.55 - y, best.x - x);
    s
      ..x = x
      ..y = y
      ..vx = exact.cos(a) * fighters[s.who].arm.speed
      ..vy = exact.sin(a) * fighters[s.who].arm.speed
      ..bounce = s.bounce - 1
      ..power = s.power * bounceLeft
      ..side = true
      ..turned = true;
    events.add(SimEvent(Ev.bounce, x: x, y: y, angle: a, foe: best, who: s.who, n: s.n));
    return true;
  }

  void _strike(Shot s, Enemy e, bool head, double x, double y) {
    s.hit.add(e.uid);
    // an image of light: the shot has only found it out
    if (e.fake) return _pop(e);
    final f = fighters[s.who], damage = f.loadout.damage, arm = f.arm;
    e.by = s.who;
    f.landed++;
    var dmg = damage * s.power;
    if (f.loadout._is(tracker) && !e.known) dmg *= trackerFirst;
    e.known = true;
    if (e.marked > 0) dmg *= 1 + markedMore;
    if (_sees(f)) dmg *= focusHit * (f.blow!.joined ? 1 + joinMore : 1);
    if (_crowd > 1 && _pairs(s, e)) {
      dmg *= 1 + pairMore;
      pairs++;
      events.add(SimEvent(Ev.pair, x: x, y: y, id: e.def.id, foe: e, who: s.who, n: s.n));
    }
    if (e.rolled) dmg *= rollHurt;
    if (e.def.trick == Trick.refill) e.clock = 0;
    if (arm.sticky > 0) e.sticky = math.max(e.sticky, arm.sticky * (e.def.isBoss ? 0.4 : 1));
    if (head) {
      dmg *= f.loadout.headMul(f.power(Power.marksman));
      // a headshot stops a charge
      if (e.rush > 0) {
        _halt(e);
        e.act = e.def.trick == Trick.pounce ? pounceEvery : (e.def.trick == Trick.swoop ? 2 : chargeEvery);
      }
      if (e.mending > 0) e.act = mendEvery;
      if (!s.side) {
        f.headshots++;
        f.streak++;
        f.bestStreak = math.max(f.bestStreak, f.streak);
        if (armed) {
          _headFills(f);
          // one pull is one headshot, however many of its shots hit
          for (final o in _withIt(s)) {
            o.side = true;
          }
        }
        // the calm eye of the tracker hits every head by itself: that sends nobody
        if (clash && !_sees(f) && f.streak % clashEvery == 0) _send(nextKind, x: x, y: y);
        if (f.streak % 5 == 0) events.add(SimEvent(Ev.streak, value: f.streak.toDouble(), x: x, y: y, who: s.who, n: s.n));
        if (f.streak % streakForTreasure == 0 && paid) _drop(e.x, golden: true);
      }
    } else if (!s.side && !s.extra && !(armed && _withIt(s).any((o) => _onItsWay(o, e)))) {
      f.streak = 0;
    }
    final steady = head && !s.side && ++f._heads % steadyEvery == 0 && has(Combo.steady, f);
    // With a friend it follows from the shot and the enemy, not from a row: a shot of his that arrives
    // late would change what every later one does.
    final often = 0.15 * f.power(Power.crit), crit = (team ? _dice(s, e) < often : hitRng.chance(often)) || steady;
    if (crit) dmg *= critHit;
    if (armed) dmg *= 1 + heavyHit * f.power(Power.heavy);
    if (f.power(Power.thorns) > 0) {
      e.sting = 3;
      e.stingDps = damage * thornShare * f.power(Power.thorns);
    }
    if (!armed) {
      e.slow = hitSlow;
    } else if (!e.runs) {
      e.slow = math.max(e.slow, hitSlow);
    }
    e.flash = hitFlash;
    final heavy = (1 + 1.3 * f.power(Power.heavy)) * (s.hammer ? hammerPush : 1);
    if (armed) {
      final push = math.min(e.give, shoveMul * e.def.weight.far * heavy * arm.push);
      e
        ..shove += push
        ..give -= push;
    } else {
      e.shove += shoveMul * (e.def.isBoss ? 1.2 : e.def.rank == Rank.tank ? 3 : 6) * heavy * arm.push;
    }
    if (!head && e.shield > 0) {
      e.shield -= dmg;
      events.add(SimEvent(e.shield > 0 ? Ev.clang : Ev.shieldBreak, x: x, y: y, foe: e, who: s.who, n: s.n, angle: exact.atan2(s.vy, s.vx)));
      if (arm.splash <= 0) return;
      dmg = 0;
    } else if (e.rolled) {
      events.add(SimEvent(Ev.clang, x: x, y: y, foe: e, who: s.who, n: s.n, angle: exact.atan2(s.vy, s.vx)));
    } else {
      events.add(SimEvent(Ev.hit, x: x, y: y, value: dmg, head: head, crit: crit, id: e.def.id, foe: e, who: s.who, n: s.n, angle: exact.atan2(s.vy, s.vx)));
    }
    if (arm.splash > 0) {
      events.add(SimEvent(Ev.splash, x: x, y: y, who: s.who, n: s.n));
      for (final o in foes) {
        if (o == e || o.dead || o.hidden || (o.x - x).abs() > splashRange + o.def.w / 2 || (enemyBase(o) + o.def.h / 2 - y).abs() > splashRange + o.def.h / 2) continue;
        if (o.fake) {
          _pop(o);
          continue;
        }
        o
          ..flash = hitFlash
          ..by = s.who;
        _hurt(o, damage * arm.splash);
      }
    }
    if (dmg > 0) _hurt(e, dmg, head: head);
  }

  /// The friend has hit this enemy a moment ago.
  bool _pairs(Shot s, Enemy e) {
    final since = time - e.pairAt;
    if (e.pairBy == 2 && since < pairRest) return false;
    final both = e.pairBy == 1 - s.who && since < pairTime;
    e
      ..pairBy = both ? 2 : s.who
      ..pairAt = time;
    return both;
  }

  /// 0-1 for one shot and one enemy, the same on every phone.
  double _dice(Shot s, Enemy e) => (s.n * 7919 + s.who * 104729 + e.uid % 100003 * 3571 + seed % 65536 * 271) % 10007 / 10007;

  void _drop(double x, {bool golden = false}) {
    chests.add(Chest(x, 1, golden: golden));
    events.add(SimEvent(Ev.chestDrop, x: x, y: groundAt(x), head: golden));
  }

  void _hurt(Enemy e, double dmg, {bool head = false}) {
    if (e.dead || phase != Phase.running) return;
    e.hp -= dmg;
    if (e.hp > 0) return;
    e.dead = true;
    kills++;
    if (head) headKills++;
    if (armed) _fill(_of(e.by), chargeKill);
    // who was sent brings nothing. With a headshot he goes back
    if (e.sent >= 0 && head) _send(e.sent, back: e, x: e.x, y: enemyBase(e) + e.def.h / 2);
    if (team) {
      _of(e.by).kills++;
      if (head) _of(e.by).headKills++;
    }
    final won = duel && e.sent < 0 ? (e.def.points * (head ? (clash && !_sees(_of(e.by)) ? clashHead : 2) : 1) * streakMul).round() * _twice : 0;
    points += won;
    felled[e.def.page] = (felled[e.def.page] ?? 0) + 1;
    for (final id in e.def.leaves) {
      _born.add((enemies[id]!, e));
    }
    for (final o in foes) {
      if (o.of == e.uid && !o.dead) _pop(o);
    }
    final earned = !paid ? 0.0 : math.max(1, (e.def.gold * _flow * goldMul * streakMul * (e.strong ? strongGold : 1) * (head && has(Combo.prize) ? 1 + prizeGold : 1)).round()).toDouble();
    gold += earned;
    xp += (e.def.isBoss ? bossXp : math.min(bossXp, e.def.gold * _flow)) * (1 + _of(e.by).loadout.worn.xp);
    events.add(SimEvent(Ev.kill, x: e.x, y: enemyBase(e), value: duel ? won.toDouble() : earned, id: e.def.id, head: head, foe: e, who: e.by));
    if (e.def.isBoss) {
      bossKills++;
      bossOut = false;
      if (endless) {
        lap++;
        for (final f in fighters) {
          f.shuffles = math.min(shuffleMost, f.shuffles + 1);
        }
        era = eras[(_first + lap) % eras.length];
        time = era.length * lapStart;
        _due = 0;
        for (final f in fighters) {
          f._filledAt = time;
        }
        _rushes = _thieves = 0;
        // the new world begins the same for everybody, however long the boss took
        rng.state = Rng.row(seed, 2 + lap).state;
        spawnIn = 3.5;
        rocks.clear();
        events.add(SimEvent(Ev.lap, id: e.def.id, x: e.x, value: lap.toDouble()));
        return;
      }
      phase = Phase.won;
      for (final c in chests) {
        _open(c);
      }
      chests.clear();
      events.add(SimEvent(Ev.win, id: e.def.id, x: e.x));
      return;
    }
    if (e.sting > 0 && _any(Combo.thicket)) _jump(e);
    // in a duel and with a friend the clocks of both runs must agree, so nothing stops them
    if (!duel && !team) freeze = head ? 0.07 : 0.035;
    if (kills % chestEvery == 0 && paid) _drop(e.x);
  }

  /// The thorns of [e] jump on to whoever is closest to it.
  void _jump(Enemy e) {
    Enemy? to;
    for (final o in foes) {
      if (o.dead || o.hidden || o.fake || o.sting > 0 || (o.x - e.x).abs() > thicketRange || o.x > stageW) continue;
      if (to == null || (o.x - e.x).abs() < (to.x - e.x).abs()) to = o;
    }
    if (to == null) return;
    to
      ..sting = 3
      ..stingDps = e.stingDps;
    events.add(SimEvent(Ev.thorn, x: e.x, y: enemyBase(e) + e.def.h * 0.5, foe: to));
  }

  void _moveChests(double dt) {
    for (final c in chests) {
      c.x -= _comes * dt;
      // it waits for the dog that is on its way
      if (!hounds.any((h) => h.does == Dog.fetch && h.chest == c)) c.t -= dt;
      if (c.t <= 0) _open(c);
    }
    chests.removeWhere((c) => c.t <= 0);
  }

  void _open(Chest c) {
    final amount = ((c.golden ? treasureGold : chestGold) * goldMul * (c.fetched ? 1 + fetchGold : 1)).roundToDouble();
    gold += amount;
    events.add(SimEvent(Ev.chestOpen, x: c.x, y: groundAt(c.x), value: amount, head: c.golden));
  }

  // ---- with a friend: one run twice ----

  /// Becomes [o], another run on the same road, without making new objects where that is possible: an
  /// enemy that is in both stays the same one, so whoever draws it does not lose it.
  void take(Sim o) {
    for (final (i, f) in fighters.indexed) {
      f._take(o.fighters[i]);
    }
    era = o.era;
    closest = o.closest;
    _freshSeen = o._freshSeen;
    _giantOut = o._giantOut;
    _came = o._came;
    _called = o._called;
    _thrown = o._thrown;
    rng.state = o.rng.state;
    hitRng.state = o.hitRng.state;
    points = o.points;
    phase = o.phase;
    tick = o.tick;
    time = o.time;
    scroll = o.scroll;
    countdown = o.countdown;
    ground = o.ground;
    pace = o.pace;
    _back = o._back;
    spawnIn = o.spawnIn;
    freeze = o.freeze;
    helpIn = o.helpIn;
    lap = o.lap;
    gold = o.gold;
    xp = o.xp;
    xpNeed = o.xpNeed;
    level = o.level;
    pairs = o.pairs;
    kills = o.kills;
    headKills = o.headKills;
    bossKills = o.bossKills;
    secondWinds = o.secondWinds;
    marks = o.marks;
    haste = o.haste;
    _due = o._due;
    _rushes = o._rushes;
    _jarred = o._jarred;
    _jarsSet = o._jarsSet;
    // the thief is never there in a run with a friend
    jars
      ..clear()
      ..addAll([for (final j in o.jars) Jar(j.x, j.n)..falls = j.falls..by = j.by]);
    _uid = o._uid;
    bossOut = o.bossOut;
    passedBest = o.passedBest;
    felled
      ..clear()
      ..addAll(o.felled);
    final had = {for (final e in foes) e.uid: e};
    foes.clear();
    for (final e in o.foes) {
      // the same number can be another kind now: whom a boss calls depends on when he was hit
      final h = had[e.uid];
      foes.add((h != null && h.def == e.def ? h : Enemy(e.def, e.x, e.alt, e.hp, e.maxHp, e.uid, e.seed)).._take(e));
    }
    shots
      ..clear()
      ..addAll([
        for (final s in o.shots)
          Shot(s.x, s.y, s.vx, s.vy, s.pierce, side: s.side, extra: s.extra, bounce: s.bounce, light: s.light, hammer: s.hammer)
            ..who = s.who
            ..n = s.n
            ..power = s.power
            ..through = s.through
            ..turned = s.turned
            ..gone = s.gone
            ..hit.addAll(s.hit),
      ]);
    rocks
      ..clear()
      ..addAll([
        for (final r in o.rocks)
          Rock(r.x, r.y, r.vx, r.vy, small: r.small, light: r.light)
            ..who = r.who
            ..n = r.n
            ..hp = r.hp
            ..t = r.t,
      ]);
    events.clear();
  }

  /// A number for everything that counts in this run. Two phones that play the same run have the same
  /// one at the same [tick], also a phone and a browser.
  int get print {
    var a = 1, b = 7;
    void add(num v) {
      final n = (v * 4096).round().abs() % 65521;
      a = (a * 31 + n) % 1000003;
      b = (b * 37 + a) % 999983;
    }

    [tick, phase.index, time, scroll, ground, spawnIn, lap, xp, level, kills, headKills, if (team) pairs, secondWinds, rng.state % 100003, hitRng.state % 100003].forEach(add);
    for (final f in fighters) {
      [f.reload, f.stun, f.fired, f.landed, f.streak, f.kills, f.pulls, f.chosen, f.shuffles, f.away ? 1 : 0].forEach(add);
      f.powers.values.forEach(add);
    }
    for (final e in foes) {
      [e.uid, e.def.h, e.x, e.alt, e.hp, e.shield, e.act, e.rush, e.clock, e.step, e.sting, e.slow, e.shove, e.give].forEach(add);
    }
    for (final s in shots) {
      [s.x, s.y, s.n].forEach(add);
    }
    for (final r in rocks) {
      [r.x, r.y, r.hp].forEach(add);
    }
    if (lively) {
      for (final f in fighters) {
        [f.charge, haste, f.strikesDone, f.blow?.t ?? -1, thief?.x ?? -1].forEach(add);
      }
      for (final e in foes) {
        add(e.dizzy);
        add(e.skid);
      }
      for (final j in jars) {
        [j.x, j.falls].forEach(add);
      }
    }
    return a * 1000 + b % 1000;
  }

  // ---- saving ----

  Map<String, dynamic> toJson() => {
        'v': 1, 'era': era.id, 'rng': rng.state, 'seed': seed, 'cards': cardRng.state, 'hits': hitRng.state, 'time': time, 'scroll': scroll, 'ground': ground, 'aim': aim, 'reload': reload,
        'spawn': spawnIn, 'gold': gold, 'xp': xp, 'need': xpNeed, 'level': level, 'kills': kills, 'heads': headshots, 'headKills': headKills,
        'streak': streak, 'bestStreak': bestStreak, 'bossOut': bossOut, 'passedBest': passedBest, 'marks': marks, 'winds': secondWinds, 'uid': _uid,
        'choosing': phase == Phase.choosing,
        'offer': [for (final p in offer) p.name],
        'powers': {for (final e in powers.entries) e.key.name: e.value},
        'foes': [for (final e in foes) e.toJson()],
        'chests': [for (final c in chests) [c.x, c.t, c.golden]],
        'arm': loadout.arm, 'hero': loadout.hero, 'outfit': loadout.outfit,
        'endless': endless, 'daily': daily, 'stage': stage?.index, 'ease': ease, 'hard': hard, 'closest': closest, 'more': me._more, 'fresh': _freshSeen, 'giant': _giantOut, 'came': _came, 'first': _first, 'lap': lap, 'bossKills': bossKills, 'help': helpIn, 'felled': felled,
        if (me._volley > 0) 'volley': me._volley,
        if (rescued) 'rescued': true,
        'shuffles': me.shuffles,
        if (_back) 'back': true,
        if (lively) 'self': [charge, _rushes, _thieves, _jarred ? 1 : 0, strikesDone, _due, haste],
        if (blow case final b?) 'blow': [b.aim, b.x, b.y, b.t, ...b.struck],
        if (jars.isNotEmpty) 'jars': [for (final j in jars) [j.x, j.falls]],
        if (thief case final t? when !t.robbed) 'thief': [t.x, t.t],
        if (!duel) 'blows': [me._blows, me._heads],
      };

  /// Puts a saved run back, ready for the 3-second countdown.
  static Sim fromJson(Map<String, dynamic> j, Loadout loadout) {
    // he goes on with the hero and the weapon he left with; runs from the first
    // version had a musket on the coast and a bow in the desert
    final worn = loadout.wearing(arm: j['arm'] as int? ?? (j['era'] == 1 ? firstGun : 0), hero: j['hero'] as int? ?? 0, outfit: j['outfit'] as int? ?? 0);
    final s = Sim(era: eras[j['era'] as int], loadout: worn, seed: j['seed'] as int? ?? j['rng'] as int, endless: j['endless'] as bool? ?? false, daily: j['daily'] as int?, stage: j['stage'] == null ? null : allLevels[j['stage'] as int], hard: j['hard'] as bool? ?? false, ease: _d(j['ease'] ?? 1), first: j['first'] as int? ?? 0);
    s.rng.state = j['rng'] as int;
    s.cardRng.state = j['cards'] as int? ?? s.cardRng.state;
    s.hitRng.state = j['hits'] as int? ?? s.hitRng.state;
    s
      ..back = j['back'] == true
      ..time = _d(j['time'])
      ..scroll = _d(j['scroll'])
      ..ground = j['ground'] == null ? _d(j['scroll']) * groundPace : _d(j['ground'])
      ..aim = _d(j['aim'])
      ..reload = _d(j['reload'])
      ..spawnIn = _d(j['spawn'])
      ..gold = _d(j['gold'])
      ..xp = _d(j['xp'])
      ..xpNeed = _d(j['need'])
      ..level = j['level'] as int
      ..kills = j['kills'] as int
      ..headKills = j['headKills'] as int? ?? 0
      ..bossOut = j['bossOut'] as bool
      ..passedBest = j['passedBest'] as bool
      ..marks = j['marks'] as int? ?? loadout.marks
      ..secondWinds = j['winds'] as int
      ..lap = j['lap'] as int? ?? 0
      ..bossKills = j['bossKills'] as int? ?? 0
      ..helpIn = _d(j['help'] ?? 3)
      ..rescued = j['rescued'] as bool? ?? false
      ..closest = _d(j['closest'] ?? stageW)
      .._freshSeen = j['fresh'] as bool? ?? false
      .._giantOut = j['giant'] as bool? ?? false
      .._came = j['came'] as int? ?? 0
      .._uid = j['uid'] as int
      ..offer = [for (final n in j['offer'] as List) _power(n as String)];
    s.me
      ..headshots = j['heads'] as int
      ..streak = j['streak'] as int
      ..bestStreak = j['bestStreak'] as int
      .._volley = j['volley'] as int? ?? 0
      .._blows = (j['blows'] as List?)?[0] as int? ?? 0
      .._heads = (j['blows'] as List?)?[1] as int? ?? 0
      ..shuffles = j['shuffles'] as int? ?? shuffleFirst
      .._more = j['more'] as int? ?? 0;
    if (j['self'] case final List own?) {
      s
        ..charge = _d(own[0])
        .._rushes = own[1] as int
        .._thieves = own[2] as int
        .._jarred = own[3] == 1
        ..strikesDone = own[4] as int
        .._due = _d(own[5])
        ..haste = _d(own[6])
        ..me._filledAt = s.time;
    }
    if (j['blow'] case final List b?) {
      s.blow = Blow(s.strikeKind, _d(b[0]), _d(b[1]), _d(b[2]), from: heroX, n: s.strikesDone)
        ..t = _d(b[3])
        ..struck.addAll([for (final n in b.skip(4)) n as int]);
    }
    s.jars.addAll([for (final k in j['jars'] as List? ?? const []) Jar(_d((k as List)[0]), s._jarsSet++)..falls = _d(k[1])]);
    if (j['thief'] case final List t?) s.thief = Thief(_d(t[0]))..t = _d(t[1]);
    s.felled.addAll((j['felled'] as Map? ?? const {}).cast<String, int>());
    for (final e in (j['powers'] as Map).entries) {
      s.powers[_power(e.key as String)] = e.value as int;
    }
    s.foes.addAll([for (final e in j['foes'] as List) Enemy.fromJson((e as Map).cast<String, dynamic>())]);
    s.chests.addAll([for (final c in j['chests'] as List) Chest(_d((c as List)[0]), _d(c[1]), golden: c.length > 2 && c[2] as bool)]);
    if (j['choosing'] as bool && s.offer.isNotEmpty) {
      s.phase = Phase.choosing;
    } else {
      s.phase = Phase.countdown;
      s.countdown = 3;
    }
    return s;
  }
}

/// Two powers had other names in the first version.
Power _power(String name) => switch (name) { 'luck' => Power.trade, 'burn' => Power.thorns, _ => Power.values.byName(name) };

/// First time a moving point touches a circle, 0-1 along the move.
double? _circle(double x0, double y0, double x1, double y1, double cx, double cy, double r) {
  final dx = x1 - x0, dy = y1 - y0, fx = x0 - cx, fy = y0 - cy;
  final a = dx * dx + dy * dy, b = 2 * (fx * dx + fy * dy), c = fx * fx + fy * fy - r * r;
  if (c <= 0) return 0;
  final d = b * b - 4 * a * c;
  if (a == 0 || d < 0) return null;
  final t = (-b - math.sqrt(d)) / (2 * a);
  return t >= 0 && t <= 1 ? t : null;
}

/// First time a moving point touches a box, 0-1 along the move.
double? _box(double x0, double y0, double x1, double y1, double l, double b, double r, double t) {
  var lo = 0.0, hi = 1.0;
  for (final (p, d, mn, mx) in [(x0, x1 - x0, l, r), (y0, y1 - y0, b, t)]) {
    if (d.abs() < 1e-9) {
      if (p < mn || p > mx) return null;
    } else {
      final t0 = (mn - p) / d, t1 = (mx - p) / d;
      lo = math.max(lo, math.min(t0, t1));
      hi = math.min(hi, math.max(t0, t1));
      if (lo > hi) return null;
    }
  }
  return lo;
}
