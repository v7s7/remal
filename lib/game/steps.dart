import 'dart:math' as math;
import 'dart:ui';

import 'hero.dart';

/// The way the hero puts one foot before the other, or behind it: a run and the page of the owner walk with it.
class Steps {
  /// [speed]: how fast the ground comes toward him, below 0 when he goes back. [slid]: how far it has gone already.
  Steps(double speed, {double slid = 0})
      : stride = HeroPainter.strideAt(speed),
        way = speed.sign {
    phase = slid / (2 * stride);
  }

  /// Double steps he has taken: they count down while he goes forward.
  double phase = 0;

  /// The length of a step, and where he goes: 1 forward, -1 back.
  double stride, way;
  double get side => way < 0 ? -1 : 1;

  /// He may change his mind on the way.
  void toward(double speed, double dt) {
    final k = math.min(1.0, 4 * dt);
    stride += (HeroPainter.strideAt(speed) - stride) * k;
    way += (speed.sign - way) * k;
  }

  /// The ground went by. After this [changed] knows which feet came down or left it: 0 and 1 are his own, 2 and 3 those of
  /// a friend beside him, who walks a quarter behind.
  void go(double moved) => phase += moved / (2 * stride);

  static const feet = 4;
  bool stands(int foot) => (phase + foot * 0.5 + (foot > 1 ? 0.25 : 0)) % 1 < 0.5;
  late final List<bool> _stood = [for (var i = 0; i < feet; i++) stands(i)];

  /// The feet that have just come down (true) or left the ground.
  Iterable<(int, bool)> changed() sync* {
    for (var i = 0; i < feet; i++) {
      final now = stands(i);
      if (now == _stood[i]) continue;
      _stood[i] = now;
      yield (i, now);
    }
  }

  /// How far from its middle a foot comes down, or leaves the ground.
  double reach(bool down) => side * stride / 2 * (down ? 1 : -1);
}

/// What his feet leave in the sand, for a few seconds.
class Prints {
  final List<_Print> _all = [];
  static const _life = 5.0;

  void add(double x, bool front) => _all.add(_Print(x, front));

  /// The ground takes them along.
  void update(double dt, double moved) {
    for (final p in _all) {
      p
        ..t += dt
        ..x += moved;
    }
    _all.removeWhere((p) => p.t > _life);
  }

  void draw(Canvas c, double Function(double x) sx, double Function(double x) ground) {
    final p = Paint();
    for (final f in _all) {
      final x = sx(f.x), y = ground(f.x) + (f.front ? 4.5 : 1.5);
      p.color = Color.fromRGBO(0x3A, 0x1D, 0x0E, 0.30 * math.min(1.0, (1 - f.t / _life) * 1.6));
      // the ball of the foot and the heel; he always looks to the right
      c
        ..drawOval(Rect.fromCenter(center: Offset(x + 2.2, y), width: 6.4, height: 2.4), p)
        ..drawOval(Rect.fromCenter(center: Offset(x - 3.4, y), width: 3.8, height: 2.1), p);
    }
  }
}

class _Print {
  _Print(this.x, this.front);

  double x, t = 0;
  final bool front;
}
