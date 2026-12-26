// How a headshot looks and feels, close up, 1/30 s from picture to picture:
//   flutter test tool/head.dart [--dart-define=WHO=first,row,boss]
// One sheet of 18 pictures for each goes to renders/head (needs ffmpeg).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/levels.dart';
import 'package:rimal2/core/sim.dart';

import '../test/support/harness.dart';

const _who = String.fromEnvironment('WHO');

/// Whom he hits, in which world and with what, how much health that one has, how many headshots he had in a
/// row before, and how many shots come (1/10 s apart). body: the same one, hit in the body, to compare.
typedef _Scene = ({int era, String Function(EraDef) who, int arm, double hp, int row, int shots, bool body});
final Map<String, _Scene> _scenes = {
  'body': (era: 0, who: (e) => e.weak, arm: 0, hp: 0.1, row: 0, shots: 1, body: true),
  'first': (era: 0, who: (e) => e.weak, arm: 0, hp: 0.1, row: 0, shots: 1, body: false),
  'row': (era: 0, who: (e) => e.medium, arm: 1, hp: 0.1, row: 3, shots: 1, body: false),
  'tenth': (era: 1, who: (e) => e.medium, arm: 4, hp: 0.1, row: 9, shots: 1, body: false),
  'tank': (era: 1, who: (e) => e.tank, arm: 1, hp: 900, row: 1, shots: 3, body: false),
  'bird': (era: 0, who: (e) => e.flyer, arm: 0, hp: 0.1, row: 5, shots: 1, body: false),
  'boss': (era: 0, who: (e) => e.boss, arm: 6, hp: 900, row: 2, shots: 2, body: false),
};
const _frames = 18, _cols = 6, _w = 620, _h = 640;

void main() {
  for (final id in _who.isEmpty ? _scenes.keys : _who.split(',')) {
    final s = _scenes[id]!;
    testWidgets(id, (t) async {
      final p = await Player.open(t, ratio: 2, setup: (p) {
        p.wins.fillRange(0, eras.length, 1);
        p.era = s.era;
        p.grant(arm: s.arm, hero: 0);
        p.reach(s.era * levelsPerWorld + 9, step: 4);
      });
      p.app.newRun(seed: 21);
      await p.run(0.2);
      final sim = p.app.sim!;
      while (sim.phase == Phase.choosing) {
        sim.choose(sim.offer.first);
      }
      await p.run(4, until: () => sim.phase == Phase.running);
      sim
        ..foes.clear()
        ..spawnIn = 999
        ..helpIn = 999
        ..xp = -999
        ..aim = 1.1;
      await p.run(1);
      sim.me.streak = s.row;
      await p.run(0.4);
      Directory('renders/head').createSync(recursive: true);
      final box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary, d = enemies[s.who(eras[s.era])]!;
      final foe = Enemy(d, 560, d.flies ? 150 : 0, s.hp, 900, 900, 0.2)..act = 9;
      sim.foes.add(foe);
      await p.run(0.3);
      final raw = File('renders/head/$id.raw').openSync(mode: FileMode.write), at = foe.x;
      for (var f = 0; f < _frames; f++) {
        if (f % 3 == 1 && f ~/ 3 < s.shots) {
          final (hx, hy) = sim.headOf(foe);
          sim.shots.add(Shot((s.body ? foe.x - d.w * 0.4 : hx) - 34, s.body ? sim.enemyBase(foe) + d.h * 0.4 : hy, 1400, 0, 50));
        }
        await p.run(1 / 30);
        final g = p.game;
        await t.runAsync(() async {
          final img = await box.toImage(pixelRatio: 2), data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
          final k = img.width / g.w, left = (g.sx(at) * k - _w / 2).round().clamp(0, img.width - _w), top = (g.sy(sim.enemyBase(foe) + d.h * 0.6) * k - _h * 0.5).round().clamp(0, img.height - _h);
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
        final r = await Process.run('/opt/homebrew/bin/ffmpeg', ['-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '${_w}x$_h', '-i', 'renders/head/$id.raw', '-vf', 'scale=310:-1,tile=${_cols}x${_frames ~/ _cols}', '-frames:v', '1', 'renders/head/$id.png']);
        // ignore: avoid_print
        print('$id ${r.exitCode} ${r.stderr}');
      });
      File('renders/head/$id.raw').deleteSync();
      await p.close();
    });
  }
}
