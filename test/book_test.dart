import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/art_data.g.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/book.dart';
import 'package:rimal/ui/figures.dart';
import 'package:rimal/ui/kit.dart';

import 'support/harness.dart';

/// In the enemy book nobody may look like somebody else. The bear and the great bear had one painting, the marine with a shield was
/// shown without it, and players asked why they stand there twice (30 December 2026).
void main() {
  test('everybody in the book has a look of his own', () {
    final seen = <(String, bool), String>{};
    for (final id in book.expand((l) => l)) {
      final d = enemies[id]!, look = (d.art, d.buckler);
      expect(seen[look], isNull, reason: '$id looks like ${seen[look]}');
      seen[look] = id;
    }
  });

  test('a giant is painted in other colours, on exactly the same body', () async {
    Future<List<int>> pixels(String name) async {
      final codec = await ui.instantiateImageCodec(File('assets/images/$name.webp').readAsBytesSync()), img = (await codec.getNextFrame()).image;
      return [img.width, img.height, ...(await img.toByteData())!.buffer.asUint8List()];
    }

    final giants = [for (final d in enemies.values) if (d.own) d];
    expect(giants.map((d) => d.id), ['big_ibex', 'big_brute', 'big_bear', 'big_viper', 'big_bull', 'big_basalt']);
    for (final d in giants) {
      // the rules measure him by his painting
      expect(spriteSize[d.art], spriteSize['en_${d.pic}'], reason: d.id);
      final a = await pixels(d.art), b = await pixels('en_${d.pic}');
      expect((a.length, a[0], a[1]), (b.length, b[0], b[1]), reason: d.id);
      var body = 0, other = 0, edge = 0;
      for (var i = 2; i < a.length; i += 4) {
        if ((a[i + 3] - b[i + 3]).abs() > 40) edge++;
        if (b[i + 3] < 200) continue;
        body++;
        if ((a[i] - b[i]).abs() + (a[i + 1] - b[i + 1]).abs() + (a[i + 2] - b[i + 2]).abs() > 60) other++;
      }
      expect(edge / body, lessThan(0.002), reason: '${d.id}: arrows stick where he is painted');
      expect(other / body, greaterThan(0.3), reason: '${d.id} looks like ${d.pic}');
    }
  });

  testWidgets('who has a round shield holds it in the book too', (t) async {
    final p = await Player.open(t), art = t.widget<ArtScope>(find.byType(ArtScope).first).art;
    Future<List<String>> parts(String id) async {
      await t.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: ArtScope(art: art, child: Center(child: SizedBox(width: 90, height: 70, child: FoePic(id))))));
      expect(t.takeException(), isNull);
      return [for (final w in t.widgetList<Pic>(find.byType(Pic))) w.name];
    }

    for (final d in enemies.values) {
      final own = await parts(d.id);
      expect(own.contains('ic_buckler'), d.buckler, reason: d.id);
      expect(own, contains(d.art), reason: d.id);
    }
    expect([for (final d in enemies.values) if (d.buckler) d.id], ['marine_s', 'brute_s', 'big_brute']);
    await p.close();
  });
}
