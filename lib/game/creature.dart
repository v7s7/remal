import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../core/balance.dart';
import '../core/sim.dart';
import 'shapes.dart';

/// Makes one painted picture walk, gallop or flap by bending it on a grid.
/// The head never bends, so a headshot is always where the head is drawn.
class Creature {
  Creature(this.def, this.img) {
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    var k = 0;
    for (var j = 0; j <= _n; j++) {
      for (var i = 0; i <= _n; i++) {
        _tex[k++] = i / _n * iw;
        _tex[k++] = j / _n * ih;
      }
    }
    k = 0;
    for (var j = 0; j < _n; j++) {
      for (var i = 0; i < _n; i++) {
        final a = j * (_n + 1) + i, b = a + 1, c = a + _n + 1, d = c + 1;
        for (final v in [a, b, c, b, d, c]) {
          _idx[k++] = v;
        }
      }
    }
    _light.shader = _paint.shader = ImageShader(img, TileMode.clamp, TileMode.clamp, Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]), filterQuality: FilterQuality.medium);
  }

  static const _n = 10;
  final EnemyDef def;
  final Image img;
  final Float32List _tex = Float32List((_n + 1) * (_n + 1) * 2), _pos = Float32List((_n + 1) * (_n + 1) * 2);
  final Uint16List _idx = Uint16List(_n * _n * 6);
  final Paint _paint = Paint(), _light = Paint()..blendMode = BlendMode.plus;

  static double _wave(double t) => math.sin(2 * math.pi * t);

  (double, double) _bend(double step, double seed, double u, double v) {
    final w = def.w, h = def.h;
    double legs(double from) => v <= from ? 0 : math.pow((v - from) / (1 - from), 1.6).toDouble();
    switch (def.motion) {
      case Motion.bound:
        // legs reach out in the air and gather under the body on landing
        final air = math.sin(math.pi * ((step / 0.62 + seed) % 1)) * 2 - 1, tail = u > 0.85 ? (u - 0.85) * 60 * _wave(step / 0.62) : 0.0;
        return (legs(0.5) * w * 0.17 * (u - 0.5) * 2 * air, tail);
      case Motion.trot:
        return (legs(0.55) * w * 0.065 * _wave(step / 0.84 + seed + u * 1.5), -legs(0.6) * h * 0.05 * math.max(0, _wave(step / 0.84 + seed + u * 1.5 + 0.25)));
      case Motion.run:
        return (-legs(0.48) * w * 0.34 * (u - 0.5) * (1 - _wave(step / 0.72 + seed)), 0);
      case Motion.walk:
        return (legs(0.52) * w * 0.17 * (u < 0.5 ? -1 : 1) * _wave(step / 1.0 + seed), 0);
      case Motion.stomp:
        final every = def.isBoss ? 1.9 : 1.24, side = _wave(step / every + (u < 0.5 ? 0 : 0.5));
        return (legs(0.56) * w * 0.05 * side, -legs(0.56) * h * 0.045 * math.max(0, side));
      case Motion.skitter:
        final leg = legs(0.45), tail = v < 0.4 ? (0.4 - v) * w * 0.22 * _wave(step / 1.7 + seed) : 0.0;
        return (leg * w * 0.024 * math.sin(step * 34 + u * 22) + tail, -leg * h * 0.04 * math.max(0, math.sin(step * 30 + u * 17)));
      case Motion.hop:
        // legs gather under the body, then stretch out behind and in front
        final h0 = (step / hopEvery + seed) % 1, air = h0 < hopRest ? 0.0 : math.sin(math.pi * (h0 - hopRest) / (1 - hopRest));
        return (legs(0.45) * w * (0.22 * air - 0.08) * (u - 0.5) * 2, 0);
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
    }
  }

  /// Draws it standing on the point (0, 0). [flash], 0-1, lights it up for a
  /// moment. The light is added on top, so the dark outline stays and the body
  /// never looks like a pale ghost. [bend], 1-0, brings the limbs to rest.
  /// [alpha] is below 1 for an image of light.
  void draw(Canvas c, double step, double seed, {double flash = 0, double bend = 1, double alpha = 1, ColorFilter? tint}) {
    var k = 0;
    for (var j = 0; j <= _n; j++) {
      final v = j / _n;
      for (var i = 0; i <= _n; i++) {
        final u = i / _n;
        final (dx, dy) = bend == 0 ? (0.0, 0.0) : _bend(step, seed, u, v);
        _pos[k++] = (u - 0.5) * def.w + dx * bend;
        _pos[k++] = (v - 1) * def.h + dy * bend;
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
  static double rock(Enemy e) {
    if (e.def.trick == Trick.swoop) {
      // nose up while it waits in the air, nose down on its way to him
      if (e.warning) return 0.16;
      return e.rush > 0 ? -0.42 * smooth((e.alt - 46) / 70) : 0;
    }
    if (e.def.trick == Trick.pounce && e.rush > 0 && !e.warning) return 0.24 * _wave((1 - e.rush / pounceRun) * 0.98);
    if (e.def.trick == Trick.sling) return 0.05 * math.sin(e.swinging * math.pi * 6) * smooth(e.swinging * 5);
    return _walkRock(e);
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
