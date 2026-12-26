import 'dart:math' as math;
import 'dart:ui';

import '../core/art_data.g.dart';
import '../core/balance.dart';
import '../core/sim.dart';

/// Width of the stone in his sling, and of the same stone in the air. The
/// painting for the enemy book has it too (`STONE` in tool/art/build.js).
const double stoneW = 20;

/// The sling of one slinger. It is not in his painting for the run
/// (`en_slinger_bare`): it turns over his head, slowly while he walks and faster
/// before he throws, and it lets go exactly where the rules begin the flight.
class Sling {
  Sling(double seed) : spin = seed * 2 * math.pi;

  /// Angle on its round: 0 right of his hand, a quarter in front of him.
  double spin;

  /// The angle and the way still to go when he began to swing for a throw, and
  /// how much of that speed is left afterwards.
  double _from = 0, _way = 0, _rest = 0;

  static const double _idle = 5.5, _go = math.pi / 3, _wide = 24.5, _flat = 6, _tilt = 0.15;

  /// The fist, from the middle of his feet.
  static const Offset hand = Offset(-17.7, -88.6);

  /// How fast it goes when it lets go: the way is run with an even push.
  double get _last => (2 * _way / slingWind) - _idle;

  void move(Enemy e, double dt) {
    final u = e.swinging;
    if (u > 0) {
      if (_way == 0) {
        _from = spin;
        _way = (_go - spin) % (2 * math.pi) + 4 * math.pi;
      }
      final a = _idle * slingWind / _way;
      spin = _from + _way * (a * u + (1 - a) * u * u);
      return;
    }
    if (_way > 0) {
      // thrown, or he came too close and gave it up
      final threw = e.act > slingWind + 1;
      if (threw) {
        spin = _go;
        _rest = _last - _idle;
      }
      _way = 0;
      if (threw) return;
    }
    if (e.net > 0) return;
    spin += (_idle + _rest) * dt;
    _rest *= math.exp(-5 * dt);
  }

  /// How large the stone in it is, 0-1. After a throw it is empty for a moment.
  static double loaded(Enemy e) => ((slingEvery - e.act - 0.9) * 4).clamp(0.0, 1.0);

  /// Where the stone is, from the middle of his feet.
  Offset at(EnemyDef d) {
    // the round lies so that the stone passes the place where its flight begins
    final x = _wide * math.cos(spin), go = Offset(-0.1 * d.w, -0.95 * d.h), dx = _wide * math.cos(_go), dy = _flat * math.sin(_go) + _tilt * dx;
    return Offset(go.dx - dx + x, go.dy - dy + _flat * math.sin(spin) + _tilt * x);
  }

  /// On this side of him, or behind him.
  bool get near => math.sin(spin) > 0;

  static final Paint _ink = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..color = const Color(0xFF3A1D0E);
  static final Paint _cord = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..color = const Color(0xFF9A6B3C);

  static void _rope(Canvas c, Path p, double wide) {
    c.drawPath(p, _ink..strokeWidth = wide + 1.5);
    c.drawPath(p, _cord..strokeWidth = wide);
  }

  void draw(Canvas c, Enemy e, void Function(Canvas c, double x, double y, double size, double turn) stone) {
    final to = at(e.def), k = loaded(e), line = to - hand, long = math.max(1.0, line.distance), side = Offset(-line.dy, line.dx) / long;
    // the cords hang back behind the stone, more the faster it goes
    final back = Offset(math.sin(spin), -_flat / _wide * math.cos(spin)) * (4 + 5 * e.swinging), r = 1.6 + stoneW * 0.36 * k;
    for (final s in const [-1.0, 1.0]) {
      final end = to + side * (r * s), mid = Offset.lerp(hand, end, 0.55)! + back;
      _rope(c, Path()..moveTo(hand.dx, hand.dy)..quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy), 1.1);
    }
    if (k > 0) stone(c, to.dx, to.dy, stoneW * k / spriteSize['fx_boulder']!.$1, _go - spin);
    // the leather pocket goes round the outer side of the stone
    final out = line / long, tip = to + out * (stoneW * 0.42 * k + 1.5), a = to + side * r, b = to - side * r;
    _rope(c, Path()..moveTo(a.dx, a.dy)..quadraticBezierTo(tip.dx + out.dx * 3, tip.dy + out.dy * 3, b.dx, b.dy), 2.4);
  }
}
