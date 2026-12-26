import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../core/art_data.g.dart';
import '../core/balance.dart';
import 'art.dart';
import 'shapes.dart';

/// How a bit is drawn: a round spot, a picture, a growing ring, a spark with a
/// tail, or a leaf-shaped feather.
enum BitLook { dot, pic, ring, spark, feather }

/// One short-lived thing on the screen. World units, y up.
class Bit {
  Bit(this.x, this.y, this.vx, this.vy, this.life, this.size,
      {this.pic, this.color = const Color(0xFFFFFFFF), this.grow = 0, this.gravity = 0, this.spin = 0, this.rot = 0, this.drag = 0, this.alpha = 1, this.grounded = true, BitLook? look})
      : left = life,
        look = look ?? (pic == null ? BitLook.dot : BitLook.pic);

  final BitLook look;

  double x, y, vx, vy, left, rot, size;
  final double life, grow, gravity, spin, drag, alpha;
  final String? pic;
  final Color color;

  /// Moves along with the ground as he walks.
  final bool grounded;
}

class _Coin {
  _Coin(this.x, this.y, this.wait, this.bend);

  final double x, y, bend;
  double wait, t = 0;
}

class _Word {
  _Word(this.text, this.x, this.y, this.size, this.color);

  final String text;
  final double x, size;
  final Color color;
  double y, t = 0;
}

/// Dust, sparks, smoke, coins and floating numbers.
class Effects {
  Effects(this.art, this._ground);

  final Art art;

  /// Height of the ground at a place.
  final double Function(double x) _ground;
  final math.Random _r = math.Random();
  final List<Bit> _bits = [];
  final List<_Coin> _coins = [];
  final List<_Word> _words = [];
  final Map<String, (TextPainter, TextPainter)> _painters = {};

  /// Fewer bits on phones that cannot keep up.
  bool light = false;

  double _v(double a, double b) => a + (b - a) * _r.nextDouble();

  void add(Bit b) {
    if (_bits.length < 160) _bits.add(b);
  }

  void dust(double x, double y, double power) {
    final n = light ? 1 : 2;
    for (var i = 0; i < n; i++) {
      add(Bit(x + _v(-14, 14) * power, y - 2, _v(-22, 22), _v(3, 10), _v(0.45, 0.8), _v(14, 22) * (0.6 + power), pic: 'fx_dust', grow: 26 * power, alpha: 0.75));
    }
    specks(x, y, (5 * power).round() + 1, const Color(0xFFE2B47E), 60 + 50 * power);
  }

  void specks(double x, double y, int n, Color color, double speed) {
    for (var i = 0; i < (light ? n ~/ 2 : n); i++) {
      final a = _v(0.2, math.pi - 0.2), v = _v(0.4, 1) * speed;
      add(Bit(x, y, math.cos(a) * v, math.sin(a) * v, _v(0.25, 0.55), _v(1.4, 3.2), color: color, gravity: 260));
    }
  }

  void hit(double x, double y, {required bool head, required bool crit}) {
    final big = head || crit;
    add(Bit(x, y, 0, 0, big ? 0.2 : 0.13, big ? 26 : 14, pic: 'fx_spark', grow: big ? 90 : 50, rot: _v(0, 6), grounded: false));
    ring(x, y, big ? 7 : 4, big ? 190 : 110, big ? 0.24 : 0.16, big ? const Color(0xFFFFE08A) : const Color(0xFFFFF4DC));
    sparks(x, y, 0, big ? 9 : 4, big ? const Color(0xFFFFD75E) : const Color(0xFFFFF1CF), big ? 330 : 210, wide: 2.6);
    if (big) specks(x, y, 6, const Color(0xFFFFD75E), 170);
  }

  /// A thin circle that opens quickly.
  void ring(double x, double y, double r, double grow, double life, Color color) => add(Bit(x, y, 0, 0, life, r, look: BitLook.ring, grow: grow, color: color, grounded: false));

  /// Glowing sparks around the direction [a], each with a short tail.
  void sparks(double x, double y, double a, int n, Color color, double speed, {double wide = 0.5}) {
    for (var i = 0; i < (light ? n ~/ 2 : n); i++) {
      final to = a + _v(-wide, wide), v = _v(0.45, 1) * speed;
      add(Bit(x, y, math.cos(to) * v, math.sin(to) * v, _v(0.14, 0.34), _v(1.1, 2.4), look: BitLook.spark, color: color, gravity: 340, drag: 2.5, grounded: false));
    }
  }

