import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'shapes.dart';

/// Random-looking but fixed number 0-1.
double _hash(int i, double seed) {
  final v = math.sin(i * 127.1 + seed * 311.7) * 43758.5453;
  return v - v.floorToDouble();
}

/// The light and the weather of a world. Nothing here is stored: every grain of
/// sand and every drop of rain follows from the time, so it costs very little.
class Air {
  Air(this.world);

  /// 0 desert, 1 coast, 2 mountains.
  final int world;

  static const _sunColor = [Color(0xFFFFD08A), Color(0xFFFFE9C4), Color(0xFFFFDDC2)];

  /// The light late in the run. It is multiplied with the whole picture.
  static const _late = [Color(0xFFF2B9A6), Color(0xFFF6C9AE), Color(0xFFB4BDDC)];

  /// One soft round spot, used in all sizes.
  /// One for every colour: a colour filter would need an extra canvas each time.
  static final Map<int, Shader> _soft = {};
  final Paint _spot = Paint();

  void spot(Canvas c, double x, double y, double rx, double ry, Color color, {BlendMode blend = BlendMode.srcOver}) {
    c.save();
    c.translate(x, y);
    c.scale(rx, ry);
    c.drawCircle(
      Offset.zero,
      1,
      _spot
        ..shader = _soft.putIfAbsent(color.toARGB32() & 0xFFFFFF, () => Gradient.radial(Offset.zero, 1, [color.withValues(alpha: 1), color.withValues(alpha: 0x80 / 0xFF), color.withValues(alpha: 0)], const [0, 0.42, 1]))
        ..color = Color.fromRGBO(255, 255, 255, color.a)
        ..blendMode = blend,
    );
    c.restore();
  }

  /// The light around the sun in the painting. [sea] is the height of the water
  /// on the screen.
  void sunlight(Canvas c, double w, Offset sun, double sea, double t, {double power = 1}) {
    if (sun.dx < -260 || sun.dx > w + 260) return;
    rays(c, sun, t, power);
    spot(c, sun.dx, sun.dy, 230, 130, _sunColor[world].withValues(alpha: (0.26 + 0.05 * math.sin(t * 0.9)) * power), blend: BlendMode.plus);
    if (world == 1) _glints(c, w, sun, sea, t);
  }

  /// Between the painting and the first dunes.
  void far(Canvas c, double w, double horizon, double t) {
    if (world == 2) {
      for (var i = 0; i < 5; i++) {
        final wide = 190 + 110 * _hash(i, 3), x = (_hash(i, 1) * (w + 2 * wide) + t * (3 + 4 * _hash(i, 5))) % (w + 2 * wide) - wide;
        spot(c, x, horizon + 34 + 34 * _hash(i, 2), wide, 13 + 9 * _hash(i, 4), const Color(0x73F4F2FF));
      }
    }
    birds(c, w, horizon, t);
  }

