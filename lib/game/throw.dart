part of 'hero.dart';

/// What his own hands do for a big strike. He reaches behind his back, takes a bundle of arrows, the spear, the net or the shield, and
/// lets it go himself: nothing starts in the air. It begins with the pose he has at that moment ([start]), and ends with his hand at
/// the quiver or back at the trigger, where his shooting goes on.
class Throw {
  Throw(this.by, this.kind, this.start)
      : _first = by.poseOf(start),
        _full = start.isBow && by.arrowsOf(by.poseOf(start), start).isNotEmpty {
    final a = by._shape;
    final (qx, qy) = _back;
    // from the drawn string he goes back with it before he leaves it
    final hand = [(0.0, _first.back.$1, _first.back.$2, true)], elbow = [(0.0, _elbow0.$1, _elbow0.$2, true)];
    if (_let > 0) {
      hand.add((_let, by._rest.$1, by._rest.$2, false));
      elbow.add((_let, by._rest.$1 - 14, by._rest.$2 + 7.5, false));
    }
    hand.add((takes, qx, qy, true));
    elbow.add((takes, qx - 9, qy + 13, true));
    void to(double t, (double, double) h, (double, double) e, [bool stop = false]) {
      // measured from his shoulder, along the line of the shot
      final (hx, hy) = by._along(a.shoulder, h.$1, h.$2);
      final (ex, ey) = by._along(a.shoulder, e.$1, e.$2);
      hand.add((t, hx, hy, stop));
      elbow.add((t, ex, ey, stop));
    }

    if (kind == Strike.push) {
      // to his chest, a hard push with the whole arm, and back behind him
      to(0.27, (1, -6), (-12, 5));
      to(0.32, (13, -6), (2, 10));
      to(pushAt + 0.02, (29, -7), (14, 0), true);
      to(pushAt + 0.08, (28.5, -6.5), (13.6, 0.4), true);
      to(0.49, (8, -4), (-1, 11));
    } else {
      // over his shoulder, like a javelin
      to(0.235, (-9, -17), (-14, -4));
      to(0.275, (-9.5, -17), (-13, -5));
      to(0.315, (-1, -27), (-4, -13.5));
      to(go, (28, -14), (13, -5));
      to(go + 0.06, (29, 0), (13, 3));
      to(0.49, (9, 6), (0, 13));
    }
    hand.add((kind.busy, qx, qy, true));
    elbow.add((kind.busy, qx - 9, qy + 13, true));
    _hand = _Way(hand);
    _arm = _Way(elbow);
  }

  final HeroPainter by;
  final Strike kind;
  final Arms start;
  final ArmPose _first;

  /// He had an arrow in his hand: it goes back into the quiver.
  final bool _full;
  late final _Way _hand, _arm;

  /// When his hand is behind his back, and how long it then takes to be at the string or at the trigger again.
  static const takes = 0.17, after = 0.16;
  double get _let => start.isBow && start.at >= start.nocked ? 0.05 : 0;

  /// When it leaves his hand.
  double get go => switch (kind) { Strike.rain => rainGo, Strike.net => seineGo, Strike.push => pushAt, _ => spearAt };

  /// Behind a gun he keeps his head down. He stands up for the throw and goes down again, and here is how tall his upper body is.
  double tall(double s) {
    if (start.isBow) return 1;
    final low = heroPart['${by._id}_musket1']!.$2 + 10, high = by._shape.aim.$2 + 10;
    return _mix(low / high, 1, smooth(s / 0.13) * (1 - smooth((s - kind.busy) / after)));
  }

  /// He goes on shooting then. After the rain his string has just let go, as after every other shot.
  double get over => kind.busy + (kind == Strike.rain ? 0 : after);

  (double, double) get _back {
    final a = by._shape;
    return (_mix(a.quiver.$1, a.mouth.$1, 0.4), _mix(a.quiver.$2, a.mouth.$2, 0.4));
  }

  (double, double) get _elbow0 => start.isBow ? _first.elbow : (_first.back.$1 - 15, _first.back.$2 + 6);

  /// The way into the quiver.
  double get _into {
    final a = by._shape;
    return math.atan2(a.mouth.$2 - a.quiver.$2, a.mouth.$1 - a.quiver.$1);
  }