  /// The air parts in front of the bow as the arrow leaves it.
  void release(double x, double y, double a) {
    ring(x, y, 3, 90, 0.16, const Color(0xCCFFF4DC));
    for (var i = 0; i < (light ? 1 : 3); i++) {
      final off = (i - 1) * 7.0, v = _v(260, 420);
      add(Bit(x - math.sin(a) * off, y + math.cos(a) * off, math.cos(a) * v, math.sin(a) * v, _v(0.1, 0.17), 1.2, look: BitLook.spark, color: const Color(0xB3FFF4DC), grounded: false));
    }
  }

  /// Grains of sand under a running foot.
  void step(double x, double y, double size) {
    add(Bit(x, y - 1, _v(10, 34), _v(2, 9), _v(0.3, 0.55), 5 + 9 * size, pic: 'fx_dust', grow: 16 * size, alpha: 0.42));
    if (!light) specks(x, y, 1 + size.round(), const Color(0xFFE2B47E), 45 + 25 * size);
  }

  void feathers(double x, double y, int n) {
    for (var i = 0; i < (light ? n ~/ 2 : n); i++) {
      add(Bit(x + _v(-12, 12), y + _v(-8, 8), _v(-60, 80), _v(10, 90), _v(0.7, 1.5), _v(3.4, 6), look: BitLook.feather, color: i.isEven ? const Color(0xFF7A4A2A) : const Color(0xFFFFF1DC), gravity: 95, drag: 1.8, rot: _v(0, 6), spin: _v(-7, 7)));
    }
  }

  /// Thin smoke that keeps rising from the barrel.
  void wisp(double x, double y) => add(Bit(x, y, _v(-6, 10), _v(14, 26), _v(0.4, 0.8), _v(4, 7), pic: _r.nextBool() ? 'fx_smoke0' : 'fx_smoke1', grow: 13, alpha: 0.34, rot: _v(-1, 1), spin: _v(-1, 1), grounded: false));

  void muzzle(double x, double y, double a) {
    final c = math.cos(a), s = math.sin(a);
    for (var i = 0; i < (light ? 2 : 5); i++) {
      final v = _v(20, 85), up = _v(-0.25, 0.25);
      add(Bit(x + c * 10, y + s * 10, (c - s * up) * v, (s + c * up) * v + 8, _v(0.5, 1.1), _v(9, 16), pic: i.isEven ? 'fx_smoke0' : 'fx_smoke1', grow: 24, drag: 2.4, rot: _v(-0.6, 0.6), spin: _v(-0.8, 0.8), alpha: 0.62));
    }
    sparks(x, y, a, 11, const Color(0xFFFFC13D), 560, wide: 0.34);
    sparks(x, y, a, 4, const Color(0xFFFFF6D8), 700, wide: 0.12);
    // the blast blows sand off the ground in front of him
    if (!light) {
      for (var i = 0; i < 3; i++) {
        add(Bit(x + _v(-10, 40), _ground(x) - 2, _v(50, 130), _v(3, 12), _v(0.35, 0.6), _v(9, 15), pic: 'fx_dust', grow: 34, drag: 3, alpha: 0.4));
      }
    }
  }

  void wind(double groundY) {
    for (var i = 0; i < 26; i++) {
      add(Bit(heroX + _v(0, 60), groundY + _v(5, 130), _v(420, 900), _v(-20, 40), _v(0.4, 0.9), _v(10, 26), pic: 'fx_dust', grow: 30, alpha: 0.8, grounded: false));
    }
  }

  void crumble(double x, double y) {
    for (var i = 0; i < 22; i++) {
      add(Bit(x + _v(-50, 50), y + _v(10, 110), _v(-90, 90), _v(20, 170), _v(0.6, 1.3), _v(3, 7), color: i.isEven ? const Color(0xFFB98A55) : const Color(0xFF8A5E36), gravity: 420, spin: 4));
    }
  }

