// Looks at the way of a shot, large: weapon, white dots and the shot itself have
// to lie on one line, for every hero, weapon and moment of a shot.
//   flutter test tool/aim.dart [--dart-define=HERO=0] [--dart-define=ARMS=0,4,5] [--dart-define=AIMS=-0.6,-0.8,-1.047]
// Pictures go to renders/aim: a row for every aim, a column for every moment. The
// thin red line is the way the rules let the shot fly.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/sim.dart';

import '../test/support/harness.dart';

const _hero = int.fromEnvironment('HERO'), _arms = String.fromEnvironment('ARMS'), _aims = String.fromEnvironment('AIMS', defaultValue: '-0.35,0.0,0.5');

void main() {
  final arms = _arms.isEmpty ? [for (final w in weapons) w.id] : [for (final s in _arms.split(',')) int.parse(s)];
  testWidgets('aim', (t) async {
    Directory('renders/aim').createSync(recursive: true);
    const scale = 5.0, cw = 190.0, ch = 130.0, whens = [0.03, 0.2, 0.45, 0.65, 0.97];
    final aims = [for (final s in _aims.split(',')) double.parse(s)];
    for (final arm in arms) {
      final p = await Player.open(t, setup: (p) {
        p.wins.fillRange(0, eras.length, 1);
        p.grant(arm: arm, hero: _hero);
        p.reach(9, step: 4);
      });
      p.app.newRun(seed: 21);
      await p.run(0.2);
      final sim = p.app.sim!;
      while (sim.phase == Phase.choosing) {
        sim.choose(sim.offer.first);
      }
      await p.run(4, until: () => sim.phase == Phase.running);
      sim.spawnIn = 999;
      await p.run(1.5);
      final box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary, game = p.game;
      final rec = ui.PictureRecorder(), c = ui.Canvas(rec);
      for (final (row, aim) in aims.indexed) {
        for (final (col, at0) in whens.indexed) {
          sim
            ..spawnIn = 999
            ..xp = -999
            ..foes.clear()
            ..aim = aim;
          await p.run(3, until: () => sim.reload < at0);
          await p.run(2, until: () => sim.reload >= at0);
          await t.runAsync(() async {
            final (mx, my) = sim.muzzle(sim.aim);
            final img = await box.toImage(pixelRatio: scale);
            final size = box.size, k = size.height / game.h;
            final from = ui.Rect.fromLTWH(game.sx(heroX - 45) * k * scale, game.sy(sim.groundAt(heroX) + 118) * k * scale, cw * k * scale, ch * k * scale);
            final to = ui.Rect.fromLTWH(col * (cw * 2 + 8), row * (ch * 2 + 8), cw * 2, ch * 2);
            c.save();
            c.clipRect(to);
            c.drawImageRect(img, from, to, ui.Paint()..filterQuality = ui.FilterQuality.high);
            ui.Offset at(double d) => ui.Offset(to.left + (mx + math.cos(aim) * d - heroX + 45) * 2, to.top + (118 - (my + math.sin(aim) * d - sim.groundAt(heroX))) * 2);
            c.drawLine(at(-60), at(200), ui.Paint()
              ..color = const ui.Color(0xCCFF0000)
              ..strokeWidth = 0.7);
            c.drawLine(at(0) + const ui.Offset(0, -5), at(0) + const ui.Offset(0, 5), ui.Paint()..color = const ui.Color(0xCCFF0000));
            c.restore();
          });
        }
      }
      final sheet = rec.endRecording();
      await t.runAsync(() async {
        final img = await sheet.toImage((whens.length * (cw * 2 + 8)).round(), (aims.length * (ch * 2 + 8)).round());
        File('renders/aim/${heroes[_hero].id}_$arm.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
      await p.close();
    }
  });
}
