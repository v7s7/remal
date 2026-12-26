import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../core/art_data.g.dart';
import '../core/balance.dart';
import 'art.dart';
import 'flex.dart';
import 'shapes.dart';

/// What his arms do at one moment: on the way from one key picture to the next.
class Arms {
  const Arms(this.from, this.to, this.k, {this.string = 0, this.loaded = true});

  final String from, to;
  final double k;

  /// How far the string is drawn, 0-1, and whether he holds an arrow.
  final double string;
  final bool loaded;

  // the weapon stays on the way of the shot all the time: only his free hand moves
  static const _bow = [(0.0, 'draw4'), (0.20, 'draw1'), (0.58, 'draw3'), (0.82, 'draw4')];

  /// With a quick bow there is no time for the quiver: he keeps the next arrows
  /// in his hand.
  static const _quickBow = [(0.0, 'draw4'), (0.30, 'draw3'), (0.82, 'draw4')];
  static const quickRate = 3.3;
  static const _gun = [(0.0, 'musket1'), (0.035, 'musket2'), (0.11, 'musket2'), (0.32, 'musket1')];

  static Arms _at(List<(double, String)> keys, double t, {double string = 0, bool loaded = true}) {
    for (var i = 1; i < keys.length; i++) {
      final (t1, b) = keys[i];
      if (t >= t1) continue;
      final (t0, a) = keys[i - 1];
      return Arms(a, b, a == b ? 0 : smooth((t - t0) / (t1 - t0)), string: string, loaded: loaded);
    }
    return Arms(keys.last.$2, keys.last.$2, 0, string: string, loaded: loaded);
  }

  /// [reload] is 0 right after a shot and 1 at the next. At the very beginning
  /// he already has his hand on the quiver.
  static Arms bow(double reload, {bool fresh = false, double rate = 1}) {
    if (rate > quickRate) return _at(_quickBow, fresh ? math.max(0.3, reload) : reload, string: smooth((reload - 0.36) / 0.46), loaded: reload > 0.3);
    return _at(_bow, fresh ? math.max(0.20, reload) : reload, string: smooth((reload - 0.5) / 0.32), loaded: reload > 0.2);
  }

  /// [since] is the time after the last shot and [every] the time between two.
  static Arms gun(double since, double every) => _at(_gun, since / math.min(1, every / 0.62));
}

/// One key picture: where the hands are painted, where they go so that the weapon
/// stays on the way of the shot, and how it lies in them.
class _Key {
  const _Key(this.front, this.back, this.toFront, this.toBack, this.grip, this.angle);