  /// The arrows of the rain: a whole bundle on one string. Those for the next pulls hang closer together in his hand.
  static const bundle = [0.0, 0.04, -0.04, 0.08, -0.08, 0.12, -0.12, 0.16, -0.16];
  static final List<double> _more = [for (final by in bundle) by * 0.35];

  /// How bow and string are at [s].
  Arms arms(double s) {
    if (kind == Strike.rain && s >= takes) {
      if (s < go) return Arms._(Arms.toQuiver + (1 - Arms.toQuiver) * (s - takes) / (go - takes), fan: bundle, keeps: _more);
      // all of them came out of the quiver together, and he pulls again and again without reaching back
      final n = math.min(rainWaves - 2, ((s - go) / rainEvery + 1e-9).floor()), at = math.min(1.0, (s - go) / rainEvery - n), turns = at >= 0.12;
      return Arms._(math.max(0, at), quick: true, fan: bundle, holds: turns, keeps: n < rainWaves - 2 || !turns ? _more : const []);
    }
    // the string goes back to its place, and nobody holds it any more
    if (!start.isBow) return start.to(0.1);
    // and the arrow he had stays in his hand until it is back in the quiver
    return s < _let ? start.to(_mix(start.at, start.nocked, smooth(s / _let)), holds: _full) : start.to(0.1, holds: _full);
  }

  /// How far he looks up into the sky for the rain, 0-1, [s] seconds after he began.
  static double up(double s) => smooth(s / 0.3) * (1 - smooth((s - Strike.rain.busy - 0.04) / 0.22));

  /// How far his hand goes with the bow when he lifts it ([Arms.along]).
  double along(double s) => kind != Strike.rain ? 0 : (s < takes ? 1 - smooth(s / takes) : arms(s).along);

  /// His arms at [s] seconds after he began, and [now] is what they do when he shoots again.
  ArmPose pose(double s, Arms now) {
    if (kind == Strike.rain && s >= takes) return by.poseOf(arms(s));
    final grip = start.isBow ? _mix2(_first.grip, by._grip, smooth(s / 0.14)) : _first.grip;
    var hand = _hand.at(s), elbow = _arm.at(s);
    var arrow = _first.arrow, long = _first.long, slid = _first.slid, fanned = _first.fanned;
    var behind = false;
    if (s < takes) {
      // the arrow he had goes the way back
      final k = smooth((s - _let) / (takes - _let)), turned = math.min(1.0, k / 0.75);
      arrow = _mix(arrow, _into + 0.12, turned);
      long = k < 0.75 ? _mix(long, HeroPainter._end, turned) : _mix(HeroPainter._end, 0.8, (k - 0.75) * 4);
      slid = _mix(slid, 9, k);
      fanned = fanned * (1 - turned);
      behind = k >= 0.75;
    } else if (s >= kind.busy) {
      final k = smooth((s - kind.busy) / after), to = by.poseOf(now);
      hand = _mix2(hand, to.back, k);
      elbow = _mix2(elbow, now.isBow ? to.elbow : (to.back.$1 - 15, to.back.$2 + 6), k);
      final out = math.min(1.0, k / 0.3);
      return ArmPose(front: start.isBow ? (_mix(grip.$1, to.grip.$1, k), _mix(grip.$2, to.grip.$2, k) + 2.6) : to.front, back: hand, shoulder: _mix2(_shoulder(elbow, s), now.isBow ? to.shoulder : _shoulder(elbow, s), k), elbow: elbow,
          grip: start.isBow ? _mix2(grip, to.grip, k) : to.grip, angle: to.angle, arrow: _mix(_into + 0.12, to.arrow, k), long: (now.quick ? 1 : to.long) * _mix(HeroPainter._end, 1, out), behind: to.behind || out < 1 && now.quick, slid: math.max(to.slid, 9 * (1 - k)), fanned: to.fanned * k);
    }
    return ArmPose(front: start.isBow ? (grip.$1, grip.$2 + 2.6) : _first.front, back: hand, shoulder: _shoulder(elbow, s), elbow: _kept(elbow, hand), grip: grip, angle: _first.angle, arrow: arrow, long: long, behind: behind, slid: slid, fanned: fanned);
  }

