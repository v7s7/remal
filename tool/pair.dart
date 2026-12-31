// Two friends on one road, close up and slow: the big strike of the friend behind him, picture by picture, over a real (slow) line.
//   flutter test tool/pair.dart [--dart-define=HERO=0,4] [--dart-define=ARM=0] [--dart-define=BOTH=true] [--dart-define=BACK=true]
//   [--dart-define=SIDES=true] (two against two: the partner whose strike falls on this road too)
//   [--dart-define=STEP=2] [--dart-define=SKIP=0] [--dart-define=WIDE=true] [--dart-define=RATE=22] (his fire rate)   then look in renders/pair
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/together.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/game/run_game.dart';

import '../test/support/harness.dart';
import '../test/support/rooms.dart';

const _heroes = String.fromEnvironment('HERO', defaultValue: '0,1,2,3,4,5,6'), _arm = int.fromEnvironment('ARM'), _step = int.fromEnvironment('STEP', defaultValue: 2), _skip = int.fromEnvironment('SKIP'), _rate = int.fromEnvironment('RATE', defaultValue: 1);
const _both = bool.fromEnvironment('BOTH'), _back = bool.fromEnvironment('BACK'), _all = bool.fromEnvironment('WIDE'), _sides = bool.fromEnvironment('SIDES');

void main() {
  for (final hero in _heroes.split(',').map(int.parse)) {
    testWidgets('$hero', (t) async {
      final rooms = Rooms(delay: const Duration(milliseconds: 60));
      Meeting.clock = () => t.binding.clock.now().microsecondsSinceEpoch / 1e6;
      final p = await Player.open(t, bot: 0.6, dial: rooms.dial('me'), setup: (p) => p
        ..name = 'عزيز'
        ..grant(arm: 4, hero: (hero + 1) % heroes.length)
        ..told = 255
        ..reach(6));
      p.app
        ..tryBack = _back
        ..openTogether(mode: _sides ? Play.sides : Play.team)
        ..meet();
      await p.run(1);
      final others = [if (_sides) for (var i = 0; i < 2; i++) BotFriend(rooms, code: p.app.meeting!.code, hero: i, name: ['خالد', 'سالم'][i], id: '${i}bcdefabcdef', dial: rooms.dial('other$i'))];
      if (_sides) await p.run(1);
      final f = BotFriend(rooms, code: p.app.meeting!.code, hero: hero, arm: _arm, rate: _rate, name: 'عبود');
      await p.run(1);
      if (_sides) {
        p.app.meeting!.choosePartner(f.room.seat!);
        await p.run(0.5);
      }
      p.app.meeting!.setReady(true);
      for (final o in [f, ...others]) {
        o.room.setReady(true);
      }
      await p.run(4, until: () => p.app.sim != null && f.run != null);
      final sim = p.app.sim!;
      Fighter him() => _sides ? sim.mate! : sim.fighters[1];
      if (_sides) {
        await p.run(80, until: () => him().blow != null);
      } else {
      final mine = p.app.meeting!.team!, his = f.team;
      await p.run(60, until: () => sim.phase == Phase.running && sim.time > 7 && sim.foes.where((e) => e.front < stageW - 60 && e.front > 420).length > 1);
      // both phones have to know that it is full, or one of them takes it back
      for (final s in [mine.now, mine.sure, his.now, his.sure]) {
        for (final f in s.fighters) {
          f.charge = 1;
        }
      }
      his.now.strike();
      if (_both) p.game.strike();
      await p.run(1, until: () => him().blow != null);
      }
      if (_skip > 0) await p.run(_skip / 60);
      const cols = 6, rows = 5;
      final scale = _all ? 1.0 : 2.4, wide = _all ? 844.0 : 236.0, high = _all ? 390.0 : 170.0, n = _all ? 3 : cols, zoom = _all ? 0.7 : 1.4;
      final box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary, game = p.game, rec = ui.PictureRecorder(), c = ui.Canvas(rec);
      for (var i = 0; i < n * rows; i++) {
        if (i > 0) await p.run(_step / 60);
        await t.runAsync(() async {
          final img = await box.toImage(pixelRatio: scale), k = box.size.height / game.h;
          final from = _all ? ui.Offset.zero & ui.Size(img.width.toDouble(), img.height.toDouble()) : ui.Rect.fromLTWH(game.sx(him().x - 66) * k * scale, game.sy(sim.groundAt(heroX) + 162) * k * scale, wide * k * scale, high * k * scale);
          c.drawImageRect(img, from, ui.Rect.fromLTWH((i % n) * (wide * zoom + 5), (i ~/ n) * (high * zoom + 5), wide * zoom, high * zoom), ui.Paint()..filterQuality = ui.FilterQuality.high);
          img.dispose();
        });
      }
      final sheet = rec.endRecording();
      await t.runAsync(() async {
        final img = await sheet.toImage((n * (wide * zoom + 5)).round(), (rows * (high * zoom + 5)).round());
        File('renders/pair/${heroes[hero].id}_$_arm${_both ? '_both' : ''}${_back ? '_back' : ''}${_all ? '_wide' : ''}${_sides ? '_sides' : ''}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
      for (final o in [f, ...others]) {
        o.close();
      }
      p.app.leaveRun();
      await p.close();
    });
  }
}
