// Shows for every enemy which part of his painting a shot really hits, and measures it:
//   flutter test tool/heads.dart            (then look in renders/heads)
// Red is painted but a level shot flies through it, the rings are his head and what stands above it ([EnemyDef.crown]), the box
// is his body. The list says for each: how many units are painted above the first ring, and how many of all his painting nobody
// can hit. `--dart-define=CLOSE=true` shows the heads large, 18 on a page (`close0.png` …), with a grid of a quarter of the ring: so a
// wrong middle or size can be read off. Look at it after a new enemy or a new painting. In motion: `tool/headmove.dart`.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/game/creature.dart';

const _k = 4;

void main() {
  testWidgets('heads', (t) async {
    await t.runAsync(() async {
      Directory('renders/heads').createSync(recursive: true);
      final all = enemies.values.toList(), rows = <String>[];
      const close = bool.fromEnvironment('CLOSE'), cols = close ? 6 : 8, each = close ? 18 : 999;
      if (close) all.removeWhere((d) => d.id.endsWith('_s')); // the same painting as the one without a shield, or as the large one
      var sheet = ui.PictureRecorder(), sc = ui.Canvas(sheet);
      final rowsOf = math.min(each, all.length) / cols;
      void fresh() {
        sheet = ui.PictureRecorder();
        sc = ui.Canvas(sheet)..drawRect(ui.Rect.fromLTWH(0, 0, cols * 300, rowsOf.ceil() * 300), ui.Paint()..color = const ui.Color(0xFFF1E3C4));
      }

      Future<void> keep(String name) async {
        final done = await sheet.endRecording().toImage(cols * 300, rowsOf.ceil() * 300);
        File('renders/heads/$name.png').writeAsBytesSync((await done.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      }

      fresh();
      for (final (n, d) in all.indexed) {
        final i = n % each;
        if (i == 0 && n > 0) {
          await keep('close${n ~/ each - 1}');
          fresh();
        }
        final name = d.pic != null && !d.own ? enemies[d.pic]?.art ?? d.art : d.art;
        final codec = await ui.instantiateImageCodec((await rootBundle.load('assets/images/$name.webp')).buffer.asUint8List()), img = (await codec.getNextFrame()).image;
        final w = (d.w * _k).ceil(), h = (d.h * _k).ceil(), rec = ui.PictureRecorder(), c = ui.Canvas(rec);
        c.scale(_k.toDouble());
        c.translate(d.w / 2, d.h);
        Creature(d, img).draw(c, 0, 0, bend: 0);
        final pic = await rec.endRecording().toImage(w, h), px = (await pic.toByteData())!;
        bool ink(int x, int y) => px.getUint8((y * w + x) * 4 + 3) > 140;
        final hx = d.head.$1 * d.w, hy = d.head.$2 * d.h, r = d.headR, b = d.box;
        // the highest painted place over the middle of his head, at least two units wide
        var top = hy;
        for (var y = 0; y < hy * _k; y++) {
          var n = 0;
          for (var x = math.max(0, ((hx - r) * _k).round()); x < math.min(w, ((hx + r) * _k).round()); x++) {
            if (ink(x, y)) n++;
          }
          if (n >= 2 * _k) {
            top = y / _k;
            break;
          }
        }
        // which level shots go through paint and hit nothing
        var through = 0;
        final red = Uint8List(w * h * 4);
        for (var y = 0; y < h; y++) {
          final v = y / _k, hit = v >= hy - r - d.crown - shotEdge && v <= hy + r || v >= math.min(b.$2 * d.h, hy + r) && v <= b.$4 * d.h;
          var n = 0;
          for (var x = 0; x < w; x++) {
            if (!ink(x, y)) continue;
            n++;
            if (!hit) red.setAll((y * w + x) * 4, const [230, 0, 0, 170]);
          }
          if (!hit && n >= 6 * _k) through++;
        }
        rows.add('${d.id.padRight(12)} ${d.w.toStringAsFixed(0).padLeft(4)}x${d.h.toStringAsFixed(0).padRight(4)} head y ${hy.toStringAsFixed(1).padLeft(5)} r ${r.toStringAsFixed(1).padLeft(4)}  above the ring ${(hy - r - top).toStringAsFixed(1).padLeft(5)}   crown ${d.crown.toStringAsFixed(1).padLeft(4)}   body from ${(b.$2 * d.h).toStringAsFixed(0).padLeft(3)}   nobody hits ${(through / _k).toStringAsFixed(1).padLeft(5)}');
        final buffer = await ui.ImmutableBuffer.fromUint8List(red), desc = ui.ImageDescriptor.raw(buffer, width: w, height: h, pixelFormat: ui.PixelFormat.rgba8888);
        final over = (await (await desc.instantiateCodec()).getNextFrame()).image;
        sc.save();
        sc.translate((i % cols) * 300 + 10, (i ~/ cols) * 300 + 10);
        // CLOSE: only his head and what stands above it
        final s = close ? 280 / (r * 4) : math.min(280 / d.w, 280 / d.h);
        if (close) sc.clipRect(const ui.Rect.fromLTWH(0, 0, 280, 280));
        sc.scale(s);
        if (close) sc.translate(2 * r - hx, 2.3 * r - hy);
        final all = ui.Rect.fromLTWH(0, 0, d.w, d.h), from = ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
        sc.drawImageRect(pic, from, all, ui.Paint()..filterQuality = ui.FilterQuality.medium);
        sc.drawImageRect(over, from, all, ui.Paint());
        if (close) {
          for (var g = -8; g <= 8; g++) {
            final thin = ui.Paint()
              ..strokeWidth = (g % 4 == 0 ? 1.4 : 0.6) / s
              ..color = ui.Color(g == 0 ? 0xFF000000 : 0x88000000);
            sc.drawLine(ui.Offset(hx + g * r / 4, hy - 3 * r), ui.Offset(hx + g * r / 4, hy + 3 * r), thin);
            sc.drawLine(ui.Offset(hx - 3 * r, hy + g * r / 4), ui.Offset(hx + 3 * r, hy + g * r / 4), thin);
          }
        }
        final line = ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 1.6 / s
          ..color = const ui.Color(0xFF0060FF);
        sc.drawCircle(ui.Offset(hx, hy), r, line);
        sc.drawCircle(ui.Offset(hx, hy - d.crown - shotEdge), r, ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 1.6 / s
          ..color = const ui.Color(0xFF00B0FF));
        sc.drawRect(ui.Rect.fromLTRB(b.$1 * d.w, b.$2 * d.h, b.$3 * d.w, b.$4 * d.h), line..color = const ui.Color(0x9900A040));
        sc.restore();
      }
      await keep(close ? 'close${(all.length - 1) ~/ each}' : 'all');
      // ignore: avoid_print
      print(rows.join('\n'));
    });
  });
}
