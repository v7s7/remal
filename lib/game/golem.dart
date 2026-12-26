import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../core/balance.dart';
import 'creature.dart';
import 'shapes.dart';

/// A turn and a move in one: where a part of the giant is drawn.
class Place {
  const Place(this.a, this.b, this.c, this.d, this.x, this.y);

  /// Turned by [angle] around the point [px], [py], which then lies on [toX],
  /// [toY]. [stretch] makes it shorter in the direction [along], as an arm looks
  /// that points away from the viewer.
  factory Place.turn(double angle, double px, double py, {double? toX, double? toY, double stretch = 1, double along = 0}) {
    final cos = math.cos(angle), sin = math.sin(angle), nx = math.cos(along), ny = math.sin(along), k = stretch - 1;
    final a11 = 1 + k * nx * nx, a12 = k * nx * ny, a22 = 1 + k * ny * ny;
    final a = cos * a11 - sin * a12, c = cos * a12 - sin * a22, b = sin * a11 + cos * a12, d = sin * a12 + cos * a22;
    return Place(a, b, c, d, (toX ?? px) - (a * px + c * py), (toY ?? py) - (b * px + d * py));
  }

  final double a, b, c, d, x, y;

  (double, double) at(double px, double py) => (a * px + c * py + x, b * px + d * py + y);

  Float64List get matrix => Float64List.fromList([a, b, 0, 0, c, d, 0, 0, 0, 0, 1, 0, x, y, 0, 1]);
}

/// Where every part of the sand giant is at one moment: only numbers, so the
/// tests can check them without a picture. He stands on the point (0, 0), up
/// is less than 0, and the hero is on his left.
class GolemPose {
  /// [go]: how fast he walks over the ground, 1 is 10 units a second.
  GolemPose(this.def, double step, double seed, {double go = 1, double lift = 0, double threw = 9, double rage = 9, double bend = 1}) {
    final w = def.w, h = def.h;
    double px(double u) => (u - 0.5) * w;
    double py(double v) => (v - 1) * h;

    // ---- his steps: a foot stands still on the sand, then comes up and stamps
    final p = step / stride + seed / 2;
    final hit = _hit((2 * p - (2 * p).floorToDouble()) * stride / 2) * bend;
    final sway = math.cos(2 * math.pi * (p + _swing / 2)) * bend;
    final (turnL, upL) = _leg(p, _reachL * go);
    final (turnR, upR) = _leg(p + 0.5, _reachR * go);
    legL = _stand(turnL * bend, upL * bend, px(_hipL.$1), py(_hipL.$2), px(0.14), px(0.415), py(0.977));
    legR = _stand(turnR * bend, upR * bend, px(_hipR.$1), py(_hipR.$2), px(0.66), px(0.895), py(0.98));

    // ---- the boulder: both arms up behind his head, and he brings it up
    final k = lift * bend, since = bend < 1 ? 9.0 : threw;
    final up = [_rise(k / 0.52), _rise((k - 0.07) / 0.52)], let = [_fling(since), _fling(since - 0.04)];
    final raise = [for (var i = 0; i < 2; i++) up[i].abs() > let[i].abs() ? up[i] : let[i]];
    final crouch = math.sin(math.pi * (k / 0.3).clamp(0.0, 1.0));
    final tall = math.max(smooth((k - 0.5) / 0.3), 1 - smooth(since / 0.15)), back = math.max(smooth((k - 0.6) / 0.3), 1 - smooth(since / 0.1));
    // he throws his weight after it
    final lunge = since >= 0.9 ? 0.0 : math.sin(math.pi * math.min(1, since / 0.5)) * math.exp(-2 * since);
    final fury = (rage >= 0.9 ? 0.0 : smooth(rage / 0.15) * (1 - smooth((rage - 0.45) / 0.45))) * bend, shiver = fury * math.sin(rage * 46);
    raised = math.max(raise[0].abs(), raise[1].abs()).clamp(0.0, 1.0);

    final bx = 1.3 * sway + 1.0 * back - 2.0 * lunge + 0.6 * shiver;
    final by = 2.0 * hit - 0.9 * (upL + upR) / _high * bend + 1.8 * crouch - 1.2 * tall + 1.6 * lunge + 1.8 * fury;
    final bt = 0.02 * sway + 0.035 * back - 0.06 * lunge;
    // The head keeps its place, because that is where the rules look for it:
    // the body swings under it, and moves only a little.
    final hx = px(def.head.$1), hy = py(def.head.$2);
    body = Place.turn(bt, hx, hy, toX: hx + bx, toY: hy + by);
    head = Place(1, 0, 0, 1, (0.5 * bx).clamp(-1.2, 1.2), (0.4 * by).clamp(-1.2, 1.2));

    final rx = -0.02 * w, ry = -1.02 * h, come = smooth((k - 0.4) / 0.42), wait = since < 0.9 ? 0.0 : 9 * (1 - smooth((k - 0.62) / 0.2));
    boulder = k > 0.4 ? (rx, -0.76 * h + (ry + 0.76 * h) * come, 0.62 + 0.38 * come) : null;

    Place arm(int i) {
      final side = i == 0 ? 1.0 : -1.0, shoulder = i == 0 ? _shoulderL : _shoulderR, fist = i == 0 ? _fistL : _fistR;
      final sx = px(shoulder.$1), sy = py(shoulder.$2);
      final (tx, ty) = body.at(sx, sy);
      final restX = px(fist.$1) - sx, restY = py(fist.$2) - sy, rest = math.atan2(restY, restX);
      // where his fist holds the boulder: on its side, a little under the middle
      final gx = rx - side * 21 - tx, gy = ry + 6 + wait - ty;
      var full = math.atan2(gy, gx) - rest;
      while (full * side < 0) {
        full += side * 2 * math.pi;
      }
      final r = raise[i], free = 1 - r.abs().clamp(0.0, 1.0);
      // hanging arms swing a little behind his body, and jump with every step
      final hang = (0.05 * math.cos(2 * math.pi * (p + _swing / 2) - 0.9) * bend + side * (0.03 * hit + 0.5 * fury + 0.03 * shiver)) * free;
      final short = 1 + (math.sqrt(gx * gx + gy * gy) / math.sqrt(restX * restX + restY * restY) - 1) * smooth((r - 0.4) / 0.6);
      return Place.turn(bt + r * full + hang, sx, sy, toX: tx, toY: ty, stretch: short, along: rest);
    }

    armL = arm(0);
    armR = arm(1);
  }

