// Films the real run, 30 pictures a second, to judge movement:
//   flutter test tool/film.dart --dart-define=ERA=0 [--dart-define=SEC=8] [--dart-define=SET=cast|boss|play|lose|dog|throw|charge|push] [--dart-define=CLOSE=true]
// cast: everybody of a world walks in and is beaten, one after the other. boss:
// the boss walks and falls. play: a computer player walks the road. lose: he is
// beaten himself. RATE=999: the level of his fire rate. dog: only the hunter's dog works (TRAIN=0 to 5).
// throw: whoever throws stones in this world throws two, and falls.
// charge: whoever charges in this world (or runs) does it three times: one is hit in the body all the way, one in the head,
// one by nobody (WHO=bear: only this one).
// push: a light one, a middle one, a heavy one and the boss, one after the other, while he shoots at each of them without a pause,
// with all powers that push. ARM=11: with this weapon. Beside the film a list says where each of them is in every picture.
// The film goes to renders/film (needs ffmpeg).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/sim.dart';

import '../test/support/harness.dart';

const _set = String.fromEnvironment('SET', defaultValue: 'cast'), _era = int.fromEnvironment('ERA'), _sec = int.fromEnvironment('SEC'), _hero = int.fromEnvironment('HERO', defaultValue: -1), _train = int.fromEnvironment('TRAIN');
const _who = String.fromEnvironment('WHO');
const _arm = int.fromEnvironment('ARM', defaultValue: -1);
const _close = bool.fromEnvironment('CLOSE');