  /// Broad, soft beams that turn slowly. Four fans of different width lie over
  /// each other, so a beam has no edge.
  void rays(Canvas c, Offset sun, double t, double power, {double reach = 460, int n = 6}) {
    final color = _sunColor[world], shade = Gradient.radial(sun, reach, [color.withValues(alpha: 0.050 * power), color.withValues(alpha: 0.032 * power), color.withValues(alpha: 0)], const [0, 0.45, 1]);
    for (var wide = 1; wide <= 4; wide++) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final a = -math.pi * (0.07 + 0.86 * (i + 0.2 + 0.6 * _hash(i, 7)) / n) + 0.06 * math.sin(t * 0.13 + i * 2.1);
        final half = (0.045 + 0.05 * _hash(i, 9) + 0.012 * math.sin(t * 0.33 + i)) * wide / 3;
        path
          ..moveTo(sun.dx, sun.dy)
          ..lineTo(sun.dx + reach * 1.3 * math.cos(a - half), sun.dy + reach * 1.3 * math.sin(a - half))
          ..lineTo(sun.dx + reach * 1.3 * math.cos(a + half), sun.dy + reach * 1.3 * math.sin(a + half))
          ..close();
      }
      c.drawPath(
        path,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = shade,
      );
    }
  }

  /// Sunlight that dances on the water.
  void _glints(Canvas c, double w, Offset sun, double sea, double t) {
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..blendMode = BlendMode.plus;
    for (var i = 0; i < 54; i++) {
      final life = t * (0.35 + 0.35 * _hash(i, 1)) + _hash(i, 2), turn = life.floor(), k = math.sin(math.pi * (life - turn));
      final deep = math.pow(_hash(i + turn * 57, 3), 1.4).toDouble(), near = i.isEven;
      final x = near ? sun.dx + (_hash(i + turn * 31, 4) - 0.5) * (70 + 150 * deep) : _hash(i + turn * 31, 4) * w;
      final len = (3 + 11 * deep) * (0.5 + 0.5 * k);
      p
        ..strokeWidth = 0.9 + 1.2 * deep
        ..color = Color.fromRGBO(255, 244, 214, (near ? 0.75 : 0.38) * k);
      final y = sea + 4 + 66 * deep;
      c.drawLine(Offset(x - len, y), Offset(x + len, y), p);
    }
  }

  /// A few birds far away, crossing the sky now and then.
  void birds(Canvas c, double w, double horizon, double t) {
    const every = 26.0;
    final run = ((t + 14) / every).floor(), k = (t + 14) / every - run;
    if (k > 0.75) return;
    final n = 3 + (_hash(run, 6) * 4).floor(), left = _hash(run, 8) > 0.5, y0 = horizon - 90 - 70 * _hash(run, 9);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = world == 1 ? const Color(0xB3FFFFFF) : const Color(0x804A2A22);
    final path = Path();
    for (var i = 0; i < n; i++) {
      final along = k / 0.75 * (w + 200) - 100 - 17 * i - 6 * _hash(i, 3), x = left ? w - along : along;
      final y = y0 + (i.isEven ? 1 : -1) * 6 * ((i + 1) ~/ 2) + 5 * math.sin(t * 0.7 + i), up = 3.4 * math.sin(t * 7 + i * 1.7);
      path
        ..moveTo(x - 6, y - up)
        ..quadraticBezierTo(x - 2.4, y - 2.4, x, y)
        ..quadraticBezierTo(x + 2.4, y - 2.4, x + 6, y - up);
    }
    c.drawPath(path, p);
  }

  /// In front of everything. [day] goes from 0 to 1 during the run: the light
  /// turns warmer, the desert wind rises, and rain reaches the mountains.
  void near(Canvas c, double w, double h, double baseY, double t, double day, {required bool light}) {
    final late = smooth((day - 0.15) / 0.7);
    if (late > 0) {
      c.drawRect(
        Rect.fromLTWH(-20, -20, w + 40, h + 40),
        Paint()
          // the same as multiply on a full picture, but phones do not have to
          // copy the whole screen for it
          ..blendMode = BlendMode.modulate
          ..color = Color.lerp(const Color(0xFFFFFFFF), _late[world], late)!,
      );
    }
    if (light) return;
    switch (world) {
      case 0:
        sand(c, w, baseY, t, 0.35 + 0.65 * late);
      case 1:
        sand(c, w, baseY, t, 0.18);
      default:
        final rain = smooth((day - 0.35) / 0.2);
        if (rain > 0) _rain(c, w, h, baseY, t, rain);
    }
  }

  /// Sand blowing along the ground.
  void sand(Canvas c, double w, double baseY, double t, double power) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 6 + 22 * power; i++) {
      final v = 190 + 260 * _hash(i, 1), len = 40 + 90 * _hash(i, 2), span = w + 2 * len + 60;
      final lap = ((t * v) / span + _hash(i, 3)), turn = lap.floor(), x = w + len - (lap - turn) * span;
      final y = baseY + 26 - (70 * math.pow(_hash(i + turn * 13, 4), 2.2)) - 4 * math.sin(t * 2 + i);
      p
        ..strokeWidth = 0.8 + 1.4 * _hash(i, 5)
        ..color = Color.fromRGBO(255, 233, 196, (0.10 + 0.22 * _hash(i, 6)) * math.min(1, power + 0.25));
      c.drawPath(Path()..moveTo(x, y)..quadraticBezierTo(x + len * 0.5, y - 5 * math.sin(t * 3 + i), x + len, y + 2), p);
    }
    for (var i = 0; i < 3; i++) {
      final wide = 170 + 120 * _hash(i, 11), span = w + 2 * wide, x = w + wide - (t * (60 + 40 * _hash(i, 12)) + span * _hash(i, 13)) % span;
      spot(c, x, baseY + 2 - 16 * _hash(i, 14), wide, 20 + 16 * power, Color.fromRGBO(244, 208, 160, 0.20 * power));
    }
  }

  static final Float32List _drops = Float32List(4 * 90);

  void _rain(Canvas c, double w, double h, double baseY, double t, double power) {
    for (var layer = 0; layer < 2; layer++) {
      final n = layer == 0 ? 90 : 40, v = layer == 0 ? 620.0 : 900.0, len = layer == 0 ? 11.0 : 21.0;
      for (var i = 0; i < n; i++) {
        final lap = t * v / (h + 60) + _hash(i, 21.0 + layer), turn = lap.floor(), y = (lap - turn) * (h + 60) - 40;
        final x = _hash(i + turn * 97, 22.0 + layer) * (w + 120) - (y / (h + 60)) * 90;
        _drops[4 * i] = x;
        _drops[4 * i + 1] = y;
        _drops[4 * i + 2] = x - len * 0.18;
        _drops[4 * i + 3] = y + len;
      }
      c.drawRawPoints(
        PointMode.lines,
        Float32List.sublistView(_drops, 0, 4 * n),
        Paint()
          ..strokeWidth = layer == 0 ? 0.9 : 1.5
          ..strokeCap = StrokeCap.round
          ..color = Color.fromRGBO(226, 236, 255, (layer == 0 ? 0.34 : 0.42) * power),
      );
    }
    // little splashes on the ground
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 16; i++) {
      final life = t * 2.6 + _hash(i, 31), turn = life.floor(), k = life - turn;
      final x = _hash(i + turn * 41, 32) * w, y = baseY + 8 + _hash(i + turn * 41, 33) * (h - baseY - 14);
      p.color = Color.fromRGBO(226, 236, 255, 0.5 * (1 - k) * power);
      c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 3 + 11 * k, height: 1.4 + 4 * k), p);
    }
  }
}
