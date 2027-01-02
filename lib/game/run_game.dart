import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show EdgeInsets;

import '../app/app.dart';
import '../app/strings.dart';
import '../core/art_data.g.dart';
import '../core/balance.dart';
import '../core/bot.dart';
import '../core/daily.dart';
import '../core/duel.dart';
import '../core/profile.dart';
import '../core/sim.dart';
import '../core/team.dart';
import '../core/versus.dart';
import 'art.dart';
import 'creature.dart';
import 'effects.dart';
import 'fall.dart';
import 'golem.dart';
import 'hero.dart';
import 'hound.dart';
import 'machines.dart';
import 'outline.dart';
import 'rig.dart';
import 'scenery.dart';
import 'slinger.dart';
import 'shapes.dart';
import 'spring.dart';
import 'steps.dart';

part 'action.dart';
part 'clash.dart';

enum Shout { combo, boss, best, wind, treasure, mission, head, world, fresh }

/// Big words over the fight.
class Banner {
  Banner(this.shout, this.text, [this.under = '']);

  final Shout shout;
  final String text, under;
}

/// Somebody who was beaten: he falls, lies there for a moment, and the sand
/// covers him.
class _Body {
  _Body(this.fall, this.x, this.arrows, {this.uid = 0, this.lift = 0, this.broken = false}) : up = fall.high;

  final Fall fall;
  final int uid;
  EnemyDef get def => fall.def;

  /// How far the giant had his boulder up when he fell.
  final double lift;

  /// His armour was broken.
  final bool broken;
  final List<_Stuck> arrows;
  double x, up, t = 0;

  /// How many of his knocks on the ground were already heard.
  int knocks = 0;

  /// Seconds he lies there before the sand covers him, and how long that takes.
  /// A camel sinks soon: its rider has jumped off and is on the painting still.
  double get lies => fall.time + (def.isBoss ? 6 : (def.id == 'rider' ? 0.1 : 1.7));
  static const sinks = 0.9;

  /// The last hit still carries him on for a moment.
  double push = 0;
}

/// An arrow that sits in the sand or in an enemy: ([x], [y]) is where it went in, [angle] the way it came, and [since] when it
/// was stopped. An enemy is hit by the rules at the edge of a box around him, so in him it still flies the last bit
/// ([dx], [dy]) until it reaches his body.
class _Stuck {
  _Stuck(this.x, this.y, this.angle, this.since, {this.dx = 0, this.dy = 0, this.speed = 800, this.his = false});

  double x;
  final double y, angle, since, dx, dy, speed;

  /// An arrow of the friend on the same road.
  final bool his;

  static const _deep = 0.3;
  double get _far => math.sqrt(dx * dx + dy * dy);

  /// How far it still is from its place (1 when it was stopped, 0 when it is there), how much of it is seen, and its angle:
  /// it trembles for a moment, like every arrow that is stopped suddenly.
  (double, double, double) at(double now) {
    final gone = (now - since) * speed, far = _far, long = HeroPainter.arrowLong, t = (gone - far - _deep * long) / speed;
    return (far == 0 ? 0 : math.max(0, 1 - gone / far), 1 - ((gone - far) / long).clamp(0.0, _deep), angle + (t > 0 && t < 0.6 ? 0.15 * math.sin(t * 78) * math.exp(-9 * t) : 0));
  }
}

/// How an enemy shows that he was hit: he leans back, is pressed together and
/// swings into place again.
class _Feel {
  EnemyDef? def;
  final Spring lean = Spring(760, 17);

  /// A hit throws him back. Many quick ones together not further than a strong one: before, they added up, and under fast shots he lay
  /// back so far that his head was two heads away from where it counts.
  void knock(double v) {
    final room = (1 - lean.at / 0.13).clamp(0.0, 1.0);
    lean.speed = math.max(lean.speed, math.min(lean.speed + v * room, 6.3));
  }

  /// His shield gives way to a hit.
  final Spring shield = Spring(900, 22);

  /// The health bar follows his real health a little later.
  double bar = 1;
  int foot = 0;

  /// His legs, when he has some.
  Walk? walk;

  /// Where he was a moment ago, and how far from his real place he is drawn. A
  /// Second Wind throws everybody back at once; the picture follows quickly.
  double? x;
  double away = 0;

  /// How fast he went in the last picture, in units a second.
  double pace = 0;

  /// The sand giant: how far his boulder is up, and the seconds since he threw
  /// one and since he got angry.
  double lift = 0, threw = 9, rage = 9, go = 1;

  /// The slinger's sling.
  Sling? sling;

  /// A fennec that jumps out of a box of the camel: 0-1. It lies folded in
  /// there, because the box is smaller than it is.
  double out = 1;

  /// How far the lion's mane is shut in the picture, 0-1.
  double mane = 0;

  /// 1 when his run is stopped, then down to 0: he stumbles over his front feet.
  double trip = 0;
  double get stumble => 0.15 * math.sin(math.pi * smooth(1 - trip));

  /// 0-1: the dog has him between its teeth, and he pulls against it.
  double tug = 0;
  double tugs(double t, Enemy e) => tug <= 0 ? 0 : smooth(tug) * (-0.03 + 0.035 * math.sin(t * 11 + e.seed * 6) + 0.014 * math.sin(t * 27)) * math.min(1, 70 / e.def.h);

  /// How he leans, how much he is pressed together and how far his legs reach out in a leap, and what is left of the last
  /// jump of each: a run that is cut short changes them at once, and the picture follows quickly.
  double? rock;
  double press = 0, reach = 0, rockLeft = 0, pressLeft = 0, reachLeft = 0;

  void settle(Enemy e, double dt) {
    final r = Creature.rock(e, walk), p = Sim.press(e), l = reachOf(e), was = rock;
    if (was != null) {
      if ((r - was).abs() > 0.05) rockLeft += was - r;
      if ((p - press).abs() > 0.03) pressLeft += press - p;
      if ((l - reach).abs() > 0.12) reachLeft += reach - l;
    }
    rock = r;
    press = p;
    reach = l;
    final k = math.exp(-11 * dt);
    rockLeft *= k;
    pressLeft *= k;
    reachLeft *= k;
    trip = math.max(0, trip - dt / 0.5);
  }

  /// 0-1: in a leap the front legs reach out and the hind legs stay behind.
  static double reachOf(Enemy e) => e.def.trick == Trick.pounce && e.rush > 0 && !e.warning ? math.sin(math.pi * (1 - e.rush / pounceRun).clamp(0, 1)) : 0;
}

/// His falcon or his net on the way to an enemy.
class _Flight {
  _Flight(this.foe, this.helper, [this.lane = 0]) : time = helper == Helper.net ? netFlight : falconFlight;

  Enemy foe;
  final Helper helper;

  /// 1 for the second one of a pair, so that they do not lie over each other.
  final int lane;

  /// How long it takes to get there, and how long it is seen.
  double time;
  double get gone => time + (helper == Helper.net ? 0 : 1.25);
  double t = 0;

  /// Where it struck, and where it turned to another one, with its tilt there.
  (double, double)? at;
  (double, double, double)? from;

  /// It goes to [to] instead, from where it is now.
  void turn(Enemy to, (double, double, double) here, double takes) {
    foe = to;
    from = here;
    at = null;
    time = takes;
    t = 0;
  }
}

/// A shot of the friend that had already hit when this phone heard of it: a short streak of light.
class _Late {
  _Late(this.x, this.y, this.tx, this.ty);

  final double x, y, tx, ty;
  double t = 0;
  static const time = 0.14;
}

/// The friend beside him, as he is drawn: in a run for two, or his partner of two against two.
class _Friend {
  _Friend(Art art, Mate who, this.hands, int arm) : painter = HeroPainter(art, hero: who.hero, outfit: who.outfit, arm: arm, small: true);

  final HeroPainter painter;

  /// Whose shots his hands follow. Of a partner that is the run on his own road.
  final Fighter Function() hands;
  final Spring recoil = Spring(620, 30), rise = Spring(420, 27);

  /// His arms in the steps before, how many shots he had let go, and after which of them his hand came from his back.
  Arms? arms, before;
  int shots = 0, backAt = -1;
  double flash = 0;

  /// Where his weapon points in the picture.
  double turned = 0;
}

/// The friend of a run for two.
class _Partner extends _Friend {
  _Partner(Art art, this.play) : super(art, play.mate, () => play.now.fighters[play.other], play.now.fighters[play.other].arm.id);

  final TeamPlay play;
  Fighter get at => hands();

  /// How much of him is there: he is pale while his phone is gone.
  double there = 1;

  /// How much of his name is seen: not while his hands are over his head with a big strike.
  double named = 1;

  /// His shots as they are drawn: since when, and those that hit before they were seen.
  final Map<int, double> seen = {};
  final List<_Late> late = [];
}

const _ink = Color(0xFF3A1D0E);

/// Draws one run and passes what happens in it to sound, vibration and progress.
class RunGame extends Game {
  RunGame({required this.app, required this.art, required this.sim, required this.onEnd})
      : scenery = Scenery(art, sim.era.id, from: _began(sim)),
        _slid = sim.slid,
        fx = Effects(art, sim.groundAt),
        hero = HeroPainter(art, hero: sim.loadout.hero, outfit: sim.loadout.outfit, arm: sim.loadout.arm, small: true),
        shared = app.sharing ? app.meeting!.play : null,
        _bot = app.newBot() {
    _turned = hero.turn(_back);
    _nextWorld();
  }

  /// On the Endless Road the scenery of the next world loads while he fights in
  /// this one.
  void _nextWorld() {
    if (sim.endless) art.need(Art.world((sim.era.id + 1) % eras.length)).ignore();
  }

  /// Set in a duel: the other player, who walks beside him, half see-through.
  late final Duel? duel = sim.duel ? app.duel : null;
  late final Rival? rival = duel?.rival;
  late final HeroPainter? _ghost = rival == null ? null : (_pal?.painter ?? HeroPainter(art, hero: rival!.run.hero, outfit: rival!.run.outfit, arm: sim.loadout.arm, small: true));

  /// Two against two: his partner beside him, whose big strikes fall on this road too.
  late final _Friend? _pal = live?.partner == null ? null : _Friend(art, live!.mate, () => rival!.sim.me, sim.loadout.arm);

  /// Set in a run with a friend, live: both runs behind [sim], and the friend himself.
  final Shared? shared;
  late final TeamPlay? team = shared is TeamPlay ? shared! as TeamPlay : null;

  /// Set in a duel against a friend who plays at this very moment.
  late final LiveDuel? live = shared is LiveDuel ? shared! as LiveDuel : null;
  late final _Partner? _partner = team == null ? null : _Partner(art, team!);

  /// Where he himself stands: with a friend he may be the one behind.
  double get myX => sim.me.x;

  bool _wasAway = false;

  /// Time that is not a whole [duelStep] yet, and the other's picture: how much
  /// of him is there, his steps and where he aims.
  double _rest = 0, _ghostThere = 1, _ghostTurned = 0, _ghostAim = 0;

  /// Where the other one of a duel stands.
  static const _ghostX = mateX;
  bool _rivalFell = false;

  /// A live duel (`clash.dart`): who flies to a friend, whose power comes to him, and what was already shown of everybody.
  final List<_ToHim> _toHim = [];
  final List<_Given> _given = [];
  final List<int> _fallsSeen = List.filled(4, 0), _givenSeen = List.filled(4, 0), _pointsSeen = List.filled(4, 0);
  final Set<int> _leftSeen = {};
  int _hisStrikes = 0, _nearSeen = 0;

  /// For everybody in a live duel, by seat: 1 at new points, falling to 0.
  final List<double> pulses = List.filled(4, 0);
  bool _clashTold = false, _sentTold = false, _giftTold = false;

  /// 0-1: his partner does his big strike here, and so he is there with all his colours.
  double _helps = 0;

  /// The points of both, as the bar at the top shows them.
  int get mineNow => live?.mineNow ?? sim.points;
  int get hisNow => live?.hisNow ?? rival?.sim.points ?? 0;

  /// 1 at new points, falling to 0: the number of whoever got them jumps.
  double minePulse = 0, theirsPulse = 0;

  /// The same for the hits of two friends together.
  double pairPulse = 0, _pairSaid = -9;

  /// What each of them has just called, and for how long already.
  final List<(int, double)?> _calls = List.filled(4, null);
  static const _callTime = 2.2;
  int _mineSeen = 0, _theirsSeen = 0;

  /// Set in a daily challenge, with the stars of this run.
  late final Daily? daily = sim.daily == null ? null : Daily(sim.daily!);
  late int stars = daily?.stars(sim.metres) ?? 0;

  final App app;
  final Art art;
  final Sim sim;
  final Effects fx;
  final HeroPainter hero;
  final void Function(RunResult) onEnd;
  final Bot? _bot;

  /// For tests: hears everything that happens.
  void Function(SimEvent)? onEvent;
  final Map<String, Creature> _creatures = {};

  /// The world he walks through, and the one he just left while it fades.
  Scenery scenery;
  Scenery? _left;
  double _fade = 1;

  /// How far the run was one step ago, and when he left the last world.
  double _progress = 0, _leftAt = 1;

  /// Changes whenever a number in the HUD changes.
  final ValueNotifier<int> tick = ValueNotifier(0);

  /// How long until his falcon, net or dog comes again: 0 it is ready, else the seconds left ([Sim.helpIn]) in tenths.
  final ValueNotifier<int> helpTick = ValueNotifier(0);
  final ValueNotifier<Banner?> banner = ValueNotifier(null);

  double w = stageW, h = stageH;
  EdgeInsets safe = EdgeInsets.zero;
  bool get held => _held;
  bool _held = false;
  set held(bool v) {
    _held = v;
    shared?.paused = v;
    if (!v && paused) resumeEngine();
  }

  /// Set by the keyboard: -1, 0 or 1.
  int keyAim = 0;

  /// True while the first-run lesson holds the game still.
  bool lesson = false;
  double _lessonMoved = 0;

  /// 0-1: how much the ground trembles. The picture moves with its square, so it
  /// dies away softly.
  double _tremble = 0;

  /// The camera and his body give way to every shot.
  final Spring _camera = Spring(320, 24), _recoil = Spring(620, 30), _rise = Spring(420, 27);

  /// The picture jumps a little toward a head he hit, and is back at once.
  final Spring _punch = Spring(700, 34);
  Offset _punchAt = Offset.zero;
  double _knockAt = -9;
  double _zoom = 1, _zoomTo = 1, _slow = 0, _wisps = 0, _flashSeed = 0;
  Offset _zoomAt = Offset.zero;

  /// His steps, and 0-1 how much he walks.
  late final Steps _legs = Steps(sim.fullSpeed, slid: sim.slid);
  double get _phase => _legs.phase;
  double _walk = 0;

  /// His footprints in the sand: where, how old, and whether of the foot in front.
  final Prints _prints = Prints();

  /// How far the ground had gone one step ago, and since then.
  double _slid, _moved = 0;

  /// In this picture a shot of the friend came late, and the last moments were played again.
  bool _corrected = false;

  /// Less shaking and zooming, for people who switched off animations.
  bool calm = false;
  final Map<int, _Feel> _feel = {};

  double _t = 0, _turned = 0, _saveIn = 3, _endT = 0, _pour = 0, _spill = 0;
  int _hash = 0;

  /// A boulder makes him let go of the string. His arms go back in a moment, not
  /// at once: where they were, and 1-0 how much of that is left.
  double _inHand = 0, _letGo = 0, _shown = 0;
  int _shotsSeen = 0;

  /// His arms in the step before, and the shot after which his hand came from his back.
  Arms? _before;
  int _backAt = -1;
  RunResult? _result;
  bool _reported = false, _rockTold = false, _stoneTold = false;

  /// Where somebody lies on the sand already.
  final Set<double> _down = {};
  double coinPulse = 0;

  /// 1 at a new headshot in a row, falling to 0: the counter jumps. The same for enemies beaten with one.
  double streakPulse = 0, headPulse = 0;
  int _streakSeen = 0, _headsSeen = 0;
  final List<_Body> _bodies = [];
  final List<_Stuck> _stuck = [];
  final List<_Flight> _flights = [];
  final List<Saluki> _dogs = [];

  /// What is seen of his big strike, 1-0 after it got full, and how long he is still shown the button for the first time.
  final List<_Show?> _shows = [null, null];
  _Show? get _show => _shows[sim.seat];

  /// The number of the strike that was begun last, for each of the two, and how many were: a picture that ends before its strike does
  /// not begin again.
  final List<int> _begun = [-1, -1];
  final List<int> strikesShown = [0, 0];
  int get strikesSeen => strikesShown[sim.seat];
  double readyPulse = 0, _hintFor = 0, _struckAt = -9, _saidAt = -9;
  bool _hinted = false;

  /// When his falcon or his dog was heard last.
  double _voiceAt = -9;
  final Map<int, List<_Stuck>> _inFoe = {};

