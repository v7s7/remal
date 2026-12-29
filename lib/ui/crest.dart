import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'kit.dart';

/// Where a star has its place on the crest, how wide it is and how it leans.
typedef StarPlace = ({Offset at, double size, double lean});

/// When the stars of a result land, in seconds from the moment the page opens. From left to right; null: not won.
class StarTimes {
  StarTimes(this.land) {
    final all = [for (final t in land) ?t]..sort();
    last = all.isEmpty ? 0 : all.last;
    full = all.length == land.length;
    _order = all;
  }

  final List<double?> land;
  late final double last;

  /// All of them are won: then there is more to see at the end.
  late final bool full;
  late final List<double> _order;

  /// The first one, and the time from one to the next.
  static const first = 0.55, step = 0.38;

  /// How long a star falls, and when the light runs over all of them, after the last one.
  static const fall = 0.3, shine = 0.3;

  /// Which one it is in the row of those that land, from 0 on.
  int turn(double t) => _order.indexOf(t);
}

/// The leather behind the stars, with an empty place for each. The panel covers its lower edge.
class Crest extends StatelessWidget {
  const Crest({super.key, required this.times, required this.clock, this.calm = false, this.light = false});

  final StarTimes times;

  /// Seconds since the page opened.
  final Animation<double> clock;
  final bool calm, light;

  static const size = Size(440, 160);
  static const places = <StarPlace>[
    (at: Offset(93, 96), size: 100, lean: -0.2),
    (at: Offset(220, 76), size: 126, lean: 0),
    (at: Offset(347, 96), size: 100, lean: 0.2),
  ];

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        if (times.full && !calm) CustomPaint(size: size, painter: _Gold(times, clock, light ? 16 : 34)),
        const RepaintBoundary(child: CustomPaint(size: size, painter: _Leather())),
      ]);
}

/// The stars themselves, over everything else: they fall in from the side of the player.
class CrestStars extends StatelessWidget {
  const CrestStars({super.key, required this.times, required this.clock, this.calm = false, this.light = false});

  final StarTimes times;
  final Animation<double> clock;
  final bool calm, light;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(child: CustomPaint(size: Crest.size, painter: _Stars(times, clock, ArtScope.of(context)['ic_star'], calm, light))),
      );
}

class _Leather extends CustomPainter {
  const _Leather();

  /// The shape around all three, with so much room to its edge.
  static Path _around(double room) {
    var p = Path()..addRect(Rect.fromLTRB(76 + room, 94, 364 - room, 200));
    for (final s in Crest.places) {
      p = Path.combine(PathOperation.union, p, Path()..addOval(Rect.fromCircle(center: s.at, radius: s.size * (s.lean == 0 ? 0.61 : 0.66) - room)));
    }
    return p;
  }

  @override
  void paint(Canvas c, Size s) {
    final all = _around(0);
    c.drawPath(all.shift(const Offset(0, 5)), Paint()..color = const Color(0x55200C04));
    c.drawPath(all, Paint()..color = Look.ink);
    c.drawPath(_around(2.8), Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), Look.leather));
    c.drawPath(
      _around(5.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFFE9B654),
    );
    for (final p in Crest.places) {
      StarHole.draw(c, p.at, p.size, p.lean);
    }
  }

  @override
  bool shouldRepaint(_Leather old) => false;
}

class _Stars extends CustomPainter {
  _Stars(this.times, this.clock, this.star, this.calm, this.light) : super(repaint: clock);

  final StarTimes times;
  final Animation<double> clock;
  final ui.Image star;
  final bool calm, light;

  static final _paint = Paint()..filterQuality = FilterQuality.medium;

