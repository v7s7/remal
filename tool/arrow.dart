// Looks at the arrow of a bow, large and slow: from the quiver onto the string, drawn, let go, and on its way. One sheet for each hero:
//   flutter test tool/arrow.dart [--dart-define=HERO=0,4] [--dart-define=ARM=0] [--dart-define=RATE=0] [--dart-define=AIM=0.1]
//   [--dart-define=SET=draw|fly|hit|strike] [--dart-define=FOE=hyena]   then look in renders/arrow
// strike: his big strike, 1/60 s apart from the moment he presses the button (AT=0.4: how far he was with his next shot).
// SKIP=40 begins that many pictures later, STEP=2 shows only every second one. TWIN=1 to 3: with Twin Shot. TABLET=true: on a large screen.
// draw: one whole shot, 1/60 s apart where it is quick. fly: the first moments after the string. hit: the arrow meets an enemy or the sand.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/game/run_game.dart';

import '../test/support/harness.dart';

const _heroes = String.fromEnvironment('HERO', defaultValue: '0'), _arm = int.fromEnvironment('ARM'), _rate = int.fromEnvironment('RATE');
const _set = String.fromEnvironment('SET', defaultValue: 'draw'), _aim = String.fromEnvironment('AIM', defaultValue: '0.12'), _foe = String.fromEnvironment('FOE', defaultValue: 'hyena'), _at = String.fromEnvironment('AT', defaultValue: '0.4');
const _back = bool.fromEnvironment('BACK'), _skip = int.fromEnvironment('SKIP'), _step = int.fromEnvironment('STEP', defaultValue: 1), _twin = int.fromEnvironment('TWIN'), _tablet = bool.fromEnvironment('TABLET');

void main() {
  for (final hero in [for (final s in _heroes.split(',')) int.parse(s)]) {
    testWidgets('$hero', (t) async {
      Directory('renders/arrow').createSync(recursive: true);
      final p = await Player.open(t, size: _tablet ? const Size(1366, 1024) : const Size(844, 390), setup: (p) {
        p
          ..wins.fillRange(0, eras.length, 1)
          ..grant(arm: _arm, hero: hero)
          ..levels[Upgrade.rate] = _rate
          ..reach(9, step: 4)
          ..told = 255;
      });
      p.app
        ..tryBack = _back
        ..newRun(seed: 21);
      final sim = p.app.sim!, aim = double.parse(_aim);
      while (sim.phase == Phase.choosing) {
        sim.choose(sim.offer.first);
      }
      await p.run(4, until: () => sim.phase == Phase.running);
      void quiet() => sim
        ..spawnIn = 999
        ..helpIn = 999
        ..xp = -999
        ..aim = aim;
      sim
        ..powers.clear()
        ..foes.clear();
      if (_twin > 0) sim.powers[Power.twin] = _twin;
      quiet();
      await p.run(1.4);
      Enemy? e;
      var hits = 0;
      if (_set == 'hit') {
        // the first arrow goes into the sand before him, the others into his body and his head
        sim.jars.clear();
        await p.run(3, until: () => sim.reload < 0.05);
        sim.aim = -0.26;
        await p.run(3, until: () => sim.shots.isNotEmpty);
        await p.run(3, until: () => sim.reload > 0.9);
        sim.foes.add(e = Enemy(enemies[_foe]!, 380, 0, 9000, 9000, 900, 0.3));
      }
      void take() {
        quiet();
        if (e == null) return;
        sim.jars.clear();
        // nobody may come too close, or the run is over
        if (e.x < 400) e.x = 400;
        // between his shots he looks at another place of the enemy: a stuck arrow must not follow
        final (hx, hy) = sim.headOf(e);
        final (mx, my) = sim.muzzle(0);
        sim.aim = sim.reload > 0.3 && sim.reload < 0.8 ? 0.5 : math.atan2(hy - (hits.isEven ? 14 : 0) - my, hx - mx);
      }

      if (e == null) await p.run(3, until: () => sim.reload < 0.05);
      if (_set == 'strike') {
        // the big strike of this hero, from the moment he presses the button. AT: how far his next shot was
        sim.foes.add(Enemy(enemies[_foe]!, 700, 0, 9e6, 9e6, 900, 0.3));
        await p.run(3, until: () => sim.reload >= double.parse(_at));
        sim.charge = 1;
        p.game.strike();
        if (_skip > 0) await p.run(_skip / 60);
      }
      final scale = _set == 'strike' ? 3.0 : 5.0;
      final close = _set != 'fly' && _set != 'strike', big = _set == 'strike', wide = close ? 124.0 : (big ? 172.0 : 300.0), high = close ? 112.0 : (big ? 150.0 : 110.0), cols = close || big ? 7 : 4, rows = close ? 4 : (big ? 6 : 5), zoom = close ? 2.4 : 1.7;
      final box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary, game = p.game, rec = ui.PictureRecorder(), c = ui.Canvas(rec);
      // a slow bow has long still moments: there the pictures lie further apart
      final every = _set == 'hit' ? 1 : big ? _step : close ? math.max(1, (60 / sim.fireRate / (cols * rows - 3)).round()) : 1;
      for (var i = 0; i < cols * rows; i++) {
        take();
        if (i > 0) await p.run((i < 6 && !big ? 1 : every) / 60);
        // what an arrow does after it has come to rest is seen picture by picture
        if (e != null && i % 14 == 0) {
          final n = i == 0 ? 0 : hits;
          for (var k = 0; k < 400 && hits == n; k++) {
            take();
            final before = e.hp;
            await p.run(1 / 60);
            if (e.hp < before) hits++;
          }
        }
        take();
        await t.runAsync(() async {
          final img = await box.toImage(pixelRatio: scale), k = box.size.height / game.h;
          final x0 = e != null ? e.x - 84 : heroX - (close ? 46 : (big ? 62 : 40));
          final from = ui.Rect.fromLTWH(game.sx(x0) * k * scale, game.sy(sim.groundAt(heroX) + (close ? 108 : (big ? 146 : 140))) * k * scale, wide * k * scale, high * k * scale);
          final to = ui.Rect.fromLTWH((i % cols) * (wide * zoom + 5), (i ~/ cols) * (high * zoom + 5), wide * zoom, high * zoom);
          c.drawImageRect(img, from, to, ui.Paint()..filterQuality = ui.FilterQuality.high);
          img.dispose();
        });
      }
      final sheet = rec.endRecording();
      await t.runAsync(() async {
        final img = await sheet.toImage((cols * (wide * zoom + 5)).round(), (rows * (high * zoom + 5)).round());
        File('renders/arrow/${_set}_${heroes[hero].id}_${_arm}_$_rate${_aim == '0.12' ? '' : '_$_aim'}${_set == 'hit' ? '_$_foe' : ''}${_set == 'strike' ? '_$_at' : ''}${_skip > 0 ? '_from$_skip' : ''}${_twin > 0 ? '_twin$_twin' : ''}${_tablet ? '_tablet' : ''}${_back ? '_back' : ''}.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
      await p.close();
    });
  }
}