  /// One step with each foot.
  static const stride = 1.9;
  static const _swing = 0.32, _high = 7.0;
  static const _shoulderL = (0.235, 0.27), _fistL = (0.1, 0.62), _hipL = (0.35, 0.6);
  static const _shoulderR = (0.765, 0.275), _fistR = (0.862, 0.625), _hipR = (0.635, 0.575);

  /// How far a leg swings forward and back, so that a standing foot moves with
  /// the sand: 10 units a second for 68% of 1.9 seconds.
  static const _reachL = 0.128, _reachR = 0.118;

  final EnemyDef def;
  late final Place body, head, armL, armR, legL, legR;

  /// The middle of the boulder and its size, when he has one.
  late final (double, double, double)? boulder;

  /// 0-1: how far his arms are up.
  late final double raised;

  /// Which step he is on. A new number means that a foot has just come down:
  /// an even one for the foot on the hero's side.
  static int foot(double step, double seed) => (2 * (step / stride + seed / 2)).floor();

  /// The body sinks when a foot lands, and comes up again.
  static double _hit(double t) => (math.exp(-t / 0.14) - math.exp(-t / 0.035)) / 0.47;

  /// How far a leg is turned and lifted: a long time on the ground, then up,
  /// forward and down hard.
  static (double, double) _leg(double p, double reach) {
    final q = p - p.floorToDouble();
    if (q < 1 - _swing) return (reach * (1 - 2 * q / (1 - _swing)), 0);
    final t = (q - (1 - _swing)) / _swing;
    return (reach * (2 * smooth(t) - 1), _high * math.sin(math.pi * math.pow(t, 1.5)));
  }

  /// A leg turned around the hip, with the lowest corner of its foot on the
  /// ground.
  static Place _stand(double turn, double up, double hx, double hy, double left, double right, double sole) {
    final cos = math.cos(turn), sin = math.sin(turn);
    double low(double x) => (x - hx) * sin + (sole - hy) * cos;
    return Place.turn(turn, hx, hy, toY: hy + (sole - hy) - math.max(low(left), low(right)) - up);
  }