  void _star(Canvas c, Offset at, double size, double turn, double alpha) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(turn);
    c.drawImageRect(star, Rect.fromLTWH(0, 0, star.width.toDouble(), star.height.toDouble()), Rect.fromCenter(center: Offset.zero, width: size, height: size), _paint..color = Color.fromRGBO(0, 0, 0, alpha));
    c.restore();
  }

  @override
  void paint(Canvas c, Size s) {
    final t = clock.value;
    // first those that lie, then the one that falls over them
    for (final falls in [false, true]) {
      for (final (i, p) in Crest.places.indexed) {
        final land = times.land[i];
        if (land == null || (t < land) != falls) continue;
        falls ? _fall(c, p, i, t - land) : _lie(c, p, i, t - land, t);
      }
    }
  }

  /// It comes from the side of the player and gets faster; its shadow waits for it.
  void _fall(Canvas c, StarPlace p, int i, double u) {
    if (calm) {
      if (u > -0.2) _star(c, p.at, p.size, p.lean, 1 + u / 0.2);
      return;
    }
    final k = 1 + u / StarTimes.fall;
    if (k <= 0) return;
    final near = math.pow(k, 2.2).toDouble(), far = 1 - near, side = i == 1 ? 0.0 : (i == 0 ? -1.0 : 1.0);
    c.drawPath(star5(p.at + Offset(side * 10 * far, 34 * far), p.size * (1 + 0.5 * far), p.lean), Paint()..color = Color.fromRGBO(30, 10, 2, 0.42 * near));
    _star(c, p.at + Offset(side * 46 * far, 30 * far), p.size * (1 + 2.5 * far), p.lean - (i == 2 ? -1 : 1) * 0.9 * far, math.min(1, k * 3.2));
  }

  void _lie(Canvas c, StarPlace p, int i, double u, double t) {
    var size = p.size;
    final n = times.turn(times.land[i]!);
    if (!calm) {
      // pressed in as it lands, and it swings out
      size *= 1 - (0.2 + 0.03 * n) * math.exp(-8.5 * u) * math.sin(23 * u);
      // all of them once more, one after the other, when none is missing
      final again = t - times.last - StarTimes.shine - 0.07 * i;
      if (times.full && again > 0 && again < 0.34) size *= 1 + 0.12 * math.sin(math.pi * again / 0.34);
    }
    // light on the leather around it
    final glow = calm ? 0.35 : 0.35 + 0.45 * math.exp(-5 * u);
    c.drawCircle(p.at, p.size * 0.66, Paint()..shader = ui.Gradient.radial(p.at, p.size * 0.66, [const Color(0xFFFFD35A).withValues(alpha: glow), const Color(0x00FFB52E)], const [0.45, 1]));
    _star(c, p.at, size, p.lean, 1);
    if (calm) return;
    if (u < 0.16) c.drawPath(star5(p.at, size, p.lean), Paint()..color = Color.fromRGBO(255, 252, 232, 0.9 * (1 - u / 0.16)));
    if (u < 0.42) {
      final k = Curves.easeOutCubic.transform(u / 0.42);
      c.drawCircle(
        p.at,
        p.size * (0.42 + (0.5 + 0.12 * n) * k),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7 * (1 - k)
          ..color = Color.fromRGBO(255, 240, 190, 0.9 * (1 - k)),
      );
    }
    _sparks(c, p, i, u, n);
    // a light runs over it once
    final light = (t - times.last - StarTimes.shine - 0.1 * i) / 0.42;
    if (light > 0 && light < 1) {
      final x = p.at.dx + p.size * (1.5 * light - 0.75);
      c.save();
      c.clipPath(star5(p.at, size * 0.9, p.lean));
      c.drawPath(
        Path()
          ..moveTo(x + p.size * 0.2, p.at.dy - p.size * 0.6)
          ..lineTo(x + p.size * 0.42, p.at.dy - p.size * 0.6)
          ..lineTo(x - p.size * 0.2, p.at.dy + p.size * 0.6)
          ..lineTo(x - p.size * 0.42, p.at.dy + p.size * 0.6)
          ..close(),
        Paint()..color = const Color(0xA6FFFFF2),
      );
      c.restore();
    }
  }

  /// They leave from its edge, to all sides, and fall.
  void _sparks(Canvas c, StarPlace p, int i, double u, int n) {
    if (u > 0.8) return;
    final many = (light ? 7 : 12) + 3 * n, rng = math.Random(31 * i + 7);
    for (var k = 0; k < many; k++) {
      final a = (k + 0.7 * rng.nextDouble()) * 2 * math.pi / many, v = 150 + 170 * rng.nextDouble(), life = 0.45 + 0.35 * rng.nextDouble(), r = 3.4 + 3.6 * rng.nextDouble(), white = rng.nextBool();
      if (u > life) continue;
      // slowed down by the air
      final way = v * (1 - math.exp(-3.2 * u)) / 3.2, q = p.at + Offset(math.cos(a), math.sin(a)) * (p.size * 0.4 + way) + Offset(0, 260 * u * u);
      _chip(c, q, r * (1 - 0.7 * u / life), a + 9 * u, white ? const Color(0xFFFFF6D0) : const Color(0xFFFFC23C));
    }
  }

  @override
  bool shouldRepaint(_Stars old) => old.times != times || old.star != star || old.calm != calm;
}

void _chip(Canvas c, Offset at, double r, double turn, Color color) {
  c.save();
  c.translate(at.dx, at.dy);
  c.rotate(turn);
  c.drawPath(
    Path()
      ..moveTo(0, -r)
      ..lineTo(r * 0.55, 0)
      ..lineTo(0, r)
      ..lineTo(-r * 0.55, 0)
      ..close(),
    Paint()..color = color,
  );
  c.restore();
}

/// All three: gold leaves fly up from behind the crest and sink down on both sides.
class _Gold extends CustomPainter {
  _Gold(this.times, this.clock, this.many) : super(repaint: clock);

  final StarTimes times;
  final Animation<double> clock;
  final int many;

  @override
  void paint(Canvas c, Size s) {
    final t = clock.value - times.last;
    if (t <= 0 || t > 2.6) return;
    final rng = math.Random(5);
    for (var k = 0; k < many; k++) {
      final side = k.isEven ? 1.0 : -1.0, vx = side * (90 + 420 * rng.nextDouble()), vy = -(40 + 250 * rng.nextDouble()), r = 4 + 4.5 * rng.nextDouble(), life = 1.6 + rng.nextDouble(), spin = 4 + 7 * rng.nextDouble(), tone = rng.nextInt(3);
      if (t > life) continue;
      // light things: the air stops them, then they sink slowly and sway
      final slow = (1 - math.exp(-2.4 * t)) / 2.4;
      final at = Offset(s.width / 2 + side * 30 + vx * slow * 1.5 + 8 * math.sin(5 * t + k), 96 + vy * slow * 1.5 + 120 * t * t / (1 + 0.5 * t));
      final alpha = math.min(1.0, (life - t) / 0.4);
      c.save();
      c.translate(at.dx, at.dy);
      c.rotate(spin * t + k);
      // it turns over in the air
      c.scale(1, 0.25 + 0.75 * math.cos(spin * t * 1.3).abs());
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: r * 1.9, height: r * 1.2), Radius.circular(r * 0.3)), Paint()..color = const [Color(0xFFFFC94A), Color(0xFFFFE9A8), Color(0xFFE8942A)][tone].withValues(alpha: alpha));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Gold old) => old.times != times;
}