  /// Reaching forward, his shoulder comes along.
  (double, double) _shoulder((double, double) elbow, double s) {
    final a = by._shape, reach = smooth((elbow.$1 - a.shoulder.$1 - 4) / 12);
    return (a.shoulder.$1 + 2.4 * reach, a.shoulder.$2 - 0.6 * reach + (tall(s) - 1) * (a.shoulder.$2 + 10));
  }

  /// His forearm is always about as long as it is.
  (double, double) _kept((double, double) elbow, (double, double) hand) {
    final long = HeroPainter._far(by._shape.fist, (0, 0)), dx = elbow.$1 - hand.$1, dy = elbow.$2 - hand.$2, d = math.max(1.0, math.sqrt(dx * dx + dy * dy)), l = d.clamp(long * 0.8, long * 1.08);
    return (hand.$1 + dx / d * l, hand.$2 + dy / d * l);
  }

  /// Whether the arrows of [arms] are in his hand.
  bool arrows(double s) => s < takes ? _full : kind == Strike.rain || s >= kind.busy && start.isBow;

  // ---- the spear, the net and the shield ----

  /// How large each of them is, in the hand and in the air.
  static const spearSize = 0.8, netSize = 0.4, shieldSize = 52.0;

  /// Where his hand is on the spear, from its end.
  static const _held = 0.42;

  /// It is in his hand between these two moments.
  bool holds(double s) => kind != Strike.rain && s >= takes - 0.02 && s < (kind == Strike.push ? kind.busy + 0.02 : go);

  /// It comes from behind his back, and the shield goes there again.
  bool hidden(double s) => s < 0.225 || kind == Strike.push && s > 0.505;

  /// How it is turned (y down), and how long it looks: coming out from behind him it points at us.
  (double, double) lies(double s) {
    final axis = by._axis;
    if (kind == Strike.push) {
      // he turns it: from the edge to its face, and back to the edge when it goes behind him
      final k = s < 0.4 ? (s < 0.225 ? 0.0 : smooth((s - 0.225) / 0.07)) : smooth((0.505 - s) / 0.08);
      return (axis, k);
    }
    final out = smooth((s - 0.225) / 0.06), long = s < 0.225 ? _mix(0.06, 0.3, smooth((s - takes + 0.02) / 0.075)) : _mix(0.3, 1, out);
    // the net swings once around over his head
    if (kind == Strike.net) return (_mix(_into, axis + 2 * math.pi - 0.3, smooth((s - takes) / (go - takes + 0.02))), long);
    return (_mix(_into + 0.12, axis, out), long);
  }

  /// The middle of it at the moment he lets go, measured like his hand.
  (double, double) get leaves {
    final (x, y) = _hand.at(go);
    final (a, _) = lies(go);
    final far = kind == Strike.net ? 0.5 * spriteSize['fx_net']!.$1 * netSize : (0.5 - _held) * spriteSize['fx_spear']!.$1 * spearSize;
    return (x + far * math.cos(a), y + far * math.sin(a));
  }

  void _thing(Canvas c, ArmPose m, double s) {
    final (angle, long) = lies(s);
    c.save();
    // the shield comes up from behind his back, and sinks down there again
    final down = kind != Strike.push ? 0.0 : 20 * (s < 0.225 ? 1 - smooth((s - takes + 0.02) / 0.06) : smooth((s - 0.505) / 0.055));
    c.translate(m.back.$1, m.back.$2 + down);
    c.rotate(angle);
    void lay(String name, Rect at) {
      final img = by.art[name];
      c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), at, by._p);
    }

    switch (kind) {
      case Strike.push:
        // seen from its edge at first, and a little from the side when he pushes
        final wide = shieldSize * _mix(0.09, 0.78, long), high = shieldSize * _mix(0.86, 1, long);
        lay('ic_buckler', Rect.fromCenter(center: const Offset(4, 0), width: wide, height: high));
      case Strike.net:
        final (w, h) = spriteSize['fx_net']!;
        c.scale(math.max(long, 0.5));
        lay('fx_net', Rect.fromLTWH(-3, -h / 2 * netSize + 1, w * netSize, h * netSize));
      default:
        final (w, h) = spriteSize['fx_spear']!;
        final l = w * spearSize;
        c.scale(long, math.min(1, long * 3.4));
        // the shaft lies in the upper part of the picture, over its ribbon
        lay('fx_spear', Rect.fromLTWH(-l * _held, -h * spearSize * 0.21, l, h * spearSize));
    }
    c.restore();
  }
}