  /// 0-1: an arm goes up. It pulls back a little first.
  static double _rise(double t) {
    if (t <= 0) return 0;
    final s = smooth((t - 0.12) / 0.88);
    return s - 0.06 * math.sin(math.pi * math.min(1, t / 0.24)) * (1 - s);
  }

  /// 1-0: an arm comes down after the throw, a little too far, and back.
  static double _fling(double t) {
    if (t <= 0) return 1;
    if (t < 0.24) return 1 - smooth(t / 0.24);
    if (t > 0.84) return 0;
    return -0.045 * math.sin(math.pi * (t - 0.24) / 0.3) * math.exp(-(t - 0.24) / 0.18);
  }
}

class _Part {
  _Part(this.image, Rect box, EnemyDef def, Image whole) {
    double x(double px) => (px / whole.width - 0.5) * def.w;
    double y(double py) => (py / whole.height - 1) * def.h;
    left = x(box.left);
    right = x(box.right);
    top = y(box.top);
    bottom = y(box.bottom);
    mesh = Vertices.raw(
      VertexMode.triangles,
      Float32List.fromList([x(box.left), y(box.top), x(box.right), y(box.top), x(box.left), y(box.bottom), x(box.right), y(box.bottom)]),
      textureCoordinates: Float32List.fromList([0, 0, box.width, 0, 0, box.height, box.width, box.height]),
      indices: Uint16List.fromList([0, 1, 2, 1, 3, 2]),
    );
    light.shader = paint.shader = ImageShader(image, TileMode.clamp, TileMode.clamp, _same, filterQuality: FilterQuality.medium);
  }

  final Image image;

  /// Where it is in the painting, in units of the game.
  late final double left, top, right, bottom;
  late final Vertices mesh;
  final Paint paint = Paint(), light = Paint()..blendMode = BlendMode.plus;
}

final Float64List _same = Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);

/// The sand giant is one painting, cut into head, body, arms and legs. So he
/// can stamp, lift a boulder with both arms and throw it. Sand runs from his
/// joints, always straight down.
class Golem extends Creature {
  Golem(super.def, super.img, this.rock, this.rockSize) {
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    Path shape(List<(double, double)> points, {bool close = true}) {
      final p = Path()..moveTo(points.first.$1 * iw, points.first.$2 * ih);
      for (final (u, v) in points.skip(1)) {
        p.lineTo(u * iw, v * ih);
      }
      return close ? (p..close()) : p;
    }

    Image picture(Rect box, void Function(Canvas c) paint) {
      final recorder = PictureRecorder(), c = Canvas(recorder)..translate(-box.left, -box.top);
      paint(c);
      final drawn = recorder.endRecording(), image = drawn.toImageSync(box.width.round(), box.height.round());
      drawn.dispose();
      return image;
    }

    final all = Rect.fromLTWH(0, 0, iw, ih), gone = Paint()..blendMode = BlendMode.clear;
    // the painted sand hangs from his arms; it would point up when he lifts them
    final clean = picture(all, (c) {
      c.drawImage(img, Offset.zero, Paint());
      for (final d in _drips) {
        c.drawPath(shape(d), gone);
      }
    });
    final from = Paint()..shader = ImageShader(clean, TileMode.clamp, TileMode.clamp, _same);
    _Part cut(Path path) {
      final box = path.getBounds().inflate(3).intersect(all), whole = Rect.fromLTRB(box.left.floorToDouble(), box.top.floorToDouble(), box.right.ceilToDouble(), box.bottom.ceilToDouble());
      return _Part(picture(whole, (c) => c.drawPath(path, from)), whole, def, img);
    }

    final limbs = [_armL, _armR, _legL, _legR, _ruin].map(shape).toList();
    _parts = [
      cut(limbs[4]),
      cut(limbs[3]),
      cut(limbs[2]),
      cut(limbs[1]),
      cut(limbs[0]),
      _Part(
        picture(all, (c) {
          c.drawImage(clean, Offset.zero, Paint());
          for (final l in limbs) {
            c.drawPath(l, gone);
          }
          // the dark line along every cut stays on the body
          final line = Paint()
            ..shader = from.shader
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round;
          for (final (points, first, last) in [(_armL, 0, 7), (_armR, 31, 36), (_legL, 2, 8), (_legR, 25, 30), (_ruin, 2, 10)]) {
            c.drawPath(shape([for (var i = first; i <= last; i++) points[i % points.length]], close: false), line);
          }
          // dark under his head, where the body shows when it sinks
          c.drawOval(_headBox(iw, ih).deflate(2), Paint()..color = const Color(0xFF3A1D0E));
        }),
        all,
        def,
        img,
      ),
      cut(Path()..addOval(_headBox(iw, ih))),
    ];
    clean.dispose();
  }