  final (double, double) front, back, toFront, toBack, grip;
  final double angle;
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
  Flex _flex(String pose, {int cols = 11, int rows = 14}) => _flexes.putIfAbsent(pose, () {
        final (l, t, w, h) = heroPart['${_id}_$pose']!;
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

  /// Where his front hand and the hand on the string or trigger are.
  ((double, double), (double, double)) handsAt(Arms p) => (_mix2(_key(p.from).toFront, _key(p.to).toFront, p.k), _mix2(_key(p.from).toBack, _key(p.to).toBack, p.k));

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

  /// The hand at the quiver in the picture `draw1` of every hero.
  static const _quiver = [(-19.0, -33.0), (-19.0, -33.0), (-19.0, -33.0), (-19.0, -33.0), (-19.0, -33.0), (-16.0, -31.0), (-16.4, -32.8)];

  final Map<String, _Key> _keys = {};
  _Key _key(String pose) => _keys.putIfAbsent(pose, () {
        final h = heroHands['${_id}_$pose']!, front = (h[0], h[1]), a = axisOf(hero, _shoots), from = handsOf(hero, _shoots).$1;
        // the closest place on the line on which the shot leaves; the kick of a gun
        // may throw it half off
        final near = pose == 'musket2' ? 0.5 : 1.0;
        (double, double) on((double, double) p) {
          final d = (p.$1 - from.$1) * math.cos(a) + (p.$2 - from.$2) * math.sin(a);
          return _mix2(p, (from.$1 + d * math.cos(a), from.$2 + d * math.sin(a)), near);
        }

        // reaching into the quiver he holds only the bow
        if (h.length < 8) {
          final grip = on((h[0] + 3, h[1] - 2.6));
          return _Key(front, _quiver[hero], (grip.$1, grip.$2 + 2.6), _quiver[hero], grip, a);
        }
        final held = handsOf(hero, pose).$2, grip = on(held);
        return _Key(front, (h[6], h[7]), (grip.$1 + front.$1 - held.$1, grip.$2 + front.$2 - held.$2), on((h[6], h[7])), grip, _mix(axisOf(hero, pose), a, near));
      });

  /// How far the hand that holds the weapon is beside the line on which the shot leaves, and how far the weapon is
  /// turned away from it. The white dots lie on that line.
  (double, double) aside(Arms p) {
    final a = axisOf(hero, _shoots), from = handsOf(hero, _shoots).$1, k = _key(p.from), l = _key(p.to);
    double far(_Key k) => (k.grip.$2 - from.$2) * math.cos(a) - (k.grip.$1 - from.$1) * math.sin(a);
    return (_mix(far(k), far(l), p.k), _mix(k.angle, l.angle, p.k) - a);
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
  /// [t] is the time, for the wind.
  void body(Canvas c, Arms p, {double twang = 0, double t = 0}) {
    final a = _key(p.from), b = _key(p.to), k = p.k;
    final (front, back) = handsAt(p);
    final grip = _mix2(a.grip, b.grip, k), angle = _mix(a.angle, b.angle, k);

    // both pictures bend until their hands are in the same place, while one
    // dissolves into the other
    (double, double) Function(double, double) toward(_Key key) {
      final fx = front.$1 - key.front.$1, fy = front.$2 - key.front.$2, bx = back.$1 - key.back.$1, by = back.$2 - key.back.$2;
      final still = fx.abs() + fy.abs() + bx.abs() + by.abs() < 0.01;
      return (x, y) {
        final air = _wind(x, y, t);
        if (still) return (air, 0);
        final f = Flex.arm(x, y, 9, -26, key.front.$1, key.front.$2), g = Flex.arm(x, y, -9, -26, key.back.$1, key.back.$2);
        return (fx * f + bx * g + air, fy * f + by * g);
      };
    }

    final mix = smooth((k - 0.22) / 0.56);
    if (mix <= 0) {
      _flex(p.from).draw(c, toward(a));
    } else if (mix >= 1) {
      _flex(p.to).draw(c, toward(b));
    } else {
      c.saveLayer(const Rect.fromLTRB(-50, -64, 62, 16), Paint());
      _flex(p.from).draw(c, toward(a), alpha: 1 - mix);
      _flex(p.to).draw(c, toward(b), alpha: mix, blend: BlendMode.plus);
      c.restore();
    }

    if (arm.isBow) {
      c.save();
      c.translate(grip.$1, grip.$2);
      c.rotate(angle);
      Offset? hand;
      if (p.string > 0) {
        final x = back.$1 - grip.$1, y = back.$2 - grip.$2, ca = math.cos(angle), sa = math.sin(angle);
        hand = Offset.lerp(Offset(_restX, 0), Offset(x * ca + y * sa, y * ca - x * sa), math.min(1, p.string * 3));
      }
      _bow(c, p.string, twang, hand: hand);
      c.restore();
      if (p.loaded) {
        c.save();
        c.translate(back.$1, back.$2);
        // out of the quiver the arrow swings forward onto the string
        c.rotate(p.from == 'draw1' ? _mix(1.0, _key('draw3').angle, k) : math.atan2(grip.$2 - back.$2, grip.$1 - back.$1));
        _arrow(c);
        c.restore();
      }
    } else {
      c.save();
      c.translate(back.$1, back.$2);
      c.rotate(angle);
      _gun(c, grip: 0.185);
      c.restore();
    }
    // his hands once more, on top of the weapon
    final (pose, key) = mix < 0.5 ? (p.from, a) : (p.to, b);
    _hand(c, pose, pose, front: true, by: Offset(front.$1 - key.front.$1, front.$2 - key.front.$2));
    _hand(c, pose, pose, front: false, by: Offset(back.$1 - key.back.$1, back.$2 - key.back.$2));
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
