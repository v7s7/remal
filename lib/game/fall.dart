import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../core/balance.dart';
import 'creature.dart';
import 'golem.dart';
import 'legs.g.dart';
import 'rig.dart';
import 'shapes.dart';

/// How somebody goes down.
enum FallKind { beast, back, front, bird, snake, bug, lamp, stone, pieces }

/// One beaten enemy, from the last hit until he lies still. The rules are done
/// with him, so everything here is only for the eye: nobody turns over like a
/// picture, everybody gives way where he stands.
class Fall {
  Fall(this.def, {this.head = false, this.seed = 0, this.step = 0, this.high = 0}) : kind = _kind(def, head, seed);

  final EnemyDef def;
  final FallKind kind;

  /// Beaten with a headshot; how high in the air he was.
  final bool head;
  final double seed, step, high;

  static FallKind _kind(EnemyDef d, bool head, double seed) {
    if (d.id == 'golem') return FallKind.stone;
    if (const {'basalt', 'volcano'}.contains(d.pic ?? d.id)) return FallKind.pieces;
    if (d.motion == Motion.hover) return FallKind.lamp;
    if (d.flies) return FallKind.bird;
    if (d.motion == Motion.slither) return FallKind.snake;
    final legs = legsOf[d.pic ?? d.id]?.length ?? 0;
    if (legs == 2) return !d.isBoss && d.motion != Motion.stomp && (head || seed > 0.7) ? FallKind.back : FallKind.front;
    if (d.motion == Motion.skitter && (d.pic ?? d.id) != 'dhabb' || const {'crab', 'locust'}.contains(d.pic ?? d.id)) return FallKind.bug;
    return FallKind.beast;
  }

  /// Seconds until he lies on the ground. Who is heavy falls slowly.
  late final double time = switch (kind) {
    FallKind.back => 0.52,
    FallKind.front => def.isBoss ? 1.7 : (def.motion == Motion.stomp ? 1.05 : 0.8),
    FallKind.beast => def.isBoss ? 1.35 : 0.42 + 0.3 * smooth((def.h - 40) / 60),
    FallKind.stone => 1.5,
    FallKind.pieces => def.isBoss ? 1.3 : 0.7,
    _ => 0.45,
  };

  /// The moments at which a part of him meets the sand, and how hard (1 is a man).
  late final List<(double, double)> knocks = switch (kind) {
    FallKind.back => [(0.94 * time, 0.8)],
    FallKind.front => [(0.47 * time, def.isBoss ? 1.3 : 0.45), (0.97 * time, def.isBoss ? 2.4 : 0.9)],
    FallKind.beast => [(0.55 * time, def.isBoss ? 1.2 : 0.4), (0.85 * time, def.isBoss ? 2.2 : 0.6)],
    FallKind.stone => [(0.3, 1.2), (0.62, 1.8), (0.95, 2.4)],
    FallKind.pieces => def.isBoss ? [(0.3, 1.2), (0.6, 1.9), (0.95, 2.4)] : [(0.3, 0.7), (0.55, 0.5)],
    FallKind.bug || FallKind.snake => [(0.6 * time, 0.3)],
    _ => const [],
  };

  static double _bump(double k, double from, double to) => k <= from || k >= to ? 0 : math.sin(math.pi * (k - from) / (to - from));

  /// 1 at the moment something lands, and quickly still.
  static double _ring(double t) => t <= 0 ? 0 : math.sin(t * 26) * math.exp(-9 * t);

  /// A machine does not sink, it gives way in jerks.
  double _go(double k) {
    if (!def.machine) return k;
    final n = (k * 4).floorToDouble();
    return math.min(1, (n + smooth((k * 4 - n) * 1.9)) / 4);
  }

  /// How far the turned body reaches down: so far it has to be lifted to lie on
  /// the ground.
  double _low(double turn) {
    final all = lowOf[def.pic ?? def.id];
    if (all == null) return 0;
    var k = turn / (math.pi / 12);
    k -= (k / 24).floor() * 24;
    final i = k.floor() % 24, part = k - k.floorToDouble();
    return (all[i] * (1 - part) + all[(i + 1) % 24] * part) / 1000 * def.h;
  }

