// Films every walking enemy on the sand, large, to look at its feet:
//   flutter test tool/walk.dart --dart-define=ONLY=wolf,bear [--dart-define=SET=walk|slope|fall|bones|parts|measure]
// Pictures go to renders/walk. The small stones on the ground move with it: a
// foot that stands has to stay on its stone.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/core/art_data.g.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/sim.dart';
import 'package:rimal2/game/creature.dart';
import 'package:rimal2/game/fall.dart';
import 'package:rimal2/game/golem.dart';
import 'package:rimal2/game/rig.dart';

const _big = bool.fromEnvironment('BIG');
const _only = String.fromEnvironment('ONLY'), _set = String.fromEnvironment('SET', defaultValue: 'walk');

Future<ui.Image> _load(String name) async {
  final codec = await ui.instantiateImageCodec((await rootBundle.load('assets/images/$name.webp')).buffer.asUint8List());
  return (await codec.getNextFrame()).image;
}

/// Measures how wide every leg is painted, and writes lib/game/legs.g.dart.
Future<void> _measure() async {
  final left = StringBuffer('\n/// Small bits that belong to no leg and are taken off the body, in thousandths:\n/// left, top, right, bottom.\nconst Map<String, List<List<int>>> legCrumbs = {\n');
  final out = StringBuffer('// Written by `flutter test tool/walk.dart --dart-define=SET=measure`. Do not edit.\n')
    ..writeln('/// Half widths of every leg at every row of [Rig.rows], in thousandths of the')
    ..writeln('/// width of the painting: front, back, front, back and so on.')
    ..writeln('const Map<String, List<List<int>>> legEdges = {');
  for (final MapEntry(key: id, value: legs) in legsOf.entries) {
    final d = [...enemies.values, houndDef].firstWhere((d) => (d.pic ?? d.id) == id), img = await _load(d.art), rig = Rig(d, legs);
    final px = (await img.toByteData())!, iw = img.width, ih = img.height;
    (int, double) at(double x, double y) {
      final u = ((x / d.w + 0.5) * iw).round(), v = ((y / d.h + 1) * ih).round();
      if (u < 0 || v < 0 || u >= iw || v >= ih) return (0, 0);
      final k = (v * iw + u) * 4;
      return (px.getUint8(k + 3), 0.3 * px.getUint8(k) + 0.59 * px.getUint8(k + 1) + 0.11 * px.getUint8(k + 2));
    }

    final unit = d.w / iw;
    out.writeln("  '$id': [");
    final wide = <List<double>>[];
    for (var i = 0; i < legs.length; i++) {
      final all = <double>[], thick = legs[i].r / 100 * d.h;
      for (var j = 0; j < Rig.rows.length; j++) {
        final s = Rig.rows[j], p = rig.still(i, j);
        final (cx, cy) = p[1];
        for (final (side, q) in [(0, p[0]), (1, p[2])]) {
          final nx = q.$1 - cx, ny = q.$2 - cy, long = math.sqrt(nx * nx + ny * ny);
          // a foot is longer than the leg is thick, most of all to the front
          final most = s > 2.1 ? math.min(0.2 * d.w, thick * (side == 0 ? 3 : 2)) : thick;
          var width = most, dark = 0.0;
          for (var f = 0.0; f <= most; f += unit * 0.5) {
            final (a, l) = at(cx + nx / long * f, cy + ny / long * f);
            if (a < 50 && f > unit * 3) {
              width = f + unit;
              break;
            }
            // over the dark line around it there is the next leg, or the body
            if (s > legs[i].cut && f > math.max(0.6 * thick, 9 * unit)) {
              if (l < 48) {
                dark = dark == 0 ? f : dark;
              } else if (dark > 0 && l > 70 && f - dark > unit * 2) {
                width = (f + dark) / 2;
                break;
              }
            }
          }
          all.add(width);
        }
      }
      wide.add(all);
    }
    for (var pass = 0; pass < 3; pass++) {
      final boxes = _crumbs(id, d, rig, wide, iw, ih, (k) => px.getUint8(k * 4 + 3) > 20, last: pass == 2);
      if (pass == 2 && boxes.isNotEmpty) left.writeln("  '$id': [${boxes.map((b) => '[${b.join(', ')}]').join(', ')}],");
    }
    // no waist where the measuring stopped at a dark spot
    for (final all in wide) {
      for (var j = 1; j < 8; j++) {
        for (final side in [0, 1]) {
          all[j * 2 + side] = math.max(all[j * 2 + side], math.min(all[j * 2 - 2 + side], all[j * 2 + 2 + side]));
        }
      }
    }
    for (final all in wide) {
      out.writeln('    [${[for (final w in all) (w / d.w * 1000).round()].join(', ')}],');
    }
    out.writeln('  ],');
  }
  out
    ..writeln('};')
    ..write(left)
    ..writeln('};')
    ..writeln('\n/// How far every painting reaches down when it is turned, for each 15 degrees, in')
    ..writeln('/// thousandths of its height from the middle of its feet. A blade or a tail that')
    ..writeln('/// sticks out does not count: it goes into the sand.')
    ..writeln('const Map<String, List<int>> lowOf = {');
  for (final d in enemies.values.where((d) => d.pic == null && d.id != 'golem')) {
    final img = await _load(d.art), px = (await img.toByteData())!, iw = img.width, ih = img.height;
    // the legs of a man are moved on their own
    final to = legsOf[d.id]?.length == 2 ? ih * 0.8 : ih, all = <(double, double)>[];
    for (var y = 0; y < to; y += 2) {
      for (var x = 0; x < iw; x += 2) {
        if (px.getUint8((y * iw + x) * 4 + 3) > 128) all.add(((x / iw - 0.5) * d.w / d.h, y / ih - 1));
      }
    }
    final far = [
      for (var k = 0; k < 24; k++)
        () {
          final s = math.sin(k * math.pi / 12), c = math.cos(k * math.pi / 12), down = [for (final (x, y) in all) x * s + y * c]..sort();
          return (down[(down.length * (const {'captain': 0.88, 'corsair': 0.94}[d.id] ?? 0.965)).floor()] * 1000).round();
        }(),
    ];
    out.writeln("  '${d.id}': [${far.join(', ')}],");
  }
  out.writeln('};');
  File('lib/game/legs.g.dart').writeAsStringSync(out.toString());
}