  /// A shield breaks.
  void crumbs(double x, double y) {
    for (var i = 0; i < (light ? 5 : 11); i++) {
      add(Bit(x + _v(-10, 10), y + _v(-14, 14), _v(-60, 120), _v(20, 190), _v(0.4, 0.9), _v(2, 5), color: i.isEven ? const Color(0xFF7A3B22) : const Color(0xFFF2B233), gravity: 460));
    }
  }

  /// Pieces of a boulder. It often breaks in the air, so its dust has no flat bottom.
  void stones(double x, double y, int n) {
    for (var i = 0; i < (light ? n ~/ 2 : n); i++) {
      final a = _v(0, 2 * math.pi), v = _v(40, 190);
      add(Bit(x + _v(-8, 8), y + _v(-8, 8), math.cos(a) * v, math.sin(a) * v + 60, _v(0.4, 0.9), _v(2, 6), color: i.isEven ? const Color(0xFF9C978F) : const Color(0xFF6D665F), gravity: 480));
    }
    for (var i = 0; i < 3; i++) {
      add(Bit(x + _v(-10, 10), y + _v(-10, 10), _v(-20, 20), _v(0, 20), _v(0.4, 0.7), _v(16, 24), pic: i.isEven ? 'fx_smoke0' : 'fx_smoke1', grow: 40, alpha: 0.7));
    }
  }

  /// A stone falls out of a sling and rolls away.
  void drop(double x, double y, double size) => add(Bit(x, y, 26, 40, 1.5, size, pic: 'fx_boulder', gravity: 480, spin: 5));

  /// The shot of the ornate musket reaches everyone close by.
  void blast(double x, double y) {
    add(Bit(x, y, 0, 0, 0.26, 40, pic: 'fx_spark', grow: 260, rot: _v(0, 6), alpha: 0.85, grounded: false));
    for (var i = 0; i < (light ? 2 : 4); i++) {
      final a = _v(0, 2 * math.pi);
      add(Bit(x + 14 * math.cos(a), y + 14 * math.sin(a), 50 * math.cos(a), 50 * math.sin(a), _v(0.3, 0.6), _v(16, 26), pic: i.isEven ? 'fx_smoke0' : 'fx_smoke1', grow: 40, drag: 3, alpha: 0.6));
    }
  }

  void coins(double x, double y, int n) {
    for (var i = 0; i < math.min(n, light ? 5 : 12); i++) {
      _coins.add(_Coin(x + _v(-14, 14), y + _v(-6, 16), i * 0.045, _v(-40, 70)));
    }
  }

  void word(String text, double x, double y, {double size = 20, Color color = const Color(0xFFFFD75E)}) => _words.add(_Word(text, x, y, size, color));

