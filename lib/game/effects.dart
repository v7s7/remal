import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../app/strings.dart' show brief;
import '../core/art_data.g.dart';
import '../core/balance.dart';
import 'art.dart';
import 'shapes.dart';

/// How a bit is drawn: a round spot, a picture, a growing ring, a spark with a
/// tail, a leaf-shaped feather, or a small star of gold with an edge of ink.
enum BitLook { dot, pic, ring, spark, feather, star }

/// One short-lived thing on the screen. World units, y up.
class Bit {
  Bit(this.x, this.y, this.vx, this.vy, this.life, this.size,
      {this.pic, this.color = const Color(0xFFFFFFFF), this.grow = 0, this.gravity = 0, this.spin = 0, this.rot = 0, this.drag = 0, this.alpha = 1, this.grounded = true, this.flip = false, this.under = false, BitLook? look})
      : left = life,
        look = look ?? (pic == null ? BitLook.dot : BitLook.pic);

  final BitLook look;

  double x, y, vx, vy, left, rot, size;
  final double life, grow, gravity, spin, drag, alpha;
  final String? pic;
  final Color color;

  /// Moves along with the ground as he walks.
  final bool grounded;

  /// The picture the other way round, and behind the hero instead of before him.
  final bool flip, under;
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

/// The flash of a headshot: a star with long points that is there at once, and gone before it is in the way.
class _Burst {
  _Burst(this.x, this.y, this.r, this.turn, this.hot);

  final double x, y, r, turn;

  /// 0-1: how many headshots in a row it stands for.
  final double hot;
  double t = 0;
  static const life = 0.24;
}

/// What stands over a head that was hit: how much it hurt, and no word (the owner's wish). Whoever is hit there again
/// within a moment has one number that grows, not five that lie over each other.
class _Tag {
  _Tag(this.uid, this.x, this.y);

  final int uid;
  double x, y, sum = 0, t = 0, pop = 0;
  int row = 1;
  static const life = 0.95, joins = 0.6;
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
  final List<_Burst> _bursts = [];
  final List<_Tag> _tags = [];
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

  void hit(double x, double y, {bool crit = false}) {
    final big = crit;
    add(Bit(x, y, 0, 0, big ? 0.2 : 0.13, big ? 26 : 14, pic: 'fx_spark', grow: big ? 90 : 50, rot: _v(0, 6), grounded: false));
    ring(x, y, big ? 7 : 4, big ? 190 : 110, big ? 0.24 : 0.16, big ? const Color(0xFFFFE08A) : const Color(0xFFFFF4DC));
    sparks(x, y, 0, big ? 9 : 4, big ? const Color(0xFFFFD75E) : const Color(0xFFFFF1CF), big ? 330 : 210, wide: 2.6);
    if (big) specks(x, y, 6, const Color(0xFFFFD75E), 170);
  }

  /// A headshot, the best thing he can do: a star bursts on the head ([r] is its size), sparks and small stars fly on along
  /// the way of the shot ([a]), more of them with every headshot in a row.
  void headshot(double x, double y, double a, {required double r, required int row, bool kill = false}) {
    final hot = ((row - 1) / 9).clamp(0.0, 1.0), size = (r * 1.9).clamp(34.0, 62.0) * (kill ? 1.3 : 1) * (1 + 0.25 * hot);
    // several balls of one shot are one burst
    if (!_bursts.any((b) => b.t < 0.07 && (b.x - x).abs() + (b.y - y).abs() < 40)) {
      _bursts.add(_Burst(x, y, size, _v(-0.3, 0.3), hot));
      ring(x, y, size * 0.7, kill ? 300 : 210, kill ? 0.24 : 0.18, const Color(0xE6FFE9A8));
      if (row >= 5) ring(x, y, size * 0.2, 460, 0.36, const Color(0xFFFFA93A));
    }
    sparks(x, y, a, kill ? 12 : 7, const Color(0xFFFFE9A8), 620, wide: 0.42);
    sparks(x, y, math.pi + a, 4, const Color(0xFFFFFFFF), 260, wide: 0.9);
    final n = (kill ? 4 : 2) + math.min(row, 6);
    for (var i = 0; i < (light ? n ~/ 2 : n); i++) {
      // spread like a fan, so that they never fly as one lump
      final to = a - 0.35 + 1.9 * (i + _v(0.1, 0.9)) / n, v = _v(230, 430);
      add(Bit(x, y, math.cos(to) * v, math.sin(to) * v + 40, _v(0.45, 0.8), _v(6.5, 10.5), look: BitLook.star, color: i.isEven ? const Color(0xFFFFC93D) : const Color(0xFFFFF3C4), gravity: 720, drag: 0.7, rot: _v(0, 6), spin: _v(-10, 10)));
    }
  }