  final Image rock;
  final (double, double) rockSize;
  late final List<_Part> _parts;

  /// 0-1 while he lifts the boulder, the seconds since he threw it, and the
  /// seconds since he got angry.
  double lift = 0, threw = 9, rage = 9, go = 1;

  /// Seconds since he was beaten: then he goes to pieces.
  double? fallen;

  static Rect _headBox(double iw, double ih) => Rect.fromCenter(center: Offset(0.4175 * iw, 0.1655 * ih), width: 0.214 * iw, height: 0.198 * ih);

  // Corners of every part, as shares of the painting's width and height. The
  // first corners of an arm or a leg run along the body.
  static const _armL = [(0.186, 0.303), (0.235, 0.322), (0.292, 0.287), (0.298, 0.3), (0.304, 0.33), (0.313, 0.37), (0.323, 0.4), (0.319, 0.425), (0.3, 0.44), (0.291, 0.452), (0.2925, 0.48), (0.2925, 0.5), (0.289, 0.527), (0.272, 0.543), (0.25, 0.558), (0.215, 0.569), (0.207, 0.575), (0.205, 0.592), (0.198, 0.62), (0.193, 0.652), (0.182, 0.68), (0.155, 0.705), (0.115, 0.718), (0.08, 0.712), (0.05, 0.7), (0.02, 0.68), (0.004, 0.63), (0.004, 0.59), (0.016, 0.548), (0.03, 0.51), (0.03, 0.488), (0.055, 0.455), (0.08, 0.436), (0.085, 0.4), (0.095, 0.376), (0.12, 0.35), (0.15, 0.343), (0.168, 0.358), (0.176, 0.37), (0.178, 0.345), (0.18, 0.32)];
  static const _armR = [(0.692, 0.302), (0.745, 0.292), (0.8, 0.28), (0.838, 0.258), (0.87, 0.268), (0.9, 0.305), (0.94, 0.303), (0.97, 0.33), (0.985, 0.37), (0.995, 0.41), (0.995, 0.46), (0.99, 0.52), (0.983, 0.55), (0.985, 0.6), (0.98, 0.66), (0.945, 0.705), (0.905, 0.72), (0.84, 0.72), (0.8, 0.702), (0.762, 0.672), (0.746, 0.638), (0.741, 0.598), (0.76, 0.563), (0.783, 0.545), (0.79, 0.52), (0.778, 0.49), (0.765, 0.455), (0.76, 0.43), (0.757, 0.42), (0.735, 0.416), (0.706, 0.408), (0.698, 0.36), (0.692, 0.33)];
  static const _legL = [(0.283, 0.585), (0.33, 0.548), (0.368, 0.524), (0.392, 0.532), (0.411, 0.556), (0.404, 0.592), (0.416, 0.602), (0.43, 0.65), (0.446, 0.686), (0.45, 0.698), (0.45, 0.725), (0.432, 0.8), (0.428, 0.85), (0.436, 0.9), (0.438, 0.955), (0.41, 0.995), (0.2, 0.997), (0.13, 0.985), (0.115, 0.94), (0.13, 0.9), (0.18, 0.87), (0.197, 0.85), (0.2, 0.79), (0.19, 0.76), (0.195, 0.71), (0.213, 0.665), (0.24, 0.635), (0.255, 0.61)];
  static const _legR = [(0.572, 0.568), (0.61, 0.552), (0.655, 0.536), (0.678, 0.528), (0.7, 0.535), (0.715, 0.57), (0.739, 0.62), (0.75, 0.665), (0.772, 0.703), (0.805, 0.712), (0.84, 0.76), (0.87, 0.82), (0.885, 0.87), (0.905, 0.92), (0.9, 0.97), (0.85, 0.998), (0.7, 0.998), (0.662, 0.975), (0.648, 0.92), (0.638, 0.875), (0.612, 0.82), (0.595, 0.768), (0.588, 0.735), (0.566, 0.7), (0.548, 0.672), (0.546, 0.645), (0.563, 0.61)];