  /// Draws him around the point (0, 0) of the ground, [t] seconds after the last
  /// hit. [up] is how high he still is, [slope] how steep the ground rises.
  void paint(Canvas c, Creature body, double t, {double up = 0, double slope = 0, double flash = 0, ColorFilter? tint, void Function((double, double) Function(double x, double y) at)? after}) {
    final k = (t / time).clamp(0.0, 1.0), rig = body.rig, w = def.w, h = def.h, rest = smooth((k - 0.5) / 0.5);
    if (body is Golem) {
      body.fallen = t;
      body.draw(c, step, seed, flash: flash, bend: 1 - smooth(t / 0.3), tint: tint);
      body.fallen = null;
      return;
    }
    final lie = -math.atan(slope);
    var dx = 0.0, y = -up, turn = 0.0, wide = 1.0, tall = 1.0, droop = 0.0, tail = 0.0, wings = 0.0;
    List<Foot>? feet;
    // [own]: his legs hang on the body and no longer stand on the ground
    var own = false;
    double long(int i) => rig!.thigh[i] + rig.shin[i];

    switch (kind) {
      case FallKind.beast:
        final g = _go(k), front = smooth((g - 0.08) / 0.5), hind = smooth((g - 0.34) / 0.5), n = rig!.legs.length;
        final hipF = n > 1 ? (rig.hips[0].$2 + rig.hips[1].$2) / 2 : rig.hips[0].$2, hipH = n > 2 ? (rig.hips[2].$2 + rig.hips[3].$2) / 2 : hipF;
        final kneels = (def.pic ?? def.id) == 'rider', folds = _folds.contains(def.pic ?? def.id);
        // how far chest and belly can sink: until the thighs that belong to the
        // body lie on the ground
        double sink(int i) => math.min(-(kneels ? 0.62 : 0.80) * rig.hips[i].$2, -0.92 * (rig.hips[i].$2 + (rig.knees[i].$2 - rig.hips[i].$2) * math.min(1, rig.legs[i].cut)));
        final dropF = (n > 1 ? math.min(sink(0), sink(1)) : sink(0)) * front, dropH = (n > 2 ? math.min(sink(2), sink(3)) : -0.80 * hipH) * hind, far = n > 2 ? (rig.hips[3].$1 - rig.hips[1].$1).abs() : w * 0.4;
        final jolt = _bump(k, 0, 0.24);
        turn = 0.09 * jolt - 0.9 * math.atan((dropF - dropH) / math.max(20, far)) + lie * rest + 0.02 * _ring(t - 0.85 * time);
        dx = 5 * jolt - 0.16 * w * smooth(k) * (def.isBoss ? 0.4 : 1);
        y += (dropF + dropH) / 2 - 2.5 * jolt - 1.6 * _ring(t - 0.85 * time).abs();
        droop = (_necks.containsKey(def.pic ?? def.id) ? -1.0 : -0.5) * smooth((g - 0.42) / 0.5) + 0.12 * jolt + 0.05 * _ring(t - time);
        tail = 0.55 * smooth((g - 0.35) / 0.65);
        feet = [
          for (var i = 0; i < n; i++)
            if (n > 1 && i < 2)
              ((folds ? 0.06 + 0.1 * i : -0.62 - 0.12 * i) * long(i) * front, up, 0)
            else
              ((folds ? -0.12 : (rig.legs[i].cut > 0.5 ? 0.24 : 0.5) + 0.12 * (i % 2)) * long(i) * hind, up, -0.5 * hind),
        ];
      case FallKind.back:
        // thrown back: his feet leave the ground, he lands flat and lies still
        final e = k * k * (1.8 - 0.8 * k), land = t - 0.94 * time;
        turn = 1.52 * e - 0.05 * _ring(land) + lie * rest;
        dx = 0.2 * w * e;
        y += -_low(turn) * smooth(k * 1.6) - 13 * math.sin(math.pi * k) - 2 * _ring(land).abs();
        final kick = _bump(k, 0.12, 1.05), soft = smooth(land / 0.25);
        own = true;
        feet = [
          for (var i = 0; i < rig!.legs.length; i++) (-(0.42 + 0.16 * i) * long(i) * kick - (i == 0 ? 0.0 : 0.16) * long(i) * soft, (0.16 + 0.10 * i) * long(i) * kick + (i == 0 ? 0.02 : 0.13) * long(i) * soft, 0.35 * kick),
        ];
      case FallKind.front:
        // he staggers, his knees give way, and he falls on his front
        final jolt = _bump(k, 0, 0.3), sink = smooth((k - 0.18) / 0.3), over = ((k - 0.5) / 0.47).clamp(0.0, 1.0), e = over * over * (1.7 - 0.7 * over);
        final high = -(rig!.hips[0].$2 + rig.hips[1].$2) / 2, down = 0.52 * high * sink, land = t - 0.97 * time;
        turn = 0.13 * jolt - 0.10 * sink * (1 - e) - 1.46 * e + 0.035 * _ring(land) + lie * rest;
        dx = 6 * jolt - 0.10 * h * e;
        // on his knees he stands on them, lying on his chest
        y += (down + 0.06 * _ring(t - 0.47 * time) * high) * (1 - e) - _low(turn) * smooth(e * 1.5) - 1.5 * _ring(land).abs();
        own = e > 0.02;
        feet = [
          for (var i = 0; i < rig.legs.length; i++)
            own ? ((0.30 * (1 - e) + (i == 0 ? 0.10 : 0.0)) * long(i), (0.5 * (1 - e) + (i == 0 ? 0.10 : 0.03)) * long(i), -0.9 * (1 - e) - 0.5 * e) : ((0.36 - 0.1 * i) * long(i) * sink, 0.03 * long(i) * sink, -1.1 * sink),
        ];
      case FallKind.bird:
        // he tumbles out of the sky with folded wings
        final way = high <= 0 ? 1.0 : 1 - up / high, ground = up > 0 ? 0.0 : smooth((t - _fell(high)) / 0.16), since = up > 0 ? 0.0 : t - _fell(high);
        final spin = high > 70 ? -2 * math.pi * smooth(way) : 0.0;
        turn = (-0.85 * smooth(way * 1.7) + spin) * (1 - ground) + ((spin < 0 ? 0 : 1) * -0.12 + lie) * ground;
        wings = 0.45 * smooth(t / 0.16) + 0.4 * ground;
        tall = 1 - 0.12 * ground;
        y += -_low(turn) * (up > 0 ? 0.55 : 1) - 5 * _ring(since).abs();
        dx = -8 * ground;
      case FallKind.lamp:
        final ground = up > 0 ? 0.0 : smooth((t - _fell(high)) / 0.12), since = up > 0 ? 0.0 : t - _fell(high);
        turn = -0.35 * smooth(t / 0.3) * (1 - ground) + (1.2 + lie) * ground + 0.10 * _ring(since);
        y += -_low(turn) * ground - 7 * _ring(since).abs();
      case FallKind.snake:
        final limp = smooth(k * 1.2);
        tall = 1 - 0.38 * limp + 0.10 * _bump(k, 0, 0.4);
        wide = 1 + 0.07 * limp;
        droop = 0.2 * _bump(k, 0, 0.4) - 0.42 * smooth((k - 0.3) / 0.7);
        turn = lie * rest;
      case FallKind.bug:
        // up in the air a little, then flat on the ground with its legs drawn in
        final flat = smooth((k - 0.35) / 0.4), hipY = rig!.hips.map((p) => p.$2).reduce((a, b) => a + b) / rig.hips.length;
        turn = 0.18 * _bump(k, 0, 0.7) + (0.05 + lie) * rest;
        y += -0.7 * hipY * flat - 9 * _bump(k, 0, 0.6) - 1.5 * _ring(t - 0.62 * time).abs();
        tail = 0.9 * smooth((k - 0.4) / 0.6);
        droop = -0.12 * flat;
        final twitch = 0.06 * math.sin(t * 31) * math.exp(-3 * t);
        feet = [
          for (var i = 0; i < rig.legs.length; i++) ((rig.legs[i].front ? -1 : 1) * (0.10 * flat + twitch) * long(i), 0.10 * long(i) * _bump(k, 0, 0.6), -0.5 * flat),
        ];
      case FallKind.stone || FallKind.pieces:
        break;
    }
    if (kind == FallKind.pieces) return _breakUp(c, body, t, up, slope, flash, tint);

    // the head comes to rest on the sand, not in it
    if (droop < 0 && kind == FallKind.beast) droop = _onSand(body, droop, y, turn, slope);

    c.save();
    c.translate(dx, y);
    c.rotate(turn);
    c.scale(wide, tall);
    if (rig != null && feet != null) {
      if (own) {
        rig.pose(feet);
      } else {
        rig.pose(feet, under: -y, rise: (x) => slope * x, turn: turn, wide: wide, tall: tall);
      }
    }
    final bend = 1 - smooth(t / 0.3), limp = droop == 0 && tail == 0 && wings == 0 ? null : _limp(body, droop, tail, wings);
    body.draw(c, step, seed, flash: flash, bend: bend, tint: tint, posed: feet != null, more: limp);
    after?.call((x, y) {
      final p = body.sway(step, seed, x, y, bend);
      return limp == null ? p : limp(p.$1, p.$2);
    });
    c.restore();
  }

