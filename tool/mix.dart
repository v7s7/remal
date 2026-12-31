// The cards of a run, slow and large: how they are shuffled, how the friend's picture lands on the card he took, and how his power flies over.
//   flutter test tool/mix.dart [--dart-define=SHOW=mix,gift] [--dart-define=LANG=en] [--dart-define=STEP=3] [--dart-define=BACK=true]
//   then look in renders/mix
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/together.dart';
import 'package:rimal/core/sim.dart';

import '../test/support/harness.dart';
import '../test/support/rooms.dart';

const _show = String.fromEnvironment('SHOW', defaultValue: 'mix,gift'), _lang = String.fromEnvironment('LANG', defaultValue: 'ar');
const _step = int.fromEnvironment('STEP', defaultValue: 3), _back = bool.fromEnvironment('BACK');

void main() {
  for (final show in _show.split(',')) {
    testWidgets(show, (t) async {
      final rooms = Rooms(delay: const Duration(milliseconds: 60)), ar = _lang == 'ar';
      Meeting.clock = () => t.binding.clock.now().microsecondsSinceEpoch / 1e6;
      final p = await Player.open(t, bot: show == 'mix' ? null : 0.8, dial: rooms.dial('me'), setup: (p) => p
        ..lang = _lang
        ..name = ar ? 'عزيز' : 'Aziz'
        ..told = 255
        ..reach(6));
      p.app
        ..tryBack = _back
        ..openTogether(mode: Play.sides)
        ..meet();
      await p.run(1);
      final all = [
        for (final (i, n) in (ar ? ['عبود', 'أم سالم', 'خالد'] : ['Abood', 'Salem', 'Khalid']).indexed)
          BotFriend(rooms, code: p.app.meeting!.code, name: n, id: '${i}bcdefabcdef', hero: const [3, 1, 5][i], skill: 0.8, dial: rooms.dial('f$i'))..card = 1,
      ];
      await p.run(1);
      final mate = all.firstWhere((f) => f.room.seat == p.app.meeting!.partnerOf(p.app.meeting!.seat!))..frozen = true;
      for (final f in all) {
        f.room.setReady(true);
      }
      p.app.meeting!.setReady(true);
      await p.run(4, until: () => p.app.sim?.offer.isNotEmpty ?? false);
      await p.run(0.7);
      final sim = p.app.sim!;
      if (show == 'gift') {
        mate.frozen = false;
        await p.run(3, until: () => sim.phase == Phase.running && sim.gifts.isNotEmpty);
      }
      const cols = 5, rows = 5, wide = 560.0, high = 259.0;
      final box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary, rec = ui.PictureRecorder(), c = ui.Canvas(rec);
      if (show == 'mix') await t.tap(find.text(p.app.s.shuffle).last);
      for (var i = 0; i < cols * rows; i++) {
        if (i > 0) await p.run(_step / 60);
        await t.runAsync(() async {
          final img = await box.toImage(pixelRatio: 1.2);
          c.drawImageRect(img, ui.Offset.zero & ui.Size(img.width.toDouble(), img.height.toDouble()), ui.Rect.fromLTWH((i % cols) * (wide + 5), (i ~/ cols) * (high + 5), wide, high), ui.Paint()..filterQuality = ui.FilterQuality.high);
          img.dispose();
        });
      }
      final sheet = rec.endRecording();
      await t.runAsync(() async {
        final img = await sheet.toImage((cols * (wide + 5)).round(), (rows * (high + 5)).round());
        File('renders/mix/${show}_$_lang${_back ? '_back' : ''}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
      for (final f in all) {
        f.close();
      }
      p.app.leaveRun();
      await p.close();
    });
  }
}
