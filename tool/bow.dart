// Draws the arms of a hero alone, large and step by step: a whole shot with the bow in 28 pictures.
//   flutter test tool/bow.dart [--dart-define=HERO=0,4] [--dart-define=ARM=0] [--dart-define=RATE=1] [--dart-define=OUTFIT=0] [--dart-define=FAN=3]
//   [--dart-define=UP=1.3] (he aims so high, with his legs)
//   [--dart-define=FROM=0 --dart-define=TO=1] [--dart-define=BIG=true]   then look in renders/bow
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/game/art.dart';
import 'package:rimal/game/hero.dart';

const _heroes = String.fromEnvironment('HERO', defaultValue: '0'), _arm = int.fromEnvironment('ARM'), _rate = String.fromEnvironment('RATE', defaultValue: '1');
const _outfit = int.fromEnvironment('OUTFIT'), _fan = int.fromEnvironment('FAN', defaultValue: 1), _from = String.fromEnvironment('FROM', defaultValue: '0'), _to = String.fromEnvironment('TO', defaultValue: '1');
const _big = bool.fromEnvironment('BIG');
const _up = String.fromEnvironment('UP'), _lean = String.fromEnvironment('LEAN', defaultValue: '9');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final hero in [for (final s in _heroes.split(',')) int.parse(s)]) {
    test('$hero', () async {
      Directory('renders/bow').createSync(recursive: true);
      final art = await Art.load(extra: [...Art.fight(hero, _outfit), '${weapons[_arm].isBow ? 'wb' : 'wp'}_$_arm']), m = HeroPainter(art, hero: hero, outfit: _outfit, arm: _arm, small: true);
      const cols = _big ? 4 : 7, rows = _big ? 3 : 4, w = _big ? 100.0 : 118.0, h = _big ? 84.0 : 104.0, k = _big ? 5.0 : 2.5;
      final rec = PictureRecorder(), c = Canvas(rec), from = double.parse(_from), to = double.parse(_to);
      c.drawColor(const Color(0xFFDFA277), BlendMode.src);
      for (var i = 0; i < cols * rows; i++) {
        final t = from + (to - from) * i / (cols * rows - 1);
        c.save();
        c.translate((i % cols) * w * k, (i ~/ cols) * h * k);
        c.scale(k);
        c.clipRect(const Rect.fromLTWH(0.5, 0.5, w - 1, h - 1));
        _up.isEmpty ? c.translate(_big ? 34 : 40, _big ? 62 : 66) : c.translate(46, _up.startsWith('-') ? 50 : (_big ? 76 : 92));
        final aim = _up.isEmpty ? 0.05 : double.parse(_up), back = math.max(math.min(aim, HeroPainter.leansBack), -double.parse(_lean)), lean = m.turn(back);
        if (_up.isNotEmpty) m.legs(c, 0, 0, (_) => 0);
        c.rotate(lean);
        final bow = weapons[_arm].isBow;
        m.body(c, bow ? Arms.bow(t, rate: double.parse(_rate), fan: [for (var j = 0; j < _fan; j++) (j.isOdd ? 1 : -1) * ((j + 1) ~/ 2) * 0.09]) : Arms.gun(t, 1), lean: _up.isEmpty ? 0 : lean, raise: aim - back);
        c.restore();
      }
      final img = await rec.endRecording().toImage((cols * w * k).round(), (rows * h * k).round());
      File('renders/bow/${heroes[hero].id}_${_arm}_${_rate}_$_outfit${_up.isEmpty ? '' : '_up'}.png').writeAsBytesSync((await img.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
    });
  }
}