  /// The number over the head of [uid].
  void headTag(int uid, double hurt, double x, double y, int row) {
    var g = _tags.where((g) => g.uid == uid && g.t < _Tag.joins).firstOrNull;
    if (g == null) _tags.add(g = _Tag(uid, x, y));
    g
      ..x = x
      ..y = math.max(g.y, y)
      ..row = row
      ..sum += hurt
      ..t = 0
      ..pop = 1;
    if (_tags.length > 5) _tags.removeAt(0);
  }

  /// Two friends have hit the same one: two rings that open into each other, and stars to all sides.
  void pair(double x, double y) {
    ring(x - 9, y, 9, 200, 0.3, const Color(0xFF7FF0DC));
    ring(x + 9, y, 9, 200, 0.3, const Color(0xFFFFC94A));
    final n = light ? 4 : 8;
    for (var i = 0; i < n; i++) {
      final a = 2 * math.pi * (i + _v(-0.2, 0.2)) / n, v = _v(150, 260);
      add(Bit(x, y, math.cos(a) * v, math.sin(a) * v, _v(0.35, 0.55), _v(5, 8), look: BitLook.star, color: i.isEven ? const Color(0xFF7FF0DC) : const Color(0xFFFFC94A), drag: 2.2, rot: _v(0, 6), spin: _v(-8, 8), grounded: false));
    }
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

  /// The air parts in front of the bow as the arrow leaves it: a thin line on each side of it, and nothing over the arrow itself.
  void release(double x, double y, double a) {
    for (final side in light ? const [1.0] : const [-1.0, 1.0]) {
      final off = side * _v(5.5, 8), v = _v(260, 420);
      add(Bit(x - math.sin(a) * off, y + math.cos(a) * off, math.cos(a) * v, math.sin(a) * v, _v(0.09, 0.15), 1.1, look: BitLook.spark, color: const Color(0x99FFF4DC), grounded: false));
    }
  }

  /// An arrow that found no hold, on a shield or a stone: it turns over and falls into the sand.
  void glance(double x, double y, double a) => add(Bit(x - 16 * math.cos(a), y - 16 * math.sin(a), _v(-120, -60), _v(90, 150), 0.62, spriteSize['fx_arrow']!.$2 * 0.8, pic: 'fx_arrow', gravity: 620, rot: -a, spin: _v(6, 10)));

  /// Grains of sand under a running foot.
  void step(double x, double y, double size) {
    add(Bit(x, y - 1, _v(10, 34), _v(2, 9), _v(0.3, 0.55), 5 + 9 * size, pic: 'fx_dust', grow: 16 * size, alpha: 0.42));
    if (!light) specks(x, y, 1 + size.round(), const Color(0xFFE2B47E), 45 + 25 * size);
  }

  /// His own foot comes down. [way] is 1 when he walks forward and -1 when he walks back: the cloud stands where the foot was
  /// and trails away from him. In the rain ([wet]) it is a splash, and [sand] is the colour of the
  /// ground: where that is not warm, the dust is grey.
  void footfall(double x, double y, double way, Color sand, {bool wet = false, bool pale = false}) {
    final side = way < 0 ? -1.0 : 1.0;
    if (wet) {
      ring(x, y - 1, 2, 40, 0.22, const Color(0x99E4F4F6));
      for (var i = 0; i < (light ? 2 : 6); i++) {
        final a = _v(0.5, math.pi - 0.5), v = _v(46, 92);
        add(Bit(x, y, math.cos(a) * v - side * 16, math.sin(a) * v, _v(0.25, 0.4), _v(1.3, 2.5), color: const Color(0xE6D9EEF2), gravity: 300));
      }
      return;
    }
    final cloud = pale ? 'fx_smoke0' : 'fx_dust';
    add(Bit(x - side * 9, y - 3, -side * _v(14, 22), _v(1, 3), _v(0.75, 0.95), 10, pic: cloud, grow: _v(20, 26), drag: 1.6, alpha: 0.8, flip: side < 0, under: true));
    if (light) return;
    // a thin rest of it that hangs in the air behind him
    add(Bit(x - side * 20, y + 3, -side * _v(14, 24), _v(5, 10), _v(1.0, 1.4), 9, pic: pale ? 'fx_smoke0' : 'fx_dust', grow: 15, drag: 0.9, alpha: 0.34, rot: side * _v(0.05, 0.25), flip: side < 0, under: true));
    grains(x, y, side, 4, sand);
  }

  /// Sand that his foot throws behind him as it leaves the ground.
  void grains(double x, double y, double side, int n, Color sand) {
    for (var i = 0; i < n; i++) {
      final a = _v(0.5, 1.25), v = _v(45, 105);
      add(Bit(x, y, -side * math.cos(a) * v, math.sin(a) * v, _v(0.25, 0.45), _v(1, 2), color: sand, gravity: 270));
    }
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

  /// A jar full of spice bursts on the ground: shards, and a red cloud that opens wide and hangs there.
  void powder(double x, double y) {
    for (var i = 0; i < (light ? 6 : 13); i++) {
      add(Bit(x + _v(-10, 10), y + _v(4, 20), _v(-170, 170), _v(60, 260), _v(0.5, 1), _v(2.5, 6), color: i.isEven ? const Color(0xFFB5532A) : const Color(0xFFF0B67A), gravity: 520));
    }
    for (var i = 0; i < (light ? 7 : 16); i++) {
      final a = _v(0.1, math.pi - 0.1), v = _v(60, 420);
      add(Bit(x + _v(-14, 14), y + _v(8, 26), math.cos(a) * v, math.sin(a) * v * 0.4, _v(0.8, 1.7), _v(26, 44), pic: i % 3 == 0 ? 'fx_spice1' : 'fx_spice0', grow: _v(22, 40), drag: 3, rot: _v(-0.8, 0.8), spin: _v(-0.7, 0.7), alpha: 0.86));
    }
    ring(x, y + 14, 14, 480, 0.3, const Color(0xCCFFB27A));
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
    for (final b in _bursts) {
      b.t += dt;
    }
    _bursts.removeWhere((b) => b.t > _Burst.life);
    for (final g in _tags) {
      g.t += dt;
      g.pop = math.max(0, g.pop - dt * 5.5);
      g.y += dt * 26 * math.max(0, 1 - 1.4 * g.t);
      g.x += scrolled;
    }
    _tags.removeWhere((g) => g.t > _Tag.life);
    return landed;
  }

  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  double _seen(Bit b) => (b.alpha * math.min(1, b.left / b.life * 1.8)).clamp(0.0, 1.0);

  /// What is behind the hero: the dust of his own feet.
  void renderUnder(Canvas c, double Function(double) sx, double Function(double) sy) {
    final p = Paint()..filterQuality = FilterQuality.low;
    for (final b in _bits) {
      if (b.under) _pic(c, b.pic!, sx(b.x), sy(b.y), b.size, b.rot, p..color = Color.fromRGBO(255, 255, 255, _seen(b)), bottom: true, flip: b.flip);
    }
  }

  void render(Canvas c, double Function(double) sx, double Function(double) sy, Offset counter, double wide) {
    final p = Paint()..filterQuality = FilterQuality.low;
    for (final b in _bursts) {
      _burst(c, b, Offset(sx(b.x), sy(b.y)));
    }
    for (final b in _bits) {
      if (b.under) continue;
      final a = _seen(b), at = Offset(sx(b.x), sy(b.y)), color = b.color.withValues(alpha: b.color.a * a);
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
        case BitLook.star:
          // it does not fade, it gets smaller: cheaper, and clearer
          final r = b.size * math.min(1.0, b.left / b.life * 2.4);
          c.drawPath(glint(at, r + 2.6, b.rot), Paint()..color = _ink);
          c.drawPath(glint(at, r, b.rot), Paint()..color = b.color);
          continue;
        case BitLook.pic:
      }
      _pic(c, b.pic!, sx(b.x), sy(b.y), b.size, b.rot, p..color = Color.fromRGBO(255, 255, 255, a), bottom: b.pic == 'fx_dust', flip: b.flip);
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
    for (final g in _tags) {
      _tag(c, g, Offset(sx(g.x), sy(g.y)), wide);
    }
  }

  static const _ink = Color(0xFF3A1D0E);

  void _burst(Canvas c, _Burst b, Offset at) {
    // out in two pictures, a moment there, then it closes: no fading, so it stays crisp
    final k = b.t / _Burst.life, r = b.r * (k < 0.16 ? 0.55 + 0.6 * k / 0.16 : (k < 0.5 ? 1.15 - 0.15 * (k - 0.16) / 0.34 : 1 - smooth((k - 0.5) / 0.5)));
    if (r < 2) return;
    final turn = b.turn + 0.5 * k;
    c.drawPath(spikes(at, r + 2.6, turn), Paint()..color = _ink);
    c.drawPath(spikes(at, r, turn), Paint()..color = Color.lerp(const Color(0xFFFFC22E), const Color(0xFFFF6B2B), b.hot)!);
    c.drawPath(spikes(at, r * 0.66, turn), Paint()..color = const Color(0xFFFFF7D6));
  }

  /// Gold for the first one, and hotter with every one in a row.
  static Color heat(int row) => switch (row) { < 2 => const Color(0xFFFFE27A), < 3 => const Color(0xFFFFCB3D), < 5 => const Color(0xFFFFA62E), < 10 => const Color(0xFFFF8330), _ => const Color(0xFFFF5F38) };

  void _tag(Canvas c, _Tag g, Offset at, double wide) {
    final size = 25.0 + math.min(g.row - 1, 9) * 1.1, number = _painter(brief((g.sum * 10).round()), size.roundToDouble(), heat(g.row));
    final fade = ((_Tag.life - g.t) / 0.22).clamp(0.0, 1.0), pop = 1 + 0.55 * g.pop * g.pop, w = number.$2.width, h = number.$2.height;
    // never over the edge of the screen
    final x = at.dx.clamp(w * 0.6 + 6, wide - w * 0.6 - 6);
    c.save();
    c.translate(x, at.dy);
    c.scale(pop);
    // a little askew, like stamped on
    c.rotate(-0.06 * g.pop - 0.035);
    if (fade < 1) c.saveLayer(Rect.fromCenter(center: Offset.zero, width: w + size, height: h + size), Paint()..color = Color.fromRGBO(0, 0, 0, fade));
    final to = Offset(-w / 2, -h / 2);
    number.$1.paint(c, to);
    number.$2.paint(c, to);
    if (fade < 1) c.restore();
    c.restore();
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
              ..color = _ink,
          )),
          make(TextStyle(fontFamily: 'Lalezar', fontSize: size, color: color)),
        );
      });

  void _pic(Canvas c, String name, double x, double y, double height, double rot, Paint p, {bool bottom = false, bool flip = false}) {
    final img = art[name];
    final (w, h) = spriteSize[name]!;
    final wide = height * w / h;
    c.save();
    c.translate(x, y);
    if (rot != 0) c.rotate(rot);
    if (flip) c.scale(-1, 1);
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), Rect.fromLTWH(-wide / 2, bottom ? -height : -height / 2, wide, height), p);
    c.restore();
  }

  /// A name over somebody's head: its middle is at [at].
  /// Words as their thick edge and their filling, kept for the next time.
  (TextPainter, TextPainter) words(String text, double size, Color color) => _painter(text, size, color);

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
