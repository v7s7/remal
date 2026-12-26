// He has won and lifts his weapon: every hero with every weapon, large.
//   flutter test tool/win.dart [--dart-define=ARMS=0,1,12] [--dart-define=HEROES=0,3] [--dart-define=SCALE=4]
// One sheet goes to renders/win: a row for every hero, a column for every weapon.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/game/art.dart';
import 'package:rimal2/game/hero.dart';

const _arms = String.fromEnvironment('ARMS'), _heroes = String.fromEnvironment('HEROES'), _scale = int.fromEnvironment('SCALE', defaultValue: 3);

void main() {
  List<int> some(String s, int n) => s.isEmpty ? [for (var i = 0; i < n; i++) i] : [for (final v in s.split(',')) int.parse(v)];
  testWidgets('win', (t) async {
    await t.runAsync(() async {
      final art = await Art.load(everything: true), arms = some(_arms, weapons.length), who = some(_heroes, heroes.length);
      const w = 104.0, h = 156.0, foot = 146.0;
      final rec = ui.PictureRecorder(), c = ui.Canvas(rec)..scale(_scale.toDouble());
      c.drawRect(ui.Rect.fromLTWH(0, 0, w * arms.length, h * who.length), ui.Paint()..color = const ui.Color(0xFFE9C49C));
      for (final (row, hero) in who.indexed) {
        for (final (col, arm) in arms.indexed) {
          c.save();
          c.translate(w * col + w * 0.42, h * row + foot);
          HeroPainter(art, hero: hero, outfit: (row + col) % 3, arm: arm).win(c);
          c.restore();
        }
      }
      final img = await rec.endRecording().toImage((w * arms.length * _scale).round(), (h * who.length * _scale).round());
      File('renders/win/${_arms.isEmpty ? 'all' : 'some'}.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  });
}