  /// When somebody who was [high] in the air reaches the ground.
  static double _fell(double high) => high <= 0 ? 0 : (math.sqrt(3600 + 1040 * high) - 60) / 520;

  /// A man of stone bursts along his cracks, and the pieces roll into a heap.
  void _breakUp(Canvas c, Creature body, double t, double up, double slope, double flash, ColorFilter? tint) {
    const n = 5;
    final img = body.img, w = def.w, h = def.h, iw = img.width.toDouble(), ih = img.height.toDouble();
    double r(int k) {
      final v = math.sin(k * 127.1 + seed * 311.7) * 43758.5453;
      return v - v.floorToDouble();
    }

    (double, double) corner(int i, int j) => ((i + (i == 0 || i == n ? 0 : 0.7 * (r(i * 9 + j) - 0.5))) / n, (j + (j == 0 || j == n ? 0 : 0.7 * (r(i * 9 + j + 50) - 0.5))) / n);
    final tex = Float32List(n * n * 8), pos = Float32List(n * n * 8), index = Uint16List(n * n * 6);
    // it shakes for a moment before it bursts, the big ones longer
    final wait = def.isBoss ? 0.28 : 0.09, shake = t < wait ? 0.02 * w * math.sin(t * 90) : 0.0;
    // what is below falls first, so the heap grows from the ground
    var o = 0, q = 0;
    for (var j = n - 1; j >= 0; j--) {
      for (var i = 0; i < n; i++) {
        final quad = [corner(i, j), corner(i + 1, j), corner(i, j + 1), corner(i + 1, j + 1)], k = i * 13 + j * 7 + 100;
        final cu = quad.fold(0.0, (a, p) => a + p.$1) / 4, cv = quad.fold(0.0, (a, p) => a + p.$2) / 4, cx = (cu - 0.5) * w, cy = (cv - 1) * h - up;
        final since = math.max(0.0, t - wait - (def.isBoss ? 0.10 : 0.05) * (n - 1 - j) * r(k)), size = 0.36 * math.min(w, h) / n;
        final out = (cx * 1.5 + (r(k + 1) - 0.4) * w * 0.55), slide = 1 - math.exp(-3.2 * since);
        final x = cx + shake + out * slide * 0.62, rise = 60 + 130 * r(k + 2), ground = -slope * x - size * (0.5 + 0.9 * (1 - (cu - 0.5).abs() * 2) * r(k + 3));
        // thrown up a little, down to the ground, and one small bounce
        var y = cy - rise * since + 460 * since * since;
        final down = (rise + math.sqrt(rise * rise + 1840 * math.max(0, ground - cy))) / 920, after = since - down;
        if (after > 0) y = ground - (after < 0.2 ? 5 * math.sin(math.pi * after / 0.2) : 0);
        final a = (r(k + 4) - 0.5) * 5 * (since < down ? since / math.max(0.01, down) : 1) * smooth(since * 6), s = math.sin(a), co = math.cos(a);
        for (final (u, v) in quad) {
          final px = (u - cu) * w, py = (v - cv) * h;
          tex[o] = u * iw;
          tex[o + 1] = v * ih;
          pos[o] = x + px * co - py * s;
          pos[o + 1] = y + px * s + py * co;
          o += 2;
        }
        final v0 = o ~/ 2 - 4;
        index.setAll(q, [v0, v0 + 1, v0 + 2, v0 + 1, v0 + 3, v0 + 2]);
        q += 6;
      }
    }
    body.shards(c, pos, tex, index, flash: flash, tint: tint);
  }

