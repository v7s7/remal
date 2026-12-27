// Measures where every enemy is really painted, so that an arrow sticks in his body and never in the air beside him:
//   flutter test tool/outlines.dart
// It writes lib/game/outlines.g.dart. Run it after a new painting of an enemy (and after `tool/walk.dart SET=measure`).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/game/creature.dart';
import 'package:rimal2/game/outline.dart';

void main() {
  testWidgets('outlines', (t) async {
    await t.runAsync(() async {
      final out = StringBuffer('// Written by `flutter test tool/outlines.dart`. Do not edit.\n')
        ..writeln('/// Where an enemy is painted (without his legs, which move): ${Outline.n} rows of ${Outline.n} squares, one bit for each.')
        ..writeln('const Map<String, String> outlines = {');
      for (final d in enemies.values) {
        if (d.pic != null && d.pic != d.id && enemies.containsKey(d.pic)) continue;
        final name = d.id == 'slinger' ? 'en_slinger_bare' : d.art;
        final codec = await ui.instantiateImageCodec((await rootBundle.load('assets/images/$name.webp')).buffer.asUint8List()), img = (await codec.getNextFrame()).image;
        final rec = ui.PictureRecorder(), c = ui.Canvas(rec), n = Outline.n.toDouble();
        c.translate(n / 2, n);
        c.scale(n / d.w, n / d.h);
        Creature(d, img).draw(c, 0, 0, bend: 0, only: 0);
        final small = await rec.endRecording().toImage(Outline.n, Outline.n), px = (await small.toByteData())!, bits = StringBuffer();
        for (var y = 0; y < Outline.n; y++) {
          for (var x = 0; x < Outline.n; x += 4) {
            var v = 0;
            for (var k = 0; k < 4; k++) {
              final gx = (x + k + 0.5) / Outline.n - 0.5, gy = 1 - (y + 0.5) / Outline.n;
              // the sand giant's arms and legs move too far for an arrow to stay in them
              final off = d.id == 'golem' && (gx.abs() > 0.2 || gy < 0.32);
              v = v * 2 + (!off && px.getUint8((y * Outline.n + x + k) * 4 + 3) > 140 ? 1 : 0);
            }
            bits.write(v.toRadixString(16));
          }
        }
        out.writeln("  '${d.id}': '$bits',");
      }
      out.writeln('};');
      File('lib/game/outlines.g.dart').writeAsStringSync('$out');
    });
  });
}
