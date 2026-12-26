import 'dart:math' as math;
import 'dart:ui';

import '../core/balance.dart';
import '../core/sim.dart';
import 'creature.dart';
import 'rig.dart';
import 'shapes.dart';

/// The hunter's Saluki. One painting does everything: it trots beside him, gallops out and home, and braces itself
/// when it holds somebody. Its feet always stand on the sand they came down on. The rules say where it is ([Hound]);
/// here it only gets up to speed and slows down softly, and turns round.
class Saluki {
  Saluki(this.body, this.at)
      : _x = at.x,
        _trot = Walk(body.rig!, 0, 0),
        _run = Walk(Rig(_gallop, body.rig!.legs, _stretch), 0, 0) {
    _trot.amount = _run.amount = 0;
  }

  /// The same dog, but it gallops: hind legs push off, front legs reach out.
  static const _gallop = EnemyDef('hound', Rank.medium, Motion.bound, hp: 1, speed: 200, gold: 0, head: (0.14, 0.2), headR: 8, box: (0.1, 0.1, 0.8, 0.96));
  static const _stretch = Gait(0.36, 0.15, [0.80, 0.90, 0.33, 0.43], lift: 0.42, more: 0.62);

  final Creature body;
  final Hound at;
  final Walk _trot, _run;

  double _x, _t = 0;

  /// 0-1: how much it gallops, and how much it pulls. [_way] is 1 when it looks at the enemies, -1 on the way home.
  double _fast = 0, _pull = 0, _way = 1;
  double get x => _x;

  /// [moved]: how far the ground came toward the hero.
  void move(double dt, double moved) {
    if (dt <= 0) return;
    _t += dt;
    final was = _x, there = at.does == Dog.holds, runs = at.does == Dog.out || at.does == Dog.home || at.does == Dog.fetch || at.leap > 0;
    _x += (at.x - _x) * (1 - math.exp(-(there ? 26 : 13) * dt));
    final home = at.does == Dog.home && at.x > at.place + 6, speed = (_x - was + moved) / dt;
    _way = (_way + (home ? -dt : dt) / 0.09).clamp(-1.0, 1.0);
    // it still runs while it slows down
    final fast = runs || speed.abs() > 150;
    _fast = (_fast + (fast ? dt / 0.12 : -dt / 0.2)).clamp(0.0, 1.0);
    _pull = (_pull + (there ? dt : -dt) / 0.14).clamp(0.0, 1.0);
    final far = speed * dt * (_way < 0 ? -1 : 1);
    _trot.go(_fast > 0.5 ? 0 : far, dt, _t, 0);
    _run.go(math.max(0, far), dt, _t, 0);
  }

  /// Its jump for a stone: how far ahead of its place, how high, and how much its nose points up.
  (double, double, double) get jump {
    if (at.leap <= 0) return (0, 0, 0);
    final k = 1 - at.leap / leapFor, top = math.sin(math.pi * k);
    return (98 * top * (1 - 0.12 * k), 44 * top, 0.55 * math.cos(math.pi * k) * math.min(1, 4 * k));
  }

  /// Draws it on the point (0, 0), where the ground is [rise] higher than under its middle at every place. [size] grows with its
  /// power, [slope] is how the ground lies there.
  void draw(Canvas c, {required double Function(double x) rise, double slope = 0, double size = 1}) {
    final rig = body.rig!, f = smooth(_fast), p = smooth(_pull), way = _way.abs() < 0.16 ? (_way < 0 ? -0.16 : 0.16) : _way, side = way < 0 ? -1.0 : 1.0;
    final feet = [
      for (var i = 0; i < rig.legs.length; i++)
        () {
          final (x1, y1, a1) = _trot.foot(i);
          final (x2, y2, a2) = _run.foot(i);
          // when it pulls, the front feet go forward and the hind feet back
          final brace = p * (rig.legs[i].front ? -5.5 : 4.5);
          return (x1 + (x2 - x1) * f + brace, y1 + (y2 - y1) * f, a1 + (a2 - a1) * f);
        }(),
    ];
    // in a gallop the body goes up and down once a round, and rocks from the front legs to the hind legs
    final turn = 2 * math.pi * _run.phase, up = f * (4.5 + 3 * math.sin(turn + 0.6)) + (1 - f) * _trot.bob - 2.5 * p;
    final rock = f * 0.10 * math.sin(turn - 0.9) + (1 - f) * _trot.rock - 0.07 * p + 0.02 * p * math.sin(_t * 31) + slope * side;
    c.save();
    c.scale(-way * size, size);
    c.translate(p * 1.2 * math.sin(_t * 37), -up);
    c.rotate(rock);
    rig.pose(feet, under: up, rise: (x) => rise(-x * side * size) / size, turn: rock);
    body.draw(c, _t, 0, posed: true);
    c.restore();
  }
}
