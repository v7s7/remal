// How far the head that is drawn is away from the head that is counted, in the real run, for every enemy:
//   flutter test tool/headmove.dart [--dart-define=WHO=hyena,wolf]
// He walks, is hit in the body and in the head, charges, dives, leaps. The list says the largest distance of each, and when.
// With `--dart-define=SHOW=gazelle,owl` also twelve pictures of each while he acts (`HOW=fast`: under quick shots), with the head that
// counts as a green ring, and as a thin red one where it stood before 1 January 2027: renders/heads/move_<id>.png
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/sim.dart';

import '../test/support/harness.dart';

const _show = String.fromEnvironment('SHOW'), _who = _show != '' ? _show : String.fromEnvironment('WHO'), _how = String.fromEnvironment('HOW', defaultValue: 'act');
const _frames = 12, _side = 300.0;

void main() {
  testWidgets('heads in motion', (t) async {
    final p = await Player.open(t, ratio: _show == '' ? 1 : 2, setup: (p) {
      p.wins.fillRange(0, eras.length, 1);
      p.era = 6;
      p.grant(arm: 1, hero: 0);
      p.reach(6 * levelsPerWorld + 9, step: 4);
    });
    p.app.newRun(seed: 21);
    await p.run(0.2);
    final sim = p.app.sim!;
    while (sim.phase == Phase.choosing) {
      sim.choose(sim.offer.first);
    }
    await p.run(4, until: () => sim.phase == Phase.running);
    await p.run(1);
    final rows = <(double, String)>[];
    var uid = 900;
    for (final d in enemies.values) {
      if (_who.isNotEmpty && !_who.split(',').contains(d.id)) continue;
      final line = StringBuffer(d.id.padRight(13));
      var worst = 0.0;
      for (final how in ['walk', 'act', 'body', 'head', 'fast']) {
        sim
          ..foes.clear()
          ..rocks.clear()
          ..shots.clear()
          ..spawnIn = 999
          ..helpIn = 999
          ..xp = -999
          ..stun = 0
          ..aim = 1.1;
        final e = Enemy(d, 620, d.flies ? 170 : 0, 1e6, 1e6, uid++, 0.2)..act = how == 'act' ? 0.2 : 99;
        sim.foes.add(e);
        await p.run(0.1);
        final rec = ui.PictureRecorder(), sheet = ui.Canvas(rec), film = _show != '' && how == _how;
        var shown = 0;
        var far = 0.0, dx = 0.0, dy = 0.0, at = 0.0, sum = 0.0, n = 0;
        for (var f = 0; f < (how == 'act' ? 150 : 90); f++) {
          if (how != 'act' && how != 'walk' && f % (how == 'fast' ? 5 : 20) == 4) {
            final (hx, hy) = sim.headOf(e);
            final y = how != 'body' ? hy : sim.enemyBase(e) + d.h * (1 - (d.box.$2 + d.box.$4) / 2);
            sim.shots.add(Shot(math.min(hx, e.left) - 30, y, 1400, 0, 0));
          }
          await p.run(1 / 60);
          if (!sim.foes.contains(e)) break;
          if (film && f % (_how == 'act' ? 10 : 4) == 0 && shown < _frames) {
            final g = p.game, box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final img = (await t.runAsync(() => box.toImage(pixelRatio: 2)))!;
            final k = img.width / g.w, part = 190.0 * math.max(1, d.h / 110);
            final (hx, hy) = sim.headOf(e);
            sheet.save();
            sheet.translate(shown % 6 * _side, shown ~/ 6 * _side);
            sheet.clipRect(const ui.Rect.fromLTWH(0, 0, _side - 4, _side - 4));
            sheet.scale(_side / part);
            final left = g.sx(hx) - part * 0.35, top = g.sy(hy) - part * 0.45;
            sheet.translate(-left, -top);
            sheet.drawImageRect(img, ui.Rect.fromLTWH(left * k, top * k, part * k, part * k), ui.Rect.fromLTWH(left, top, part, part), ui.Paint()..filterQuality = ui.FilterQuality.medium);
            final line = ui.Paint()..style = ui.PaintingStyle.stroke;
            final (u, v, r) = headsBefore[d.id] ?? (d.head.$1, d.head.$2, d.headR);
            sheet.drawCircle(ui.Offset(g.sx(e.left + u * d.w), g.sy(sim.enemyBase(e) + (1 - v) * d.h)), r, line
              ..strokeWidth = 0.8
              ..color = const ui.Color(0xFFFF2020));
            sheet.drawCircle(ui.Offset(g.sx(hx), g.sy(hy)), d.headR, line
              ..strokeWidth = 1.6
              ..color = const ui.Color(0xFF20E040));
            sheet.restore();
            shown++;
          }
          if (e.hidden || e.rolled) continue;
          final (x, y) = p.game.drawnHead(e);
          final (hx, hy) = sim.headOf(e);
          final q = math.sqrt((x - hx) * (x - hx) + (y - hy) * (y - hy));
          sum += q;
          n++;
          if (q > far) (far, dx, dy, at) = (q, x - hx, y - hy, f / 60);
        }
        if (film) {
          await t.runAsync(() async {
            Directory('renders/heads').createSync(recursive: true);
            final done = await rec.endRecording().toImage((6 * _side).round(), (_frames / 6 * _side).round());
            File('renders/heads/move_${d.id}.png').writeAsBytesSync((await done.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
          });
        }
        worst = math.max(worst, far / d.headR);
        line.write('  $how ${far.toStringAsFixed(1).padLeft(4)} (${dx.toStringAsFixed(0).padLeft(3)},${dy.toStringAsFixed(0).padLeft(3)}) at ${at.toStringAsFixed(2)} mean ${(n == 0 ? 0 : sum / n).toStringAsFixed(1).padLeft(4)}');
      }
      rows.add((worst, '${worst.toStringAsFixed(2)} r  $line'));
    }
    rows.sort((a, b) => b.$1.compareTo(a.$1));
    // ignore: avoid_print
    print(rows.map((r) => r.$2).join('\n'));
    await p.close();
  });
}