  /// The arch on his back. An arm goes up in front of it and behind his
  /// shoulder.
  static const _ruin = [(0.54, 0.0), (0.72, 0.0), (0.72, 0.1), (0.7, 0.105), (0.655, 0.115), (0.655, 0.13), (0.635, 0.135), (0.6, 0.155), (0.556, 0.155), (0.556, 0.115), (0.54, 0.1)];
  static const _drips = [
    [(0.012, 0.672), (0.04, 0.688), (0.068, 0.699), (0.068, 0.8), (0.012, 0.8)],
    [(0.082, 0.714), (0.152, 0.708), (0.152, 0.86), (0.082, 0.86)],
    [(0.207, 0.578), (0.215, 0.569), (0.252, 0.556), (0.255, 0.64), (0.236, 0.662), (0.207, 0.662)],
    [(0.293, 0.44), (0.323, 0.427), (0.325, 0.55), (0.293, 0.55)],
    [(0.426, 0.714), (0.447, 0.7), (0.45, 0.82), (0.426, 0.82)],
    [(0.712, 0.39), (0.748, 0.393), (0.75, 0.54), (0.71, 0.54)],
    [(0.986, 0.47), (0.999, 0.47), (0.999, 0.67), (0.982, 0.67), (0.982, 0.56)],
    [(0.855, 0.716), (0.925, 0.708), (0.925, 0.895), (0.874, 0.895), (0.868, 0.86), (0.862, 0.8)],
    [(0.305, 0.424), (0.318, 0.424), (0.318, 0.435), (0.305, 0.435)],
    [(0.686, 0.989), (0.694, 0.989), (0.694, 0.996), (0.686, 0.996)],
    [(0.0, 0.605), (0.006, 0.605), (0.006, 0.618), (0.0, 0.618)],
  ];

  /// Where sand runs out: the part (as in [_parts]), the place on the
  /// painting, how long the thread is and how wide.
  static const _sand = [(4, 0.04, 0.685, 12.0, 2.6), (4, 0.117, 0.706, 18.0, 3.4), (4, 0.225, 0.558, 13.0, 3.0), (4, 0.303, 0.436, 14.0, 2.2), (2, 0.437, 0.704, 13.0, 2.6), (3, 0.722, 0.404, 16.0, 3.0), (3, 0.884, 0.712, 22.0, 3.6)];

  @override
  void draw(Canvas c, double step, double seed,
      {double flash = 0, double bend = 1, double alpha = 1, ColorFilter? tint, bool posed = false, (double, double) Function(double x, double y)? more, int? only}) {
    final pose = GolemPose(def, step, seed, go: go, lift: lift, threw: threw, rage: rage, bend: bend);
    final places = [pose.body, pose.legR, pose.legL, pose.armR, pose.armL, pose.body, pose.head];
    for (var i = 0; i < _parts.length; i++) {
      final part = _parts[i];
      c.save();
      final since = fallen;
      if (since != null) _tumble(c, i, part, places[i], since);
      c.transform(places[i].matrix);
      c.drawVertices(part.mesh, BlendMode.srcOver, part.paint..colorFilter = tint);
      if (flash > 0) {
        c.drawVertices(
          part.mesh,
          BlendMode.srcOver,
          part.light
            ..color = Color.fromRGBO(255, 255, 255, 0.62 * flash)
            ..colorFilter = const ColorFilter.mode(Color(0x59FFE3B0), BlendMode.srcATop),
        );
      }
      // where his head was the stone is broken, not black
      if (since != null && i == 5) {
        final at = _headBox(def.w, def.h).shift(Offset(-def.w / 2, -def.h));
        c.drawOval(at.deflate(0.5), Paint()..color = const Color(0xFF9A6A3C));
        c.drawOval(at.deflate(4).translate(1, 2), Paint()..color = const Color(0xFF7C5230));
      }
      c.restore();
      // the boulder comes up behind him, in front of the arch
      final b = pose.boulder;
      if (i == 0 && b != null) {
        c.drawImageRect(rock, Rect.fromLTWH(0, 0, rock.width.toDouble(), rock.height.toDouble()), Rect.fromCenter(center: Offset(b.$1, b.$2), width: rockSize.$1 * b.$3, height: rockSize.$2 * b.$3), Paint()..filterQuality = FilterQuality.medium);
      }
    }
    if (bend > 0) _pour(c, places, step, bend, pose.raised);
  }