  bool get light => fx.light;
  set light(bool v) => fx.light = v;
  bool get _bow => sim.arm.isBow;

  /// With a friend each has a weapon of his own.
  WeaponDef _armOf(int who) => who < sim.fighters.length ? sim.fighters[who].arm : sim.arm;
  bool get ended => sim.phase == Phase.won || sim.phase == Phase.lost;

  /// A live duel: he is through, and his friend still plays.
  bool get waitsForHim => live != null && ended && _result == null;
  Machines get _machines => Machines(art, scenery.air);
  Creature _creature(String id) => _creatures.putIfAbsent(id, () {
        final d = enemies[id] ?? houndDef;
        return id == 'golem' ? Golem(d, art[d.art], art['fx_boulder'], spriteSize['fx_boulder']!) : Creature(d, art[d.trick == Trick.sling ? '${d.art}_bare' : d.art]);
      });

  /// He as he looks now: armour that broke stays broken.
  Creature _asNow(EnemyDef d, {required bool broken}) => broken && EnemyDef.armoured.contains(d.id) ? _creatures.putIfAbsent('${d.id}_broken', () => Creature(d, art['${d.art}_broken'])) : _creature(d.id);

  double get baseY => h - 92 - (h - stageH) * 0.3;

  /// Wide phones get their extra room behind the hero, away from the notch.
  double get _ox => w - stageW;
  double sx(double x) => x + _ox;
  double sy(double y) => baseY - y;
  Offset get counter => Offset(w - safe.right - 116, safe.top + 27);

