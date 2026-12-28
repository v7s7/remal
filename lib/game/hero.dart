import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../core/art_data.g.dart';
import '../core/balance.dart';
import '../core/sim.dart';
import 'arm_shape.dart';
import 'arms.g.dart';
import 'art.dart';
import 'flex.dart';
import 'shapes.dart';

part 'throw.dart';

/// What his arms do at one moment. With a bow [at] is the share of the time between two shots: 0 right after a shot, 1 at the next.
class Arms {
  const Arms._(this.at, {this.isBow = true, this.quick = false, this.fan = const [0], this.stack = 1, this.slide = 1, this.kick = 0, this.far = 1, this.keeps, bool? holds}) : holds = holds ?? at >= (quick ? turnsOut : toQuiver - 0.03);

  /// [fresh]: at the very beginning his hand is at the quiver already. [fan]: how every arrow on the string is turned.
  ///
  /// With a very high fire rate more arrows go right behind the first one. All of them lie on the string: [follow] of them go after
  /// it, [waiting] still do, [gap] is the share of the time between two pulls from one to the next, and [pace] is how
  /// fast his hand must be when most of them follow.
  factory Arms.bow(double reload, {bool fresh = false, double rate = 1, List<double> fan = const [0], int follow = 0, int waiting = 0, int next = 0, double gap = 0, double? pace}) {
    final quick = (pace ?? rate) > quickRate, busy = follow * gap, far = math.min(1.0, 3.7 / (pace ?? rate));
    if (waiting > 0) {
      // the string springs back a part of the way, and he draws it once more for the next one
      final k = ((reload - (follow - waiting) * gap) / gap).clamp(0.0, 1.0);
      return Arms._(drawn - (drawn - (quick ? 0.45 : draws)) * 0.45 * math.min(1, gap / rate / 0.13) * math.sin(math.pi * math.pow(k, 0.7)), quick: quick, fan: fan, stack: waiting, slide: smooth(k), far: far);
    }
    final at = busy > 0 ? ((reload - busy) / (1 - busy)).clamp(0.0, 1.0) : reload;
    return Arms._(fresh ? math.max(quick ? 0.1 : toQuiver, at) : at, quick: quick, fan: fan, stack: 1 + next, far: far);
  }

  /// [since] is the time after the last shot and [every] the time between two.
  factory Arms.gun(double since, double every) {
    final t = since / math.min(1, every / 0.62);
    return Arms._(1, isBow: false, kick: t < 0.11 ? smooth(t / 0.035) : 1 - smooth((t - 0.11) / 0.21));
  }

  /// What the arms of [f] do at this moment of the run [sim].
  /// [fresh]: his hand comes from his back.
  factory Arms.of(Sim sim, Fighter f, {bool fresh = false}) {
    final rate = f.fireRate, sent = f.loadout.sent;
    if (!f.arm.isBow) return Arms.gun(f.away ? 9 : f.sinceOut(f.arm.burst), 1 / rate);
    final most = (sent - 1 - 1e-9).ceil(), busy = most * math.min(burstGap * rate, 0.8 / (most + 1));
    return Arms.bow(f.away ? 0 : f.reload,
        fresh: fresh || f.fired == 0, rate: rate, fan: sim.fanOf(f), follow: f.followers, waiting: f.away ? 0 : f.waiting, next: f.nextFollowers, gap: f.gap * rate, pace: rate / (1 - busy));
  }

  /// The same with his hand somewhere else on its way. [holds]: whether the arrow is still in it.
  Arms to(double at, {bool? holds}) => Arms._(at, isBow: isBow, quick: quick, fan: fan, stack: stack, slide: slide, kick: kick, far: far, keeps: keeps, holds: holds);

  final double at, kick;
  final bool isBow, quick;
  final List<double> fan;

  /// Whether the arrows of the next shot are in his hand.
  final bool holds;

  /// Only in the rain: the bundles come out of his hand, and how each arrow is turned that he keeps there for the next pull. Everywhere else
  /// an arrow that hung in his hand looked like one that is stuck there (the owner saw it on a large screen).
  final List<double>? keeps;

  /// How many shots lie on the string, and how far those behind have moved up since the last one went.
  final int stack;
  final double slide;

  /// How far his hand goes back to the bow for the next arrow, 0-1: with the very fastest ones he only takes hold of the string again.
  final double far;

  /// With a quick bow there is no time for the quiver: the next arrow points at us behind his fist, where nobody sees it, and from [turnsOut] on
  /// he turns it out onto the string.
  static const quickRate = 2.35, turnsOut = 0.06;

  /// When his hand is at the quiver, when the arrow is out of it, when it is on the string, when he begins to draw, and when he has drawn.
  static const toQuiver = 0.165, isOut = 0.265, onString = 0.52, draws = 0.56, drawn = 0.87;

  double get nocked => quick ? 0.40 : onString;
  double get pulls => quick ? 0.45 : draws;