  /// How every part of him comes to rest: when it lets go, how far it turns and
  /// rolls (the arch, the legs, the arms, the body, the head).
  static const _pieces = [(0.34, 0.16, 10.0), (0.52, 0.34, 16.0), (0.44, -0.30, -14.0), (0.12, 0.9, 30.0), (0.0, -1.2, -34.0), (0.50, -0.10, -4.0), (0.22, -2.1, -58.0)];

  /// He is only sand and stone, held together: when he is beaten his arms drop,
  /// his head rolls down, and the rest falls in a heap.
  void _tumble(Canvas c, int i, _Part part, Place place, double since) {
    final (start, far, slide) = _pieces[i];
    final t = math.max(0.0, since - start);
    // he sways once before he lets go
    final sway = 0.035 * math.sin(math.min(since, 0.5) * 11) * (1 - smooth((since - 0.3) / 0.3));
    c.rotate(sway);
    if (t <= 0) return;
    // his body is cut out of the whole painting: only its middle is seen
    final whole = i == 5;
    final (x0, y0) = place.at(whole ? -0.21 * def.w : part.left, whole ? -0.88 * def.h : part.top);
    final (x1, y1) = place.at(whole ? 0.25 * def.w : part.right, whole ? -0.34 * def.h : part.bottom);
    final mx = (x0 + x1) / 2, my = (y0 + y1) / 2;
    final hw = (x1 - x0).abs() / 2 * 0.86, hh = (y1 - y0).abs() / 2 * 0.86;
    double low(double a) => math.sin(a).abs() * hw + math.cos(a).abs() * hh;
    // the way down to the sand, and one small bounce
    final deep = math.max(0.0, -low(far) - my), down = math.sqrt(2 * deep / 900), k = down < 0.01 ? 1.0 : math.min(1.0, t / down), after = t - down;
    final bounce = after > 0 && deep > 12 ? 7 * math.max(0, math.sin(math.pi * after / 0.2)) * (after < 0.2 ? 1 : 0) : 0.0, turn = far * (0.75 * k * k + 0.25 * smooth(after / 0.3));
    c.translate(mx + slide * (0.6 * k + 0.4 * smooth(after / 0.35)), math.min(my + deep * k * k, -low(turn) + 4) - bounce);
    c.rotate(turn);
    c.translate(-mx, -my);
  }

  /// Threads of sand that get thinner on the way down.
  void _pour(Canvas c, List<Place> places, double t, double bend, double raised) {
    const rows = 6;
    final at = Float32List(_sand.length * rows * 12), colors = Int32List(_sand.length * rows * 6);
    var k = 0, n = 0;
    for (final (i, (part, u, v, long, wide)) in _sand.indexed) {
      // nothing runs out of a fist that is over his head
      final much = bend * (part >= 3 && part <= 4 ? 1 - smooth(raised * 4) : 1);
      final (x, y) = places[part].at((u - 0.5) * def.w, (v - 1) * def.h);
      (double, double, double, int) row(int j) {
        final f = j / rows, half = wide / 2 * (1 - 0.82 * f) * (0.86 + 0.14 * math.sin(t * 9 - j * 1.3 + i * 2.1));
        final alpha = (200 * math.pow(1 - f, 1.2) * much).round().clamp(0, 255);
        return (x + 0.7 * f * math.sin(t * 5 + j * 0.9 + i * 2), y + long * f, half, alpha << 24 | 0xE6C27A);
      }

      for (var j = 0; j < rows; j++) {
        final (x0, y0, h0, c0) = row(j);
        final (x1, y1, h1, c1) = row(j + 1);
        for (final (px, py, color) in [(x0 - h0, y0, c0), (x0 + h0, y0, c0), (x1 - h1, y1, c1), (x0 + h0, y0, c0), (x1 + h1, y1, c1), (x1 - h1, y1, c1)]) {
          at[k++] = px;
          at[k++] = py;
          colors[n++] = color;
        }
      }
    }
    final threads = Vertices.raw(VertexMode.triangles, at, colors: colors);
    c.drawVertices(threads, BlendMode.dst, Paint());
    threads.dispose();
  }
}
