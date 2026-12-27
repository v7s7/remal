// A finished Reel (1080 x 1920, 60 pictures a second) out of the real game, with its own sounds:
//   flutter test tool/reel.dart [--dart-define=FROM=5 --dart-define=TO=7 --dart-define=PART=a] [--dart-define=SHEET=true]
//   then look in renders/reel (needs ffmpeg). SHEET puts every ninth picture (EVERY), small, on one sheet. The whole film takes two minutes, a part
//   (FROM, TO, PART) or a sheet some seconds. SOUND=true only mixes the sound again.
// The game is wide and a Reel is tall, so it is drawn on an almost square stage and the camera takes a tall piece of it. Everything that
// happens is the game itself: his arrows, the stone, the giant. Only the finger (where he aims), the camera, the slow moment and the words
// are made here. No music, only the sounds the game plays (the owner's rule).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/sfx.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/sim.dart';

import '../test/support/harness.dart';

const _from = String.fromEnvironment('FROM', defaultValue: '0'), _to = String.fromEnvironment('TO', defaultValue: '12'), _sheet = bool.fromEnvironment('SHEET');
/// Only plays it and mixes the sound again, under the pictures that are there already.
const _soundOnly = bool.fromEnvironment('SOUND');
const _part = String.fromEnvironment('PART', defaultValue: 'giant'), _small = _sheet ? 0.25 : 1.0;
const _cols = int.fromEnvironment('COLS', defaultValue: 12), _every = int.fromEnvironment('EVERY', defaultValue: 9);

/// How far the stone is up when he begins to aim at it: everybody has to see it first.
const _wait = int.fromEnvironment('WAIT', defaultValue: 50) / 100;
const _w = 1080.0, _h = 1920.0, _fps = 60;
const _ink = Color(0xFF3A1D0E), _cream = Color(0xFFFFF4DC), _gold = Color(0xFFFFC94A), _red = Color(0xFFD9432B);

/// Writes down what would be heard, and when.
class _Tape extends Sfx {
  _Tape() : super(available: false);
  final List<(double, String, double, double)> heard = [];
  double at = 0, pitch = 1;
  bool on = false;

  @override
  void play(String name, {double volume = 1}) {
    if (on) heard.add((at, name, volume, pitch));
  }

  void add(double when, String name, double volume, [double pitch = 1]) => heard.add((when, name, volume, pitch));
}

/// Follows a goal like something with weight: no jump, no stop.
class _Follow {
  _Follow(this.at, this.speed);
  double at, v = 0, speed;
  void go(double to, double dt) {
    final a = speed * speed * (to - at) - 2 * speed * v;
    v += a * dt;
    at += v * dt;
  }
}

/// From 0 to 1 with a small bounce over the end.
double _pop(double t) => t <= 0 ? 0 : 1 - math.exp(-9 * t) * math.cos(13 * t);
double _ease(double t) => t <= 0 ? 0 : (t >= 1 ? 1 : t * t * (3 - 2 * t));

/// Words with a thick outline. [mark] is the word in another colour.
void _words(Canvas c, String text, Offset at, double size, {String mark = '', Color color = _gold, double scale = 1, double alpha = 1}) {
  if (alpha <= 0 || scale <= 0) return;
  TextPainter paint(bool edge) {
    TextStyle style(Color fill) => TextStyle(
          fontFamily: 'Lalezar', fontSize: size, height: 1.12, //
          foreground: edge ? (Paint()..style = PaintingStyle.stroke..strokeWidth = size * 0.2..strokeJoin = StrokeJoin.round..color = _ink) : (Paint()..color = fill),
        );
    final i = mark.isEmpty ? -1 : text.indexOf(mark);
    return TextPainter(
      textDirection: TextDirection.rtl, textAlign: TextAlign.center,
      text: TextSpan(children: i < 0
          ? [TextSpan(text: text, style: style(_cream))]
          : [TextSpan(text: text.substring(0, i), style: style(_cream)), TextSpan(text: mark, style: style(color)), TextSpan(text: text.substring(i + mark.length), style: style(_cream))]),
    )..layout(maxWidth: 960);
  }

  c.save();
  c.translate(at.dx, at.dy);
  c.scale(scale);
  final layer = alpha < 1;
  if (layer) c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
  for (final edge in const [true, false]) {
    final p = paint(edge);
    p.paint(c, Offset(-p.width / 2, -p.height / 2 + (edge ? size * 0.05 : 0)));
  }
  if (layer) c.restore();
  c.restore();
}

