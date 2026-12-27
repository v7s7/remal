import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../core/balance.dart';
import '../core/sim.dart';
import 'legs.g.dart';
import 'rig.dart';
import 'shapes.dart';

/// Makes one painted picture walk, gallop or flap by bending it on a grid.
/// Whoever has legs has a skeleton too ([Rig]): every leg is cut out of the
/// painting and moves on its own, the far ones behind the body and the near
/// ones in front, and his feet stand on the sand.
/// The head never bends, so a headshot is always where the head is drawn.
class Creature {
  Creature(this.def, this.img) : rig = Rig.of(def) {
    final legs = rig?.legs.length ?? 0, points = legs * Rig.rows.length * 3 + (_n + 1) * (_n + 1), corners = (legs * (Rig.rows.length - 1) * 2 + _n * _n) * 6;
    _tex = Float32List(points * 2);
    _pos = Float32List(points * 2);
    _idx = Uint16List(corners);
    var at = 0, k = 0;
    void leg(int i, Offset by) {
      _legAt[i] = at;
      for (var j = 0; j < Rig.rows.length; j++) {
        for (final p in rig!.still(i, j)) {
          final o = _onPicture(p) + by;
          _tex[at * 2] = o.dx;
          _tex[at * 2 + 1] = o.dy;
          at++;
        }
      }
      for (var j = 0; j < Rig.rows.length - 1; j++) {
        for (var side = 0; side < 2; side++) {
          final a = _legAt[i] + j * 3 + side, b = a + 1, c = a + 3, d = c + 1;
          for (final v in [a, b, c, b, d, c]) {
            _idx[k++] = v;
          }
        }
      }
    }

    final (sheet, moved) = rig == null ? (img, const <Offset>[]) : _cutOut(rig!);
    _legAt = List.filled(legs, 0);
    for (var i = 0; i < legs; i++) {
      if (!rig!.legs[i].near) leg(i, moved[i]);
    }
    _bodyAt = at;
    for (var j = 0; j <= _n; j++) {
      for (var i = 0; i <= _n; i++) {
        _tex[at * 2] = i / _n * img.width;
        _tex[at * 2 + 1] = j / _n * img.height;
        at++;
      }
    }
    for (var j = 0; j < _n; j++) {
      for (var i = 0; i < _n; i++) {
        final a = _bodyAt + j * (_n + 1) + i, b = a + 1, c = a + _n + 1, d = c + 1;
        for (final v in [a, b, c, b, d, c]) {
          _idx[k++] = v;
        }
      }
    }
    for (var i = 0; i < legs; i++) {
      if (rig!.legs[i].near) leg(i, moved[i]);
    }
    _light.shader = _paint.shader = ImageShader(sheet, TileMode.clamp, TileMode.clamp, Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]), filterQuality: FilterQuality.medium);
  }

  static const _n = 10;
  final EnemyDef def;
  final Image img;
  final Rig? rig;
  late final Float32List _tex, _pos;
  late final Uint16List _idx;
  late final List<int> _legAt;
  late final int _bodyAt;
  final Paint _paint = Paint(), _light = Paint()..blendMode = BlendMode.plus;

  /// A point of the game on the painting.
  Offset _onPicture((double, double) p) => Offset((p.$1 / def.w + 0.5) * img.width, (p.$2 / def.h + 1) * img.height);

  /// Outline of leg [i] on the painting, from the place where it leaves the body.
  Path _shape(Rig rig, int i, {bool whole = false}) {
    final front = <Offset>[], back = <Offset>[];
    for (var j = 0; j < Rig.rows.length; j++) {
      if (!whole && Rig.rows[j] < rig.legs[i].cut - 0.01) continue;
      final p = rig.still(i, j);
      front.add(_onPicture(p[0]));
      back.add(_onPicture(p[2]));
    }
    return Path()..addPolygon([...front, ...back.reversed], true);
  }

  /// One picture with the body without legs, and under it every leg alone.
  (Image, List<Offset>) _cutOut(Rig rig) {
    final all = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), gone = Paint()..blendMode = BlendMode.clear, n = rig.legs.length;
    final edge = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke;
    final whole = [for (var i = 0; i < n; i++) _shape(rig, i, whole: true)], low = [for (var i = 0; i < n; i++) _shape(rig, i)];
    final moved = <Offset>[], boxes = <Rect>[];
    var x = 2.0, high = 0.0;
    for (final p in whole) {
      final box = p.getBounds().inflate(2).intersect(all);
      boxes.add(box);
      moved.add(Offset(x.ceilToDouble() - box.left.floorToDouble(), all.height + 4 - box.top.floorToDouble()));
      x += box.width + 6;
      high = math.max(high, box.height + 8);
    }
    final recorder = PictureRecorder(), c = Canvas(recorder);
    c.saveLayer(all, Paint());
    c.drawImage(img, Offset.zero, Paint());
    for (final p in low) {
      c.drawPath(p, gone);
      c.drawPath(p, edge..strokeWidth = 2.5);
    }
    // A leg that swings opens a hole beside the shoulder or the hip. Under it
    // lies a round piece of fur with a dark line, as in a puppet.
    if (n == 4) {
      final fur = Paint()
        ..blendMode = BlendMode.dstOver
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..shader = ImageShader(img, TileMode.clamp, TileMode.clamp, Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0.08 * all.height, 0, 1]), filterQuality: FilterQuality.low);
      final line = Paint()
        ..blendMode = BlendMode.dstOver
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF3A1D0E);
      for (final (a, b) in [(0, 1), (2, 3)]) {
        final thick = 1.7 * math.min(rig.legs[a].r, rig.legs[b].r) / 100 * all.height;
        final from = _onPicture(rig.hips[a]) - Offset(0, 0.2 * thick), to = _onPicture(rig.hips[b]) - Offset(0, 0.2 * thick);
        c.save();
        c.clipRect(Rect.fromLTRB(0, math.max(from.dy, to.dy), all.width, all.height));
        c.drawLine(from, to, fur..strokeWidth = thick);
        c.drawLine(from, to, line..strokeWidth = thick + 0.028 * all.height);
        c.restore();
      }
    }
    // what is left of a foot under his body
    final trim = trimsOf[def.pic ?? def.id];
    for (final b in [...?legCrumbs[def.pic ?? def.id], if (trim != null) trim.map((v) => v * 10).toList()]) {
      c.drawRect(Rect.fromLTRB(b[0] / 1000 * all.width, b[1] / 1000 * all.height, b[2] / 1000 * all.width, b[3] / 1000 * all.height), gone);
    }
    c.drawRect(Rect.fromLTRB(0, (bareOf[def.pic ?? def.id] ?? 88) / 100 * all.height, all.width, all.height + 2), gone);
    c.restore();
    for (var i = 0; i < n; i++) {
      c.save();
      c.translate(moved[i].dx, moved[i].dy);
      c.clipRect(boxes[i]);
      c.saveLayer(boxes[i], Paint());
      c.clipPath(whole[i]);
      c.drawImage(img, Offset.zero, Paint());
      for (var j = i + 1; j < n; j++) {
        c.drawPath(low[j], gone);
        c.drawPath(low[j], edge..strokeWidth = 5);
      }
      c.restore();
      c.restore();
    }
    final drawn = recorder.endRecording(), sheet = drawn.toImageSync(math.max(all.width, x).ceil(), (all.height + 4 + high).ceil());
    drawn.dispose();
    return (sheet, moved);
  }

  static double _wave(double t) => math.sin(2 * math.pi * t);

  /// What moves besides the legs: tails, wings, claws and the body of a snake.
  (double, double) _bend(double step, double seed, double u, double v) {
    final w = def.w, h = def.h;
    switch (def.motion) {
      case Motion.bound || Motion.hop:
        return (0, u > 0.84 && v < 0.75 ? (u - 0.84) * 48 * _wave(step / 0.62 + seed) : 0);
      case Motion.trot:
        return (0, u > 0.9 && v < 0.75 ? (u - 0.9) * 36 * _wave(step / 1.68 + seed) : 0);
      case Motion.skitter:
        return (v < 0.4 ? (0.4 - v) * w * 0.2 * _wave(step / 1.7 + seed) : 0, 0);
      case Motion.slither:
        // waves run from the neck to the tail; the head stays where it is
        final k = u <= 0.22 ? 0.0 : (u - 0.22) / 0.78, wave = _wave(step / 0.55 + seed - u * 1.5);
        return (k * w * 0.02 * wave, -k * h * 0.11 * (0.5 + 0.5 * wave) * v);
      case Motion.hover:
        // the claws swing under the lantern
        return (v > 0.72 ? (v - 0.72) * w * 0.16 * _wave(step / 1.7 + seed) : 0, 0);
      case Motion.fly:
        final flap = 0.5 - 0.5 * _wave(step / 0.52 + seed);
        return (0, v < 0.5 ? (0.5 - v) * h * 0.62 * flap : 0);
      case Motion.run || Motion.walk || Motion.stomp:
        return (0, 0);
    }
  }

  /// Where a point of his body is right now, for what sits in it: tails and wings move.
  (double, double) sway(double step, double seed, double x, double y, [double bend = 1]) {
    final (dx, dy) = _bend(step, seed, (x / def.w + 0.5).clamp(0.0, 1.0), (y / def.h + 1).clamp(0.0, 1.0));
    return (x + dx * bend, y + dy * bend);
  }

  /// Draws it standing on the point (0, 0). [flash], 0-1, lights it up for a
  /// moment. The light is added on top, so the dark outline stays and the body
  /// never looks like a pale ghost. [bend], 1-0, brings the limbs to rest.
  /// [alpha] is below 1 for an image of light. With [posed] the legs stand as
  /// [Rig.pose] has set them, without it they stay as they are painted. [more]
  /// moves any point of the body (not of the legs), for a fall.
  void draw(Canvas c, double step, double seed, {double flash = 0, double bend = 1, double alpha = 1, ColorFilter? tint, bool posed = false, (double, double) Function(double x, double y)? more, int? only}) {
    var k = _bodyAt * 2;
    for (var j = 0; j <= _n; j++) {
      final v = j / _n;
      for (var i = 0; i <= _n; i++) {
        final u = i / _n;
        final (dx, dy) = bend == 0 ? (0.0, 0.0) : _bend(step, seed, u, v);
        _pos[k++] = (u - 0.5) * def.w + dx * bend;
        _pos[k++] = (v - 1) * def.h + dy * bend;
      }
    }
    final bones = rig;
    if (bones != null) {
      if (!posed) bones.stand();
      for (var i = 0; i < bones.legs.length; i++) {
        bones.ribbon(i, _pos, _legAt[i] * 2);
      }
    }
    if (only != null) {
      // for the tool: 0 the body, 1 the legs
      final body = (_bodyAt * 2, (_bodyAt + (_n + 1) * (_n + 1)) * 2);
      for (var i = 0; i < _pos.length; i++) {
        if ((i >= body.$1 && i < body.$2) == (only == 1)) _pos[i] = 0;
      }
    }
    if (more != null) {
      for (var i = _bodyAt * 2; i < (_bodyAt + (_n + 1) * (_n + 1)) * 2; i += 2) {
        final (x, y) = more(_pos[i], _pos[i + 1]);
        _pos[i] = x;
        _pos[i + 1] = y;
      }
    }
    final mesh = Vertices.raw(VertexMode.triangles, _pos, textureCoordinates: _tex, indices: _idx);
    c.drawVertices(mesh, BlendMode.srcOver, _paint
      ..color = Color.fromRGBO(255, 255, 255, alpha)
      ..colorFilter = tint);
    if (flash > 0) {
      c.drawVertices(
        mesh,
        BlendMode.srcOver,
        _light
          ..color = Color.fromRGBO(255, 255, 255, 0.62 * flash)
          ..colorFilter = const ColorFilter.mode(Color(0x59FFE3B0), BlendMode.srcATop),
      );
    }
    mesh.dispose();
  }

  /// The painting in loose pieces: [pos] in units of the game, [tex] on the
  /// painting.
  void shards(Canvas c, Float32List pos, Float32List tex, Uint16List index, {double flash = 0, ColorFilter? tint}) {
    final mesh = Vertices.raw(VertexMode.triangles, pos, textureCoordinates: tex, indices: index);
    final shader = _whole ??= ImageShader(img, TileMode.clamp, TileMode.clamp, Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]), filterQuality: FilterQuality.medium);
    c.drawVertices(mesh, BlendMode.srcOver, Paint()
      ..shader = shader
      ..colorFilter = tint);
    if (flash > 0) {
      c.drawVertices(mesh, BlendMode.srcOver, Paint()
        ..shader = shader
        ..blendMode = BlendMode.plus
        ..color = Color.fromRGBO(255, 255, 255, 0.62 * flash)
        ..colorFilter = const ColorFilter.mode(Color(0x59FFE3B0), BlendMode.srcATop));
    }
    mesh.dispose();
  }

  ImageShader? _whole;

  /// How much it is pressed together: before a jump, after one, and while it
  /// gathers its strength for a charge.
  static double press(Enemy e) {
    if (e.warning) {
      final left = e.rush - e.runTime, t = math.min((e.warnTime - left) / 0.2, left / 0.14).clamp(0.0, 1.0), k = t * t * (3 - 2 * t);
      return k * (0.08 + 0.012 * math.sin(e.rush * 38));
    }
    if (e.def.motion != Motion.hop) return 0;
    final t = Sim.hopAt(e) / hopRest;
    return t >= 1 ? 0 : 0.17 * math.sin(math.pi * t);
  }

  /// Rocking of the whole body, in radians.
  static double rock(Enemy e, [Walk? walk]) {
    if (e.def.trick == Trick.swoop) {
      // nose up while it waits in the air, nose down on its way to him
      if (e.warning) return 0.16;
      return e.rush > 0 ? -0.42 * smooth((e.alt - 46) / 70) : 0;
    }
    if (e.def.trick == Trick.pounce && e.rush > 0 && !e.warning) return 0.24 * _wave((1 - e.rush / pounceRun) * 0.98);
    if (e.def.trick == Trick.sling) return 0.05 * math.sin(e.swinging * math.pi * 6) * smooth(e.swinging * 5);
    return walk != null && walk.free ? walk.rock : _walkRock(e);
  }

  static double _walkRock(Enemy e) => switch (e.def.motion) {
        // nose up on the way up, nose down on the way down, level on the ground
        Motion.bound => 0.05 * _wave(e.step / 0.62 + e.seed),
        Motion.stomp => 0.03 * _wave(e.step / (e.def.isBoss ? 1.9 : 1.24)),
        Motion.run => -0.05 + 0.02 * _wave(e.step / 0.36),
        Motion.walk => 0.02 * _wave(e.step / 1.0 + e.seed),
        // nose up while it rises, nose down while it comes down
        Motion.hop => () {
            final t = (Sim.hopAt(e) - hopRest) / (1 - hopRest);
            return t <= 0 ? 0.0 : 0.26 * _wave(t);
          }(),
        _ => 0,
      };
}