/// Small bits that stay on the body when the legs are cut out (a claw, the tip
/// of a shoe) go to the leg next to them.
List<List<int>> _crumbs(String id, EnemyDef d, Rig rig, List<List<double>> wide, int iw, int ih, bool Function(int k) solid, {required bool last}) {
  final gone = Uint8List(iw * ih), unit = d.w / iw;
  (double, double) onPicture((double, double) p) => ((p.$1 / d.w + 0.5) * iw, (p.$2 / d.h + 1) * ih);
  List<(double, double)> row(int i, int j) {
    final p = rig.still(i, j);
    final (x, y) = p[1];
    final nx = p[0].$1 - x, ny = p[0].$2 - y, long = math.sqrt(nx * nx + ny * ny), f = wide[i][j * 2], b = wide[i][j * 2 + 1];
    return [onPicture((x + nx / long * f, y + ny / long * f)), onPicture((x, y)), onPicture((x - nx / long * b, y - ny / long * b))];
  }

  void fill((double, double) a, (double, double) b, (double, double) c) {
    final x0 = [a.$1, b.$1, c.$1].reduce(math.min).floor().clamp(0, iw - 1), x1 = [a.$1, b.$1, c.$1].reduce(math.max).ceil().clamp(0, iw - 1);
    final y0 = [a.$2, b.$2, c.$2].reduce(math.min).floor().clamp(0, ih - 1), y1 = [a.$2, b.$2, c.$2].reduce(math.max).ceil().clamp(0, ih - 1);
    double side((double, double) p, (double, double) q, double x, double y) => (q.$1 - p.$1) * (y - p.$2) - (q.$2 - p.$2) * (x - p.$1);
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final s1 = side(a, b, x + 0.0, y + 0.0), s2 = side(b, c, x + 0.0, y + 0.0), s3 = side(c, a, x + 0.0, y + 0.0);
        if ((s1 >= 0 && s2 >= 0 && s3 >= 0) || (s1 <= 0 && s2 <= 0 && s3 <= 0)) gone[y * iw + x] = 1;
      }
    }
  }

  for (var i = 0; i < rig.legs.length; i++) {
    for (var j = 0; j < Rig.rows.length - 1; j++) {
      if (Rig.rows[j] < rig.legs[i].cut - 0.01) continue;
      final a = row(i, j), b = row(i, j + 1);
      for (final (p, q, r) in [(a[0], a[1], b[0]), (a[1], b[1], b[0]), (a[1], a[2], b[1]), (a[2], b[2], b[1])]) {
        fill(p, q, r);
      }
    }
  }
  final seen = Uint8List(iw * ih), parts = <List<int>>[];
  for (var k = 0; k < iw * ih; k++) {
    if (seen[k] == 1 || gone[k] == 1 || !solid(k)) continue;
    final part = <int>[k];
    seen[k] = 1;
    for (var at = 0; at < part.length; at++) {
      final x = part[at] % iw, y = part[at] ~/ iw;
      for (final (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]) {
        if (nx < 0 || ny < 0 || nx >= iw || ny >= ih) continue;
        final n = ny * iw + nx;
        if (seen[n] == 1 || gone[n] == 1 || !solid(n)) continue;
        seen[n] = 1;
        part.add(n);
      }
    }
    parts.add(part);
  }
  parts.sort((a, b) => b.length - a.length);
  if (last) {
    final main = {...parts.first}, bare = (bareOf[id] ?? 88) / 100 * ih;
    return [
      for (final part in parts.skip(1))
        if (part.first ~/ iw < bare)
          () {
            final xs = part.map((k) => k % iw), ys = part.map((k) => k ~/ iw);
            final x0 = xs.reduce(math.min) - 1, x1 = xs.reduce(math.max) + 2, y0 = ys.reduce(math.min) - 1, y1 = ys.reduce(math.max) + 2;
            var body = 0;
            for (var y = y0; y < y1; y++) {
              for (var x = x0; x < x1; x++) {
                if (main.contains(y * iw + x)) body++;
              }
            }
            if (body > 0) debugPrint('$id: $body pixels of the body beside ${part.length} at ${x0 * 100 ~/ iw}, ${y0 * 100 ~/ ih}');
            return body > part.length ? null : [(x0 / iw * 1000).floor(), (y0 / ih * 1000).floor(), (x1 / iw * 1000).ceil(), (y1 / ih * 1000).ceil()];
          }(),
    ].nonNulls.toList();
  }
  for (final part in parts.skip(1)) {
    for (final k in part) {
      final x = (k % iw / iw - 0.5) * d.w, y = (k ~/ iw / ih - 1) * d.h;
      (double, int, int, double, int)? best;
      for (var i = 0; i < rig.legs.length; i++) {
        for (var j = 0; j < Rig.rows.length - 1; j++) {
          if (Rig.rows[j] < rig.legs[i].cut - 0.01) continue;
          final p = rig.still(i, j);
          final (ax, ay) = p[1];
          final (bx, by) = rig.still(i, j + 1)[1];
          final vx = bx - ax, vy = by - ay;
          final t = (((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy)).clamp(0.0, 1.0), dx = x - ax - vx * t, dy = y - ay - vy * t, far = math.sqrt(dx * dx + dy * dy);
          if (best == null || far < best.$1) best = (far, i, j, t, dx * (p[0].$1 - ax) + dy * (p[0].$2 - ay) >= 0 ? 0 : 1);
        }
      }
      final (far, i, j, t, side) = best!;
      if (far > 0.24 * d.w) continue;
      if (t < 0.99) wide[i][j * 2 + side] = math.max(wide[i][j * 2 + side], far + unit * 2);
      if (t > 0.01) wide[i][j * 2 + 2 + side] = math.max(wide[i][j * 2 + 2 + side], far + unit * 2);
    }
  }
  return const [];
}