/// All that was heard, at its moment, under the pictures. The wind is noise that comes and goes: no music (the owner's rule).
Future<void> _mix(_Tape tape, double length, double stunned, double aim, double flight, double hit, double end) async {
  tape.heard.removeWhere((h) => h.$1 > end && h.$2.startsWith('coin'));
  // the one big hit is louder than all before it, and heavy
  for (final (i, h) in tape.heard.indexed) {
    if (h.$1 < hit) tape.heard[i] = (h.$1, h.$2, h.$3 * 0.7, h.$4);
  }
  tape
    ..add(stunned, 'rock', 0.9, 0.8)
    ..add(hit, 'rock', 1.5, 0.72)
    ..add(hit + 0.02, 'crack', 1.3, 0.85)
    ..add(aim, 'whoosh', 0.45)
    ..add(flight, 'whoosh', 0.7, 0.55)
    ..add(end + 0.02, 'whoosh', 0.6, 0.8)
    ..add(end + 0.45, 'land', 0.6);
  final heard = [for (final h in tape.heard) if (h.$1 < length) h], graph = StringBuffer();
  for (final (i, (at, _, vol, pitch)) in heard.indexed) {
    final ms = (at * 1000).round();
    graph.write('[${i + 2}:a]asetrate=${(32000 * pitch).round()},aresample=48000,volume=$vol,aformat=channel_layouts=stereo,adelay=$ms|$ms[s$i];');
  }
  graph
    ..write('[1:a]highpass=f=180,lowpass=f=1300,tremolo=f=0.23:d=0.5,volume=1.5,aformat=channel_layouts=stereo[w];')
    ..write('[w]${[for (var i = 0; i < heard.length; i++) '[s$i]'].join()}amix=inputs=${heard.length + 1}:normalize=0:duration=longest,')
    ..write('volume=1.9,alimiter=limit=0.84:attack=2:release=60:level=false,afade=t=out:st=${length - 0.35}:d=0.35[a]');
  final r = await Process.run(Platform.isMacOS ? '/opt/homebrew/bin/ffmpeg' : 'ffmpeg', [
    '-y', '-loglevel', 'error', '-i', 'renders/reel/$_part.mp4', '-f', 'lavfi', '-t', '$length', '-i', 'anoisesrc=color=pink:amplitude=0.12:sample_rate=48000:seed=7', //
    for (final h in heard) ...['-i', 'assets/sfx/${h.$2}.wav'],
    '-filter_complex', '$graph', '-map', '0:v', '-map', '[a]', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '256k', '-t', '$length', '-movflags', '+faststart', 'renders/reel/${_part}_sound.mp4',
  ]);
  // ignore: avoid_print
  print('sound ${r.exitCode} ${r.stderr}');
}

