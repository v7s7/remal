import 'dart:math' as math;
import 'dart:ui';

import '../core/art_data.g.dart';
import '../core/balance.dart';
import 'air.dart';
import 'art.dart';
import 'shapes.dart';

/// What the machines of the Arab future do with light: turning rotors, the
/// shield of a guard, the lamp of the fixer and the balls the lion throws.
/// Everything is drawn around the feet of an enemy, y down.
class Machines {
  Machines(this.art, this.air);

  final Art art;
  final Air air;

  static const sky = Color(0xFF58CDF5), pale = Color(0xFFD8F6FF);

  /// An image of light, not the real gazelle.
  static const imageTint = ColorFilter.mode(Color(0x527FDDF8), BlendMode.srcATop);
  static double imageAlpha(double t, double seed) => 0.80 + 0.08 * math.sin(t * 9 + seed * 6);

  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// The two rotors of a lantern.
  void rotors(Canvas c, EnemyDef d, double t) {
    for (final u in const [0.105, 0.895]) {
      final at = Offset((u - 0.5) * d.w, -d.h * 0.945), wide = 15.0 * math.cos(t * 37 + u * 5).abs();
      c.drawOval(Rect.fromCenter(center: at, width: 32, height: 6.4), Paint()..color = const Color(0x38FFFFFF));
      c.drawOval(Rect.fromCenter(center: at, width: 32, height: 6.4), _line..strokeWidth = 0.9..color = const Color(0x66FFFFFF));
      c.drawLine(at.translate(-wide, 0), at.translate(wide, 0), _line..strokeWidth = 2.2..color = const Color(0xB33A1D0E));
    }
  }

  /// The light inside the guard's ring. [full] is what his shield still takes,
  /// 0-1, and [push] how much a hit presses it in.
  void shield(Canvas c, EnemyDef d, double full, double push, double t) {
    final at = Offset((0.338 - 0.5) * d.w + 40 * push, (0.449 - 1) * d.h), r = d.h * 0.095;
    if (full <= 0) return;
    air.spot(c, at.dx, at.dy, r * 2.1, r * 2.1, sky.withValues(alpha: 0.30 * full), blend: BlendMode.plus);
    c.drawCircle(at, r, Paint()..color = sky.withValues(alpha: 0.26 + 0.42 * full));
    // light runs around in it
    final a = t * 1.7;
    c.drawArc(Rect.fromCircle(center: at, radius: r * 0.72), a, 1.5, false, _line..strokeWidth = 1.8..color = pale.withValues(alpha: 0.85 * full));
    c.drawArc(Rect.fromCircle(center: at, radius: r * 0.42), -a * 1.3, 1.9, false, _line..strokeWidth = 1.4..color = pale.withValues(alpha: 0.7 * full));
  }

  /// The lamp on the fixer's arm lights up, [k] 0-1, before it mends.
  void lamp(Canvas c, EnemyDef d, double k, double t) {
    final p = 0.35 + 0.65 * k;
    air.spot(c, (0.195 - 0.5) * d.w, (0.185 - 1) * d.h, 15 + 15 * k, 15 + 15 * k, sky.withValues(alpha: p * (0.62 + 0.10 * math.sin(t * 11))), blend: BlendMode.plus);
  }

  /// The beam from his lamp to the machine he mends, on the screen.
  void beam(Canvas c, Offset from, Offset to, double k, double t) {
    final line = to - from, n = math.max(4, (line.distance / 14).round()), side = Offset(-line.dy, line.dx) / math.max(1, line.distance), path = Path()..moveTo(from.dx, from.dy);
    for (var i = 1; i <= n; i++) {
      final u = i / n, at = from + line * u + side * (4.5 * math.sin(math.pi * u) * math.sin(u * 13 - t * 16));
      path.lineTo(at.dx, at.dy);
    }
    c.drawPath(path, _line..strokeWidth = 7..color = sky.withValues(alpha: 0.28 * k));
    c.drawPath(path, _line..strokeWidth = 2.2..color = pale.withValues(alpha: 0.95 * k));
    air.spot(c, to.dx, to.dy, 26, 22, sky.withValues(alpha: 0.55 * k), blend: BlendMode.plus);
  }

  /// A ball of light in its bronze rings, around the point (x, y).
  void ball(Canvas c, double x, double y, double size, double turn, {double alpha = 1}) {
    if (size <= 0) return;
    final (w, h) = spriteSize['fx_light']!;
    final img = art['fx_light'];
    air.spot(c, x, y, 27 * size, 27 * size, sky.withValues(alpha: 0.65 * alpha), blend: BlendMode.plus);
    c.save();
    c.translate(x, y);
    c.rotate(turn);
    c.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: w * size, height: h * size),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, alpha),
    );
    c.restore();
  }

  /// Light streams together where the lion makes the next ball.
  void gather(Canvas c, double x, double y, double k, double t) {
    for (var i = 0; i < 9; i++) {
      final u = (t * 1.6 + i / 9) % 1, a = i * 2.399 + t * 0.6, far = 46 * (1 - u);
      c.drawCircle(Offset(x + math.cos(a) * far, y + math.sin(a) * far * 0.8), 1.2 + 1.4 * u, Paint()..color = pale.withValues(alpha: math.sin(math.pi * u) * smooth(k * 3)));
    }
    ball(c, x, y, smooth(k), t * 5);
  }

  /// The tail of an arrow of light. The arrow flies along the x axis and its
  /// head is at (0, 0).
  void tail(Canvas c, double long) {
    if (long > 12) {
      for (final (half, color) in [(8.0, sky.withValues(alpha: 0.42)), (3.2, pale.withValues(alpha: 0.95))]) {
        c.drawPath(
          Path()
            ..moveTo(2, -half)
            ..lineTo(-long, 0)
            ..lineTo(2, half)
            ..close(),
          Paint()..shader = Gradient.linear(Offset(-long, 0), Offset.zero, [color.withValues(alpha: 0), color]),
        );
      }
    }
    air.spot(c, -4, 0, 24, 15, sky.withValues(alpha: 0.75), blend: BlendMode.plus);
  }
}
