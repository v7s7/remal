// What he does himself besides aiming, step by step: the big strike of every hero, the jar, the thief, a boulder that falls on its
// own boss, and a rush of small ones. Looks into the real app and writes one sheet for each:
//   flutter test tool/strike.dart [--dart-define=WHO=rain,jar] [--dart-define=STEP=4] [--dart-define=BACK=true] [--dart-define=ARM=4]
//   then look in renders/strike. With --dart-define=FILM=true it writes a short film of each, where they can be beaten
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/game/run_game.dart';

import '../test/support/harness.dart';

const _aim = String.fromEnvironment('AIM');
const _who = String.fromEnvironment('WHO'), _step = int.fromEnvironment('STEP', defaultValue: 4), _back = bool.fromEnvironment('BACK'), _film = bool.fromEnvironment('FILM'), _arm = int.fromEnvironment('ARM');
const _cols = 3, _rows = 5;

void main() {
  final all = [for (final k in Strike.values) k.name, 'jar', 'thief', 'bonk', 'rush', 'hint'];
  for (final id in _who.isEmpty ? all : _who.split(',')) {
    testWidgets(id, (t) async {
      final k = Strike.values.where((k) => k.name == id).firstOrNull, world = id == 'bonk' ? 0 : (k?.index ?? 0) % 3;
      final p = await Player.open(t, setup: (p) {
        p.wins.fillRange(0, eras.length, 1);
        p.era = world;
        p.grant(arm: _arm, hero: k?.index ?? 0);
        p.reach(world * levelsPerWorld + 9, step: 4);
        p.told = id == 'hint' ? 0 : 255;
      });
      p.app
        ..tryBack = _back
        ..newRun(seed: 21);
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
        ..jars.clear()
        ..aim = _aim.isNotEmpty ? double.parse(_aim) : (id == 'thief' || id == 'jar' ? 0.95 : 0.05);
      final list = eras[world];
      Enemy add(String who, double x, {double up = 0, double hp = _film ? 7 : 400}) {
        final e = Enemy(enemies[who]!, x, up, hp, hp, 900 + sim.foes.length, 0.3)..act = 9;
        sim.foes.add(e);
        return e;
      }

      switch (id) {
        case 'bonk':
          add(list.boss, 640, hp: _film ? 60 : 4000).act = 1.2;
        case 'jar':
          sim.jars.add(Jar(590));
          for (final x in const [540.0, 600.0, 660.0]) {
            add(list.weak, x);
          }
        case 'thief':
          sim.thief = Thief(640);
          add(list.weak, 700);
        case 'rush':
          final many = rushMany(9);
          for (var i = 0; i < many; i++) {
            add(list.weak, 560 + rushGap * i, hp: 60);
          }
        default:
          add(list.weak, 470);
          add(list.medium, 560);
          add(list.tank, 670);
          add(list.flyer, 600, up: 150);
          add(list.weak, 760);
      }
      await p.run(0.4);
      sim.charge = id == 'hint' || k != null ? 1 : 0.6;
      if (k != null && !_film) p.game.strike();
      Directory('renders/strike').createSync(recursive: true);
      final box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary, raw = File('renders/strike/$id.raw').openSync(mode: FileMode.write);
      var w = 0, h = 0;
      for (var f = 0; f < (_film ? (id == 'focus' ? 300 : 216) : _cols * _rows); f++) {
        if (id == 'jar' && f == 1) sim.shots.add(Shot(sim.jars.first.x - 60, sim.groundAt(sim.jars.first.x) + jarHigh, 900, 0, 50));
        if (id == 'thief' && f == 2) {
          final (x, y) = sim.purseOf(sim.thief!);
          sim.shots.add(Shot(x - 80, y, 900, 0, 50));
        }
        if (_film && f == 36 && k != null) p.game.strike();
        final b = sim.boss;
        if (id == 'bonk' && b != null && b.lifting > 0.7) {
          final (x, y) = sim.rockAt(b);
          sim.shots.add(Shot(x - 60, y + 6, 1200, 0, 50));
        }
        await p.run(_film ? 1 / 60 : _step / 30);
        await t.runAsync(() async {
          final img = await box.toImage(pixelRatio: _film ? 2 : 1), data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          w = img.width;
          h = img.height;
          raw.writeFromSync(data.buffer.asUint8List());
          img.dispose();
        });
      }
      raw.closeSync();
      await t.runAsync(() async {
        final r = await Process.run(Platform.isMacOS ? '/opt/homebrew/bin/ffmpeg' : 'ffmpeg', ['-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '${w}x$h', if (_film) ...['-r', '60'], '-i', 'renders/strike/$id.raw', //
          if (_film) ...['-vf', 'scale=trunc(iw/2)*2:trunc(ih/2)*2', '-pix_fmt', 'yuv420p', '-crf', '19', 'renders/strike/$id.mp4'] else ...['-vf', 'scale=640:-1,tile=${_cols}x$_rows', '-frames:v', '1', 'renders/strike/$id.png'],
        ]);
        // ignore: avoid_print
        print('$id ${r.exitCode} ${r.stderr}');
      });
      File('renders/strike/$id.raw').deleteSync();
      await p.close();
    });
  }
}
