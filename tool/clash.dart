// A live duel, moment by moment: an enemy goes to the friend, one comes from him, somebody is reached, the last seconds.
//   flutter test tool/clash.dart [--dart-define=SHOW=sends,near,back,caught,his,last] [--dart-define=LANG=en] [--dart-define=STEP=4]
//   [--dart-define=BACK=true] [--dart-define=UP=true]   then look in renders/clash
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/together.dart';
import 'package:rimal/core/sim.dart';

import '../test/support/harness.dart';
import '../test/support/rooms.dart';

const _show = String.fromEnvironment('SHOW', defaultValue: 'sends,near,back,caught,his,last'), _lang = String.fromEnvironment('LANG', defaultValue: 'ar');
const _step = int.fromEnvironment('STEP', defaultValue: 5), _back = bool.fromEnvironment('BACK'), _up = bool.fromEnvironment('UP');

void main() {
  for (final show in _show.split(',')) {
    testWidgets(show, (t) async {
      final rooms = Rooms(delay: const Duration(milliseconds: 60)), ar = _lang == 'ar';
      Meeting.clock = () => t.binding.clock.now().microsecondsSinceEpoch / 1e6;
      final p = await Player.open(t, bot: show == 'caught' ? 0 : 0.8, size: _up ? const ui.Size(390, 844) : const ui.Size(844, 390), dial: rooms.dial('me'), setup: (p) => p
        ..lang = _lang
        ..name = ar ? 'عزيز' : 'Aziz'
        ..told = 255
        ..reach(6));
      p.app
        ..tryBack = _back
        ..openTogether(mode: Play.solo)
        ..meet();
      await p.run(1);
      final f = BotFriend(rooms, code: p.app.meeting!.code, hero: 3, name: ar ? 'عبود' : 'Abood', skill: 0.8);
      await p.run(1);
      p.app.meeting!.setReady(true);
      f.room.setReady(true);
      await p.run(4, until: () => p.app.sim != null);
      final sim = p.app.sim!, live = p.game.live!, his = live.rival!.sim;
      var seen = false;
      p.game.onEvent = (e) => seen |= switch (show) {
            'sends' => e.type == Ev.sends && e.n == 0,
            'back' => e.type == Ev.sends && e.n == 1,
            'caught' => e.type == Ev.caught,
            'last' => e.type == Ev.last,
            _ => false,
          };
      await p.run(100, until: () => seen || p.game.ended || sim.time > 8 && (show == 'near' && live.nears.isNotEmpty || show == 'his' && his.falls > 0));
      const cols = 4, rows = 5, wide = _up ? 300.0 : 560.0, high = _up ? 649.0 : 259.0;
      final box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary, rec = ui.PictureRecorder(), c = ui.Canvas(rec);
      for (var i = 0; i < cols * rows; i++) {
        if (i > 0) await p.run((show == 'near' ? 2 * _step : _step) / 60);
        await t.runAsync(() async {
          final img = await box.toImage(pixelRatio: 1.2);
          c.drawImageRect(img, ui.Offset.zero & ui.Size(img.width.toDouble(), img.height.toDouble()), ui.Rect.fromLTWH((i % cols) * (wide + 5), (i ~/ cols) * (high + 5), wide, high), ui.Paint()..filterQuality = ui.FilterQuality.high);
          img.dispose();
        });
      }
      final sheet = rec.endRecording();
      await t.runAsync(() async {
        final img = await sheet.toImage((cols * (wide + 5)).round(), (rows * (high + 5)).round());
        File('renders/clash/${show}_$_lang${_back ? '_back' : ''}${_up ? '_up' : ''}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
      f.close();
      p.app.leaveRun();
      await p.close();
    });
  }
}