void main() {
  testWidgets('reel', (t) async {
    final tape = _Tape();
    final p = await Player.open(t, size: const Size(970, 960), ratio: 1, sfx: tape, setup: (p) {
      p.wins.fillRange(0, eras.length, 1);
      p.era = 0;
      p.grant(arm: 0, hero: 0);
      p.reach(9, step: 4);
      p.told = 255;
      p.levels[Upgrade.rate] = 14;
    });
    p.app.newRun(seed: 21);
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
      // a boss comes at the end of the road, in the evening light
      ..bossOut = true
      ..time = sim.length * 0.99
      ..aim = 0.05;
    final d = enemies[eras[0].boss]!;
    // the giant in the middle of the fight
    final full = 7 * sim.loadout.strength / 0.12, b = Enemy(d, 450, 0, full * const int.fromEnvironment('HEALTH', defaultValue: 175) / 1000, full, 900, 0.3)
      ..act = 9
      ..angry = true;
    sim.foes.add(b);
    await p.run(1.2);
    final game = p.game;
    late ui.Image logo;
    await t.runAsync(() async {
      final data = await rootBundle.load('assets/images/logo.webp');
      logo = (await (await ui.instantiateImageCodec(data.buffer.asUint8List())).getNextFrame()).image;
    });

    Directory('renders/reel').createSync(recursive: true);
    final from = double.parse(_from), to = double.parse(_to);
    Process? film;
    await t.runAsync(() async {
      if (_soundOnly) return;
      final f = film = await Process.start(Platform.isMacOS ? '/opt/homebrew/bin/ffmpeg' : 'ffmpeg', ['-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '${(_w * _small).toInt()}x${(_h * _small).toInt()}', '-r', '$_fps', '-i', '-', //
        if (_sheet) ...['-vf', 'scale=270:-1,tile=${_cols}x${const int.fromEnvironment('ROWS', defaultValue: 7)}', '-frames:v', '1', 'renders/reel/$_part.png'] else ...['-pix_fmt', 'yuv420p', '-c:v', 'libx264', '-preset', 'medium', '-crf', '15', 'renders/reel/$_part.mp4'],
      ], mode: ProcessStartMode.normal);
      f.stderr.transform(const SystemEncoding().decoder).listen(stderr.write);
      f.stdout.drain<void>();
    });
    final zoom = _Follow(1.95, 4.6), cx = _Follow(b.x - 14, 4.6), cy = _Follow(game.baseY - 118, 4.6), aim = _Follow(sim.aim, 11), pace = _Follow(1, 34);
    double? flight, bonk, fell, stood;
    var second = false, frames = 0;
    var lifted = 0.0, length = 0.0;
    b.act = windUp * 0.42; // the stone is already going up in the first picture
    tape.on = true;

    for (var f = 0; ; f++) {
      final now = f / _fps, sinceBonk = bonk == null ? -1.0 : now - bonk;
      length = now;
      if (now > to || (fell != null && now >= fell + 5.4)) break;
      tape.at = now;
      // the slow moment, softly in and out: from the arrow that will hit the stone until he breaks. The game slows down by itself when a boss falls.
      pace.go(bonk == null ? (flight == null ? 1 : 0.24) : (sinceBonk < 0.8 ? 0.6 : 1), 1 / _fps);
      final slow = pace.at.clamp(0.2, 1.0);
      tape.pitch = 1;
      final dt = slow / _fps;

      // ---- the finger ----
      final (mx, my) = sim.muzzle(sim.aim);
      final (rx, ry) = sim.rockAt(b);
      final (hx, hy) = sim.headOf(b);
      final atStone = second && b.lifting > _wait && bonk == null;
      final goal = b.dead || fell != null ? 0.1 : (bonk != null ? math.atan2(hy - my, hx - mx) : (atStone ? math.atan2(ry + 6 - my, rx - mx) : math.atan2(d.h * 0.42 + sim.enemyBase(b) - my, b.x - mx)));
      aim.go(goal, dt);
      sim.aim = aim.at.clamp(aimMin, aimMax);

      if (stood == null && sim.stun > 0) stood = now;
      if (stood != null && !second && sim.stun <= 0) {
        second = true;
        b.act = windUp + 0.25;
        // ignore: avoid_print
        print('before the second stone ${(100 * b.hp / b.maxHp).toStringAsFixed(1)}%');
      }
      if (!second && bonk == null && b.act > 1.2) b.act = 9;
      await t.pump(Duration(microseconds: (dt * 1e6).round()));
      if (bonk == null && b.dizzy > 0) bonk = now;
      if (bonk == null) lifted = b.lifting;
      if (atStone && flight == null && sim.shots.any((s) => s.x > heroX + 40 && s.x < rx && (s.y + s.vy / s.vx * (rx - s.x) - ry - 6).abs() < bonkR * 0.8)) flight = now;
      if (fell == null && b.dead) fell = now;

      // ---- the camera ----
      // close on the giant, wide while the stone flies, close on the one it hits, wide again, and close on the giant's head
      final flying = sim.rocks.isEmpty ? null : sim.rocks.first;
      final (z, tx, ty) = switch (0) {
        _ when now < 0.45 => (1.95, b.x - 14, game.baseY - 118.0),
        _ when sinceBonk >= 0 && sinceBonk < 1.5 => (1.95, b.x - 24, game.baseY - 122.0),
        _ when flight != null && bonk == null => (1.75, b.x - 46, game.baseY - 128.0),
        _ when !second && (stood != null || (flying != null && flying.x < heroX + 150)) => (1.8, heroX + 34.0, game.baseY - 122.0),
        // slowly closer to the end, so that the last picture never stands still
        _ when fell != null => (1.03 + 0.035 * math.max(0.0, now - fell - 1.5), 288.0, game.baseY - 150.0),
        _ => (1.1, 286.0, game.baseY - 150.0),
      };
      zoom.go(z, 1 / _fps);
      cx.go(tx, 1 / _fps);
      cy.go(ty, 1 / _fps);
      if (_soundOnly || now < from) continue;
      if (_sheet && f % _every != 0) continue;

      final rec = ui.PictureRecorder(), c = Canvas(rec, const Rect.fromLTWH(0, 0, _w * _small, _h * _small));
      c.scale(_small);
      final z0 = math.max(1.0, zoom.at), s = _h / game.h * z0, halfW = _w / 2 / s, halfH = _h / 2 / s;
      final x = cx.at.clamp(halfW, game.w - halfW), y = cy.at.clamp(halfH, game.h - halfH);
      c.save();
      c.translate(_w / 2, _h / 2);
      c.scale(s);
      c.translate(-x, -y);
      // a little brighter than the evening in the game, for a small screen in daylight
      c.saveLayer(null, Paint()..colorFilter = const ColorFilter.matrix([1.10, 0, 0, 0, -5, 0, 1.17, 0, 0, -6, 0, 0, 1.16, 0, -6, 0, 0, 0, 1, 0]));
      game.render(c);
      c.restore();
      c.restore();

      final end = fell == null ? -1.0 : now - fell - 2.7;
      // ---- how much is left of him ----
      final bar = bonk == null ? 1.0 : 1 - _ease((sinceBonk - 0.1) / 0.18);
      if (bar > 0) {
        final left = (b.hp / b.maxHp).clamp(0.0, 1.0), box = RRect.fromRectAndRadius(const Rect.fromLTWH(270, 625, 540, 40), const Radius.circular(20));
        c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, bar));
        c.drawRRect(box.inflate(7), Paint()..color = _ink);
        c.save();
        c.clipRRect(box);
        c.drawRRect(box, Paint()..color = const Color(0xFF6B3A1C));
        c.drawRect(Rect.fromLTWH(270 + 540 * (1 - left), 625, 540 * left, 40), Paint()..color = _red);
        c.drawRect(Rect.fromLTWH(270 + 540 * (1 - left), 631, 540 * left, 9), Paint()..color = const Color(0x44FFFFFF));
        c.restore();
        c.restore();
      }

      // ---- the words ----
      const top = Offset(_w / 2, 400);
      if (!second) {
        _words(c, 'لا تصوّب\nعلى العملاق!', top, 160, mark: 'العملاق!', color: const Color(0xFFFF7A55), scale: 0.9 + 0.1 * _pop(now + 0.12));
      } else if (bonk == null) {
        final k = now - stood! - stunTime;
        _words(c, 'صوّب على\nالصخرة!', top, 172, mark: 'الصخرة!', scale: _pop(k + 0.02));
      } else if (end < 0) {
        _words(c, 'على راسه!', const Offset(_w / 2, 420), 190, mark: 'راسه!', scale: _pop(sinceBonk - 0.12), alpha: 1 - _ease((sinceBonk - 2.35) / 0.25));
      }

      // ---- the finger on the sand ----
      final thumb = _ease((now - 0.35) / 0.35) * (bonk == null ? 1 : 1 - _ease(sinceBonk / 0.25));
      if (thumb > 0) {
        final at = Offset(_w / 2, 1580 - 760 * (aim.at - 0.05)), alpha = thumb;
        final dots = Paint()..color = _cream.withValues(alpha: 0.55 * alpha);
        for (var i = 0; i <= 6; i++) {
          c.drawCircle(Offset(_w / 2, 1330 + 46.0 * i), 7, dots);
        }
        c.drawCircle(at, 62, Paint()..color = _ink.withValues(alpha: 0.35 * alpha));
        c.drawCircle(at, 52, Paint()..color = _cream.withValues(alpha: 0.95 * alpha));
        c.drawCircle(at, 52, Paint()..style = PaintingStyle.stroke..strokeWidth = 9..color = _gold.withValues(alpha: alpha));
      }

      // ---- the end ----
      if (end >= 0) {
        c.drawRect(const Rect.fromLTWH(0, 0, _w, _h), Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(0, 1250), [_ink.withValues(alpha: 0.72 * _ease(end / 0.35)), _ink.withValues(alpha: 0)]));
        final k = _pop(end - 0.05), size = Size(820 * k, 820 * k * logo.height / logo.width);
        if (k > 0) c.drawImageRect(logo, Rect.fromLTWH(0, 0, logo.width * 1.0, logo.height * 1.0), Rect.fromCenter(center: const Offset(_w / 2, 470), width: size.width, height: size.height), Paint()..filterQuality = FilterQuality.high);
        _words(c, 'جرّبها بنفسك', const Offset(_w / 2, 830), 150, mark: 'بنفسك', scale: _pop(end - 0.45) * (1 + 0.018 * math.sin(math.max(0, end - 1) * 5)));
        _words(c, 'بإصبع واحد', const Offset(_w / 2, 960), 70, alpha: _ease((end - 0.85) / 0.3));
      }

      final pic = rec.endRecording();
      await t.runAsync(() async {
        final img = await pic.toImage((_w * _small).toInt(), (_h * _small).toInt()), data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        film!.stdin.add(data.buffer.asUint8List());
        await film!.stdin.flush();
        img.dispose();
      });
      pic.dispose();
      frames++;
    }
    // ignore: avoid_print
    print('stone on him $stood, second ${second ? 'yes' : 'no'}, flight $flight, bonk $bonk at lift ${lifted.toStringAsFixed(2)}, fell $fell, left ${b.hp}, $frames pictures');
    File('renders/reel/$_part.txt').writeAsStringSync([for (final (at, name, vol, pitch) in tape.heard) '${at.toStringAsFixed(3)} $name ${vol.toStringAsFixed(2)} $pitch'].join('\n'));
    await t.runAsync(() async {
      await film?.stdin.close();
      await film?.exitCode;
      if (!_sheet && from == 0) await _mix(tape, frames == 0 ? length : frames / _fps, stood!, stood + stunTime, flight!, bonk!, fell! + 2.7);
    });
    await p.close();
  }, timeout: const Timeout(Duration(minutes: 30)));
}
