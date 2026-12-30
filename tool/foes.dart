// One enemy after the other, close up, while he does what he can do: digs, dives,
// loses his shield, breaks into two. For judging whether picture and rules agree:
//   flutter test tool/foes.dart [--dart-define=WHO=smith,camel] [--dart-define=PART=0/2]
// One sheet of 24 pictures for each goes to renders/foes (needs ffmpeg).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/sim.dart';

import '../test/support/harness.dart';

const _who = String.fromEnvironment('WHO'), _part = String.fromEnvironment('PART', defaultValue: '0/1');

/// Where he starts, how long he is filmed, his time to the next act, his clock,
/// and when a shot breaks his shield or beats him.
typedef _Scene = ({double x, double sec, double act, double clock, double hit});
const _Scene _plain = (x: 600, sec: 2, act: 4, clock: 0, hit: 99);
const Map<String, _Scene> _scenes = {
  'viper': _plain, 'jerboa': _plain, 'raider': _plain, 'mongoose': _plain, 'stork': (x: 640, sec: 3.4, act: 4, clock: 0, hit: 99), 'caracal': _plain, 'fennec': _plain, //
  'dhabb': (x: 640, sec: 3, act: 4, clock: 2.1, hit: 99), 'king_dhabb': (x: 640, sec: 3, act: 4, clock: 2.1, hit: 99), //
  'owl': (x: 640, sec: 3.2, act: 0, clock: 0, hit: 99), 'big_hawk': (x: 640, sec: 5.4, act: 0, clock: 0, hit: 99), //
  'rider': (x: 560, sec: 2, act: 4, clock: 0, hit: 0.6), 'basalt': (x: 560, sec: 2, act: 4, clock: 0, hit: 0.6), 'big_basalt': (x: 560, sec: 2.4, act: 4, clock: 0, hit: 0.6), 'camel': (x: 560, sec: 2, act: 4, clock: 0, hit: 0.6), //
  'big_ibex': (x: 600, sec: 2.6, act: 0.3, clock: 0, hit: 99), 'big_bear': (x: 600, sec: 2.6, act: 0.3, clock: 0, hit: 99), 'big_bull': (x: 600, sec: 2.6, act: 0.3, clock: 0, hit: 99), 'big_brute': (x: 560, sec: 2.4, act: 4, clock: 0, hit: 0.6),
  'big_viper': (x: 600, sec: 2.6, act: 0.3, clock: 0, hit: 99), 'bull': (x: 600, sec: 2.6, act: 0.3, clock: 0, hit: 99), 'oryx': (x: 600, sec: 2.6, act: 0.3, clock: 0, hit: 99), //
  'king_leopard': (x: 640, sec: 2.6, act: 0.3, clock: 0, hit: 99), 'bearer': (x: 620, sec: 2, act: 4, clock: 0, hit: 99), 'porcupine': (x: 640, sec: 3.4, act: 4, clock: 1.8, hit: 99), //
  'beetle': (x: 560, sec: 1.8, act: 4, clock: 0, hit: 0.6), 'eagle': (x: 560, sec: 1.8, act: 4, clock: 0, hit: 0.6), 'smith': (x: 560, sec: 1.8, act: 4, clock: 0, hit: 0.6), 'sentinel': (x: 560, sec: 4.6, act: 4, clock: 0, hit: 0.6), //
  'slinger': (x: 600, sec: 3, act: 2, clock: 0, hit: 99), 'volcano': (x: 680, sec: 3, act: 1.6, clock: 0, hit: 99), //
  'fixer': (x: 640, sec: 2.6, act: 1.4, clock: 0, hit: 99), 'lantern': (x: 510, sec: 2.6, act: 4, clock: 0, hit: 99), 'gazelle': (x: 672, sec: 2, act: 4, clock: 0, hit: 99), 'lion': (x: 680, sec: 5.4, act: 4, clock: 0, hit: 99), //
};
const _frames = 24, _cols = 6, _w = 620, _h = 640;

void main() {
  final all = _who.isEmpty ? _scenes.keys.toList() : _who.split(',');
  final [n, of] = [for (final v in _part.split('/')) int.parse(v)];
  for (var era = 0; era < eras.length; era++) {
    // of the first three worlds only the giants
    final e = eras[era], giant = allLevels.firstWhere((l) => l.world == era && l.giant != null).giant, mine = [
      for (final (i, id) in all.indexed)
        if (i % of == n && (id == giant || era > 2 && [e.boss, e.weak, e.medium, e.tank, e.flyer, e.jumper, e.shielded].contains(id))) id,
    ];
    if (mine.isEmpty) continue;
    testWidgets('world ${era + 1}', (t) async {
      final p = await Player.open(t, ratio: 2, setup: (p) {
        p.wins.fillRange(0, eras.length, 1);
        p.era = era;
        p.grant(arm: 1, hero: 0);
        p.reach(era * levelsPerWorld + 9, step: 4);
      });
      p.app.newRun(seed: 21);
      await p.run(0.2);
      final sim = p.app.sim!;
      while (sim.phase == Phase.choosing) {
        sim.choose(sim.offer.first);
      }
      await p.run(4, until: () => sim.phase == Phase.running);
      await p.run(1);
      Directory('renders/foes').createSync(recursive: true);
      final box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      var uid = 900;
      for (final id in mine) {
        final s = _scenes[id]!, d = enemies[id]!, hp = s.hit < 99 && d.leaves.isNotEmpty ? 0.1 : 900.0;
        sim
          ..foes.clear()
          ..rocks.clear()
          ..spawnIn = 999
          ..helpIn = 999
          ..xp = -999
          ..stun = 0
          ..aim = 1.1;
        final foe = Enemy(d, s.x, d.flies ? 170 : 0, hp, 900, uid++, 0.2)
          ..act = s.act
          ..clock = s.clock
          ..shield = d.shield * 900
          ..maxShield = d.shield * 900;
        sim.foes.add(foe);
        if (id == 'bearer') sim.foes.add(Enemy(enemies['mongoose']!, s.x + 70, 0, 900, 900, uid++, 0.3));
        if (id == 'fixer') sim.foes.add(Enemy(enemies['fennec']!, s.x - 90, 0, 300, 900, uid++, 0.3));
        final raw = File('renders/foes/$id.raw').openSync(mode: FileMode.write);
        var at = foe.x, hit = false;
        for (var f = 0; f < _frames; f++) {
          final now = f * s.sec / _frames;
          if (now >= s.hit && !hit) {
            hit = true;
            foe.shield = foe.shield.clamp(0, 0.1);
            sim.shots.add(Shot(foe.x - d.w * 0.4 - 20, sim.enemyBase(foe) + d.h * 0.4, 1400, 0, 50));
          }
          await p.run(s.sec / _frames);
          if (sim.foes.contains(foe)) at = foe.x;
          final g = p.game;
          await t.runAsync(() async {
            final img = await box.toImage(pixelRatio: 2), data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
            final k = img.width / g.w, left = (g.sx(at) * k - _w / 2).round().clamp(0, img.width - _w), top = (g.sy(sim.groundAt(at)) * k - _h * 0.82).round().clamp(0, img.height - _h);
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
          final r = await Process.run('/opt/homebrew/bin/ffmpeg', ['-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '${_w}x$_h', '-i', 'renders/foes/$id.raw', '-vf', 'scale=310:-1,tile=${_cols}x${_frames ~/ _cols}', '-frames:v', '1', 'renders/foes/$id.png']);
          // ignore: avoid_print
          print('$id ${r.exitCode} ${r.stderr}');
        });
        File('renders/foes/$id.raw').deleteSync();
      }
      await p.close();
    });
  }
}