  /// How far his hand goes with the bow when he lifts it, 0-1: on the string it does all the way, at the quiver not at all.
  double get along => !isBow || quick || at >= nocked ? 1 : (at < toQuiver ? 1 - smooth(at / toQuiver) : smooth((at - toQuiver) / (nocked - toQuiver)));

  /// How far the string is drawn, 0-1.
  double get string => !isBow || at < nocked ? 0 : 1 - far * (1 - smooth((at - pulls) / (drawn - pulls)));
}

/// Where everything is at one moment, measured from his sash, y down.
class ArmPose {
  const ArmPose({required this.front, required this.back, required this.shoulder, required this.elbow, required this.grip, required this.angle, this.arrow = 0, this.long = 1, this.behind = false, this.fanned = 0, this.slid = 0, this.turned = 0});

  /// The fist around the bow or under the barrel, and the fingers on the string or the trigger.
  final (double, double) front, back, shoulder, elbow, grip;

  /// How bow or gun is turned, and how far the arrows in his hand are turned with it (see [HeroPainter.raised]).
  final double angle, turned;

  /// How the arrow in his hand is turned, how long it looks (it points at us when it comes out of the quiver), whether it is still
  /// behind his back, and how far the arrows of one shot are spread.
  final double arrow, long, fanned;

  /// He takes it out of the quiver below its feathers, and by the time it is on the string his fingers are at its end.
  final double slid;
  final bool behind;
}

/// An arrow in his hand: how it is turned, how long it looks, how far his fingers are from its end, and how far it lies below them.
class HeldArrow {
  const HeldArrow(this.angle, this.long, this.slid, this.below);
  final double angle, long, slid, below;
}

/// A way through places at fixed times, without a corner: (time, x, y). Where [stop] is true he stands still for a moment.
class _Way {
  _Way(this.keys);
  final List<(double t, double x, double y, bool stop)> keys;

  (double, double) at(double t) {
    if (t <= keys.first.$1) return (keys.first.$2, keys.first.$3);
    for (var i = 1; i < keys.length; i++) {
      final (t1, x1, y1, _) = keys[i];
      if (t >= t1) continue;
      final (t0, x0, y0, _) = keys[i - 1];
      final d = t1 - t0, k = (t - t0) / d;
      final (ax, ay) = _speed(i - 1);
      final (bx, by) = _speed(i);
      final k2 = k * k, k3 = k2 * k, h0 = 2 * k3 - 3 * k2 + 1, h1 = (k3 - 2 * k2 + k) * d, h2 = 3 * k2 - 2 * k3, h3 = (k3 - k2) * d;
      return (h0 * x0 + h1 * ax + h2 * x1 + h3 * bx, h0 * y0 + h1 * ay + h2 * y1 + h3 * by);
    }
    return (keys.last.$2, keys.last.$3);
  }

  (double, double) _speed(int i) {
    if (i == 0 || i == keys.length - 1 || keys[i].$4) return (0, 0);
    final (t0, x0, y0, _) = keys[i - 1];
    final (t1, x1, y1, _) = keys[i + 1];
    return ((x1 - x0) / (t1 - t0), (y1 - y0) / (t1 - t0));
  }
}

double _mix(double a, double b, double k) => a + (b - a) * k;
(double, double) _mix2((double, double) a, (double, double) b, double k) => (_mix(a.$1, b.$1, k), _mix(a.$2, b.$2, k));

/// Draws a hero in his outfit with any weapon in his hands. The pictures show
/// him with empty hands; the weapon is laid between them, and then the hands
/// are drawn once more on top, so he really holds it.
class HeroPainter {
  HeroPainter(this.art, {required this.hero, required this.outfit, required int arm, this.small = false}) : arm = weapons[arm];

  final Art art;
  final int hero, outfit;
  final WeaponDef arm;

  /// In a run the hero is drawn small, in the menus large.
  final bool small;

  Image get _bowPic => art['${small ? 'wb' : 'wp'}_${arm.id}'];

  final Paint _p = Paint()..filterQuality = FilterQuality.medium;

  String get _id => heroes[hero].id;
  String pic(String pose) => Art.heroPic(hero, outfit, pose);