  @override
  Color backgroundColor() => const Color(0xFFE9B48C);

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    w = size.x;
    h = size.y;
  }

  // ---- input ----

  /// A thumb moved this many units up. Works anywhere on the screen.
  /// For whoever is far away every unit counts. Further down, where somebody stands close and is large, it goes faster and faster,
  /// so that a finger from the middle of the screen reaches the lowest aim before the screen ends (before, it needed 315 of the
  /// 440 units of its height, and players said that the arrow does not come down).
  /// Two units at a time: a quick swipe comes in a few large pieces, and has to bring him exactly as far as a slow one.
  void dragAim(double up) {
    for (var left = up; left != 0;) {
      final piece = left.clamp(-2.0, 2.0);
      _turn(piece * 0.17 * math.pi / 180 * (1 + 2.5 * _close));
      left -= piece;
    }
  }

  /// How near he aims: 0 down to 10 degrees below level (nobody is closer than about 200 units there), 1 from 35 degrees on.
  double get _close => ((-sim.aim * 180 / math.pi - 10) / 25).clamp(0, 1);

  void _turn(double by) {
    if (held || ended || sim.phase == Phase.choosing) return;
    sim.aim = (sim.aim + by).clamp(sim.aimLow, aimMax);
    if (lesson) {
      _lessonMoved += by.abs();
      if (_lessonMoved > 0.12) {
        lesson = false;
        app.profile.tutorialDone = true;
        app.changed();
        _say(Shout.head, app.s.tutorialHead);
      }
    }
  }

  // ---- time ----

  /// The longest time one picture may stand for. Alone a phone that cannot follow shows everything a little slower. With friends the
  /// run has to go on with the clock, or all of them see slow motion because one phone is slow: then only its pictures are fewer.
  static const longest = 0.05, longestLive = 0.15;

  @override
  void update(double dt) {
    final real = math.min(dt, longestLive);
    dt = math.min(dt, longest);
    // while the game is paused rain, sand and wind stand still as well
    if (!held) _t += dt;
    if (!held) {
      if (keyAim != 0) _turn(keyAim * 0.95 * dt * (1 + _close));
      if (_bot != null && _reported == false) {
        // with a friend he thinks for a second, like somebody who reads the cards
        final t = shared;
        if (t != null && sim.phase == Phase.choosing) {
          if ((t.chooseLeft ?? t.chooseMost) < t.chooseMost - 1.2) t.choose(sim.offer.first);
        } else {
          _bot.play(sim, dt);
        }
        if (lesson) _turn(0.02);
      }
      _checkLesson();
      if (!sim.duel && !sim.team) sim.back = app.back;
      // how far the ground goes in this picture
      var gone = 0.0;
      if (!lesson) {
        _slow = math.max(0, _slow - dt);
        _moveHint(dt);
        if (ended) _next.clear();
        _sayWaiting();
        var left = dt * (_hintFor > 0 ? 0.25 : (!calm && (_slow > 0 || (ended && _endT < 1.3)) ? 0.4 : 1));
        final exact = !ended && (sim.duel || sim.team), before = team?.returns ?? 0;
        if (exact) left = _duelSteps(shared == null ? left : real);
        // with a friend something happens also while the run stands and waits for him: the friend falls, or
        // the moments before were played again
        var go = left > 1e-6 || (team != null && dt > 0);
        while (go) {
          final step = exact || sim.duel ? left : math.min(left, 1 / 60);
          if (!exact && !sim.duel) sim.step(step);
          if ((team?.returns ?? 0) != before) _playedAgain();
          _hear();
          if (step <= 0) break;
          _moved = sim.slid - _slid;
          _slid = sim.slid;
          gone += _moved;
          _legs.go(_moved);
          _dustOfSteps();
          _moveBodies(step);
          _moveFlights(step);
          _moveShow(step);
          _moveDogs(step);
          _moveFeel(step);
          _progress = sim.progress;
          if (sim.me.fired != _shotsSeen) _inHand = 0;
          _shotsSeen = sim.me.fired;
          _shown = (_before = _arms).at;
          if (_partner ?? _pal case final p?) {
            p
              ..shots = p.hands().fired
              ..before = p.arms
              ..arms = Arms.of(_pal == null ? sim : rival!.sim, p.hands(), fresh: p.backAt == p.hands().fired);
          }
          _letGo = math.max(0, _letGo - step / 0.3);
          _corrected = false;
          left -= step;
          go = left > 1e-6;
        }
      }
      if (live case final l? when waitsForHim) {
        l.advance((dt / duelStep).round(), dt);
        if (l.ended) _decide();
      }
      if (sim.duel) _moveRival(dt);
      if (team != null) _movePartner(dt);
      if (ended) _afterEnd(dt);
      if (sim.phase == Phase.running) {
        _saveIn -= dt;
        if (_saveIn <= 0) {
          _saveIn = 3;
          app.live?.ask(playing: true);
          app.saveRun();
        }
      }
      if (_left != null) {
        // two worlds at once are heavy, so a slow phone does it faster
        _fade += dt / (light ? 0.7 : 1.6);
        if (_fade >= 1) _left = null;
      }
      for (final s in _stuck) {
        s.x += gone;
      }
      _prints.update(dt, gone);
      _stuck.removeWhere((s) => s.x > stageW + 40 || s.x < -_ox - 40);
      if (fx.update(dt, gone) > 0) coinPulse = 1;
    }
    _tremble = math.max(0, _tremble - dt * 1.7);
    _camera.move(dt);
    _punch.move(dt);
    _recoil.move(dt);
    _rise.move(dt);
    _zoom += (_zoomTo - _zoom) * (1 - math.exp(-5 * dt));
    coinPulse = math.max(0, coinPulse - dt * 6);
    if (sim.streak > _streakSeen) streakPulse = 1;
    _streakSeen = sim.streak;
    streakPulse = math.max(0, streakPulse - dt * 5);
    if (sim.headKills > _headsSeen) headPulse = 1;
    _headsSeen = sim.headKills;
    headPulse = math.max(0, headPulse - dt * 4);
    pairPulse = math.max(0, pairPulse - dt * 4);
    if (shared case final t?) {
      for (final (who, i) in t.said) {
        _calls[who] = (i, 0);
        app.sfx.play(who == t.seat ? 'tap' : 'pick', volume: 0.8);
        if (who != t.seat) app.buzz(1);
      }
      t.said.clear();
      for (final (who, call) in _calls.indexed) {
        if (call != null) _calls[who] = call.$2 + dt > _callTime ? null : (call.$1, call.$2 + dt);
      }
    }
    final walking = sim.phase == Phase.running && !held && !lesson && sim.stun <= 0 && (sim.loadout.fair || sim.pace.abs() > 0.5);
    _walk = (_walk + (walking ? dt : -dt) * 6).clamp(0.0, 1.0);
    _legs.toward(sim.fullSpeed, dt);
    _turned = hero.turn(_back);
    if (_wisps > 0) {
      final before = (_wisps / 0.09).floor();
      _wisps -= dt;
      if ((_wisps / 0.09).floor() != before && !light && !ended) {
        final (mx, my) = sim.muzzle(sim.aim);
        fx.wisp(mx, my);
      }
    }
    // no time went by: Flame asks for this while the screen is being built, and there nothing may change
    if (dt > 0) _refreshHud();
    // paused and everything at rest: nothing to draw until he goes on
    if (held && _walk == 0 && _tremble == 0 && coinPulse == 0 && streakPulse == 0 && headPulse == 0 && (_zoom - _zoomTo).abs() < 1e-3 && [_camera, _punch, _recoil, _rise].every((s) => s.at == 0 && s.speed == 0)) pauseEngine();
  }

  /// Both runs of a duel go on in steps that are always the same, so they come
  /// out the same on every phone. Returns the time that went by.
  double _duelSteps(double dt) {
    // a screen's own beat is a whole number of steps: nothing is left over, so
    // the walk never stutters
    var n = (dt / duelStep).round();
    if ((dt - n * duelStep).abs() > 0.0006) {
      _rest += dt;
      n = (_rest / duelStep).floor();
      _rest -= n * duelStep;
    }
    if (shared case final t?) return t.advance(n, dt) * duelStep;
    final other = rival;
    for (var i = 0; i < n && sim.phase == Phase.running; i++) {
      sim.step(duelStep);
      if (other != null && !other.over) other.step();
    }
    return n * duelStep;
  }

  /// The other player's picture and points.
  void _moveRival(double dt) {
    if (mineNow > _mineSeen) minePulse = 1;
    _mineSeen = mineNow;
    minePulse = math.max(0, minePulse - dt * 5);
    final r = rival;
    if (live != null) _moveClash(dt);
    if (r == null) return;
    if (hisNow > _theirsSeen) theirsPulse = 1;
    _theirsSeen = hisNow;
    theirsPulse = math.max(0, theirsPulse - dt * 5);
    // only the aim of each shot is known, so he turns toward the next one
    final shots = r.run.aims, next = r.sim.aims.length, want = next < shots.length ? r.sim.aimOf(shots[next]) : r.sim.aim;
    _ghostAim += (want - _ghostAim) * (1 - math.exp(-7 * dt));
    _ghostTurned = _ghost!.turn(math.max(_ghostAim, -bendOf(r.sim.arm)));
    if (_pal case final p?) {
      p.recoil.move(dt);
      p.rise.move(dt);
      p.turned = p.painter.turn(_backOf(sim.mate!));
    }
    if (r.sim.phase != Phase.lost && !ended) return;
    _ghostThere = math.max(0, _ghostThere - dt / 0.7);
    if (_rivalFell || ended) return;
    _rivalFell = true;
    if (duel!.self) return;
    _say(Shout.head, app.s.rivalFell(r.run.name.isEmpty ? app.s.friend : r.run.name), r.sim.points >= sim.points ? app.s.rivalStays(r.sim.points) : '');
    app.sfx.play('knock', volume: 0.8);
  }

  /// A shot of the friend came late, and the last moments were played again. Another enemy may have a number now
  /// that this phone knows already, when a boss called him: then nothing of the first one's picture fits him.
  void _playedAgain() {
    _corrected = true;
    for (final e in sim.foes) {
      final d = _feel[e.uid]?.def;
      if (d == null || d == e.def) continue;
      _feel.remove(e.uid);
      _inFoe.remove(e.uid);
    }
  }

  /// The ground of every world, for the grains his feet throw up.
  static const _sand = [Color(0xFFE2B47E), Color(0xFFEBD3A4), Color(0xFFC2AA94), Color(0xFFC6C4EC), Color(0xFFD9EEF2), Color(0xFFA08E88), Color(0xFFE2B47E)];

  /// A foot comes down, or leaves the ground: dust and a footprint.
  void _dustOfSteps() {
    final wet = sim.era.id == 4, sand = _sand[sim.era.id], quiet = _walk <= 0.6 || _corrected || ended;
    for (final (foot, down) in _legs.changed()) {
      final p = foot > 1 ? _partner : null, front = foot.isOdd;
      if (quiet || foot > 1 && (p == null || p.at.away)) continue;
      final (far, near) = (p?.painter ?? hero).feet;
      final x = (p?.at.x ?? myX) + (front ? near : far) + _legs.reach(down), g = sim.groundAt(x);
      if (down) {
        fx.footfall(x, g, _legs.side, sand, wet: wet, pale: const {2, 3, 5}.contains(sim.era.id));
        if (!light) _prints.add(x, front);
      } else if (!light && !wet) {
        fx.grains(x, g, _legs.side, 2, sand);
      }
    }
  }

  /// The friend's picture: his hands, and the shots that came late.
  void _movePartner(double dt) {
    final p = _partner!, f = p.at;
    p.recoil.move(dt);
    p.rise.move(dt);
    p.turned = p.painter.turn(_backOf(f));
    if (f.away != _wasAway) {
      _wasAway = f.away;
      final name = p.play.mate.name.isEmpty ? app.s.friend : p.play.mate.name;
      f.away ? _say(Shout.head, app.meeting?.left ?? false ? app.s.mateLeft(name) : app.s.mateAway(name), app.s.goAlone) : _say(Shout.wind, app.s.mateBack(name));
      app.sfx.play(f.away ? 'knock' : 'pick', volume: 0.7);
    }
    p.there = (p.there + (f.away ? -dt : dt) * 2).clamp(0.0, 1.0);
    p.named = (p.named + (f.blow?.busy ?? false ? -dt * 9 : dt * 3)).clamp(0.0, 1.0);
    for (final uid in p.play.risen) {
      // a shot of the friend changed it: he stands after all
      _bodies.removeWhere((b) => b.uid == uid);
    }
    p.play.risen.clear();
    final flying = <int>{};
    for (final s in sim.shots) {
      if (s.who != f.who) continue;
      flying.add(s.n);
      p.seen[s.n] ??= _t;
    }
    if (p.seen.length > 60) p.seen.removeWhere((n, _) => !flying.contains(n));
    for (final l in p.late) {
      l.t += dt;
    }
    p.late.removeWhere((l) => l.t > _Late.time);
  }

  /// A shot of the friend hit something and was never seen in the air.
  void _lateHit(SimEvent e) {
    final p = _partner;
    if (p == null || e.who == sim.seat || p.seen.containsKey(e.n)) return;
    p.seen[e.n] = _t;
    final (mx, my) = sim.muzzle(p.at.aim, p.at);
    p.late.add(_Late(mx, my, e.x, e.y));
  }

  /// Shakes the ground: 1 is a small knock, 10 a falling giant.
  void _shake(double power) => _tremble = math.max(_tremble, math.sqrt(math.min(1, power / 11)));

  /// The camera looks closer at one place, or back at everything.
  void _look(double zoom, [double x = 0, double y = 0]) {
    if (calm) return;
    _zoomTo = zoom;
    if (zoom > 1) _zoomAt = Offset(sx(x), sy(y));
  }

  /// Leaning, health bars and the sand under running feet.
  void _moveFeel(double dt) {
    if (sim.freeze > 0) return;
    for (final e in sim.foes) {
      final f = _feel.putIfAbsent(e.uid, () => _Feel()..bar = e.hp / e.maxHp)..def = e.def;
      var was = f.x ?? e.x;
      if (_corrected && f.x != null) {
        // the last moments were played again and he stands somewhere else: the picture follows quickly
        final jump = e.x - (was + f.pace * dt);
        if (jump.abs() > 1) {
          f.away -= jump;
          was = e.x - f.pace * dt;
        }
      } else if (dt > 0) {
        f.pace = (e.x - was) / dt;
      }
      f.x = e.x;
      f.away *= math.exp(-9 * dt);
      f.lean.move(dt);
      f.shield.move(dt);
      f.bar += (e.hp / e.maxHp - f.bar) * (1 - math.exp(-5 * dt));
      if (e.def.id == 'golem') _moveGiant(e, f, dt);
      f.tug = (f.tug + (bitten(e) ? dt : -dt) / 0.16).clamp(0, 1);
      f.out = math.min(1, f.out + dt / 0.42);
      f.mane = (f.mane + (e.rolled ? dt : -dt) / 0.16).clamp(0, 1);
      if (e.def.trick == Trick.sling) (f.sling ??= Sling(e.seed)).move(e, dt);
      f.settle(e, dt);
      final body = _creature(e.def.id), rig = body.rig;
      if (body is Golem) body.go = f.go += (((was - e.x + _moved) / dt).clamp(0.0, 18.0) / 10 - f.go) * (1 - math.exp(-6 * dt));
      if (rig == null) continue;
      rig.ground = sim.fullSpeed;
      final walk = f.walk ??= Walk(rig, e.step, e.seed);
      // his way over the ground: his own, and what the ground came toward him.
      // Whoever is thrown back drags his feet
      walk.go(was - e.x + _moved, dt, e.step, e.seed, held: e.held);
      if (walk.landed.isEmpty || e.x > stageW + 20 || e.deep > 0 || e.alt > 0 || _quiet.contains(e.def.motion)) continue;
      for (final i in walk.landed) {
        // only the legs on this side raise dust
        if (!rig.legs[i].near && rig.legs.length > 2) continue;
        final x = e.x + rig.rest[i] - 0.2 * rig.most, g = sim.groundAt(x), size = e.def.h / (e.def.motion == Motion.stomp ? 60 : 90);
        fx.step(x, g, e.def.motion == Motion.walk ? 0.7 * size : size);
        if (e.def.motion != Motion.stomp) continue;
        _shake(e.def.isBoss ? 2.2 : 0.5);
        if (!e.def.isBoss) continue;
        fx.dust(x, g, 0.6);
        app.sfx.play('land', volume: 0.34);
      }
    }
    if (_feel.length > sim.foes.length + 12) _feel.removeWhere((uid, _) => !sim.foes.any((e) => e.uid == uid));
  }

  /// These make no dust with every step: they jump, or are too light.
  static const _quiet = {Motion.hop, Motion.skitter};

  /// The sand giant: every foot that comes down is heard and felt, and his
  /// arms never jump when a throw is called off.
  void _moveGiant(Enemy e, _Feel f, double dt) {
    f.threw += dt;
    f.rage += dt;
    f.lift = e.lifting >= f.lift ? e.lifting : math.max(e.lifting, f.lift - 4 * dt);
    final foot = GolemPose.foot(e.step, e.seed);
    if (foot != f.foot && f.foot != 0 && e.x < stageW + 40) {
      final x = e.x + e.def.w * (foot.isEven ? -0.24 : 0.22), g = sim.groundAt(x);
      fx.dust(x, g, 0.55);
      fx.step(x, g, 1.5);
      _shake(1.6);
      app.sfx.play('land', volume: 0.42);
    }
    f.foot = foot;
  }

  void _refreshHud() {
    helpTick.value = math.max(0, (sim.helpIn * 10).ceil());
    final b = sim.boss;
    final now = Object.hash(sim.phase, sim.gold.round(), Object.hash(sim.kills, sim.headKills), Object.hash(sim.level, sim.picked), (sim.nextPower * 60).floor(), sim.endless ? sim.metres : (sim.progress * 200).floor(), sim.lap, sim.secondWinds, sim.countdown.ceil(),
        b == null ? -1 : (b.hp / b.maxHp * 100).ceil(), Object.hash(lesson, held, _teamHash, sim.duel ? Object.hash(mineNow, hisNow, sim.streak % clashEvery, sim.time.floor(), (minePulse * 5).ceil(), (theirsPulse * 5).ceil()) : 0), (coinPulse * 5).ceil(), sim.streak, (streakPulse * 5).ceil(), Object.hash(sim.marks, (headPulse * 5).ceil(), (sim.charge * 90).floor(), sim.canStrike, sim.blow != null, (readyPulse * 8).ceil(), _hintFor > 0));
    if (now != _hash) {
      _hash = now;
      tick.value++;
    }
  }

  /// Everything the screen says about the friend.
  int get _teamHash {
    final l = live, m = app.meeting;
    if (l != null) {
      return Object.hash(l.hisTurn, l.hisPause, l.alone, l.choosing, l.chooseLeft?.ceil(), waitsForHim ? Object.hash(l.hisSeconds, l.patience.ceil(), l.quiet > 3) : l.quiet > 4, m?.linked,
          Object.hashAll([for (var i = 0; i < l.two.length; i++) ...[l.pointsOf(i), (pulses[i] * 5).ceil(), l.goneOf(i), l.takenBy(i)]]), Object.hashAll(l.choosers));
    }
    final t = team;
    if (t == null) return 0;
    final (a, b) = (sim.fighters[0], sim.fighters[1]);
    return Object.hash(a.kills, b.kills, sim.pairs, (pairPulse * 5).ceil(), (t.waiting || t.hisTurn) && t.quiet > 1, t.hisPause, t.alone, t.outside, t.broken, t.choosing, t.hisTurn, t.chooseLeft?.ceil(), t.waiting || t.hisTurn || t.hisPause ? t.patience.ceil() : 0, m?.linked);
  }

  void _checkLesson() {
    if (team != null) return;
    if (app.profile.tutorialDone || lesson || sim.phase != Phase.running) return;
    if (sim.foes.any((e) => !e.def.flies && e.x < 600)) lesson = true;
  }

  void _say(Shout k, String text, [String under = '']) {
    _saidAt = _t;
    banner.value = Banner(k, text, under);
  }

  /// Words that can wait until those on the screen have been read: the name of a new enemy, a finished mission.
  final List<Banner> _next = [];
  bool get _said => _t - _saidAt >= (banner.value?.shout == Shout.boss ? 2.6 : 1.7);

  void _sayNext(Shout k, String text, [String under = '']) {
    if (_next.length < 2) _next.add(Banner(k, text, under));
    _sayWaiting();
  }

  void _sayWaiting() {
    if (_next.isEmpty || !_said) return;
    final b = _next.removeAt(0);
    _say(b.shout, b.text, b.under);
  }

  void _mission(MissionKind k, int value) {
    for (final m in app.countMission(k, value)) {
      _sayNext(Shout.mission, app.s.missionDone, app.s.mission(m.kind, m.target));
      app.sfx.play('mission', volume: 0.8);
    }
  }

  void _hear() {
    for (final e in sim.events) {
      onEvent?.call(e);
      // what the friend does is seen, and heard a little; only his own shakes the hand and the camera
      final his = team != null && e.who != sim.seat || sim.mate != null && e.who == 1 && e.type == Ev.hit;
      if (his && _ofHand.contains(e.type)) {
        _hisHand(e);
        continue;
      }
      switch (e.type) {
        case Ev.ready || Ev.strike || Ev.rain || Ev.rush || Ev.thief || Ev.purse || Ev.gone || Ev.jar || Ev.burst || Ev.bonk || Ev.joined:
          _hearAction(e);
        case Ev.sends || Ev.sent || Ev.caught || Ev.last || Ev.gift:
          if (live != null) _hearClash(e);
        case Ev.quiver:
          app.sfx.play(_bow ? 'bow_quiver' : 'pump_back', volume: _bow ? 0.55 : 0.6);
        case Ev.nock:
          if (_bow) {
            app.sfx.play('bow_nock', volume: 0.5);
            app.sfx.play('bow_draw', volume: 0.5);
          } else {
            app.sfx.play('pump_fwd', volume: 0.6);
          }
        case Ev.shot:
          // one that follows by a high fire rate is quieter, and his arm hardly feels it
          final soft = e.value == 3 ? 0.35 : 1.0;
          if (e.value == 2) fx.ring(e.x, e.y, 6, 210, 0.22, const Color(0xFFFFC94A));
          if (_bow) {
            if (e.value == 1) {
              fx.ring(e.x, e.y, 5, 170, 0.2, Machines.pale);
              app.sfx.play('whoosh', volume: 0.5);
            }
            app.sfx.oneOf('bow_release', 3, volume: 0.75 * math.sqrt(soft));
            fx.release(e.x, e.y, e.angle);
            _recoil.push(26 * soft);
            _camera.push(14 * soft);
          } else {
            app.sfx.oneOf('musket_shot', 2, volume: 0.8 * math.sqrt(soft));
            fx.muzzle(e.x, e.y, e.angle);
            _flashSeed = (_flashSeed + 0.618) % 1;
            _wisps = 0.5;
            final heavy = (sim.arm.damage > 1.4 || sim.arm.pellets > 1 ? 1.25 : 1.0) * soft;
            _recoil.push(190 * heavy);
            _rise.push(4.6 * heavy);
            _camera.push(90 * heavy);
            _shake(1.1 * heavy);
          }
        case Ev.hit:
          if (his) _lateHit(e);
          _hit(e, his: his);
        case Ev.splash:
          fx.blast(e.x, e.y);
          _shake(1.4);
        case Ev.kill:
          _fall(e);
          // who was sent by the friend brings nothing
          if (sim.duel) {
            if (e.value > 0) fx.word('+${brief(e.value.round())}', e.x, e.y + enemies[e.id]!.h * 0.8, size: e.head ? 30 : 24, color: e.head ? const Color(0xFFFFC94A) : const Color(0xFFFFF4DC));
            } else if (e.value > 0) {
            // over the head stands the word for the headshot already
            final d = enemies[e.id]!;
            fx.word('+${brief(e.value.round())}', e.x + (e.head ? math.max(34, d.w * 0.5) : 0), e.y + d.h * (e.head ? 0.45 : 0.8));
            fx.coins(e.x, e.y + enemies[e.id]!.h * 0.4, 1 + e.value ~/ 3);
            app.sfx.play('coin', volume: 0.5);
          }
          if (his) break;
          if (!e.head) app.buzz(1);
          _mission(MissionKind.kills, 1);
        case Ev.stomp:
          // his steps are heard when a foot comes down in the picture
          if (e.id == 'step') break;
          fx.dust(e.x, e.y, e.value * 0.8);
          _shake(e.value > 0.9 ? 2.6 : 0.5);
          if (e.value > 0.9) app.buzz(1);
        case Ev.chestDrop:
          fx.dust(e.x, e.y, 0.4);
          if (e.head) fx.specks(e.x, e.y + 30, 14, const Color(0xFFFFD75E), 170);
        case Ev.chestOpen:
          fx.word('+${brief(e.value.round())}', e.x, e.y + 62, size: e.head ? 34 : 24);
          fx.coins(e.x, e.y + 24, e.head ? 12 : 6);
          app.sfx.play('coins', volume: 0.8);
          if (e.head) {
            _say(Shout.treasure, app.s.treasure, '+${brief(e.value.round())}');
            _shake(3);
            app.buzz(3);
          }
        case Ev.boss:
          _say(Shout.boss, app.s.enemyName(e.id), !enemies[e.id]!.isBoss ? app.s.enemyTip(e.id) : (sim.endless ? app.s.bossOnRoad : app.s.bossGoal));
          app.sfx.play('boss');
          app.buzz(3);
        case Ev.fresh:
          _sayNext(Shout.fresh, app.s.enemyName(e.id), app.s.enemyTip(e.id));
          app.sfx.play('knock', volume: 0.8);
        case Ev.warn:
          fx.word('!', e.x - e.foe!.def.w * 0.3, e.y + 16, size: 40, color: const Color(0xFFFF6A3D));
          if (!e.foe!.def.flies) fx.dust(e.x + e.foe!.def.w * 0.3, sim.groundAt(e.x), 0.4);
          app.sfx.play('grit', volume: 0.7);
        case Ev.charge:
          if (!e.foe!.def.flies) fx.dust(e.x + e.foe!.def.w * 0.4, sim.groundAt(e.x), 0.8);
          app.sfx.play('whoosh', volume: 0.6);
          _shake(1.6);
        case Ev.trip:
          _feel[e.foe!.uid]?.trip = 1;
          // out of a leap the dust comes when he lands
          if (!e.foe!.def.flies && e.foe!.alt <= 0) fx.dust(e.x - e.foe!.def.w * 0.25, e.y, 0.7);
        case Ev.clang:
          fx.specks(e.x, e.y, 6, const Color(0xFFFFE28A), 130);
          if (_armOf(e.who).isBow && (e.n > 0 || e.angle != 0)) fx.glance(e.x, e.y, e.angle);
          _feel[e.foe!.uid]?.shield.push(5);
          app.sfx.play('clang', volume: 0.7);
        case Ev.shieldBreak:
          fx.crumbs(e.x, e.y);
          if (_armOf(e.who).isBow && (e.n > 0 || e.angle != 0)) fx.glance(e.x, e.y, e.angle);
          app.sfx.play('crack', volume: 0.8);
          app.buzz(1);
          _shake(1.4);
        case Ev.falcon || Ev.net || Ev.hound:
          if (e.type != Ev.hound) {
            final second = _flights.any((f) => f.t == 0);
            _flights.add(_Flight(e.foe!, e.type == Ev.net ? Helper.net : Helper.falcon, second ? 1 : 0));
            if (second) break;
          }
          // the falcon calls as it comes down, the dog barks as it runs, but not every
          // time when they come often
          final voice = e.type != Ev.net && _t - _voiceAt > 6;
          if (voice) {
            _voiceAt = _t;
            app.sfx.oneOf(e.type == Ev.hound ? 'dog' : 'falcon', 2, volume: 0.55);
          } else {
            app.sfx.play(e.type == Ev.hound ? 'grit' : 'whoosh', volume: 0.6);
          }
        case Ev.turn:
          final f = _flights.where((f) => f.foe.uid == e.value.round()).firstOrNull;
          if (f != null) f.turn(e.foe!, _flightAt(f), f.at == null ? math.max(turnTime, f.time - f.t) : againTime);
          app.sfx.play('whoosh', volume: 0.5);
        case Ev.bark:
          fx.ring(e.x, e.y, 12, 330, 0.45, const Color(0xCCFFF4DC));
          if (_t - _voiceAt > 2.5) {
            _voiceAt = _t;
            app.sfx.oneOf('dog', 2, volume: 0.6);
          }
        case Ev.fetch:
          fx.specks(e.x, e.y + 12, 10, const Color(0xFFFFD75E), 150);
          app.sfx.play('coins', volume: 0.6);
        case Ev.leap:
          app.sfx.play('whoosh', volume: 0.5);
        case Ev.trap:
          fx.dust(e.x, e.y, 0.7);
        case Ev.combo:
          final all = [for (final o in sim.events) if (o.type == Ev.combo && o.who == e.who) Combo.values.byName(o.id)];
          if (e.id != all.first.name) break;
          final h = sim.loadout.helper;
          _say(Shout.combo, [for (final c in all) app.s.comboName(c, h)].join(' + '), all.length == 1 ? app.s.comboText(all.first, h) : '');
          fx.ring(e.x, e.y, 10, 420, 0.5, const Color(0xFFFFC94A));
          app.sfx.play('combo', volume: 0.7);
          app.buzz(2);
        case Ev.pair:
          fx.pair(e.x, e.y);
          // on the sand below the enemy, where no headshot and no health bar stands, and not every time
          if (_t - _pairSaid > 4) {
            _pairSaid = _t;
            fx.word(app.s.pairHit, e.x, sim.enemyBase(e.foe!) - 34, size: 25, color: const Color(0xFF7FF0DC));
          }
          app.sfx.play('combo', volume: 0.4);
          app.buzz(1);
          pairPulse = 1;
        case Ev.thorn:
          final (tx, ty) = _middle(e.foe!);
          fx.sparks(e.x, e.y, math.atan2(ty - e.y, tx - e.x), 9, const Color(0xFF8A5A2B), 420, wide: 0.25);
          fx.ring(tx, ty, 5, 120, 0.22, const Color(0xFFD9B98A));
        case Ev.dig:
          if (e.x > stageW) break;
          fx.dust(e.x, e.y, e.foe!.def.isBoss ? 1.6 : 0.7);
          if (e.value > 0) _inFoe.remove(e.foe!.uid);
          app.sfx.play('grit', volume: e.foe!.def.isBoss ? 0.9 : 0.5);
          if (e.foe!.def.isBoss) _shake(2);
        case Ev.roll:
          if (e.x > stageW) break;
          fx.dust(e.x, e.y, 0.35);
          if (e.value > 0) _inFoe.remove(e.foe!.uid);
          app.sfx.play('grit', volume: 0.45);
        case Ev.sling:
          if (!_stoneTold) _say(Shout.head, app.s.shootStone);
          _stoneTold = true;
        case Ev.leave:
          fx.dust(e.x, sim.groundAt(e.x), 0.5);
          final from = _bodies.isEmpty ? null : _bodies.last;
          if (e.id == 'fennec' && from?.def.id == 'camel') {
            // out of the box in front or the one behind it
            final f = _feel.putIfAbsent(e.foe!.uid, _Feel.new);
            f
              ..out = 0
              ..x = e.x
              ..away = from!.x + (e.x < from.x ? 0.045 : 0.262) * from.def.w - e.x;
          }
        case Ev.bounce:
          fx.specks(e.x, e.y, 7, const Color(0xFFBFD6FF), 150);
          app.sfx.play('clang', volume: 0.3);
        case Ev.mend:
          fx.specks(e.x, e.y, 9, Machines.sky, 120);
          fx.word('+', e.x, e.y + 14, size: 26, color: Machines.sky);
          app.sfx.play('clang', volume: 0.3);
        case Ev.mirage:
          fx.specks(e.x, e.y, 14, Machines.sky, 190);
          app.sfx.play('whoosh', volume: 0.45);
        case Ev.pop:
          fx.ring(e.x, e.y, 6, 150, 0.22, Machines.pale);
          fx.specks(e.x, e.y, 12, Machines.sky, 150);
          app.sfx.play('whoosh', volume: 0.35);
        case Ev.refill:
          fx.specks(e.x - e.foe!.def.w * 0.2, e.y, 7, Machines.sky, 90);
          app.sfx.play('clang', volume: 0.25);
        case Ev.mane:
          if (e.x > stageW) break;
          if (e.value > 0) _inFoe.remove(e.foe!.uid);
          fx.dust(e.x, sim.groundAt(e.x), 0.4);
          app.sfx.play('clang', volume: 0.6);
          _shake(1.5);
        case Ev.land:
          if (e.x > stageW) break;
          fx.dust(e.x, sim.groundAt(e.x), 0.25);
          app.sfx.play('land', volume: 0.5);
        case Ev.angry:
          _feel[e.foe?.uid]?.rage = 0;
          fx.word(app.s.angry, e.x, e.y + 16, size: 26, color: const Color(0xFFFF6A3D));
          fx.dust(e.x, sim.groundAt(e.x), 1);
          app.sfx.play('boss', volume: 0.8);
          app.buzz(2);
          _shake(5);
        case Ev.windUp:
          if (!_rockTold) _say(Shout.head, e.id == 'lion' ? app.s.shootLight : (sim.lively ? app.s.shootLifted : app.s.shootRock));
          _rockTold = true;
          app.sfx.play('grit', volume: 0.6);
        case Ev.rock:
          if (enemies[e.id]!.isBoss) {
            _feel[sim.boss?.uid]
              ?..threw = 0
              ..lift = 0;
          }
          app.sfx.play('whoosh', volume: 0.9);
        case Ev.rockBreak:
          if (e.id == 'light') {
            fx.ring(e.x, e.y, 8, 190, 0.26, Machines.pale);
            fx.specks(e.x, e.y, 16, Machines.sky, 200);
          } else {
            fx.stones(e.x, e.y, 16);
            if (_armOf(e.who).isBow) fx.glance(e.x - 8, e.y, 0.2);
          }
          if (e.value > 0) {
            fx.word('+${brief(e.value.round())}', e.x, e.y + 18);
            fx.coins(e.x, e.y, 3);
          }
          app.sfx.play('rock', volume: 0.8);
          app.buzz(1);
        case Ev.rockLand:
          if (sim.stun > 0 && !his && e.value > 0) {
            _inHand = _shown;
            _letGo = 1;
          }
          final big = e.value > 0;
          e.id == 'light' ? fx.specks(e.x, e.y, 14, Machines.sky, 190) : fx.stones(e.x, e.y, big ? 14 : 6);
          fx.dust(e.x, sim.groundAt(e.x), big ? 1 : 0.4);
          app.sfx.play('rock', volume: big ? 1 : 0.6);
          app.buzz(big ? 3 : 1);
          _shake(big ? 8 : 2.5);
        case Ev.call:
          // an animal does not talk
          if (enemies[e.id]!.motion == Motion.stomp) {
            fx.word(app.s.callMen, e.x, sim.groundAt(e.x) + enemies[e.id]!.h + 14, size: 22, color: const Color(0xFFFFF4DC));
          } else {
            fx.dust(e.x, sim.groundAt(e.x), 1.2);
          }
          app.sfx.play('knock', volume: 0.8);
        case Ev.levelUp:
          app.sfx.play('levelup', volume: 0.8);
          _mission(MissionKind.power, e.value.round());
        case Ev.streak:
          // the count stands at the top; no words over the fight for it (the owner's wish)
          break;
        case Ev.secondWind || Ev.rescue:
          _say(Shout.wind, e.type == Ev.rescue ? app.s.dogSaved : app.s.secondWind);
          if (e.type == Ev.rescue) app.sfx.oneOf('dog', 2, volume: 0.8);
          _pushedBack();
          app.sfx.play('upgrade_rate');
        case Ev.newBest:
          _say(Shout.best, app.s.newBest);
          app.sfx.play('pick', volume: 0.7);
        case Ev.mark:
          _say(Shout.treasure, app.s.roadMark(sim.loadout.mark(sim.marks - 1).$1), '+${brief(e.value.round())}');
          app.sfx.play('coins', volume: 0.8);
          app.buzz(2);
          coinPulse = 1;
        case Ev.stuck:
          if (_armOf(e.who).isBow && _stuck.length < 24) {
            _stuck.add(_Stuck(e.x, e.y, e.angle, _t, his: _isHis(e.who)));
          }
          fx.specks(e.x, e.y, 3, const Color(0xFFE2B47E), 70);
        case Ev.lap:
          _mission(MissionKind.bosses, 1);
          _enter(sim.era.id);
          _say(Shout.world, app.s.eraName(sim.era.id), sim.round > 1 ? app.s.round(sim.round) : app.s.tougher);
          app.sfx.play('explosion', volume: 0.9);
          app.sfx.play('levelup', volume: 0.9);
          app.buzz(3);
          _shake(9);
          // two phones have one time
          if (team == null) _slow = 0.7;
          if (daily == null && team == null) _spill = 1.7;
        case Ev.win when sim.duel:
          _timeUp();
        case Ev.win:
          _result = app.finishRunAfter(() {
            if (enemies[e.id]?.isBoss ?? false) _mission(MissionKind.bosses, 1);
          });
          app.sfx.play('explosion', volume: 0.9);
          app.sfx.play('win', volume: 0.9);
          app.buzz(3);
          _shake(9);
          _look(1.13, e.x - 60, sim.groundAt(e.x) + 40);
        case Ev.lose:
          if (live == null) _result = app.finishRunAfter(() {});
          app.sfx.play('gameover', volume: 0.8);
          app.buzz(3);
          _shake(6);
          _look(1.16, myX, sim.groundAt(myX) + 50);
      }
    }
    sim.events.clear();
    final d = daily;
    if (d != null && !ended && d.stars(sim.metres) > stars) {
      stars++;
      _say(Shout.treasure, app.s.starWon, app.s.metres(d.goals[stars - 1]));
      app.sfx.play('mission');
      app.buzz(3);
    }
  }

  /// What only the one feels who does it.
  static const _ofHand = {Ev.quiver, Ev.nock, Ev.shot, Ev.streak, Ev.combo};

  /// The friend's hands.
  void _hisHand(SimEvent e) {
    final p = _partner!;
    if (e.type == Ev.combo) return fx.ring(e.x, e.y, 10, 300, 0.45, const Color(0xFFFFC94A));
    if (e.type != Ev.shot) return;
    final soft = e.value == 3 ? 0.35 : 1.0;
    if (p.at.arm.isBow) {
      p.recoil.push(26 * soft);
      fx.release(e.x, e.y, e.angle);
      app.sfx.oneOf('bow_release', 3, volume: 0.35 * math.sqrt(soft));
    } else {
      p.recoil.push(190 * soft);
      p.rise.push(4.6 * soft);
      fx.muzzle(e.x, e.y, e.angle);
      p.flash = (p.flash + 0.618) % 1;
      app.sfx.oneOf('musket_shot', 2, volume: 0.35 * math.sqrt(soft));
    }
  }

  /// The old world fades into the new one, as soon as its pictures are there.
  static double _began(Sim sim) => sim.slid + sim.time * (sim.oldGround ? -walkSpeed : groundRun(sim.back));

  void _enter(int era) {
    final pics = Art.world(era);
    if (!art.hasAll(pics)) {
      art.need(pics).then((_) => sim.era.id == era ? _enter(era) : null, onError: (Object _) {});
      return;
    }
    _left = scenery;
    _leftAt = _progress;
    scenery = Scenery(art, era, from: _began(sim));
    _fade = 0;
    _nextWorld();
  }

  /// The clock of a duel has run out and he still stands. Whoever is left on the
  /// road is gone in a cloud of dust.
  /// The wind that pushes all enemies back, so that nobody jumps to another place.
  void _pushedBack() {
    for (final foe in sim.foes) {
      final f = _feel[foe.uid], x = f?.x;
      if (x != null) f!.away += x - foe.x;
    }
    fx.wind(sim.groundAt(heroX));
    app.buzz(3);
    _shake(5);
  }

  void _timeUp() {
    for (final f in sim.foes) {
      fx.dust(f.x, sim.enemyBase(f) + f.def.h * 0.3, 1);
    }
    sim.foes.clear();
    sim.shots.clear();
    final l = live;
    _say(Shout.best, l != null && l.left ? (l.now.lineup!.rivals.length > 1 ? app.s.allLeft : app.s.mateLeft(nameOf(l.now.lineup!.rivals.first))) : app.s.timeUp);
    app.buzz(3);
    _shake(3);
    l == null ? _decide() : app.sfx.play('knock', volume: 0.8);
  }

  /// Both are through: now it is known who has won.
  void _decide() {
    _result = app.finishRunAfter(() {});
    // whoever fell has heard it already
    if (sim.phase == Phase.won || live != null && duel!.lead > 0) app.sfx.play(duel!.lead >= 0 ? 'win' : 'gameover', volume: 0.85);
  }

  /// How far a hit throws his body over: whoever is light far, a heavy one hardly at all. The rules push him by the same [Weight].
  static double _sways(Enemy e) => switch (e.def.weight) { Weight.light => 1.2, Weight.mid => 1, Weight.heavy => 0.7, Weight.boss => 0 } * 60 / math.max(60, e.def.h) + (e.def.isBoss ? 0.35 : 0);

  void _hit(SimEvent e, {bool his = false}) {
    if (e.id == 'rock') {
      fx.stones(e.x, e.y, 5);
      if (_armOf(e.who).isBow) fx.glance(e.x - 8, e.y, 0.2);
      return;
    }
    final foe = e.foe;
    if (e.id == 'strike' && foe != null) {
      // many at once: one number for each that grows, and not a rattle of sounds
      final (x, y) = _rainOn(foe, e.who) ?? (e.x, e.y);
      fx.hit(x, y, crit: true);
      fx.headTag(foe.uid, e.value, e.x, sim.enemyBase(foe) + foe.def.h + 30, 1);
      _feel.putIfAbsent(foe.uid, _Feel.new).knock(3.4 * _sways(foe));
      if (_t - _struckAt > 0.06) app.sfx.play('hit', volume: 0.7);
      _struckAt = _t;
      return;
    }
    final (hx, hy) = _meets(e);
    if (e.head && foe != null) {
      final (sx, sy) = _onHead(foe, hx, hy);
      _headshot(e, foe, sx, sy, his: his);
    } else {
      fx.hit(hx, hy, crit: e.crit);
      app.sfx.play('hit', volume: 0.4);
    }
    if (foe != null) _feel.putIfAbsent(foe.uid, _Feel.new).knock((e.head ? 5.2 : (e.crit ? 3.4 : 2.0)) * _sways(foe));
    if (e.id == 'falcon' || e.id == 'hound') {
      app.buzz(1);
      return;
    }
    // damage is shown ten times as large, here as on every page
    if (e.crit && !e.head) fx.word('${brief((e.value * 10).round())}!', e.x, e.y + 16, size: his ? 16 : 21, color: his ? _hisColor : const Color(0xFFFF8A3D));
    // a shot that jumps on or a shell of quills keeps no arrow
    if (_armOf(e.who).bounce == 0) _stickIn(e);
    if (_armOf(e.who).sticky > 0) fx.specks(e.x, e.y, 5, const Color(0xFFF0A93A), 90);
    if (his) return;
    if (e.head) _mission(MissionKind.headshots, 1);
    if (sim.streak > 0) _mission(MissionKind.streak, sim.streak);
  }

  /// A shot may touch a paw or the chest a moment before the head it counts for. The star belongs on the head, as it is painted now.
  (double, double) _onHead(Enemy foe, double x, double y) {
    final (hx, hy) = drawnHead(foe);
    final far = math.sqrt((x - hx) * (x - hx) + (y - hy) * (y - hy)), r = foe.def.headR + (y > hy ? foe.def.crown : 0);
    return far <= r ? (x, y) : (hx + (x - hx) / far * r, hy + (y - hy) / far * r);
  }

  /// The best thing he can do has to feel like it: a star on the head, the number over it, a crack that
  /// gets heavier with every one in a row, and a knock in his hand. That of a friend is seen and heard, no more.
  void _headshot(SimEvent e, Enemy foe, double x, double y, {required bool his}) {
    final by = sim.fighters[e.who], row = math.max(1, by.streak), kill = foe.dead;
    fx.headshot(x, y, e.angle, r: foe.def.headR, row: row, kill: kill);
    app.sfx.play(row >= 5 ? 'head3' : (row >= 2 ? 'head2' : 'head1'), volume: his ? 0.3 : 0.85);
    if (his) return;
    fx.headTag(foe.uid, e.value, e.x, math.max(e.y + foe.def.headR, sim.enemyBase(foe) + foe.def.h) + 40, row);
    _punch.push(kill ? 1.5 : 0.7);
    _punchAt = Offset(sx(e.x), sy(e.y));
    if (kill) _shake(1.5);
    // not a rattle when many shots land at once
    if (_t - _knockAt < 0.09 && !kill) return;
    _knockAt = _t;
    app.buzz(kill ? 3 : 2);
  }

  /// Where the arrow of this hit meets the painted body: he is hit by the rules at the edge of a box around him.
  (double, double) _meets(SimEvent e) {
    final f = e.foe;
    if (!_armOf(e.who).isBow || f == null || e.id != f.def.id) return (e.x, e.y);
    final base = sim.enemyBase(f), p = Outline.of(f.def).meets(e.x - f.x, e.y - base, e.angle);
    return p == null ? (e.x, e.y) : (f.x + p.$1, base + p.$2);
  }

  void _stickIn(SimEvent e) {
    final f = e.foe;
    // one that flies on through him, or to the next one, does not stay in him
    if (!_armOf(e.who).isBow || f == null || sim.shots.any((s) => s.n == e.n && s.who == e.who && !s.gone)) return;
    final x = e.x - f.x, y = e.y - sim.enemyBase(f), p = Outline.of(f.def).meets(x, y, e.angle);
    // between his legs or over his back: it finds no hold
    if (p == null) return fx.glance(e.x, e.y, e.angle);
    final list = _inFoe.putIfAbsent(f.uid, () => []);
    if (list.length > 3) list.removeAt(0);
    list.add(_Stuck(p.$1, p.$2, e.angle, _t, dx: p.$1 - x, dy: p.$2 - y, speed: _armOf(e.who).speed, his: _isHis(e.who)));
  }

  void _fall(SimEvent e) {
    final f = e.foe!;
    final high = f.def.flies || f.alt > 0 ? math.max(0.0, e.y - sim.groundAt(e.x)) : 0.0;
    _bodies.add(_Body(Fall(f.def, head: e.head, seed: f.seed, step: f.step, high: high), f.x, _inFoe.remove(f.uid) ?? const [], uid: f.uid, lift: _feel[f.uid]?.lift ?? 0, broken: f.shield <= 0 && f.maxShield > 0)..push = f.def.isBoss ? 0 : (e.head ? 130 : 70));
    final sling = _feel[f.uid]?.sling;
    if (sling != null && Sling.loaded(f) > 0) {
      final at = sling.at(f.def);
      fx.drop(f.x + at.dx, e.y - at.dy, stoneW * 0.9 * Sling.loaded(f));
    }
    _feel.remove(f.uid);
    if (f.def.machine) {
      fx.crumbs(f.x, e.y + f.def.h * 0.5);
      fx.specks(f.x, e.y + f.def.h * 0.5, f.def.isBoss ? 24 : 9, Machines.sky, 170);
    } else if (f.def.flies) {
      fx.feathers(f.x, e.y + f.def.h * 0.5, 9);
    }
    // a stone man goes to pieces, and some of the pieces walk on
    if (_bodies.last.fall.kind == FallKind.pieces) fx.stones(f.x, e.y + f.def.h * 0.5, f.def.scale > 1 ? 18 : 9);
    // whoever falls apart leaves the arrows that sat in him to the sand
    if (_bodies.last.fall.kind == FallKind.pieces || f.def.id == 'golem') {
      final base = sim.enemyBase(f);
      for (final s in _bodies.last.arrows) {
        fx.glance(f.x + s.x, base + s.y, s.angle);
      }
    }
    if (_bodies.length > 30) _bodies.removeAt(0);
  }

  void _moveFlights(double dt) {
    if (sim.phase == Phase.choosing || sim.phase == Phase.countdown || sim.freeze > 0) return;
    for (final f in _flights) {
      f.t += dt;
      if (f.at == null && f.t >= f.time) f.at = _middle(f.foe);
    }
    _flights.removeWhere((f) => f.t > f.gone);
  }

  /// The dogs of the hunter. When the run is over they come back to him.
  void _moveDogs(double dt) {
    final all = sim.hounds;
    while (_dogs.length < all.length) {
      _dogs.add(Saluki(_creature('hound'), all[_dogs.length]));
    }
    for (final d in _dogs) {
      final h = d.at;
      if (ended && h.does != Dog.beside) {
        h
          ..does = h.x == h.place ? Dog.beside : Dog.home
          ..x += (h.place - h.x).clamp(-houndHome * dt, houndHome * dt);
      } else if (sim.phase == Phase.lost && h.x > h.place - 58) {
        // he falls on his back: the dog steps out of the way
        h.x -= 120 * dt;
      } else if (h.does != Dog.beside && (sim.phase != Phase.running || sim.freeze > 0)) {
        continue;
      }
      d.move(dt, _moved);
    }
  }

  void _drawDog(Canvas c, Saluki d) {
    final x = d.x, here = sim.groundAt(x), size = 1 + 0.08 * sim.power(Power.claw) + 0.02 * sim.loadout.training;
    final (ahead, high, up) = d.jump;
    if (x < -_ox - 60) return;
    _shadow(c, x + ahead, 50 * size, 0.24 * (1 - high / 130));
    c.save();
    c.translate(sx(x) + ahead, sy(here) + 2 - high);
    c.rotate(-up);
    d.draw(c, rise: (dx) => sim.groundAt(x + dx) - here, slope: -(sim.groundAt(x + 16) - sim.groundAt(x - 16)) / 32, size: size);
    c.restore();
  }

  (double, double) _middle(Enemy e) => (e.x, sim.enemyBase(e) + e.def.h * 0.6);

  void _moveBodies(double dt) {
    if (sim.freeze > 0 && sim.phase == Phase.running) return;
    for (final b in _bodies) {
      b.t += dt;
      b.x += _moved + b.push * dt;
      b.push *= math.exp(-6 * dt);
      if (b.up > 0) {
        b.up = math.max(0, b.up - (60 + b.t * 520) * dt);
        if (b.up == 0) {
          fx.dust(b.x, sim.groundAt(b.x), 0.4 + b.def.h / 200);
          if (b.def.flies && !b.def.machine) fx.feathers(b.x, sim.groundAt(b.x) + 10, 4);
          app.sfx.play('land', volume: 0.35);
        }
      }
      final knocks = b.fall.knocks;
      while (b.knocks < knocks.length && b.t >= knocks[b.knocks].$1) {
        _knock(b, knocks[b.knocks++].$2);
      }
    }
    _bodies.removeWhere((b) => b.t > b.lies + _Body.sinks || b.x > stageW + b.def.h + 40);
    if (_spill <= 0 || sim.phase != Phase.running) return;
    _spill -= dt;
    _pourCoins(dt);
  }

  /// A part of him meets the sand.
  void _knock(_Body b, double power) {
    final d = b.def, boss = d.isBoss;
    // on his knees first, and then his whole length
    final x = b.x + switch (b.fall.kind) { FallKind.back => 0.4 * d.h, FallKind.front when b.knocks > 1 => -0.45 * d.h, _ => 0.0 }, g = sim.groundAt(x);
    fx.dust(x, g, power * math.min(1.4, 0.4 + d.h / 130));
    if (!boss) {
      if (power >= 0.6) app.sfx.play('land', volume: 0.3);
      return;
    }
    _shake(power * 4);
    app.sfx.play('knock', volume: 0.4 + 0.2 * power);
    if (power < 1.8) return;
    if (d.id == 'golem' || d.id == 'volcano') fx.crumble(x, g);
    fx.dust(x + 50, g, 1.8);
    app.buzz(3);
  }

  /// Coins roll out of the beaten boss.
  void _pourCoins(double dt) {
    _pour -= dt;
    if (_pour > 0) return;
    _pour = 0.16;
    for (final b in _bodies.where((b) => b.def.isBoss && b.t > 0.4 && b.x < stageW)) {
      fx.coins(b.x + 40, sim.groundAt(b.x) + 40, 5);
      app.sfx.play('coin', volume: 0.35);
    }
  }

  void _afterEnd(double dt) {
    if (_endT == 0) {
      // nothing hangs in the air when time stops for a boulder
      for (final r in sim.rocks) {
        fx.stones(r.x, r.y, 8);
      }
      sim.rocks.clear();
    }
    // against a friend who still plays, nobody cheers yet
    _endT = waitsForHim ? math.min(_endT + dt, sim.phase == Phase.won ? 0.4 : 1.7) : _endT + dt;
    if (_endT > 1.9) _look(1);
    if (sim.phase == Phase.won && _endT > 0.5 && _endT < 2.2) _pourCoins(dt);
    if (!_reported && _result != null && _endT > (sim.phase == Phase.won ? 3.0 : 2.3)) {
      _reported = true;
      onEnd(_result!);
    }
  }

  // ---- drawing ----

  @override
  void render(Canvas canvas) {
    final c = canvas;
    final jolt = calm ? 0.0 : 11 * _tremble * _tremble, push = calm ? 0.0 : _camera.at;
    final dx = -push + jolt * (0.6 * math.sin(_t * 67) + 0.4 * math.sin(_t * 109 + 2)), dy = 0.35 * push + jolt * 0.7 * (0.6 * math.sin(_t * 83 + 1) + 0.4 * math.sin(_t * 121));
    c.save();
    c.translate(dx, dy);
    if (_zoom > 1.0005) {
      c.translate(_zoomAt.dx, _zoomAt.dy);
      c.scale(_zoom);
      c.translate(-_zoomAt.dx, -_zoomAt.dy);
    }
    if (!calm && _punch.at > 0.0005) {
      c.translate(_punchAt.dx, _punchAt.dy);
      c.scale(1 + _punch.at);
      c.translate(-_punchAt.dx, -_punchAt.dy);
    }
    c.save();
    // a little larger than the view, so shaking never shows an edge
    final edge = 1 + 2.4 * math.max(dx.abs() / w, dy.abs() / h);
    c.translate(w / 2, h / 2);
    c.scale(edge);
    c.translate(-w / 2, -h / 2);
    _drawWorld(c, _left ?? scenery);
    if (_left != null) {
      c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, smooth(_fade)));
      _drawWorld(c, scenery);
      c.restore();
    }
    c.restore();

    _drawFlags(c);
    _drawPosts(c);
    _prints.draw(c, sx, (x) => sy(sim.groundAt(x)));
    for (final b in _bodies) {
      _drawBody(c, b);
    }
    for (final s in _stuck) {
      _pinned(c, s, sx(s.x), sy(s.y));
    }
    for (final n in sim.traps) {
      _drawTrap(c, n);
    }
    for (final k in sim.chests) {
      _drawChest(c, k);
    }
    _drawShow(c, behind: true);
    final foes = [...sim.foes]..sort((a, b) => b.x.compareTo(a.x));
    for (final e in foes) {
      _drawFoe(c, e);
      _drawSender(c, e);
    }
    _drawJars(c);
    _drawThief(c);
    for (final d in _dogs) {
      if (d.at.leap <= 0) _drawDog(c, d);
    }
    _drawRival(c);
    fx.renderUnder(c, sx, sy);
    final aims = !ended && app.profile.aimLine && team?.outside != true;
    if (aims && team == null) _drawAimLine(c);
    _drawPartner(c);
    // the friend in front of him must not hide where he aims
    if (aims && team != null) _drawAimLine(c);
    _drawHero(c);
    // in its jump for a stone it is in front of him
    for (final d in _dogs) {
      if (d.at.leap > 0) _drawDog(c, d);
    }
    // his own lie over those of the friend
    if (team != null) {
      for (final s in sim.shots) {
        if (_isHis(s.who)) _drawShot(c, s);
      }
    }
    for (final s in sim.shots) {
      if (!_isHis(s.who)) _drawShot(c, s);
    }
    for (final l in _partner?.late ?? const <_Late>[]) {
      final k = l.t / _Late.time, a = Offset(sx(l.x), sy(l.y)), b = Offset(sx(l.tx), sy(l.ty)), from = Offset.lerp(a, b, smooth(k * 1.4 - 0.4))!, to = Offset.lerp(a, b, math.min(1, k * 1.6))!;
      c.drawLine(from, to, Paint()..strokeWidth = 3.4..strokeCap = StrokeCap.round..color = _hisColor.withValues(alpha: 0.6 * (1 - k)));
    }
    for (final r in sim.rocks) {
      if (r.light) {
        _machines.ball(c, sx(r.x), sy(r.y), 1, -r.t * 5);
        continue;
      }
      _boulder(c, sx(r.x), sy(r.y), r.small ? stoneW / spriteSize['fx_boulder']!.$1 : 1, -r.t * (r.small ? 9 : 5));
    }
    for (final f in _flights) {
      _drawFlight(c, f);
    }
    _drawShow(c);
    // the counter keeps its place while the camera moves
    fx.render(c, sx, sy, _zoomAt + (counter - Offset(dx, dy) - _zoomAt) / _zoom, w);
    if (!light) (_left != null && _fade < 0.5 ? _left! : scenery).inFront(c, w, h, sim.slid, alpha: _left == null ? 1 : (2 * _fade - 1).abs());
    if (_left != null && _fade < 0.5) {
      _left!.air.near(c, w, h, baseY, _t, 1 - 2 * _fade, light: light);
    } else {
      scenery.air.near(c, w, h, baseY, _t, _left != null ? sim.progress * (2 * _fade - 1) : (sim.phase == Phase.won ? 1 : sim.progress), light: light);
    }
    _drawLights(c);
    _drawNames(c);
    if (live != null) {
      _drawNears(c);
      _drawToHim(c);
      _drawGiven(c);
    }
    c.restore();
    _drawDanger(c);
    if (lesson) _drawLesson(c);
  }

  void _drawWorld(Canvas c, Scenery s) {
    // the rain in the mountains hides the sun, and the mist of Dhofar half of it
    s.behind(c, w, h, baseY, sim.slid, _t, sun: s.air.world == 2 ? 1 - 0.75 * smooth(((s == _left ? _leftAt : sim.progress) - 0.3) / 0.25) : (s.air.world == 4 ? 0.7 : 1));
    s.ground(c, w, h, baseY, sim.slid, _ox);
  }

  void _image(Canvas c, String name, Rect to, {double alpha = 1}) {
    final img = art[name];
    c.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      to,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, alpha),
    );
  }

  /// A picture around the point (0, 0), [size] times its own size.
  void _middleOf(Canvas c, String name, double size, {double alpha = 1}) {
    final (iw, ih) = spriteSize[name]!;
    _image(c, name, Rect.fromCenter(center: Offset.zero, width: iw * size, height: ih * size), alpha: alpha);
  }

  /// The dark place under somebody, and his soft shadow. The sun stands low behind the road, so it falls toward us and away from
  /// the sun, and grows longer toward the evening.
  void _shadow(Canvas c, double x, double width, [double alpha = 0.26]) {
    final at = Offset(sx(x), sy(sim.groundAt(x)) + 2);
    final (way, dark) = shade(at.dx);
    final long = math.min(54.0, 14 + width * (0.3 + 0.3 * day));
    c
      ..save()
      ..translate(at.dx, at.dy)
      ..skew(way * (0.9 + 1.3 * day), 0);
    // darkest at his feet
    scenery.air.spot(c, 0, long * 0.24, width * 0.5, long * 0.56, _ink.withValues(alpha: math.min(1, alpha * 1.6 * dark)));
    c.restore();
    c.drawOval(Rect.fromCenter(center: at, width: width, height: width * 0.16), Paint()..color = _ink.withValues(alpha: alpha));
  }

  /// Where a shadow at [x] on the screen falls. While one world becomes the next it turns slowly from the old sun to the new one.
  (double, double) shade(double x) {
    final (way, dark) = scenery.shade(x);
    final left = _left;
    if (left == null) return (way, dark);
    final (oldWay, oldDark) = left.shade(x);
    final k = smooth(_fade);
    return (oldWay + (way - oldWay) * k, oldDark + (dark - oldDark) * k);
  }

  /// How far the day has gone, from 0 to 1. The old world leaves in its evening.
  double get day => _left != null ? _leftAt + (sim.progress - _leftAt) * smooth(_fade) : (sim.phase == Phase.won ? 1 : sim.progress);

  void _arrow(Canvas c, double x, double y, double angle, {double sink = 1, double alpha = 1}) {
    final (aw, ah) = spriteSize['fx_arrow']!;
    final img = art['fx_arrow'];
    c.save();
    c.translate(x, y);
    c.rotate(-angle);
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width * sink, img.height.toDouble()), Rect.fromLTWH(-aw * 0.8 * sink, -ah * 0.4, aw * 0.8 * sink, ah * 0.8), Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(0, 0, 0, alpha));
    c.restore();
  }

  /// An arrow in the sand or in an enemy, whose place on the screen is ([x], [y]).
  void _pinned(Canvas c, _Stuck s, double x, double y) {
    final (away, seen, angle) = s.at(_t);
    _arrow(c, x - s.dx * away, y + s.dy * away, angle, sink: seen, alpha: s.his ? 0.5 : 1);
  }

  void _boulder(Canvas c, double x, double y, double size, double turn) {
    c.save();
    c.translate(x, y);
    c.rotate(turn);
    _middleOf(c, 'fx_boulder', size);
    c.restore();
  }

  static const _fire = Color(0xFFFFB24A);

  /// Two on one road shoot at the same enemies, and with the same arrows nobody knew any more which ones were his own (the owner, 1 January
  /// 2027). So everything of the friend is of this colour and pale, and what is his own is golden and strong.
  static const _hisColor = Color(0xFF7FF0DC), _myColor = Color(0xFFFFD04A);
  bool _isHis(int who) => team != null && who != sim.seat;

  void _drawShot(Canvas c, Shot s) {
    final by = sim.fighters[s.who], bow = by.arm.isBow, a = math.atan2(s.vy, s.vx), k = bow ? 1.0 : (by.arm.pellets > 1 ? 0.6 : 1.0);
    final len = bow ? 104.0 : 130.0 * k, his = _isHis(s.who), mine = team != null && !his, half = (bow ? 2.6 : 3.1 * k) * (s.hammer ? 2 : 1) * (mine ? 1.45 : 1);
    // a tail that gets thinner, never longer than the way flown
    final (mx, my) = sim.muzzle(by.aim, by);
    var x = s.x, y = s.y;
    if (_partner?.seen[s.n] case final since? when s.who != sim.seat) {
      // it was on its way before this phone heard of it: it leaves his bow, and has caught up in a moment
      final on = smooth((_t - since) / 0.18);
      x = mx + (x - mx) * on;
      y = my + (y - my) * on;
    }
    c.save();
    c.translate(sx(x), sy(y));
    c.rotate(-a);
    if (s.hammer) c.scale(1.45);
    final flown = math.min(len, math.sqrt((x - mx) * (x - mx) + (y - my) * (y - my)));
    final from = bow ? -30.0 : -2.0;
    if (s.light) {
      _machines.tail(c, math.min(230, math.sqrt((x - mx) * (x - mx) + (y - my) * (y - my))));
    } else if (flown > 6 - from) {
      final tail = Path()
        ..moveTo(from, -half)
        ..lineTo(-flown, 0)
        ..lineTo(from, half)
        ..close();
      c.drawPath(
        tail,
        Paint()
          ..blendMode = bow || team != null ? BlendMode.srcOver : BlendMode.plus
          ..shader = Gradient.linear(Offset(-flown, 0), Offset(from, 0), [his ? _hisColor.withValues(alpha: 0) : const Color(0x00FFFFFF), his ? _hisColor.withValues(alpha: 0.6) : mine ? _myColor.withValues(alpha: 0.95) : s.hammer ? const Color(0xE6FFC94A) : bow ? const Color(0xB3FFF6DC) : const Color(0xE6FFC05A)]),
      );
    }
    if (bow) {
      _arrow(c, 0, 0, 0, alpha: his ? 0.5 : 1);
    } else {
      scenery.air.spot(c, -3, 0, 17 * k, 11 * k, (his ? _hisColor : _fire).withValues(alpha: his ? 0.45 : 0.75), blend: BlendMode.plus);
      final (bw, bh) = spriteSize['fx_ball']!;
      _image(c, 'fx_ball', Rect.fromLTWH(-bw * 0.8 * k, -bh * 0.4 * k, bw * 0.8 * k, bh * 0.8 * k), alpha: his ? 0.55 : 1);
    }
    c.restore();
  }

  /// How his whole painting is turned about the point between his feet, and how wide and tall it is drawn.
  (double, double, double) _bearing(Enemy e) {
    final feel = _feel[e.uid], lean = feel?.lean.at ?? 0;
    final turn = (_creature(e.def.id) is Golem ? 0 : Creature.rock(e, feel?.walk) + 0.05 * e.lifting + (feel == null ? 0 : feel.rockLeft - feel.stumble + feel.tugs(_t, e))) + 0.62 * lean, press = Sim.press(e) + (feel?.pressLeft ?? 0);
    return (turn, 1 - 0.9 * lean + 0.6 * press, 1 + 0.55 * lean - press);
  }

  /// Where the middle of his head is drawn, on the stage like [Sim.headOf]. Both have to be the same place (`test/heads_test.dart`).
  (double, double) drawnHead(Enemy e) {
    final (turn, wide, tall) = _bearing(e);
    final d = e.def, feel = _feel[e.uid], walk = feel?.walk, ex = e.x + (feel?.away ?? 0);
    final up = sim.enemyBase(e) - sim.groundAt(e.x) + (walk != null && walk.free ? walk.bob - Sim.stepLift(e) : 0) - (d.flies ? 0 : 2);
    final x = (d.head.$1 - 0.5) * d.w * wide, y = (d.head.$2 - 1) * d.h * tall, co = math.cos(turn), si = math.sin(turn);
    return (ex + x * co - y * si, sim.groundAt(ex) + up - (x * si + y * co));
  }

  void _drawFoe(Canvas c, Enemy e) {
    final d = e.def, feel = _feel[e.uid], ex = e.x + (feel?.away ?? 0), walk = feel?.walk;
    // whoever takes his own steps also goes up and down with them
    final up = sim.enemyBase(e) - sim.groundAt(e.x) + (walk != null && walk.free ? walk.bob - Sim.stepLift(e) : 0), base = sim.groundAt(ex) + up;
    final deep = e.deep, ground = sy(sim.groundAt(ex));
    // an image of light throws no shadow: that is how he tells them apart
    if (deep < 1 && !e.fake) _shadow(c, ex, d.w * (d.flies ? 0.5 : 0.8) * (1 - (up / 400).clamp(0, 0.6)), (d.flies ? 0.18 : 0.28) * (1 - deep));
    if (deep > 0) {
      c.save();
      c.translate(sx(ex), ground);
      final heap = d.h * (d.isBoss ? 0.2 : 0.34) * smooth(deep * 2);
      scenery.mound(c, d.w * (0.62 + 0.03 * math.sin(e.step * 17)), heap * (1 + 0.07 * math.sin(e.step * 23)));
      c.restore();
      if (deep >= 1) return;
    }
    if (_fast(e)) _hurry(c, e, sx(ex), sy(base));
    final out = feel?.out ?? 1;
    c.save();
    // under the sand nothing of him is seen
    if (deep > 0) c.clipRect(Rect.fromLTRB(0, 0, w, ground + 3));
    c.translate(sx(ex), sy(base) + (d.flies ? 0 : 2));
    final body = _asNow(d, broken: e.shield <= 0 && e.maxShield > 0);
    // the sand giant moves his own arms and legs, and holds his boulder himself
    if (body is Golem) {
      body
        ..lift = sim.phase == Phase.running ? feel?.lift ?? 0 : 0
        ..threw = feel?.threw ?? 9
        ..rage = feel?.rage ?? 9;
    }
    // when the others have won the road he turns round and runs
    final flees = sim.phase == Phase.won && !sim.duel ? math.cos(math.pi * smooth(_endT / 0.22)) : 1.0;
    if (out < 1) {
      // in a small arc from the height of the boxes down to the ground
      c.translate(0, -(1 - out) * (1 + 1.6 * out) * 42);
      c.rotate(0.5 * math.sin(math.pi * out) * (1 - 2 * out));
      c.scale(0.42 + 0.58 * smooth(out * 1.25));
    }
    if (flees < 1) c.scale(flees.abs() < 0.12 ? 0.12 * (flees < 0 ? -1 : 1) : flees, 1);
    final (turn, wide, tall) = _bearing(e);
    c.rotate(turn);
    c.scale(wide, tall);
    if (walk != null) _pose(e, walk, up, ex, turn, wide, tall, flees < 0 ? -1 : 1, body.rig);
    final boulder = (d.id == 'chief' || d.id == 'volcano') && sim.phase == Phase.running ? _boulderOf(e) : null;
    if (boulder != null) _boulder(c, boulder.$1, boulder.$2, boulder.$3, 0);
    final sling = feel?.sling;
    if (sling != null && !sling.near) sling.draw(c, e, _boulder);
    if (d.trick == Trick.mane) {
      final k = smooth(feel?.mane ?? 0), flash = (e.flash / hitFlash).clamp(0.0, 1.0), tint = e.sticky > 0 ? _resinTint : (e.angry ? _strongTint : null);
      if (k < 1) body.draw(c, e.step, e.seed, flash: flash, tint: tint, posed: walk != null);
      // the same lion with his mane shut lies exactly over it
      if (k > 0) {
        final shut = _creatures.putIfAbsent('lion_shut', () => Creature(d, art['en_lion_shut']));
        if (walk != null) _pose(e, walk, up, ex, turn, wide, tall, flees < 0 ? -1 : 1, shut.rig);
        shut.draw(c, e.step, e.seed, flash: k < 1 ? 0 : flash, alpha: k, tint: tint, posed: walk != null);
      }
    } else if (e.rolled) {
      // it rolls over the ground, one turn for every length of its rim
      final (bw, bh) = spriteSize['en_porcupine_ball']!;
      c.save();
      c.translate(0, -bh / 2);
      c.rotate(e.x / (bh / 2));
      _image(c, 'en_porcupine_ball', Rect.fromCenter(center: Offset.zero, width: bw, height: bh));
      c.restore();
    } else {
      if (e.loaded) {
        // the small one hangs in its claws
        c.save();
        c.translate(0, sim.enemyBase(e) - sim.hangs(e));
        c.rotate(0.10 * math.sin(e.step * 3.7));
        _creature('fennec').draw(c, e.step * 0.7, e.seed, tint: e.strong ? _strongTint : null);
        c.restore();
      }
      body.draw(c, e.step, e.seed,
          posed: walk != null, flash: (e.flash / hitFlash).clamp(0, 1), alpha: e.fake ? Machines.imageAlpha(_t, e.of + e.x * 0.01) : 1, tint: e.fake ? Machines.imageTint : (e.sticky > 0 ? _resinTint : (e.strong || e.angry ? _strongTint : null)));
      if (d.trick == Trick.carry) _machines.rotors(c, d, _t);
      if (d.trick == Trick.mend) _machines.lamp(c, d, e.mending, _t);
      if (d.trick == Trick.refill) _machines.shield(c, d, (e.shield / e.maxShield).clamp(0, 1), feel?.shield.at ?? 0, _t);
    }
    if (sling != null && sling.near) sling.draw(c, e, _boulder);
    if (e.shield > 0 && d.buckler) _shield(c, d, turn: 0.05 * math.sin(e.step * 5), push: _feel[e.uid]?.shield.at ?? 0);
    for (final s in _inFoe[e.uid] ?? const <_Stuck>[]) {
      final (x, y) = body is Golem ? (s.x, -s.y) : body.sway(e.step, e.seed, s.x, -s.y);
      _pinned(c, s, x, y);
    }
    if (e.sting > 0) _thorns(c, e);
    if (e.net > 0 && !e.hound) _net(c, e);
    c.restore();
    if (e.mending > 0 && sim.phase == Phase.running) {
      final to = sim.mends(e);
      if (to != null) _machines.beam(c, Offset(sx(ex) + (0.195 - 0.5) * d.w, sy(base) + (0.185 - 1) * d.h), Offset(sx(to.x), sy(sim.enemyBase(to) + to.def.h * 0.55)), smooth(e.mending * 4), _t);
    }
    if ((e.dizzy > 0 || e.hound && e.net > 0 && !bitten(e)) && !ended) {
      final (hx, hy) = sim.headOf(e);
      _stars(c, sx(hx + ex - e.x), sy(hy) - e.def.headR - 3, math.max(17, e.def.headR * 1.3));
    }
    if (e.gathering > 0 && sim.phase == Phase.running) {
      final (lx, ly) = sim.lightAt(e);
      _machines.gather(c, sx(lx), sy(ly), e.gathering, _t);
    }
    // the sling turns above his head, and the marks stand over it
    final top = d.h + (sling == null ? 0 : 20);
    if (e.marked > 0 && !ended) _target(c, sx(ex), sy(base) - top - (d.isBoss ? 26 : (e.hp < e.maxHp ? 24 : 15)), math.min(1, e.marked * 3));
    if (sim.loadout.hero == tracker && !sim.duel && !e.known && !e.fake && e.x < stageW - 10 && !ended) {
      // the tracker has read its tracks: the next hit is the strong one
      _footprint(c, sx(ex), sy(base) - top - (d.isBoss ? 24 : 13) + 1.5 * math.sin(_t * 4 + e.seed * 6));
    }
    if (!d.isBoss && !e.fake && e.hp < e.maxHp) _bar(c, sx(ex), sy(base) - top - (d.id == 'ibex' ? 6 : 9), math.max(30, d.w * 0.5), e.hp / e.maxHp, _feel[e.uid]?.bar ?? 0);
  }

  /// Puts his feet where they belong: on the ground, also on a slope, or hanging
  /// when he is in the air.
  void _pose(Enemy e, Walk walk, double up, double ex, double turn, double wide, double tall, double way, [Rig? other]) {
    final rig = other ?? walk.rig, d = e.def, here = sim.groundAt(ex), n = rig.legs.length;
    var under = up;
    if (e.deep > 0) under += e.deep * d.h * 1.02;
    // still falling from the claws of a lantern
    if (e.alt > 0) under -= e.alt;
    final feet = [for (var i = 0; i < n; i++) walk.foot(i)];
    final k = _Feel.reachOf(e) + (_feel[e.uid]?.reachLeft ?? 0);
    if (d.trick == Trick.pounce && k > 0.01) {
      // in the leap the front legs reach out and the hind legs stay behind
      if (e.rush > 0 && !e.warning) under -= pounceLeap * 4 * (e.rush / pounceRun) * (1 - e.rush / pounceRun);
      for (var i = 0; i < n; i++) {
        final long = rig.thigh[i] + rig.shin[i];
        final (x, y, a) = feet[i];
        feet[i] = (x * (1 - k) + (rig.legs[i].front ? -0.62 : 0.55) * long * k, y * (1 - k) + (rig.legs[i].front ? 0.34 : 0.12) * long * k, a * (1 - k) - 0.6 * k);
      }
    } else if (e.warning && d.charges && n > 1) {
      // before the charge it scrapes the sand with one foot
      final t = (e.rush * 2.6) % 1, long = rig.thigh[1] + rig.shin[1], back = t < 0.55 ? 1 - t / 0.55 : smooth((t - 0.55) / 0.45);
      feet[1] = ((0.22 - 0.44 * back) * long, t < 0.55 ? 0 : 0.16 * long * math.sin(math.pi * (t - 0.55) / 0.45), 0.2);
    }
    rig.pose(feet, under: under, rise: (x) => sim.groundAt(ex + way * x) - here, turn: turn, wide: wide, tall: tall);
  }

  /// Over somebody his falcon, net or dog has marked: his shots hurt it more.
  void _target(Canvas c, double x, double y, double alpha) {
    final at = Offset(x, y), r = 7.5 + 0.8 * math.sin(_t * 7);
    Paint ring(Color color, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = color.withValues(alpha: alpha);
    c.drawCircle(at, r, ring(_ink, 5));
    c.drawCircle(at, r, ring(const Color(0xFFFFC94A), 2.4));
    c.drawCircle(at, 3.4, Paint()..color = _ink.withValues(alpha: alpha));
    c.drawCircle(at, 2.2, Paint()..color = const Color(0xFFE5432B).withValues(alpha: alpha));
  }

  /// A golden footprint: sole and heel.
  void _footprint(Canvas c, double x, double y) {
    c.save();
    c.translate(x, y);
    c.rotate(0.35);
    for (final (grow, color) in const [(1.9, _ink), (0.0, Color(0xFFFFC94A))]) {
      final p = Paint()..color = color;
      c.drawOval(Rect.fromLTRB(-3.6, -8, 3.6, 2.4).inflate(grow), p);
      c.drawOval(Rect.fromLTRB(-2.7, 4, 2.7, 8.6).inflate(grow), p);
    }
    c.restore();
  }

  static const _resinTint = ColorFilter.mode(Color(0x70F2A62C), BlendMode.srcATop);

  /// Somebody holds a flag up on the road, and this one hurries behind it.
  bool _fast(Enemy e) => !e.def.isBoss && e.def.trick != Trick.banner && !e.held && e.x < stageW - 10 && sim.phase == Phase.running && sim.foes.any((o) => o.def.trick == Trick.banner && o.x < stageW);

  /// Short lines behind him show that he is faster than usual.
  void _hurry(Canvas c, Enemy e, double x, double y) {
    final d = e.def, p = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.4;
    for (var i = 0; i < 3; i++) {
      final k = (_t * 2.6 + i * 0.37 + e.seed) % 1, from = x + d.w * 0.46 + 6 + 16 * k, at = y - d.h * (0.25 + 0.24 * i);
      c.drawLine(Offset(from, at), Offset(from + 15, at), p..color = Color.fromRGBO(255, 244, 220, 0.75 * math.sin(math.pi * k)));
    }
  }

  static const _strongTint = ColorFilter.mode(Color(0x4DD42A10), BlendMode.srcATop);

  /// A round shield in front of him. It gives way a little to every hit.
  void _shield(Canvas c, EnemyDef d, {double turn = 0, double push = 0}) {
    final (x, y, size) = d.bucklerAt;
    c.save();
    c.translate(x + 60 * push, y);
    c.rotate(turn + 1.6 * push);
    c.scale(0.86, 1);
    _image(c, 'ic_buckler', Rect.fromCenter(center: Offset.zero, width: size, height: size));
    c.restore();
  }

  /// Where the chief holds his boulder, from his feet, and its size. He always
  /// has the next one ready. The sand giant brings his up himself (`Golem`). The
  /// volcano's lies between his hands and comes forward while he throws.
  (double, double, double)? _boulderOf(Enemy e) {
    final (x, y) = sim.rockAt(e);
    final age = throwEvery - e.act;
    final rest = e.def.id == 'volcano' ? 0.08 * e.def.w * (1 - smooth(e.lifting)) : 0.0;
    return age < 1 ? null : (x - e.x + rest, sim.enemyBase(e) - y - 5 * smooth(e.lifting), math.min(1, (age - 1) * 4));
  }

  /// Acacia twigs caught in the fur or the clothes.
  void _thorns(Canvas c, Enemy e) {
    final b = e.def.box, w = e.def.w, h = e.def.h, n = e.def.isBoss ? 5 : (h > 70 ? 4 : 3), left = math.min(1.0, e.sting * 2);
    for (var i = 0; i < n; i++) {
      final r1 = (math.sin(e.uid * 12.9 + i * 78.2) * 43758.5).abs() % 1, r2 = (math.sin(e.uid * 39.3 + i * 11.1) * 24634.6).abs() % 1;
      final x = (b.$1 + (b.$3 - b.$1) * ((i + 0.2 + 0.6 * r1) / n) - 0.5) * w, y = -h + (b.$2 + (b.$4 - b.$2) * (0.2 + 0.5 * r2)) * h;
      c.save();
      c.translate(x, y);
      c.rotate(r1 * 5 + 0.08 * math.sin(_t * 16 + i));
      _middleOf(c, 'fx_thorns', (h > 100 ? 0.62 : 0.42) * (0.85 + 0.3 * r2), alpha: left);
      c.restore();
    }
  }

  void _net(Canvas c, Enemy e) {
    final (nw, nh) = spriteSize['fx_net']!;
    final d = e.def;
    c.save();
    c.translate(0, -d.h * 0.55);
    c.scale(d.w * 1.02 / nh, d.h * 1.22 / nw);
    c.rotate(math.pi / 2 + 0.03 * math.sin(_t * 20));
    _middleOf(c, 'fx_net', 1, alpha: math.min(1, e.net * 3));
    c.restore();
  }

  /// Where his falcon or his net is now, and how it is turned.
  (double, double, double) _flightAt(_Flight f) {
    final k = math.min(1.0, f.t / f.time), from = f.from;
    final (tx, ty) = _middle(f.foe);
    if (f.helper == Helper.net) {
      final (x0, y0, a0) = from ?? (heroX + 34, sim.groundAt(heroX) + 82, -0.5);
      return (x0 + (tx - x0) * k, y0 + (ty - y0) * k + (from == null ? 34 : 12) * math.sin(math.pi * k), a0 + (0.7 - a0) * k);
    }
    final hit = f.at;
    if (hit != null) {
      final u = f.t - f.time;
      return (hit.$1 + 210 * u, hit.$2 + 8 + 130 * u + 190 * u * u, -0.5 * math.min(1, u * 5));
    }
    if (from != null) {
      // it turns in the air: over a small bow to the other one
      final (x0, y0, a0) = from;
      return (x0 + (tx - x0) * smooth(k), y0 + (ty + 8 - y0) * k + 30 * math.sin(math.pi * k), a0 * (1 - k) + 0.5 * math.sin(math.pi * k));
    }
    // down from the sky behind the hero, claws first
    final fromX = -_ox - 40 - 70 * f.lane, fromY = 330.0 + 46 * f.lane;
    return (fromX + (tx - fromX) * k, fromY + (ty + 8 - fromY) * math.sin(k * math.pi / 2), 0.55 * (1 - k));
  }

  void _drawFlight(Canvas c, _Flight f) {
    // stronger with every step of its power, and he sees it
    final grown = 1 + 0.1 * sim.power(f.helper == Helper.net ? Power.call : Power.claw), net = f.helper == Helper.net;
    final (x, y, tilt) = _flightAt(f);
    c.save();
    c.translate(sx(x), sy(y));
    // going back it looks the other way
    if (!net && f.at == null && f.from != null && _middle(f.foe).$1 < f.from!.$1 - 8) c.scale(-1, 1);
    c.rotate(tilt);
    _middleOf(c, net ? 'fx_net' : (f.at != null && (f.t * 9).floor().isEven ? 'fx_falcon1' : 'fx_falcon0'), net ? (0.35 + 0.65 * (f.from == null ? math.min(1, f.t / f.time) : 1)) * grown : 1.05 * grown);
    c.restore();
  }

  /// A net that lies on the sand.
  void _drawTrap(Canvas c, Trap n) {
    final here = sim.groundAt(n.x), slope = (sim.groundAt(n.x + 20) - sim.groundAt(n.x - 20)) / 40;
    c.save();
    c.translate(sx(n.x), sy(here) + 3);
    c.rotate(-math.atan(slope));
    c.scale(1.05, 0.2);
    c.rotate(math.pi / 2);
    _middleOf(c, 'fx_net', 1, alpha: math.min(1, math.min(n.t * 2, (trapFor - n.t) * 5)));
    c.restore();
  }

  void _bar(Canvas c, double x, double y, double width, double part, double late) {
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: width, height: 6.5), const Radius.circular(3.3));
    c.drawRRect(r, Paint()..color = _ink);
    // the part he just lost stays white for a moment
    if (late > part) c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left + 1.4, r.top + 1.4, (width - 2.8) * late.clamp(0, 1), 3.7), const Radius.circular(1.8)), Paint()..color = const Color(0xFFFFF4DC));
    final fill = Rect.fromLTWH(r.left + 1.4, r.top + 1.4, (width - 2.8) * part.clamp(0, 1), 3.7);
    c.drawRRect(RRect.fromRectAndRadius(fill, const Radius.circular(1.8)), Paint()..color = Color.lerp(const Color(0xFFE5432B), const Color(0xFFF7B733), part)!);
  }

  void _drawBody(Canvas c, _Body b) {
    final d = b.def, g = sim.groundAt(b.x), gone = smooth((b.t - b.lies) / _Body.sinks), body = _asNow(d, broken: b.broken), slope = (sim.groundAt(b.x + 10) - sim.groundAt(b.x - 10)) / 20;
    final long = switch (b.fall.kind) { FallKind.back || FallKind.front => d.w * 0.7 + (d.h - d.w * 0.4) * smooth(b.t / b.fall.time), _ => d.w * 0.8 };
    _shadow(c, b.x + switch (b.fall.kind) { FallKind.back => 0.4, FallKind.front => -0.4, _ => 0.0 } * d.h * smooth(b.t / b.fall.time), long, 0.26 * (1 - gone) * (b.up > 0 ? 1 - math.min(0.6, b.up / 400) : 1));
    // lights up once, then slowly turns darker
    final dim = (d.machine ? 0.42 : 0.26) * smooth((b.t - 0.3) / 0.6);
    c.save();
    if (gone > 0) {
      // the sand takes him: he sinks behind the line of the ground
      final path = Path()..moveTo(-20, -20);
      for (var x = -20.0; x <= w + 40; x += 20) {
        path.lineTo(x, sy(sim.groundAt(x - _ox)) + 3);
      }
      c.clipPath(path
        ..lineTo(w + 40, -20)
        ..close());
    }
    c.translate(sx(b.x), sy(g) + (d.flies ? 0 : 2) + gone * d.h * 0.6);
    if (body is Golem) {
      body
        ..lift = b.lift
        ..threw = 9
        ..rage = 9;
    }
    b.fall.paint(
      c,
      body,
      b.t,
      up: b.up,
      slope: slope,
      flash: (1 - b.t / hitFlash).clamp(0, 1),
      tint: dim > 0 ? ColorFilter.mode(const Color(0xFF5A3520).withValues(alpha: dim), BlendMode.srcATop) : null,
      after: (at) {
        for (final s in b.arrows) {
          final (x, y) = at(s.x, -s.y);
          _pinned(c, s, x, y);
        }
      },
    );
    c.restore();
  }

  /// Flags in the sand that he walks toward: the three goals of the Daily
  /// Challenge, the marks of the Endless Road that still pay, and the farthest
  /// he ever came on this road.
  void _drawFlags(Canvas c) {
    if (!sim.endless) return;
    for (final m in daily?.goals ?? const <int>[]) {
      _flag(c, m, goal: true);
    }
    // the marks that had not paid him when this run began
    for (var i = sim.loadout.marks; daily == null && team == null; i++) {
      final at = sim.loadout.mark(i).$1;
      if (at * unitsPerMetre > sim.scroll + 2 * stageW) break;
      _flag(c, at, goal: true);
    }
    if (sim.loadout.bestRoad > 20) _flag(c, sim.loadout.bestRoad, goal: false);
  }

  void _flag(Canvas c, int metres, {required bool goal}) {
    // it stands on the sand, comes with it, and is beside him at its metre
    // it waits for him on the way he walks: behind his back when he goes back
    final x = heroX + (metres * unitsPerMetre - sim.scroll) * (sim.oldGround ? 1 : _legs.way * (_legs.way < 0 ? backPace : groundPace)), px = sx(x);
    if (px < -70 || px > w + 70) return;
    const ink = Color(0xFF3A1D0E);
    final wave = math.sin(_t * 3.1 + metres), flap = math.sin(_t * 6.3 + metres * 0.7);
    _shadow(c, x, 26);
    c.save();
    c.translate(px, sy(sim.groundAt(x)) + 3);
    final pole = RRect.fromLTRBR(-2.6, -96, 2.6, 0, const Radius.circular(2.6));
    c.drawRRect(pole.inflate(2.2), Paint()..color = ink);
    c.drawRRect(pole, Paint()..color = const Color(0xFFA9733C));
    c.drawRect(const Rect.fromLTRB(0.4, -94, 2.6, -2), Paint()..color = const Color(0xFF7A4B22));
    // the cloth flies ahead of him, and its end moves more than where it is tied
    final cloth = Path()
      ..moveTo(2, -92)
      ..quadraticBezierTo(24, -96 + 4 * wave, 47, -88 + 3.2 * flap)
      ..lineTo(35, -77 + 2.4 * flap)
      ..lineTo(47, -66 + 3.2 * flap)
      ..quadraticBezierTo(24, -70 + 4 * wave, 2, -64)
      ..close();
    c.drawPath(
        cloth,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.6
          ..strokeJoin = StrokeJoin.round);
    c.drawPath(cloth, Paint()..color = goal ? const Color(0xFFFFC94A) : const Color(0xFFD9432B));
    c.save();
    c.clipPath(cloth);
    c.drawRect(Rect.fromLTRB(0, -73 + 3 * wave, 50, -58), Paint()..color = goal ? const Color(0x59B86A10) : const Color(0x597E1C12));
    c.restore();
    c.drawPath(star8(Offset(17, -78 + 2.2 * wave), 7.4, 0.4), Paint()..color = goal ? ink : const Color(0xFFFFF4DC));
    if (goal) {
      _image(c, 'ic_star', const Rect.fromLTWH(-14, -122, 28, 28));
    } else {
      c.drawCircle(const Offset(0, -98), 5.6, Paint()..color = ink);
      c.drawCircle(const Offset(0, -98), 3.4, Paint()..color = const Color(0xFFFFC94A));
    }
    c.restore();
  }

  void _drawChest(Canvas c, Chest k) {
    final open = k.t < 0.12, age = 1 - k.t, drop = age < 0.25 ? (1 - age / 0.25) : 0.0, wiggle = k.t < 0.6 ? 0.09 * math.sin(_t * 38) : 0.0;
    _shadow(c, k.x, 40);
    c.save();
    c.translate(sx(k.x), sy(sim.groundAt(k.x)) + 3 - 60 * drop * drop);
    if (k.golden) {
      // light around the chest that ten headshots in a row have earned
      const at = Offset(0, -24);
      c.drawCircle(at, 54, Paint()..shader = Gradient.radial(at, 54, const [Color(0xD9FFE28A), Color(0x00FFE28A)]));
      c.drawPath(star8(at, 34, _t * 0.8), Paint()..color = const Color(0x66FFF4C2));
      c.scale(1.22);
    }
    c.rotate(wiggle);
    _image(c, open ? 'ic_chest_open' : 'ic_chest', const Rect.fromLTWH(-23, -44, 46, 46));
    c.restore();
  }

  /// His own arms. A boulder that hits him makes him let the string down, but the arrow stays in his hand. When he has won, he
  /// lays the arrow on the string or lets the string down, and nothing stops in the middle.
  Arms get _arms {
    final a = Arms.of(sim, sim.me, fresh: _backAt == sim.me.fired);
    if (!a.isBow) return a;
    double down(double from, double k) => from <= a.nocked ? from : a.nocked + (math.max(from, a.pulls) - a.nocked) * (1 - smooth(k));
    if (sim.phase == Phase.won) return a.to(a.at < a.nocked ? math.min(a.nocked, a.at + _endT * sim.fireRate) : down(a.at, _endT / 0.4));
    if (_inHand > a.at) return a.to(down(_inHand, 1 - _letGo));
    return a;
  }

  /// How far the string of [f] still trembles.
  double _twang(Sim of, Fighter f) {
    final t = f.sinceOut(f.arm.burst);
    return f.arm.isBow && f.waiting == 0 && t < 0.4 ? 3.4 * math.exp(-t * 11) * math.sin(t * 95) : 0;
  }

  /// He puts his feet together at [_cheer], jumps three times and stands.
  static const _cheer = 2 / 3, _cheered = 8 / 3;

  void _drawHero(Canvas c) {
    final x = sx(myX), y = sy(sim.groundAt(myX)) + 2;
    if (sim.phase == Phase.lost) return _drawLoss(c, myX, hero, sim.loadout.hero, _endT);
    // in a duel he cheers only when he won it
    if (sim.phase == Phase.won && _endT >= _cheer && (duel?.lead ?? 1) >= 0) return _drawCheer(c, x, y);
    final dip = _dip;
    if (dip <= 0) return _drawArcher(c, x, y);
    c.save();
    c.translate(x, y);
    c.scale(1 + dip, 1 - dip);
    c.translate(-x, -y);
    _drawArcher(c, x, y);
    c.restore();
  }

  /// The two pictures of the win differ too much to blend: for a moment he
  /// would have two bows. So he bends his knees before the first jump, and
  /// the picture changes at the lowest point, as he leaves the ground.
  double get _dip {
    if (sim.phase != Phase.won || (duel?.lead ?? 1) < 0) return 0;
    final t = _endT - _cheer;
    return 0.06 * (t < 0 ? smooth((t + 0.14) / 0.14) : 1 - smooth(t / 0.08));
  }

  void _drawCheer(Canvas c, double x, double y) {
    final jumps = _endT >= _cheer && _endT < _cheered, jump = jumps ? 16 * math.sin(math.pi * ((_endT * 1.5) % 1)) : 0.0;
    _shadow(c, heroX, 52 - jump * 0.7);
    c.save();
    c.translate(x, y - jump);
    // a little pressed together when he lands
    final land = math.max(_dip, jumps ? 0.05 * math.pow(1 - jump / 16, 4) * smooth((_endT - _cheer) / 0.1) * smooth((_cheered - _endT) / 0.1) : 0.0);
    c.scale(1 + land, 1 - land);
    // up in the air he swings it a little higher
    hero.win(c, tilt: -0.012 * jump);
    c.restore();
  }

  /// The other player of a duel, a step behind and half see-through, until he
  /// falls. While the strike of a partner falls on this road he is there with all his colours.
  void _drawRival(Canvas c) {
    final r = rival, g = _ghost, mate = _pal == null ? null : sim.mate;
    if (r == null || g == null || _ghostThere <= 0) return;
    const at = _ghostX;
    final solid = 0.5 + 0.5 * _helps;
    final x = sx(at), here = sim.groundAt(at), y = sy(here) + 2, bob = 1.2 * _walk * -math.cos(4 * math.pi * (_phase + 0.25));
    _shadow(c, at, 50, 0.26 * solid * _ghostThere);
    c.saveLayer(Rect.fromLTRB(x - 80, y - 170, x + 110, y + 10), Paint()..color = Color.fromRGBO(0, 0, 0, solid * _ghostThere));
    c.translate(x, y - waistY);
    g.legs(c, _phase + 0.25, _walk, (dx) => sim.groundAt(at + dx) - here, step: _legs.stride, way: _legs.way);
    if (mate != null) {
      _upper(c, mate, Arms.of(r.sim, r.sim.me, fresh: _pal!.backAt == r.sim.me.fired), _t + 1.7);
      c.restore();
      if (_helps > 0) _muzzleFire(c, mate, _pal.flash);
    } else {
      final up = Offset(0, -bob - _inSand);
      c.translate(up.dx, up.dy);
      c.rotate(_ghostTurned);
      g.body(c, Arms.of(r.sim, r.sim.me), twang: _twang(r.sim, r.sim.me), t: _t + 1.7, lean: _ghostTurned, up: up, raise: math.min(0, _ghostAim + bendOf(r.sim.arm)));
      c.restore();
    }
    // somebody has reached him
    if (r.live && r.sim.stun > 0 && !ended) _stars(c, x, y - 108);
  }

  /// How far his feet stand in the sand. His arms do not go down with them, or
  /// the weapon would lie below its own shots.
  static const _inSand = 2.0;

  /// How far his upper body goes up with his steps and his breath.
  double get _bob => 1.2 * _walk * -math.cos(4 * math.pi * _phase) + 0.8 * (1 - _walk) * math.sin(_t * 2.2);

  /// Where his weapon points. A partner of two against two aims on his own road.
  double _aimOf(Fighter f) => _pal != null && f == sim.mate ? _ghostAim : f.aim;

  /// Where one of the two looks: where he aims, and up into the sky when he lets the arrows rain.
  double _gazeOf(Fighter f) => _aimOf(f) + (rainUp - _aimOf(f)) * _upOf(f);

  /// How far his back goes with that, and how far his arms lift the weapon above it.
  /// Aiming far down he bends only so far, and his arms go down the rest ([bendOf]).
  double _backOf(Fighter f) {
    final bend = math.max(_aimOf(f), -bendOf(f.arm));
    return bend + (HeroPainter.leansBack - bend) * _upOf(f);
  }

  double get _back => _backOf(sim.me);
  double _raiseOf(Fighter f) {
    final low = math.min(0.0, _aimOf(f) + bendOf(f.arm));
    return low + (rainUp - HeroPainter.leansBack - low) * _upOf(f);
  }

  /// Where a shot leaves the barrel now, without the kick.
  (double, double) _barrelOf(Fighter f) {
    if (_upOf(f) == 0) return sim.muzzle(_aimOf(f), f);
    final raise = _raiseOf(f);
    final (x, y) = _painterOf(f).mouth(raise);
    final (at, _) = _inWorld(f, x, y, 0);
    return (at.dx + _recoilOf(f).at, at.dy);
  }

  double _upOf(Fighter f) {
    final v = _shows[f.who];
    return v == null || v.blow.kind != Strike.rain ? 0 : Throw.up(v.t);
  }

  /// He himself, or the friend beside him.
  _Friend? _hisOf(Fighter f) => f.who == sim.seat ? null : (_partner ?? _pal);
  Fighter _fighterOf(int who) => who < sim.fighters.length ? sim.fighters[who] : sim.mate!;

  /// How often he has shot: a partner of two against two on his own road.
  int _firedOf(Fighter f) => _hisOf(f)?.hands().fired ?? f.fired;
  HeroPainter _painterOf(Fighter f) => _hisOf(f)?.painter ?? hero;
  Spring _recoilOf(Fighter f) => _hisOf(f)?.recoil ?? _recoil;
  Spring _riseOf(Fighter f) => _hisOf(f)?.rise ?? _rise;
  double _bobOf(Fighter f) => _hisOf(f) == null ? _bob : 1.2 * _walk * -math.cos(4 * math.pi * (_phase + 0.25)) + 0.8 * (1 - _walk) * math.sin(_t * 2.2 + 1);

  /// How his upper body is moved, and how it is turned after that.
  Offset _liftedOf(Fighter f) {
    final back = _recoilOf(f).at, a = _gazeOf(f);
    return Offset(-back * math.cos(a), -_bobOf(f) - _inSand + back * math.sin(a));
  }

  double _leanedOf(Fighter f) => (_hisOf(f)?.turned ?? _turned) - _riseOf(f).at + (f.stun > 0 && !ended ? 0.07 * math.sin(_t * 11) : 0);

  /// A place on his upper body, measured from his sash with y down, and an angle there, on the road.
  (Offset, double) _inWorld(Fighter f, double x, double y, double angle) {
    final up = _liftedOf(f), l = _leanedOf(f), ca = math.cos(l), sa = math.sin(l);
    return (Offset(f.x + up.dx + x * ca - y * sa, sim.groundAt(f.x) - 2 + waistY - up.dy - x * sa - y * ca), -l - angle);
  }

  /// His upper body with everything his hands do at this moment.
  void _upper(Canvas c, Fighter f, Arms arms, double t) {
    final up = _liftedOf(f), lean = _leanedOf(f), v = _shows[f.who], act = v?.act, busy = act != null && v!.t < act.over;
    c.translate(up.dx, up.dy);
    c.rotate(lean);
    final own = _pal != null && f == sim.mate;
    _painterOf(f).body(c, arms, twang: own ? _twang(rival!.sim, rival!.sim.me) : _twang(sim, f), t: t, lean: lean, up: up, act: busy ? act : null, s: v?.t ?? 0, raise: _raiseOf(f));
  }

  /// The fire at the barrel of his gun, right after a shot.
  void _muzzleFire(Canvas c, Fighter f, double seed) {
    final since = f.sinceOut(f.arm.burst);
    if (f.arm.isBow || since >= _flashTime || sim.time <= 0 || ended || f.away) return;
    final (mx, my) = _barrelOf(f);
    final (fw, fh) = spriteSize['fx_muzzle']!;
    final t = since / _flashTime, k = (0.95 + 0.35 * seed) * (0.8 + 0.5 * math.sqrt(t)), left = math.min(1.0, (1 - t) * 2.2);
    c.save();
    c.translate(sx(mx) - _recoilOf(f).at, sy(my));
    c.rotate(-_gazeOf(f) + 0.12 * (seed - 0.5));
    if (seed > 0.5) c.scale(1, -1);
    _image(c, 'fx_muzzle', Rect.fromLTWH(-6, -fh * k / 2, fw * k * 1.15, fh * k), alpha: left);
    c.restore();
  }

  void _drawArcher(Canvas c, double x, double y) {
    _shadow(c, myX, 56);
    final dizzy = sim.stun > 0 && !ended;
    final here = sim.groundAt(myX);
    c.save();
    c.translate(x, y - waistY);
    hero.legs(c, _phase, _walk, (dx) => sim.groundAt(myX + dx) - here, step: _legs.stride, way: _legs.way);
    _upper(c, sim.me, _arms, _t);
    c.restore();
    _drawGlint(c);
    if (dizzy) _stars(c, x, y - 108);
    _muzzleFire(c, sim.me, _flashSeed);
  }

  /// Stars around the head of somebody who was hit by a boulder: [y] is where they turn.
  void _stars(Canvas c, double x, double y, [double wide = 24]) {
    for (var i = 0; i < 4; i++) {
      final a = _t * 5 + i * math.pi / 2, at = Offset(x + wide * math.cos(a), y + wide * 0.29 * math.sin(a));
      c.drawPath(star8(at, 6.4, _t * 3), Paint()..color = _ink);
      c.drawPath(star8(at, 4.4, _t * 3), Paint()..color = const Color(0xFFFFD75E));
    }
  }

  /// The friend who walks this road with him: as real as he is himself, and pale while his phone is gone.
  void _drawPartner(Canvas c) {
    final p = _partner;
    if (p == null) return;
    final f = p.at, at = f.x, x = sx(at), here = sim.groundAt(at), y = sy(here) + 2;
    if (sim.phase == Phase.lost && !f.away) return _drawLoss(c, at, p.painter, f.loadout.hero, math.max(0, _endT - 0.18));
    if (p.there <= 0 && ended) return;
    final there = 0.35 + 0.65 * p.there, dizzy = f.stun > 0 && !ended;
    _shadow(c, at, 56, 0.26 * there);
    if (there < 0.99) {
      c.saveLayer(Rect.fromLTRB(x - 80, y - 150, x + 100, y + 10), Paint()..color = Color.fromRGBO(0, 0, 0, there));
    } else {
      c.save();
    }
    c.translate(x, y - waistY);
    p.painter.legs(c, _phase + 0.25, _walk, (dx) => sim.groundAt(at + dx) - here, step: _legs.stride, way: _legs.way);
    _upper(c, f, Arms.of(sim, f, fresh: p.backAt == f.fired), _t + 1.7);
    c.restore();
    if (dizzy) _stars(c, x, y - 108);
    _muzzleFire(c, f, p.flash);
  }

  /// The friend's name stays over him. His own only shows him at the start which of the two he is.
  void _drawNames(Canvas c) {
    if (live case final l? when !ended) {
      // against each other: his name over the pale one beside him, and what they call to each other. Whoever is not seen on this road
      // calls it from his picture at the top
      final at = Offset(sx(_ghostX), sy(sim.groundAt(_ghostX)) - 116), beside = l.partner ?? (l.two.length == 2 ? 1 - l.seat : null);
      if (beside != null && _calls[beside] == null) fx.label(c, nameOf(beside), at, 14, const Color(0xFFFFF4DC), 0.75 * _ghostThere * (1 - _helps));
      for (final (who, call) in _calls.indexed) {
        if (call == null) continue;
        final (i, t) = call;
        if (who == l.seat) {
          _bubble(c, app.s.teamSign(i), Offset(sx(heroX), sy(sim.groundAt(heroX)) - 112), t, mine: true, aside: 16);
        } else if (who == beside) {
          if (_ghostThere > 0) _bubble(c, app.s.teamSign(i), at + const Offset(0, 4), t, mine: false, aside: -16);
        } else {
          _bubble(c, app.s.teamSign(i), _picture(who) + Offset(0, l.pairs ? 24 : 55), t, mine: false, aside: 0, below: true);
        }
      }
      return;
    }
    final p = _partner;
    if (p == null || ended) return;
    void name(Fighter f, String text, Color color, double alpha) {
      if (alpha > 0 && _calls[f.who] == null) fx.label(c, text, Offset(sx(f.x), sy(sim.groundAt(f.x)) - 116), 15, color, alpha);
    }

    name(p.at, p.play.mate.name.isEmpty ? app.s.friend : p.play.mate.name, _hisColor, (0.5 + 0.5 * p.there) * p.named);
    name(sim.me, app.s.you, const Color(0xFFFFC94A), 1);
    for (final f in sim.fighters) {
      if (_calls[f.who] case (final i, final t) when !f.away) _bubble(c, app.s.teamSign(i), Offset(sx(f.x), sy(sim.groundAt(f.x)) - 112), t, mine: f.who == sim.seat, aside: f.who == 0 ? 16 : -16);
    }
  }

  /// What one of them calls, over his head (or [below] his picture), a little [aside] so that both can be read. It jumps up, and goes softly.
  void _bubble(Canvas c, String text, Offset at, double t, {required bool mine, required double aside, bool below = false}) {
    final (_, fill) = fx.words(text, 21, _ink);
    final w = fill.width + 24, h = fill.height + 6;
    // it stays on the screen, also over somebody who stands at its edge
    aside = math.max(aside, safe.left + 7 + w / 2 - at.dx);
    final up = t < 0.12 ? 1.12 * smooth(t / 0.12) : 1 + 0.12 * math.exp(-(t - 0.12) * 14), out = smooth((_callTime - t) / 0.25), k = up * (0.7 + 0.3 * out);
    final top = below ? 11.0 : -h - 11, side = below ? -1.0 : 1.0;
    final box = RRect.fromRectAndRadius(Rect.fromLTWH(aside - w / 2, top, w, h), const Radius.circular(13));
    final shape = Path.combine(PathOperation.union, Path()..addRRect(box), Path()..addPolygon([Offset(-7, -13 * side), const Offset(1, 0), Offset(8, -13 * side)], true));
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(k);
    if (out < 1) c.saveLayer(Rect.fromLTRB(-w / 2, -h - 11, w / 2, h + 11).inflate(24), Paint()..color = Color.fromRGBO(0, 0, 0, out));
    c
      ..drawPath(shape, Paint()..style = PaintingStyle.stroke..strokeWidth = 5..strokeJoin = StrokeJoin.round..color = _ink)
      ..drawPath(shape, Paint()..color = mine ? const Color(0xFFFFE39A) : const Color(0xFFFFFAEC));
    fill.paint(c, Offset(aside - fill.width / 2, top + (h - fill.height) / 2));
    if (out < 1) c.restore();
    c.restore();
  }

  static const _flashTime = 0.11;

  /// Firelight of the musket on him, on the sand and in the air. It is drawn
  /// after the evening light, so it shines brighter the later it is.
  void _drawLights(Canvas c) {
    if (_bow || sim.sinceShot >= 0.2 || sim.time <= 0 || ended) return;
    final (mx, my) = _barrelOf(sim.me);
    final k = math.pow(1 - sim.sinceShot / 0.2, 1.6).toDouble(), x = sx(mx), air = scenery.air;
    air.spot(c, x + 14, sy(my), 170, 130, _fire.withValues(alpha: 0.42 * k), blend: BlendMode.plus);
    air.spot(c, x + 6, sy(my), 46, 40, const Color(0xFFFFF1C4).withValues(alpha: 0.8 * k), blend: BlendMode.plus);
    air.spot(c, x + 20, sy(sim.groundAt(mx)) + 6, 150, 17, _fire.withValues(alpha: 0.5 * k), blend: BlendMode.plus);
  }

  /// Light runs over the arrowhead when the bow is fully drawn.
  void _drawGlint(Canvas c) {
    if (_bow && sim.rayNext && sim.reload > 0.5 && sim.phase == Phase.running) {
      // the next arrow is one of light
      final (mx, my) = sim.muzzle(sim.aim);
      final k = smooth((sim.reload - 0.5) / 0.4);
      scenery.air.spot(c, sx(mx) - 8, sy(my), 34, 24, Machines.sky.withValues(alpha: 0.8 * k), blend: BlendMode.plus);
    }
    if (!_bow || sim.reload < 0.84 || sim.phase != Phase.running) return;
    final k = math.sin(math.pi * (sim.reload - 0.84) / 0.16);
    final (mx, my) = sim.muzzle(sim.aim);
    final at = Offset(sx(mx) - 1, sy(my)), r = 7.5 * k, p = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + 0.5, d = i.isEven ? r : r * 0.2, q = at + Offset(math.cos(a) * d, math.sin(a) * d);
      i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    c.drawPath(p..close(), Paint()..color = Color.fromRGBO(255, 252, 235, k));
  }

  /// [who] at [at] falls, [since] the end of the run.
  void _drawLoss(Canvas c, double at, HeroPainter who, int kind, double since) {
    final x = sx(at), y = sy(sim.groundAt(at)) + 2;
    // he is thrown back on his heels, falls backwards, and lies on his back: one
    // movement through three paintings, which change while he moves fastest
    const hitFor = 0.26, fallFor = 0.44;
    final t = since * 0.8, id = heroes[kind].id;
    final (_, fallH) = spriteSize['h_${id}_fall']!;
    final String pose;
    var dx = 0.0, high = 0.0, turn = 0.0;
    if (t < hitFor) {
      pose = 'hit';
      final k = smooth(t / hitFor);
      dx = -24 * k;
      turn = -0.16 * k;
    } else if (t < hitFor + fallFor) {
      pose = 'fall';
      final k = (t - hitFor) / fallFor;
      dx = -24 - 40 * k;
      // from almost upright to flat, his middle on one curve down to the sand
      turn = 0.42 - 0.98 * k * (1.4 - 0.4 * k);
      high = fallH * (0.56 + (0.24 - 0.56) * k * k + 0.13 * math.sin(math.pi * k));
    } else {
      pose = 'down';
      final after = t - hitFor - fallFor;
      dx = -64 - 6 * smooth(after / 0.3);
      high = 5 * math.max(0, math.sin(math.pi * math.min(1, after / 0.16)));
      if (_down.add(at)) {
        fx.dust(at + dx, sim.groundAt(at), 1);
        _shake(3);
      }
    }
    // the weapon slips out of his hands and comes to rest in front of him
    final bow = who.arm.isBow, k = math.min(1.0, t / 0.7), lie = bow ? math.pi / 2 : 0.0;
    c.save();
    c.translate(x + 26 + 34 * k, y - 80 * (1 - k * k) - 26 * math.sin(math.pi * k) - (bow ? 4 : 3) * k);
    c.rotate(lie * k + 2 * math.pi * k);
    who.loose(c);
    c.restore();
    final (hw, hh) = spriteSize['h_${id}_$pose']!;
    final ground = sy(sim.groundAt(at + dx)) + 2;
    _shadow(c, at + dx, hw * 0.8);
    c.save();
    if (pose == 'fall') {
      c.translate(x + dx, ground - high);
      c.rotate(turn);
      _image(c, who.pic(pose), Rect.fromCenter(center: Offset.zero, width: hw, height: hh));
    } else {
      c.translate(x + dx, ground - high);
      c.rotate(turn);
      _image(c, who.pic(pose), Rect.fromLTWH(-hw / 2, -hh + (pose == 'down' ? 4 : 0), hw, hh));
    }
    c.restore();
  }

  void _drawAimLine(Canvas c) {
    final (mx, my) = sim.muzzle(sim.aim);
    // beside a friend it is longer, larger and golden
    final two = team != null, a = sim.aim, len = (two ? 300 : 215) * (1 + 0.75 * sim.power(Power.eagle)), bob = _bob;
    // they show the way of his next shot, and there is none while he looks into the sky
    final seen = 1 - _upOf(sim.me);
    if (seen <= 0.01) return;
    for (var d = 14.0; d < len; d += 14) {
      final x = mx + math.cos(a) * d, y = my + math.sin(a) * d;
      if (y < sim.groundAt(x) + 2 || sx(x) > w) return;
      // the first ones go up and down with the weapon, the far ones show the spot he hits
      final k = 1 - d / len, at = Offset(sx(x), sy(y) - bob * k), r = (1.3 + 1.5 * k) * (two ? 1.35 : 1);
      c.drawCircle(at, r + 1, Paint()..color = _ink.withValues(alpha: (0.15 + 0.35 * k) * seen));
      c.drawCircle(at, r, Paint()..color = (two ? _myColor : const Color(0xFFFFF4DC)).withValues(alpha: ((two ? 0.45 : 0.25) + (two ? 0.55 : 0.75) * k) * seen));
    }
  }

  void _drawDanger(Canvas c) {
    final d = sim.phase == Phase.running ? sim.danger : 0.0;
    if (d <= 0) return;
    final a = (0.25 + 0.4 * d) * (0.72 + 0.28 * math.sin(_t * 9));
    c.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..shader = Gradient.radial(Offset(w / 2, h / 2), w * 0.62, [const Color(0x00C0180C), const Color(0x00C0180C), Color.fromRGBO(192, 24, 12, a)], [0, 0.55, 1]),
    );
  }

  /// First run: everything dark except the hero and the enemy's head, with a
  /// hand showing how to slide.
  void _drawLesson(Canvas c) {
    Enemy? near;
    for (final e in sim.foes) {
      if (!e.def.flies && (near == null || e.x < near.x)) near = e;
    }
    final hero = Rect.fromCenter(center: Offset(sx(heroX) + 6, sy(sim.groundAt(heroX) + 54)), width: 150, height: 150);
    final holes = [hero];
    if (near != null) {
      final (hx, hy) = sim.headOf(near);
      // never smaller than a fingertip: a scorpion's head is tiny
      final r = math.max(27.0, near.def.headR * 2.1) + 2.5 * math.sin(_t * 5);
      holes.add(Rect.fromCircle(center: Offset(sx(hx), sy(hy)), radius: r));
    }
    final dark = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Rect.fromLTWH(0, 0, w, h));
    for (final o in holes) {
      dark.addOval(o);
    }
    c.drawPath(dark, Paint()..color = const Color(0xB3200C10));
    for (final o in holes) {
      c.drawOval(
        o,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFFFD75E),
      );
    }
    final (fw, fh) = spriteSize['fx_hand']!;
    final slide = 46 * math.sin(_t * 2.6), x = w * 0.45, y = h * 0.56;
    final rail = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: 14, height: 150), const Radius.circular(7));
    c.drawRRect(rail, Paint()..color = const Color(0x55FFF4DC));
    _image(c, 'fx_hand', Rect.fromLTWH(x - fw * 0.42, y + slide - 8, fw, fh));
  }

  void close() {
    fx.dispose();
    tick.dispose();
    helpTick.dispose();
    banner.dispose();
  }
}
