import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../core/art_data.g.dart';
import '../core/balance.dart';
import 'art.dart';

/// One short-lived thing on the screen. World units, y up.
class Bit {
  Bit(this.x, this.y, this.vx, this.vy, this.life, this.size,
      {this.pic, this.color = const Color(0xFFFFFFFF), this.grow = 0, this.gravity = 0, this.spin = 0, this.rot = 0, this.drag = 0, this.alpha = 1, this.grounded = true})
      : left = life;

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
  Effects(this.art);

  final Art art;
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
    specks(x, y, big ? 9 : 4, big ? const Color(0xFFFFD75E) : const Color(0xFFFFF1CF), big ? 190 : 110);
  }

  void muzzle(double x, double y, double a) {
    final c = math.cos(a), s = math.sin(a);
    for (var i = 0; i < (light ? 2 : 5); i++) {
      final v = _v(20, 85), up = _v(-0.25, 0.25);
      add(Bit(x + c * 10, y + s * 10, (c - s * up) * v, (s + c * up) * v + 8, _v(0.5, 1.1), _v(9, 16), pic: i.isEven ? 'fx_smoke0' : 'fx_smoke1', grow: 24, drag: 2.4, rot: _v(-0.6, 0.6), spin: _v(-0.8, 0.8), alpha: 0.62));
    }
    for (var i = 0; i < (light ? 4 : 9); i++) {
      final up = _v(-0.35, 0.35), v = _v(160, 380);
      add(Bit(x, y, (c - s * up) * v, (s + c * up) * v, _v(0.12, 0.3), _v(1.4, 2.8), color: const Color(0xFFFFC13D), gravity: 300, grounded: false));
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

  void render(Canvas c, double Function(double) sx, double Function(double) sy, Offset counter) {
    final p = Paint()..filterQuality = FilterQuality.low;
    for (final b in _bits) {
      final a = (b.alpha * math.min(1, b.left / b.life * 1.8)).clamp(0.0, 1.0);
      if (b.pic == null) {
        c.drawCircle(Offset(sx(b.x), sy(b.y)), b.size, Paint()..color = b.color.withValues(alpha: a));
        continue;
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
      if (fade < 1) c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, fade));
      final at = Offset(-fill.width / 2, -fill.height / 2);
      stroke.paint(c, at);
      fill.paint(c, at);
      if (fade < 1) c.restore();
      c.restore();
    }
  }

  (TextPainter, TextPainter) _painter(String text, double size, Color color) => _painters.putIfAbsent('$text|$size|${color.toARGB32()}', () {
        TextPainter make(TextStyle s) => TextPainter(text: TextSpan(text: text, style: s), textDirection: TextDirection.ltr)..layout();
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

  void dispose() {
    for (final (a, b) in _painters.values) {
      a.dispose();
      b.dispose();
    }
    _painters.clear();
  }
}