  void _part(Canvas c, String pose) {
    final (l, t, w, h) = heroPart['${_id}_$pose']!;
    final img = art[pic(pose)];
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), Rect.fromLTWH(l, t, w, h), _p);
  }

  /// Draws one hand of a pose again, on top of the weapon.
  void _hand(Canvas c, String part, String pose, {required bool front, Offset by = Offset.zero}) {
    final all = heroHands['${_id}_$pose']!, at = front ? 2 : 8;
    if (all.length < at + 4) return;
    final (l, t, w, h) = heroPart['${_id}_$part']!;
    final img = art[pic(part)], box = Rect.fromLTRB(all[at], all[at + 1], all[at + 2], all[at + 3]), k = img.width / w, m = img.height / h;
    c.drawImageRect(img, Rect.fromLTRB((box.left - l) * k, (box.top - t) * m, (box.right - l) * k, (box.bottom - t) * m), box.shift(by), _p);
  }

  // ---- whole figures, standing on (0, 0) ----

  /// At full draw, for the menus.
  /// [t] is the time, for his breath and the wind in his clothes.
  void stand(Canvas c, {double t = 0}) {
    c.save();
    c.translate(0, -waistY);
    final whole = arm.isBow ? 'bow' : 'gun', pose = arm.isBow ? 'draw4' : 'musket1';
    _flex(whole, cols: 14, rows: 24).draw(c, (x, y) => (_wind(x, y, t) + _sway(y, t), -_breath(y, t)));
    // the weapon goes up and down with his hands
    final (back, front) = handsOf(hero, pose);
    c.translate(0, -_breath((front.$2 + back.$2) / 2, t));
    _hold(c, whole, pose);
    c.restore();
  }

  /// He holds his weapon up in his fist, across his arm and high over his head. It lies behind him, so his fingers close
  /// around it, and neither his arm nor his face is ever covered.
  void win(Canvas c, {double tilt = 0}) {
    c.save();
    c.translate(0, -waistY);
    final h = heroHands['${_id}_win']!;
    c.save();
    c.translate(h[0], h[1]);
    if (arm.isBow) {
      c.rotate(-1.72 + tilt);
      _bow(c, 0, 0);
    } else {
      c.rotate(-0.42 + tilt);
      _gun(c, grip: 0.40);
    }
    c.restore();
    _part(c, 'win');
    c.restore();
  }

  /// The weapon on its own, middle at (0, 0), for the moment he drops it.
  void loose(Canvas c) {
    if (arm.isBow) {
      _bow(c, 0, 0);
    } else {
      _gun(c, grip: 0.5);
    }
  }

  // ---- in a run, with his sash at (0, 0) ----

  final Map<String, Flex> _flexes = {};
  Flex _flex(String pose, {int cols = 11, int rows = 14, (double, double, double, double)? box}) => _flexes.putIfAbsent(pose, () {
        final (l, t, w, h) = box ?? heroPart['${_id}_$pose']!;
        return Flex(art[pic(pose)], Rect.fromLTWH(l, t, w, h), cols: cols, rows: rows);
      });

  /// Middles of his two feet in the picture of his legs (tool/art/feet.js).
  static const _feet = [(-15.4, 13.1), (-12.9, 15.6), (-16.1, 11.9), (-19.1, 18.9), (-15.9, 12.1), (-14.3, 15.3), (-15.2, 16.6)];

  /// His longest step in game units. The foot on the ground moves exactly with
  /// the ground, so it never slides.
  static const stride = 12.6;

  /// The step he takes when the ground goes by at [speed]: who walks slowly takes shorter steps, and not the same ones in
  /// slow motion.
  static double strideAt(double speed) => math.min(stride, 2.42 * math.sqrt(speed.abs()));

  /// Middles of his feet: the far one and the one in front.
  (double, double) get feet => _feet[hero];

  /// One foot during a double step: how far along it is, and how high (0-1). In
  /// the first half it stands on the ground, in the second it swings forward.
  static (double, double) footAt(double p, [double stride = stride]) {
    p -= p.floorToDouble();
    if (p < 0.5) return (stride * (2 * p - 0.5), 0);
    final s = 2 * p - 1;
    return (stride * (0.5 - smooth(s)), math.sin(math.pi * s));
  }

  /// His legs. [phase] counts double steps, [amount] is 0 when he stands still,
  /// and [rise] tells how much higher the ground is beside him. [step] is the length of a step and
  /// [way] where he goes: 1 forward, -1 back.
  void legs(Canvas c, double phase, double amount, double Function(double x) rise, {double step = stride, double way = 0}) {
    final (a, b) = _feet[hero];
    final mid = (a + b) / 2;
    (double, double, double) foot(double at, double p) {
      var (x, lift) = footAt(p, step);
      // the foot behind him hangs from its toes, the one in front comes with the heel first; it is the same when he goes back
      final tilt = lift * (0.10 - 0.62 * x / step);
      x *= amount;
      lift *= amount;
      return (x, -rise(at + x) - 5.5 * lift, tilt * amount);
    }

    final (ax, ay, at) = foot(a, phase);
    final (bx, by, bt) = foot(b, phase + 0.5);
    _flex('low1', cols: 12, rows: 16).draw(c, (x, y) {
      final leg = smooth((y - 31) / 12), cloth = 0.5 * smooth((y - 5) / 34), w = math.max(leg, cloth), s = smooth((x - mid + 5) / 10);
      var dx = _mix(ax, bx, s) * w, dy = _mix(ay, by, s) * leg;
      if (y > 40) {
        final tilt = _mix(at, bt, s) * smooth((y - 40) / 6), cx = s < 0.5 ? a : b;
        dx -= tilt * (y - 52);
        dy += tilt * (x - cx);
      }
      // the hem swings with his steps, and stays a little behind him
      dx += amount * (1.3 * math.sin(4 * math.pi * phase - y * 0.07) - 1.5 * way) * cloth * 2 * (1 - leg);
      return (dx, dy);
    });
  }

  /// The picture in which he shoots.
  String get _shoots => arm.isBow ? 'draw4' : 'musket1';

  /// How far the upper body must turn so that arrow or barrel point along
  /// [aim] (radians, up is positive).
  double turn(double aim) => -aim - axisOf(hero, _shoots);

  ArmShape get _shape => armShapes[_id]!;

  /// The line on which the shot leaves: a place on it, and its direction.
  late final (double, double) _from = handsOf(hero, _shoots).$1, _grip = handsOf(hero, _shoots).$2;
  late final double _axis = axisOf(hero, _shoots), _ca = math.cos(_axis), _sa = math.sin(_axis);
  (double, double) _along((double, double) p, double by, [double beside = 0]) => (p.$1 + by * _ca - beside * _sa, p.$2 + by * _sa + beside * _ca);

  /// While he lays the arrow on the string he holds the bow a little closer, and pushes it out as he draws.
  static const _closer = 5.0;

  /// Where the string is when nobody pulls it, and how far away from there it is when he has drawn.
  late final (double, double) _rest = _along(_grip, _restX - _closer);

  /// The way of his hand from one shot to the next, and that of his elbow.
  final Map<double, (_Way, _Way)> _allWays = {};

  (_Way, _Way) _ways(bool quick, double far) {
    final a = _shape;
    final (sx, sy) = a.shoulder;
    final (dx, dy) = _from;
    final (nx, ny) = _mix2(_from, _rest, far);
    final (bx, by) = _along(_from, -3, -0.6);
    // he takes the arrow just below its feathers
    final qx = _mix(a.quiver.$1, a.mouth.$1, 0.4), qy = _mix(a.quiver.$2, a.mouth.$2, 0.4);
    final on = quick ? 0.40 : Arms.onString, go = quick ? 0.45 : Arms.draws, len = Arms.drawn - go;
    // drawing, the hand stays on the line of the shot; the times are those of [Arms.string]
    final hand = _Way([
      (0, dx, dy, false),
      (0.045, bx, by, true),
      if (!quick) ...[
        (Arms.toQuiver, qx, qy, true),
        (Arms.isOut, qx + 1.6, qy - 9.5, false),
        (0.38, dx - 0.5, dy - 1.5, false),
      ],
      (on, nx, ny, true),
    ]);
    final elbow = _Way([
      (0, dx - 15.5, dy + 6.5, false),
      (0.045, dx - 18, dy + 5.6, true),
      if (!quick) ...[
        (Arms.toQuiver, qx - 9, qy + 13, true),
        (Arms.isOut, sx - 11.5, sy - 7, false),
        (0.38, sx - 2.5, sy + 9, false),
      ] else if (far == 1)
        (0.21, sx + 1.5, sy + 9.5, false),
      (on, _mix(dx - 15.5, nx - 14, far), ny + 7.5, true),
      (go, _mix(dx - 15.5, nx - 14, far), ny + 7.5, true),
      if (far == 1) ...[
        (go + len * 0.36, sx + 7.5, sy + 8, false),
        (go + len * 0.62, sx - 1, sy + 8.5, false),
      ],
      (Arms.drawn, dx - 15.5, dy + 6.5, true),
      (1, dx - 15.8, dy + 6.3, true),
    ]);
    return (hand, elbow);
  }

  /// Where his arms, the weapon and the arrow are.
  ArmPose poseOf(Arms p) {
    if (!p.isBow) return _gunPose(p.kick);
    final t = p.at, pull = p.string;
    final (hand, elbow) = _allWays.putIfAbsent(p.quick ? p.far : 0, () => _ways(p.quick, p.quick ? p.far : 1));
    // the bow comes closer as his hand comes with the arrow, and jumps forward a little when the string is let go
    final near = t < p.pulls ? p.far * smooth((t - p.nocked + 0.2) / 0.2) : 1 - pull, jump = 1.6 * math.sin(math.pi * math.min(1, t / 0.12));
    final grip = _along(_grip, jump - _closer * near);
    final back = t < p.pulls ? hand.at(t) : _mix2(_rest, _along(_from, -0.7 * smooth((t - Arms.drawn) / (1 - Arms.drawn))), pull);
    var (ex, ey) = elbow.at(t);
    // his forearm is always about as long as it is
    final a = _shape, long = _far(a.fist, (0, 0)), dx = ex - back.$1, dy = ey - back.$2, d = math.sqrt(dx * dx + dy * dy), l = d.clamp(long * 0.86, long * 1.08);
    ex = back.$1 + dx / d * l;
    ey = back.$2 + dy / d * l;
    // reaching forward, his shoulder comes along
    final reach = smooth((ex - a.shoulder.$1 - 4) / 12), shoulder = (a.shoulder.$1 + 2.4 * reach, a.shoulder.$2 - 0.6 * reach);
    final front = (grip.$1, grip.$2 + 2.6);
    ArmPose pose(double arrow, {double long = 1, bool behind = false, double fanned = 0, double slid = 0}) => ArmPose(front: front, back: back, shoulder: shoulder, elbow: (ex, ey), grip: grip, angle: _axis, arrow: arrow, long: long, behind: behind, fanned: fanned, slid: slid);
    if (t >= p.nocked) return pose(_axis, fanned: smooth((t - p.nocked) / 0.12));
    // the next arrow turns out of his hand onto the string; in the rain it is a bundle that he held already
    if (p.quick) return pose(_mix(_axis + spare, _axis, smooth((t - 0.12) / (p.nocked - 0.12))), long: p.keeps != null ? 1 : ((t - Arms.turnsOut) / 0.3).clamp(0, 1));
    // it comes out from behind his shoulder: first it points into the quiver, then at us, then forward onto the string
    final into = math.atan2(a.mouth.$2 - a.quiver.$2, a.mouth.$1 - a.quiver.$1);
    if (t < _turns) {
      final k = smooth((t - Arms.toQuiver) / (_turns - Arms.toQuiver));
      return pose(into + 0.12 * k, long: _mix(0.8, _end, k), behind: true, slid: 9);
    }
    final k = smooth((t - _turns) / (p.nocked - _turns));
    return pose(_mix(into + 0.12, _axis, k), long: _mix(_end, 1, math.sin(math.pi / 2 * math.min(1, (t - _turns) / 0.13))), slid: 9 * (1 - k));
  }

  /// When the arrow turns from behind his shoulder to the front, and how long it looks then.
  static const _turns = 0.275, _end = 0.36;

  /// How an arrow is turned when it comes out of the hand of a quick archer, and how those hang that he keeps for the next pull of the rain.
  static const spare = 0.42;

  ArmPose _gunPose(double kick) {
    // the kick throws the gun half off the line
    final h = heroHands['${_id}_musket1']!, g = heroHands['${_id}_musket2']!;
    (double, double) thrown(int at) {
      final d = (g[at] - _from.$1) * _ca + (g[at + 1] - _from.$2) * _sa;
      return _mix2((g[at], g[at + 1]), _along(_from, d), 0.5);
    }

    final front = _mix2((h[0], h[1]), thrown(0), kick), back = _mix2((h[6], h[7]), thrown(6), kick);
    return ArmPose(front: front, back: back, shoulder: (0, 0), elbow: (0, 0), grip: front, angle: _mix(_axis, _mix(axisOf(hero, 'musket2'), _axis, 0.5), kick));
  }

  static double _far((double, double) a, (double, double) b) => math.sqrt((a.$1 - b.$1) * (a.$1 - b.$1) + (a.$2 - b.$2) * (a.$2 - b.$2));

  /// How far the hand that holds the weapon is beside the line on which the shot leaves, and how far the weapon is
  /// turned away from it. The white dots lie on that line.
  (double, double) aside(Arms p) {
    final k = poseOf(p);
    return ((k.grip.$2 - _from.$2) * _ca - (k.grip.$1 - _from.$1) * _sa, k.angle - _axis);
  }

  /// Aiming high into the sky he does not fall over backwards: his back leans only so far (radians), and his arms lift the weapon the rest.
  static const leansBack = 0.36;

  /// Around these places his arm with the bow turns, both arms with a gun, and his head.
  (double, double) get _hinge => arm.isBow ? (9, -20) : (-3, -23);
  static (double, double) _turnedAbout((double, double) at, double x, double y, double by) {
    final dx = x - at.$1, dy = y - at.$2, ca = math.cos(by), sa = math.sin(by);
    return (at.$1 + dx * ca + dy * sa, at.$2 - dx * sa + dy * ca);
  }

  /// The arms [m] with the weapon lifted by [raise] (radians) above the line of his body. The hand on the string goes [along] with it.
  ArmPose raised(ArmPose m, double raise, double along) {
    if (raise == 0) return m;
    (double, double) lift((double, double) p, double by) => _turnedAbout(_hinge, p.$1, p.$2, by);
    final hand = raise * along;
    return ArmPose(front: lift(m.front, raise), back: lift(m.back, hand), shoulder: m.shoulder, elbow: lift(m.elbow, hand), grip: lift(m.grip, raise), angle: m.angle - raise, arrow: m.arrow, long: m.long, behind: m.behind, fanned: m.fanned, slid: m.slid, turned: hand);
  }

  /// Where the fingers on the string are and the arrow points when he lets go with his arms lifted by [raise], measured from his sash.
  ((double, double), double) letsGo(double raise) {
    final m = raised(poseOf(const Arms._(1)), raise, 1);
    return (m.back, m.angle);
  }

  /// The end of the barrel then, or the place where an arrow leaves the bow.
  (double, double) mouth(double raise) {
    final (x, y) = muzzleOf(hero, arm);
    return _turnedAbout(_hinge, x * _ca + y * _sa, x * _sa - y * _ca, raise);
  }

  /// How far his breath lifts a place: chest, arms and head, never his legs.
  static double _breath(double y, double t) => y > 6 ? 0 : 0.55 * smooth((6 - y) / 28) * (1 - math.cos(t * 1.6535));

  /// The robe of a standing hero moves a little between sash and hem. The hem is
  /// at 40 and his legs begin there, so nothing may move from 36 on.
  static double _sway(double y, double t) => y < 8 || y > 36 ? 0 : 1.1 * smooth((y - 8) / 14) * (1 - smooth((y - 24) / 12)) * math.sin(t * 1.6755 + y * 0.06);

  /// The loose end of the falconer's headcloth in the wind. Nobody else has one:
  /// on the others this place shows an elbow, the quiver and a leg.
  double _wind(double x, double y, double t) =>
      hero != falconer || x > -8 || y < -20 || y > 8 ? 0 : 1.5 * smooth((-8 - x) / 6) * smooth((y + 20) / 12) * (1 - smooth((y - 3) / 5)) * math.sin(t * 5 + y * 0.16);

  /// The upper body with the weapon. [twang] shakes the string after a shot and
  /// [t] is the time, for the wind. [lean] is how far the canvas is turned for it, and [up] how far it was moved before that:
  /// his waist bends, so that his belt stays on his legs.
  /// While he throws ([act]) it is [s] seconds since he began.
  void body(Canvas c, Arms p, {double twang = 0, double t = 0, double lean = 0, Offset up = Offset.zero, Throw? act, double s = 0, double raise = 0}) {
    final low = act?.pose(s, p) ?? poseOf(p), m = raised(low, raise, act != null && s < act.kind.busy ? act.along(s) : p.along), cl = math.cos(lean), sl = math.sin(lean);
    final busy = act != null && s < act.kind.busy, arms = busy ? act.arms(s) : p, full = act?.arrows(s) ?? true, thing = act != null && act.holds(s);
    (double, double) waist(double x, double y) {
      final k = smooth((y + 12) / 11);
      if (k == 0) return (0, 0);
      final dx = x - up.dx, dy = y - up.dy;
      return (k * (dx * cl + dy * sl - x), k * (dy * cl - dx * sl - y));
    }

    // looking up, his head and his back go with his arms
    (double, double) look(double x, double y) {
      if (raise == 0) return (x, y);
      final k = smooth((-15 - y) / 16);
      return k == 0 ? (x, y) : _turnedAbout((-3, -22), x, y, raise * 0.3 * k);
    }

    if (!p.isBow && act == null) return _gunner(c, low, m, t, waist, look, raise);
    final a = _shape;
    final (gx, gy) = m.grip;
    final (bx, by) = m.back;
    if (m.behind && full) _arrows(c, m, arms);
    if (thing && act.hidden(s)) act._thing(c, m, s);
    // his stretched arm bends a little, so that the bow stays on the line of the shot
    final fx = low.front.$1 - a.front.$1, fy = low.front.$2 - a.front.$2, tall = act?.tall(s) ?? 1.0;
    if (!p.isBow) {
      // with a gun he wears no quiver
      final (qx, qy) = a.quiver;
      final (ox, oy) = a.mouth;
      final dx = qx - ox, dy = qy - oy, d = math.sqrt(dx * dx + dy * dy), ux = dx / d, uy = dy / d;
      Offset at(double along, double beside) => Offset(ox + ux * along - uy * beside, oy + uy * along + ux * beside);
      c.save();
      c.clipPath(Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(const Rect.fromLTRB(-90, -120, 90, 90))
        ..addPolygon([at(-8, -14), at(-8, 1), at(-1, 6), at(24, 8), at(24, -15)], true));
    }
    _flex('aim', box: a.aim).draw(c, (x, y) {
      final f = Flex.arm(x, y, 9, -20, a.front.$1, a.front.$2);
      final (wx, wy) = waist(x, y);
      final px = x + fx * f + _wind(x, y, t), py = y + fy * f + (tall - 1) * math.min(0, y + 10) * (1 - f);
      if (raise == 0) return (px - x + wx, py - y + wy);
      // his stretched arm turns in the shoulder as one piece, all the rest is his chest and his head
      final (ax, ay) = _turnedAbout(_hinge, px, py, raise);
      final (qx, qy) = look(px, py);
      final k = Flex.limb(x, y, 9, -20, a.front.$1, a.front.$2);
      return (_mix(qx, ax, k) - x + wx, _mix(qy, ay, k) - y + wy);
    });
    if (!p.isBow) c.restore();
    c.save();
    if (p.isBow) {
      c.translate(gx, gy);
      c.rotate(m.angle);
      final held = arms.at >= arms.nocked, x = bx - gx, y = by - gy;
      _bow(c, arms.string, twang, hand: held ? Offset(x * math.cos(m.angle) + y * math.sin(m.angle), y * math.cos(m.angle) - x * math.sin(m.angle)) : null);
    } else {
      // it stays where it was: only his hand has left the trigger
      final (hx, hy) = _gunPose(0).back;
      c.translate(hx, hy);
      c.rotate(m.angle);
      _gun(c, grip: 0.185);
    }
    c.restore();
    if (!m.behind && full) _arrows(c, m, arms);
    final ahead = thing && !act.hidden(s);
    if (ahead && act.kind != Strike.push) act._thing(c, m, s);
    _sleeve(c, m);
    // his other hand once more, on top of the bow
    final (hl, ht, hr, hb) = a.hand;
    final (l, top, w, h) = a.aim;
    final img = art[pic('aim')], k = img.width / w, n = img.height / h;
    c.save();
    c.translate(m.front.$1, m.front.$2);
    c.rotate(-raise);
    c.drawImageRect(img, Rect.fromLTRB((hl - l) * k, (ht - top) * n, (hr - l) * k, (hb - top) * n), Rect.fromLTRB(hl, ht, hr, hb).shift(Offset(-a.front.$1, -a.front.$2)), _p);
    c.restore();
    // his fist is behind the shield
    if (ahead && act.kind == Strike.push) act._thing(c, m, s);
  }

  /// The arrows in his hand, the last one on top.
  List<HeldArrow> arrowsOf(ArmPose m, Arms p) => [
        // in the rain: those of the next pull hang below the string
        for (final more in p.keeps ?? const <double>[]) HeldArrow((p.quick ? _axis + spare : _mix(m.arrow, _axis + spare, m.fanned)) + more, m.long, m.slid * math.max(m.long, 0.7), 0),
        if (p.holds)
          for (var i = p.stack - 1; i >= 0; i--)
            // those that go later lie below the first one, and move up when it is gone
            for (final by in p.fan.reversed) HeldArrow(m.arrow - by * (p.fan == Throw.bundle ? math.max(0.35, m.fanned) : m.fanned), m.long, m.slid * math.max(m.long, 0.7), 2.7 * (i + 1 - p.slide) * m.fanned),
      ];

  /// How far the head of an arrow is from its end.
  static final double arrowLong = spriteSize['fx_arrow']!.$1 * 0.8 - 2;

  void _arrows(Canvas c, ArmPose m, Arms p) {
    c.save();
    c.translate(m.back.$1, m.back.$2);
    c.rotate(-m.turned);
    for (final a in arrowsOf(m, p)) {
      c.save();
      c.rotate(a.angle);
      // his fist is always at the same place of the shaft, however the arrow is turned towards us
      c.translate(-a.slid, a.below);
      c.scale(a.long, 1);
      _arrow(c);
      c.restore();
    }
    c.restore();
  }

  /// The arm that shoots: its sleeve hangs on the shoulder, and the forearm with the fist on the elbow.
  void _sleeve(Canvas c, ArmPose m) {
    final a = _shape;
    void part(String id, (double, double, double, double) box, (double, double) at, (double, double) end, (double, double) painted) {
      final (l, t, w, h) = box;
      final img = art[pic(id)], dx = end.$1 - at.$1, dy = end.$2 - at.$2;
      c.save();
      c.translate(at.$1, at.$2);
      c.rotate(math.atan2(dy, dx));
      c.scale(math.sqrt(dx * dx + dy * dy) / _far(painted, (0, 0)), 1);
      c.rotate(-math.atan2(painted.$2, painted.$1));
      c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), Rect.fromLTWH(l, t, w, h), _p);
      c.restore();
    }

    part('sleeve', a.sleeve, m.shoulder, m.elbow, a.elbow);
    part('fore', a.fore, m.elbow, m.back, a.fist);
  }

  /// With a gun in both hands. The kick moves his arms, never the picture.
  /// [low] is how they were before he lifted them.
  void _gunner(Canvas c, ArmPose low, ArmPose m, double t, (double, double) Function(double x, double y) waist, (double, double) Function(double x, double y) look, double raise) {
    final h = heroHands['${_id}_musket1']!, fx = low.front.$1 - h[0], fy = low.front.$2 - h[1], bx = low.back.$1 - h[6], by = low.back.$2 - h[7];
    _flex('musket1').draw(c, (x, y) {
      final f = Flex.arm(x, y, 9, -26, h[0], h[1]), g = Flex.arm(x, y, -9, -26, h[6], h[7]);
      final (wx, wy) = waist(x, y);
      if (raise == 0) return (fx * f + bx * g + wx + _wind(x, y, t), fy * f + by * g + wy);
      final px = x + fx * f + bx * g + _wind(x, y, t), py = y + fy * f + by * g;
      final (ax, ay) = _turnedAbout(_hinge, px, py, raise);
      final (hx, hy) = look(px, py);
      final k = math.max(f, g);
      return (_mix(hx, ax, k) - x + wx, _mix(hy, ay, k) - y + wy);
    });
    c.save();
    c.translate(m.back.$1, m.back.$2);
    c.rotate(m.angle);
    _gun(c, grip: 0.185);
    c.restore();
    void hand(bool front, double x, double y, (double, double) at) {
      c.save();
      c.translate(at.$1, at.$2);
      c.rotate(-raise);
      c.translate(-x, -y);
      _hand(c, 'musket1', 'musket1', front: front);
      c.restore();
    }

    hand(true, h[0], h[1], m.front);
    hand(false, h[6], h[7], m.back);
  }

  void _hold(Canvas c, String part, String pose) {
    final (back, front) = handsOf(hero, pose);
    final axis = axisOf(hero, pose), reach = math.sqrt(math.pow(front.$1 - back.$1, 2) + math.pow(front.$2 - back.$2, 2));
    c.save();
    c.translate(back.$1, back.$2);
    c.rotate(axis);
    if (arm.isBow) {
      c.save();
      c.translate(reach, 0);
      _bow(c, 1, 0, hand: Offset(-reach, 0));
      c.restore();
      _arrow(c);
    } else {
      _gun(c, grip: 0.185);
    }
    c.restore();
    _hand(c, part, pose, front: true);
    _hand(c, part, pose, front: false);
  }

  /// An arrow with its end just behind the hand on the string.
  void _arrow(Canvas c) {
    final (w, h) = spriteSize['fx_arrow']!;
    final img = art['fx_arrow'];
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), Rect.fromLTWH(-2, -h * 0.4, w * 0.8, h * 0.8), _p);
  }

  /// A gun lying along the x axis, with the place [grip] (share of its length)
  /// at (0, 0). Every barrel ends at the same height, where the shots leave.
  void _gun(Canvas c, {required double grip}) {
    final shape = weaponShape[arm.id], first = weaponShape[firstGun], h = gunLength / shape[0], img = art['wp_${arm.id}'];
    final top = -h * shape[3] - (first[2] - first[3]) * gunLength / first[0];
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), Rect.fromLTWH(-gunLength * grip, top, gunLength, h), _p);
  }

  // ---- the bow, bent by the string ----

  static const _rows = 14;
  static final Float32List _pos = Float32List((_rows + 1) * 4), _tex = Float32List((_rows + 1) * 4);
  static final Uint16List _idx = Uint16List.fromList([
    for (var i = 0; i < _rows; i++) ...[i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2],
  ]);
  late final Paint _wood = Paint()
    ..filterQuality = FilterQuality.medium
    ..shader = ImageShader(_bowPic, TileMode.clamp, TileMode.clamp, Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]), filterQuality: FilterQuality.medium);

  /// Where the string is when nobody pulls it.
  double get _restX => (weaponShape[arm.id][2] - weaponShape[arm.id][1]) * bowLength * weaponShape[arm.id][0];

  /// The bow with its grip at (0, 0), shooting along the x axis. [hand] is where
  /// the string is held; without it the string is straight.
  void _bow(Canvas c, double pull, double twang, {Offset? hand}) {
    final shape = weaponShape[arm.id], img = _bowPic, w = bowLength * shape[0];
    // the tips come back and closer together
    (double, double) bend(double u, double v) {
      final far = (v - 0.5) * 2, k = far * far * pull;
      return ((u - shape[1]) * w - 8.5 * k, (v - 0.5) * bowLength * (1 - 0.07 * k));
    }

    final (sx0, sy0) = bend(shape[2], shape[3]);
    final (sx1, sy1) = bend(shape[2], shape[4]);
    final line = Path()..moveTo(sx0, sy0);
    if (hand != null) {
      line.lineTo(hand.dx, hand.dy);
    } else {
      line.quadraticBezierTo((sx0 + sx1) / 2 + twang, (sy0 + sy1) / 2, sx1, sy1);
    }
    if (hand != null) line.lineTo(sx1, sy1);
    c.drawPath(line, _string(1.9, const Color(0xFF3A1D0E)));
    c.drawPath(line, _string(0.9, const Color(0xFFFFF4DC)));
    var k = 0;
    for (var i = 0; i <= _rows; i++) {
      final v = i / _rows;
      for (final u in const [0.0, 1.0]) {
        final (x, y) = bend(u, v);
        _tex[k] = u * img.width;
        _pos[k++] = x;
        _tex[k] = v * img.height;
        _pos[k++] = y;
      }
    }
    final mesh = Vertices.raw(VertexMode.triangles, _pos, textureCoordinates: _tex, indices: _idx);
    c.drawVertices(mesh, BlendMode.srcOver, _wood);
    mesh.dispose();
  }

  static Paint _string(double width, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;
}