  /// Returns how many coins reached the counter.
  int update(double dt, double scrolled) {
    for (final b in _bits) {
      b.left -= dt;
      b.vy -= b.gravity * dt;
      if (b.drag > 0) {
        final k = math.exp(-b.drag * dt);
        b.vx *= k;
        b.vy *= k;
      }
      b.x += b.vx * dt + (b.grounded ? scrolled : 0);
      b.y += b.vy * dt;
      // what falls stays on top of the ground and bounces once or twice
      if (b.gravity > 0 && b.vy < 0 && b.grounded) {
        final floor = _ground(b.x) + b.size * 0.5;
        if (b.y < floor) {
          b.y = floor;
          b.vy *= -0.35;
          b.vx *= 0.6;
        }
      }
      b.size += b.grow * dt;
      b.rot += b.spin * dt;
    }
    _bits.removeWhere((b) => b.left <= 0);
    var landed = 0;
    for (final c in _coins) {
      if (c.wait > 0) {
        c.wait -= dt;
      } else {
        c.t += dt / 0.62;
        if (c.t >= 1) landed++;
      }
    }
    _coins.removeWhere((c) => c.t >= 1);
    for (final w in _words) {
      w.t += dt;
      w.y += dt * 34 * math.max(0, 1 - w.t);
    }
    _words.removeWhere((w) => w.t > 1.05);
    return landed;
  }

  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  void render(Canvas c, double Function(double) sx, double Function(double) sy, Offset counter) {
    final p = Paint()..filterQuality = FilterQuality.low;
    for (final b in _bits) {
      final a = (b.alpha * math.min(1, b.left / b.life * 1.8)).clamp(0.0, 1.0);
      final at = Offset(sx(b.x), sy(b.y)), color = b.color.withValues(alpha: b.color.a * a);
      switch (b.look) {
        case BitLook.dot:
          c.drawCircle(at, b.size, Paint()..color = color);
          continue;
        case BitLook.ring:
          c.drawCircle(
            at,
            b.size,
            _line
              ..blendMode = BlendMode.srcOver
              ..strokeWidth = 0.6 + 4.4 * b.left / b.life
              ..color = color,
          );
          continue;
        case BitLook.spark:
          c.drawLine(
            at,
            at + Offset(-b.vx, b.vy) * 0.034,
            _line
              ..blendMode = BlendMode.plus
              ..strokeWidth = b.size
              ..color = color,
          );
          continue;
        case BitLook.feather:
          c.save();
          c.translate(at.dx, at.dy);
          c.rotate(b.rot + 0.5 * math.sin(b.left * 9));
          c.drawOval(Rect.fromCenter(center: Offset.zero, width: b.size * 2.4, height: b.size * 0.8), Paint()..color = color);
          c.restore();
          continue;
        case BitLook.pic:
      }
      _pic(c, b.pic!, sx(b.x), sy(b.y), b.size, b.rot, p..color = Color.fromRGBO(255, 255, 255, a), bottom: b.pic == 'fx_dust');
    }
    for (final k in _coins) {
      if (k.wait > 0) continue;
      final t = k.t, e = t * t * (3 - 2 * t), from = Offset(sx(k.x), sy(k.y));
      final pos = Offset.lerp(from, counter, e)! + Offset(0, -k.bend * math.sin(math.pi * t));
      final img = art['ic_coin'], s = 17.0 - 3 * t;
      c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), Rect.fromCenter(center: pos, width: s * (0.45 + 0.55 * math.cos(t * 14).abs()), height: s), Paint()..filterQuality = FilterQuality.medium);
    }
    for (final w in _words) {
      final pop = w.t < 0.12 ? 0.6 + 0.6 * w.t / 0.12 : (w.t < 0.2 ? 1.2 - 0.2 * (w.t - 0.12) / 0.08 : 1.0);
      final (stroke, fill) = _painter(w.text, w.size, w.color);
      c.save();
      c.translate(sx(w.x), sy(w.y));
      c.scale(pop);
      final fade = ((1.05 - w.t) / 0.3).clamp(0.0, 1.0);
      final at = Offset(-fill.width / 2, -fill.height / 2);
      if (fade < 1) c.saveLayer((at & fill.size).inflate(w.size * 0.3), Paint()..color = Color.fromRGBO(0, 0, 0, fade));
      stroke.paint(c, at);
      fill.paint(c, at);
      if (fade < 1) c.restore();
      c.restore();
    }
  }

  (TextPainter, TextPainter) _painter(String text, double size, Color color) => _painters.putIfAbsent('$text|$size|${color.toARGB32()}', () {
        TextPainter make(TextStyle s) => TextPainter(text: TextSpan(text: text, style: s), textDirection: flow(text))..layout();
        return (
          make(TextStyle(
            fontFamily: 'Lalezar',
            fontSize: size,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * 0.24
              ..strokeJoin = StrokeJoin.round
              ..color = const Color(0xFF3A1D0E),
          )),
          make(TextStyle(fontFamily: 'Lalezar', fontSize: size, color: color)),
        );
      });

  void _pic(Canvas c, String name, double x, double y, double height, double rot, Paint p, {bool bottom = false}) {
    final img = art[name];
    final (w, h) = spriteSize[name]!;
    final wide = height * w / h;
    c.save();
    c.translate(x, y);
    if (rot != 0) c.rotate(rot);
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), Rect.fromLTWH(-wide / 2, bottom ? -height : -height / 2, wide, height), p);
    c.restore();
  }

  /// A name over somebody's head: its middle is at [at].
  void label(Canvas c, String text, Offset at, double size, Color color, double alpha) {
    final (edge, fill) = _painter(text, size, color);
    final to = at - Offset(edge.width / 2, edge.height / 2);
    if (alpha < 1) c.saveLayer((to & edge.size).inflate(4), Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
    edge.paint(c, to);
    fill.paint(c, to);
    if (alpha < 1) c.restore();
  }

  void dispose() {
    for (final (a, b) in _painters.values) {
      a.dispose();
      b.dispose();
    }
    _painters.clear();
  }
}
