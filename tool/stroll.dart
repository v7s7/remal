// How the hero walks, close up, forward and back, with his footprints and the dust of his feet:
//   flutter test tool/stroll.dart [--dart-define=HERO=0] [--dart-define=ERA=0] [--dart-define=WAY=ahead|back|turn|duel|start|startback]
// One sheet for each goes to renders/stroll, 1/10 s from picture to picture ("turn": he changes the direction in the
// middle of a run; "start": the first seconds of a run, as they are), and a film of three seconds next to it (needs ffmpeg).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/sim.dart';

import '../test/support/harness.dart';

const _hero = int.fromEnvironment('HERO'), _era = int.fromEnvironment('ERA'), _way = String.fromEnvironment('WAY');
const _w = 640, _h = 480, _seconds = 3, _ratio = 3.0;

void main() {
  for (final way in _way.isEmpty ? ['ahead', 'back'] : _way.split(',')) {
    testWidgets(way, (t) async {
      final p = await Player.open(t, ratio: _ratio, setup: (p) {
        p.wins.fillRange(0, eras.length, 1);
        p.era = _era;
        p.grant(arm: 0, hero: _hero);
        p.reach(_era * levelsPerWorld + 9, step: 4);
      });
      way == 'duel' ? p.app.playDuel(seed: 21) : p.app.newRun(seed: 21);
      await p.run(0.2);
      final back = way.endsWith('back'), start = way.startsWith('start'), sim = p.app.sim!..back = back;
      p.app.tryBack = back;
      while (sim.phase == Phase.choosing) {
        sim.choose(sim.offer.first);
      }
      await p.run(4, until: () => sim.phase == Phase.running);
      if (!start) {
        sim
          ..foes.clear()
          ..spawnIn = 999
          ..helpIn = 999
          ..aim = 0.1;
        await p.run(2.5);
      }
      if (way == 'turn') p.app.tryBack = true;
      Directory('renders/stroll').createSync(recursive: true);
      final name = 'renders/stroll/${way}_${_era}_$_hero', box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary, raw = File('$name.raw').openSync(mode: FileMode.write);
      for (var f = 0; f < 60 * _seconds; f++) {
        sim.xp = -999;
        await p.run(1 / 60);
        if (f.isOdd) continue;
        final g = p.game;
        await t.runAsync(() async {
          final img = await box.toImage(pixelRatio: _ratio), data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
          final k = img.width / g.w, left = (g.sx(heroX) * k - _w * 0.5).round().clamp(0, img.width - _w), top = (g.sy(sim.groundAt(heroX)) * k - _h * 0.86).round().clamp(0, img.height - _h);
          final out = Uint8List(_w * _h * 4);
          for (var y = 0; y < _h; y++) {
            out.setRange(y * _w * 4, (y + 1) * _w * 4, data, ((top + y) * img.width + left) * 4);
          }
          raw.writeFromSync(out);
          img.dispose();
        });
      }
      raw.closeSync();
      await t.runAsync(() async {
        for (final (vf, out) in [('fps=10,crop=iw:ih*0.62:0:ih*0.38,scale=448:-1,tile=4x3', 'png'), ('format=yuv420p', 'mp4')]) {
          final r = await Process.run('/opt/homebrew/bin/ffmpeg', ['-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '${_w}x$_h', '-r', '30', '-i', '$name.raw', '-vf', vf, if (out == 'png') ...['-frames:v', '1'], '$name.$out']);
          // ignore: avoid_print
          print('$name.$out ${r.exitCode} ${r.stderr}');
        }
      });
      File('$name.raw').deleteSync();
      await p.close();
    });
  }
}