void main() {
  testWidgets('film $_set $_era', (t) async {
    final p = await Player.open(t, ratio: _close ? 2 : 1, bot: _set == 'play' || _set == 'lose' ? 0.8 : null, setup: (p) {
      p.wins.fillRange(0, eras.length, 1);
      p.era = _era;
      p.grant(arm: _arm >= 0 ? _arm : [1, 4, 6, 8, 10, 11, 12][_era], hero: _set == 'dog' && _hero < 0 ? hunter : (_hero < 0 ? [0, 2, 4, 5, 6, 5, 0][_era] : _hero));
      p.trained.fillRange(0, heroes.length, _train);
      p.levels[Upgrade.weapon] = 13 + 4 * _era;
      p.levels[Upgrade.rate] = const int.fromEnvironment('RATE', defaultValue: handLevel);
      p.reach(_era * levelsPerWorld + 9, step: 4);
    });
    p.app.newRun(seed: 21);
    await p.run(0.2);
    final sim = p.app.sim!;
    while (sim.phase == Phase.choosing) {
      sim.choose(sim.offer.first);
    }
    await p.run(4, until: () => sim.phase == Phase.running);
    Directory('renders/film').createSync(recursive: true);
    const name = '${_set}_$_era';
    final raw = File('renders/film/$name.raw').openSync(mode: FileMode.write), box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final e = eras[_era], cast = _set == 'boss' ? [e.boss] : {e.weak, e.medium, e.tank, e.flyer, e.jumper, e.shielded}.nonNulls.toList();
    if (_set == 'play') await p.run(14);
    var w = 0, h = 0, uid = 900, next = 0.0, i = 0;
    final marked = <(Enemy, double, bool)>[], trace = <String>[];
    final seconds = _sec > 0 ? _sec : (_set == 'boss' ? 9 : (_set == 'cast' ? cast.length * 1.6 + 2.5 : (_set == 'charge' ? (_who.isEmpty ? 18 : 9) : (_set == 'push' ? 12 : 8))));
    for (var f = 0; f < seconds * 30; f++) {
      final now = f / 30;
      if (_set == 'lose' && f == 12) {
        sim.secondWinds = 0;
        sim.foes.add(Enemy(enemies[e.weak]!, heroX + 90, 0, 900, 900, uid++, 0.2));
      }
      if (_set == 'dog') {
        sim
          ..spawnIn = 999
          ..xp = -999
          ..aim = 1.1;
        if (f == 0) sim.helpIn = 1.5;
        if (now >= next) {
          final d = enemies[[e.weak, e.medium, e.tank][i++ % 3]]!;
          sim.foes.add(Enemy(d, sim.hounds.isEmpty ? 640 : 700, 0, 60, 60, uid++, 0.2));
          next = now + 1.3;
          // a stone and a chest for the dog
          if (sim.hounds.any((h) => h.does == Dog.beside && h.tired <= 0)) {
            final y = sim.groundAt(heroX) + 60;
            sim.rocks.add(Rock(heroX + 330, y, -322 / 1.2, -15 / 1.2 + rockGravity * 0.6, small: true));
          }
          if (i % 4 == 3 && sim.hounds.isNotEmpty) sim.chests.add(Chest(heroX + 280, 3));
        }
        // whom the falcon or the net comes for falls before it is there: it has to turn
        if (sim.hounds.isEmpty && sim.foes.length > 1 && now > 1.6 && ((now - 1.6) % (sim.helpEvery * 2)) < 1 / 30) {
          sim.foes.reduce((a, b) => a.front < b.front ? a : b).hp = 0.01;
          sim.shots.add(Shot(sim.foes.reduce((a, b) => a.front < b.front ? a : b).x - 60, sim.enemyBase(sim.foes.first) + 25, 500, 0, 50));
        }
        // nobody comes too close to the camera
        sim.foes.removeWhere((x) => x.x < heroX + 90);
      } else if (_set == 'throw') {
        sim
          ..spawnIn = 999
          ..xp = -999
          ..helpIn = 99
          ..aim = 1.1;
        final d = enemies[_era == 4 ? 'slinger' : e.boss]!;
        if (f == 0) sim.foes.add(Enemy(d, d.isBoss ? 700 : 600, 0, 900, 900, uid, 0.2)..act = 2);
        if (now > 6.8 && sim.foes.isNotEmpty && !sim.foes.first.dead) {
          final foe = sim.foes.first..hp = 0.1;
          sim.shots.add(Shot(foe.x - foe.def.w * 0.3 - 30, sim.enemyBase(foe) + foe.def.h * 0.45, 1400, 0, 50));
        }
      } else if (_set == 'charge') {
        sim
          ..spawnIn = 999
          ..xp = -999
          ..helpIn = 99
          ..aim = 1.1;
        final wild = [for (final id in {e.weak, e.medium, e.tank, e.flyer, e.jumper, e.boss}.nonNulls) if (_who.isNotEmpty ? id == _who : enemies[id]!.charges || const {Trick.pounce, Trick.swoop}.contains(enemies[id]!.trick) || const {Motion.run, Motion.bound}.contains(enemies[id]!.motion)) enemies[id]!];
        if (f == 0) trace.add('${wild.map((d) => d.id)}');
        if (now >= next && i < 3 * wild.length) {
          sim.foes.clear();
          sim.foes.add(Enemy(wild[i ~/ 3], 600, 0, 9000, 9000, uid++, 0.2)..act = 0.3);
          i++;
          next = now + 3;
        }
        for (final foe in sim.foes) {
          final way = (i - 1) % 3, run = foe.runs;
          final (hx, hy) = sim.headOf(foe);
          if (way == 0 && run && f % 8 == 0) sim.shots.add(Shot(foe.left + 4, sim.enemyBase(foe) + foe.def.h * 0.3, 900, 0, 0));
          if (way == 1 && foe.rush > 0 && foe.rush < foe.runTime * 0.6) sim.shots.add(Shot(hx - 30, hy, 1400, 0, 0));
          if (f % 3 == 0 || run) trace.add('$f ${foe.def.id} $way x ${foe.x.toStringAsFixed(1)} y ${sim.enemyBase(foe).toStringAsFixed(1)} rush ${foe.rush.toStringAsFixed(2)} slow ${foe.slow.toStringAsFixed(2)}');
        }
      } else if (_set == 'push') {
        sim
          ..spawnIn = 999
          ..xp = -999
          ..helpIn = 99
          ..charge = 0;
        if (f == 0) sim.powers.addAll({Power.heavy: 2, Power.twin: 3, Power.quick: 3});
        if (now >= next && i < 4) {
          final d = enemies[[e.weak, e.medium, e.tank, e.boss][i++]]!;
          sim.foes
            ..clear()
            ..add(Enemy(d, 560, 0, 1e9, 1e9, uid++, 0.2)..act = 99);
          next = now + 3;
        }
        for (final foe in sim.foes) {
          final (mx, my) = sim.muzzle(sim.aim);
          sim.aim = math.atan2(sim.enemyBase(foe) + foe.def.h * 0.4 - my, foe.x - mx).clamp(sim.aimLow, aimMax);
          trace.add('$f ${foe.def.id} x ${foe.x.toStringAsFixed(1)} give ${foe.give.toStringAsFixed(1)}');
        }
      } else if (_set != 'play' && _set != 'lose') {
        sim
          ..spawnIn = 999
          ..xp = -999
          ..helpIn = 99
          ..aim = 1.1;
        if (now >= next && i < cast.length) {
          final d = enemies[cast[i]]!, foe = Enemy(d, _set == 'boss' ? 760 : 660, d.flies ? 170 : 0, 900, 900, uid++, 0.2);
          sim.foes.add(foe);
          marked.add((foe, now + (_set == 'boss' ? 4.5 : 2.4), i.isOdd));
          i++;
          next = now + 1.6;
        }
        for (final (foe, at, head) in marked) {
          if (now < at || foe.dead) continue;
          foe.hp = 0.1;
          final (hx, hy) = sim.headOf(foe);
          sim.shots.add(Shot(head ? hx - 40 : foe.x - foe.def.w * 0.3 - 30, head ? hy : sim.enemyBase(foe) + foe.def.h * 0.45, 1400, 0, 50));
        }
      }
      await p.run(1 / 30);
      await t.runAsync(() async {
        final img = await box.toImage(pixelRatio: _close ? 2 : 1), data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        w = img.width;
        h = img.height;
        raw.writeFromSync(data.buffer.asUint8List());
        img.dispose();
      });
    }
    raw.closeSync();
    if (trace.isNotEmpty) File('renders/film/$name.txt').writeAsStringSync(trace.join('\n'));
    await t.runAsync(() async {
      final r = await Process.run('/opt/homebrew/bin/ffmpeg', ['-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '${w}x$h', '-r', '30', '-i', 'renders/film/$name.raw', '-pix_fmt', 'yuv420p', '-crf', '20', 'renders/film/$name.mp4']);
      // ignore: avoid_print
      print('${r.exitCode} ${r.stderr} renders/film/$name.mp4 ${w}x$h');
    });
    File('renders/film/$name.raw').deleteSync();
    await p.close();
  });
}