/// Everybody goes down once, twelve pictures each: hit, falling, lying still.
Future<void> _falls() async {
  Directory('renders/walk').createSync(recursive: true);
  final ids = _only.isEmpty ? [for (final d in enemies.values) if (d.pic == null) d.id] : _only.split(',');
  for (final id in ids) {
    final d = enemies[id]!;
    final body = id == 'golem' ? Golem(d, await _load(d.art), await _load('fx_boulder'), spriteSize['fx_boulder']!) : Creature(d, await _load(d.art));
    const cols = _big ? 3 : 6, count = _big ? 6 : 12, cell = _big ? 460.0 : 230.0;
    final size = body.rig?.legs.length == 2 || id == 'golem' ? 2.3 * d.h : 1.5 * math.max(d.w, d.h), zoom = cell / size, high = d.flies ? 120.0 : 0.0;
    for (final (name, head) in [('', false), if (body.rig?.legs.length == 2 && !d.isBoss && d.motion != Motion.stomp) ('_head', true)]) {
      final fall = Fall(d, head: head, seed: 0.3, step: 0.2, high: high), rec = ui.PictureRecorder(), c = Canvas(rec);
      final slope = _slope ? 0.13 : 0.0, tall = (size * 0.86 + high * 0.8 + 16) * zoom;
      c.drawColor(const Color(0xFFE9C9A0), BlendMode.src);
      final end = math.max(fall.time, d.flies ? 0.62 : 0.0) + 0.45;
      for (var n = 0; n < count; n++) {
        final t = end * n / (count - 1);
        c.save();
        c.translate((n % cols + 0.5) * cell, (n ~/ cols + 1) * tall - 14 * zoom);
        c.clipRect(Rect.fromLTRB(-cell / 2, -tall, cell / 2, 14 * zoom));
        c.scale(zoom);
        c.drawPath(
          Path()
            ..moveTo(-size, slope * size)
            ..lineTo(size, -slope * size)
            ..lineTo(size, 60)
            ..lineTo(-size, 60),
          Paint()..color = const Color(0xFFC9814F),
        );
        final up = math.max(0.0, high - 60 * t - 260 * t * t);
        fall.paint(c, body, t, up: up, slope: slope, flash: (1 - t / hitFlash).clamp(0, 1));
        c.restore();
      }
      final img = await rec.endRecording().toImage((cols * cell).round(), (2 * tall).round());
      File('renders/walk/fall_$id$name.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    }
  }
}

const _slope = bool.fromEnvironment('SLOPE');

void main() {
  testWidgets('walk', (t) async {
    await t.runAsync(() async {
      if (_set == 'measure') return _measure();
      if (_set == 'fall') return _falls();
      final ids = _only.isEmpty ? [for (final d in enemies.values) if (d.pic == null && legsOf.containsKey(d.id)) d.id] : _only.split(',');
      Directory('renders/walk').createSync(recursive: true);
      for (final id in ids) {
        final d = enemies[id] ?? houndDef, body = Creature(d, await _load(d.art)), rig = body.rig!;
        const zoom = _big ? 6.0 : 2.6;
        final count = _set == 'bones' ? 1 : (_set == 'parts' ? 3 : 8), cw = (d.w * 1.45) * zoom, ch = (d.h + 46 + d.leap * 0.5) * zoom;
        final rec = ui.PictureRecorder(), c = Canvas(rec);
        final cols = _set == 'bones' ? 1 : (_set == 'parts' ? 3 : 4), rows = (count / cols).ceil();
        c.drawColor(const Color(0xFFE9C9A0), BlendMode.src);
        final speed = d.speed * enemySpeedScale - walkSpeed * groundPace, walk = Walk(rig, 0, 0);
        for (var k = 0; k < 90; k++) {
          walk.go(speed / 60, 1 / 60, k / 60, 0);
        }
        // one whole round of his legs
        final cycle = rig.gait.cycle / (walk.free ? walk.rate : 1);
        for (var n = 0; n < count; n++) {
          final time = n / 8 * cycle, e = Enemy(d, 500, 0, 9, 9, 1, 0)..step = time;
          c.save();
          c.translate((n % cols + 0.5) * cw, (n ~/ cols + 1) * ch - 22 * zoom);
          c.clipRect(Rect.fromLTRB(-cw / 2, -ch, cw / 2, 22 * zoom));
          c.scale(zoom);
          double rise(double x) => _set == 'slope' ? -0.14 * x : 0;
          final ground = Path()..moveTo(-cw, -rise(-cw));
          ground
            ..lineTo(cw, -rise(cw))
            ..lineTo(cw, 40)
            ..lineTo(-cw, 40);
          c.drawPath(ground, Paint()..color = const Color(0xFFC9814F));
          for (var s = -12; s < 12; s++) {
            final x = s * 16 + (time * speed) % 16;
            c.drawCircle(Offset(x, 3.5 - rise(x)), 1.6, Paint()..color = (s + (time * speed) ~/ 16 * -1) % 4 == 0 ? const Color(0xFF3A1D0E) : const Color(0xFFF6DDB4));
          }
          if (_set == 'parts') {
            // the body without legs, the legs alone, and both put together
            body.draw(c, 0, 0, bend: 0, only: n == 0 ? 0 : (n == 1 ? 1 : null));
          } else if (_set == 'bones') {
            body.draw(c, 0, 0, bend: 0);
            for (var i = 0; i < rig.legs.length; i++) {
              final p = Paint()..strokeWidth = 1.2..color = const [Color(0xFF2196F3), Color(0xFFF44336), Color(0xFF00BCD4), Color(0xFF9C27B0), Color(0xFF4CAF50)][i];
              Offset o((double, double) a) => Offset(a.$1, a.$2);
              c.drawLine(o(rig.hips[i]), o(rig.knees[i]), p);
              c.drawLine(o(rig.knees[i]), o(rig.ankles[i]), p);
              c.drawLine(o(rig.ankles[i]), o(rig.ankles[i]) + Offset(0, rig.drop[i]), p);
            }
          } else {
            if (n > 0) {
              for (var k = 0; k < 12; k++) {
                walk.go(speed * cycle / 8 / 12, cycle / 8 / 12, time - cycle / 8 * (1 - (k + 1) / 12), 0);
              }
            } else {
              walk.go(speed / 240, 1 / 240, 0, 0);
            }
            final up = walk.free ? walk.bob : Sim.lift(e), turn = Creature.rock(e, walk), press = Creature.press(e);
            rig.pose([for (var i = 0; i < rig.legs.length; i++) walk.foot(i)], under: up, rise: rise, turn: turn, wide: 1 + 0.6 * press, tall: 1 - press);
            c.translate(0, -up);
            c.rotate(turn);
            c.scale(1 + 0.6 * press, 1 - press);
            body.draw(c, time, 0, posed: true);
          }
          c.restore();
        }
        final img = await rec.endRecording().toImage((cols * cw).round(), (rows * ch).round());
        File('renders/walk/${_set}_$id.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      }
    });
  });
}