  /// How far the head can hang before the chin lies on the ground.
  double _onSand(Creature body, double droop, double y, double turn, double slope) {
    final r = def.headR, hx = (def.head.$1 - 0.5) * def.w, hy = (def.head.$2 - 1) * def.h, s = math.sin(turn), c = math.cos(turn);
    for (var a = droop; a < 0.6; a += 0.04) {
      final limp = _limp(body, a, 0, 0);
      var low = -1e9;
      for (final (dx, dy) in [(-0.9, 0.9), (0.0, 1.25), (0.8, 1.1), (-1.5, 0.5)]) {
        final (px, py) = limp(hx + dx * r, hy + dy * r);
        low = math.max(low, px * s + py * c + slope * px);
      }
      if (low + y <= 2) return a;
    }
    return 0.6;
  }

  /// Long necks bend at the shoulder and not behind the head.
  static const _necks = {'gazelle': (0.30, 0.56), 'camel': (0.36, 0.46)};

  /// Head, tail and wings hang.
  /// They lie down as camels do: the feet stay under them, and the legs fold.
  static const _folds = {'rider', 'camel', 'oryx'};

  (double, double) Function(double, double) _limp(Creature body, double droop, double tail, double wings) {
    final w = def.w, h = def.h, r = def.headR, neck = _necks[def.pic ?? def.id], nx = ((neck?.$1 ?? def.head.$1) - 0.5) * w + (neck == null ? 1.7 * r : 0), ny = ((neck?.$2 ?? def.head.$2) - 1) * h + (neck == null ? 0.2 * r : 0);
    // the tail hangs on the back end, under its own weight
    final hips = body.rig?.hips, tx = hips == null ? 0.30 * w : math.max(0.14 * w, hips.map((p) => p.$1).reduce(math.max) + 0.08 * w), ty = -0.5 * h;
    return (x, y) {
      if (wings > 0) {
        // the wings are painted above the back
        final top = -0.45 * h;
        if (y < top) y = top + (y - top) * (1 - wings);
      }
      if (tail > 0 && x > tx) {
        final a = tail * smooth((x - tx) / (0.2 * w)), s = math.sin(a), c = math.cos(a), dx = x - tx, dy = y - ty;
        x = tx + dx * c - dy * s;
        y = math.min(ty + dx * s + dy * c, math.max(y, -0.04 * h));
      }
      if (droop != 0 && x < nx) {
        final a = droop * smooth((nx - x) / (1.4 * r)), s = math.sin(a), c = math.cos(a), dx = x - nx, dy = y - ny;
        x = nx + dx * c - dy * s;
        y = ny + dx * s + dy * c;
      }
      return (x, y);
    };
  }
}
