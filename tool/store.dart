// The pictures for the App Store and Google Play:
//   flutter test tool/store.dart [--dart-define=ONLY=iphone|ipad|play] [--dart-define=LANG=ar|en]
// Real screens of the game with a line above them, in renders/store. Every number in a line is
// a number of the game. The people in the lists are made up.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/levels.dart';
import 'package:rimal2/core/sim.dart';
import 'package:rimal2/game/art.dart';
import 'package:rimal2/game/creature.dart';
import 'package:rimal2/game/hero.dart';
import 'package:rimal2/ui/home_screen.dart';
import 'package:rimal2/ui/kit.dart';
import 'package:rimal2/ui/sheets.dart';

import '../test/support/harness.dart';
import '../test/support/lists.dart';

const _only = String.fromEnvironment('ONLY'), _lang = String.fromEnvironment('LANG');

/// Name, points, and pixels for one point: Apple's 6.9 inch phone and 13 inch tablet, Google's 16:9.
const _devices = [('iphone', Size(956, 440), 3.0), ('ipad', Size(1376, 1032), 2.0), ('play', Size(960, 540), 2.0)];

/// The scenes in the order of the store, with their line.
final _scenes = <(String, String ar, String en)>[
  ('giant', 'صوّب بإصبع واحد', 'Aim with one finger'),
  ('future', '${eras.length} عوالم و${allLevels.length} مرحلة', '${eras.length} worlds, ${allLevels.length} levels'),
  ('hero', '${heroes.length} أبطال، ولكل واحد ميزته', '${heroes.length} heroes, each with his own strength'),
  ('weapons', '${weapons.length} سلاحًا وعتاد تطوّره بنفسك', '${weapons.length} weapons, and gear you improve'),
  ('leaders', 'نافس ربعك وبلدك', 'Compete with your friends and your country'),
  ('home', 'بلا إعلانات، وتلعب بدون إنترنت', 'No ads, and it plays offline'),
];

Future<ui.Image> _look(WidgetTester t, String scene, String lang, Size size, double ratio) async {
  final fake = FakeLists()..people = _people(lang);
  final p = await Player.open(t, size: size, ratio: ratio, online: fake.call, cloud: scene == 'home' ? null : fake.keep, setup: (p) {
    p
      ..lang = lang
      ..name = lang == 'ar' ? 'سالم' : 'Salem'
      ..reach(scene == 'giant' ? 9 : (scene == 'future' ? 63 : 34), step: 4)
      ..gold = 5240
      ..road = 2310
      ..duelsWon = 14
      ..levels[Upgrade.weapon] = 16
      ..levels[Upgrade.rate] = 10
      ..levels[Upgrade.income] = 6
      ..grant(arm: 7)
      ..grant(arm: 3)
      ..grant(hero: 1)
      ..grant(arm: scene == 'giant' ? 2 : (scene == 'future' ? 12 : 4), hero: scene == 'giant' ? 0 : (scene == 'future' ? tracker : hunter));
    p.trained[hunter] = 2;
  });
  final home = t.state<HomeScreenState>(find.byType(HomeScreen)), s = p.app.s;
  Future<void> wait() async {
    await p.run(0.8);
    for (var i = 0; i < 3; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await p.run(0.1);
    }
  }

  switch (scene) {
    case 'giant' || 'future':
      p.app.newRun(seed: 21);
      await p.run(0.2);
      final sim = p.app.sim!;
      while (sim.phase == Phase.choosing) {
        sim.choose(sim.offer.first);
      }
      await p.run(4, until: () => sim.phase == Phase.running);
      sim
        ..spawnIn = 999
        ..xp = -999
        ..aim = scene == 'giant' ? 0.16 : 0.05;
      final all = scene == 'giant' ? const [('golem', 640.0, 0.0), ('hyena', 440.0, 0.0), ('kite', 500.0, 150.0), ('scorpion', 330.0, 0.0)] : [(eras[6].boss, 800.0, 130.0), (eras[6].weak, 600.0, 0.0), (eras[6].medium, 690.0, 0.0)];
      for (final (i, (id, x, up)) in all.indexed) {
        final d = enemies[id]!;
        sim.foes.add(Enemy(d, x, d.flies ? up : 0, 900, 900, 900 + i, 0.2));
      }
      // in the seventh world a hint stands over the first seconds
      await p.run(scene == 'giant' ? 0.9 : 3.4);
    case 'hero':
      home.show(SheetKind.bag);
      await p.run(0.6);
      await t.tap(find.text(s.heroesTab).last);
      await wait();
    case 'weapons':
      home.show(SheetKind.bag);
      await p.run(0.6);
      await t.tap(find.text(s.weaponsTab).last);
      await p.run(0.5);
      await t.tap(find.bySemanticsLabel(s.weaponName(7)).last);
      await wait();
    case 'leaders':
      await p.app.online!.playFor('bh');
      home.show(SheetKind.leaders);
      await wait();
      await t.tap(find.text(s.worldTab).last);
      await wait();
    default:
      await wait();
  }
  final box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final img = (await t.runAsync(() => box.toImage(pixelRatio: ratio)))!;
  await p.close();
  return img;
}

Future<ui.Image> _file(String path) async => (await (await ui.instantiateImageCodec(File(path).readAsBytesSync())).getNextFrame()).image;

List<Map<String, dynamic>> _people(String lang) {
  final names = lang == 'ar' ? ['راشد', 'فهد', 'ناصر', 'خليفة', 'ماجد', 'جاسم', 'حمد', 'تركي', 'يوسف', 'سيف'] : ['Rashid', 'Fahad', 'Nasser', 'Khalifa', 'Majid', 'Jassim', 'Hamad', 'Turki', 'Yousif', 'Saif'];
  const lands = ['sa', 'ae', 'bh', 'om', 'kw', 'qa', 'bh', 'sa', 'jo', 'ae'];
  return [for (var i = 0; i < names.length; i++) FakeLists.citizen('s$i', names[i], lands[i], 203 - i * 11, hero: const [2, 4, 1, 3, 6, 0, 5, 1, 2, 4][i], face: const [0, 0, 0, 7, 3, 11, 5, 14, 2, 9][i], road: 2400 - i * 120)];
}

void main() {
  // the wide picture at the top of Google's page: no words but the logo
  testWidgets('banner', (t) async {
    await t.runAsync(() async {
      final art = await Art.load(extra: [...Art.show(hunter, 0), houndDef.art, enemies['golem']!.art, 'bg_home']), logo = await _file('art/raw/logo.webp');
      final rec = ui.PictureRecorder(), c = Canvas(rec), bg = art['bg_home'], p = Paint()..filterQuality = FilterQuality.high;
      const area = Rect.fromLTWH(0, 0, 1024, 500);
      final h = bg.width * area.height / area.width;
      c.drawImageRect(bg, Rect.fromLTWH(0, (bg.height - h) * 0.86, bg.width.toDouble(), h), area, p);
      void stand(double x, double k, void Function() draw) {
        c.save();
        c.translate(x, 470);
        c.scale(k);
        c.drawOval(const Rect.fromLTWH(-30, -4, 60, 8), Paint()..color = const Color(0x66200A06)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
        draw();
        c.restore();
      }

      stand(222, 3.3, () => HeroPainter(art, hero: hunter, outfit: 0, arm: 0).stand(c, t: 1));
      stand(96, 3.3, () {
        c.scale(-1, 1);
        Creature(houndDef, art[houndDef.art]).draw(c, 0, 0, bend: 0);
      });
      final foe = enemies['golem']!, size = Size(foe.w, foe.h), k = 330 / size.height, pic = art[foe.art];
      stand(865, 1, () => c.drawImageRect(pic, Rect.fromLTWH(0, 0, pic.width.toDouble(), pic.height.toDouble()), Rect.fromLTWH(-size.width * k / 2, -size.height * k, size.width * k, size.height * k), p));
      c.drawImageRect(logo, Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()), Rect.fromCenter(center: const Offset(545, 150), width: 420, height: 420 * logo.height / logo.width), p);
      final img = await rec.endRecording().toImage(1024, 500), data = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('renders/store/play_banner.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data.buffer.asUint8List());
    });
  });

  final frame = GlobalKey();
  for (final (device, size, ratio) in _devices) {
    if (_only.isNotEmpty && _only != device) continue;
    for (final lang in ['ar', 'en']) {
      if (_lang.isNotEmpty && _lang != lang) continue;
      for (final (i, (scene, ar, en)) in _scenes.indexed) {
        testWidgets('$device $lang $scene', (t) async {
          final img = await _look(t, scene, lang, size, ratio);
          final top = size.height * 0.165, h = size.height * 0.80, w = h * size.aspectRatio;
          await t.pumpWidget(Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: frame,
              child: DecoratedBox(
                decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8E3B2E), Color(0xFFE08A3C)])),
                child: Stack(fit: StackFit.expand, children: [
                  Positioned(left: 0, right: 0, top: 0, height: top, child: Center(child: SizedBox(width: size.width * 0.9, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(lang == 'ar' ? ar : en, size: size.height * 0.092))))),
                  Positioned(
                    left: (size.width - w) / 2,
                    top: top,
                    width: w,
                    height: h,
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: Look.ink, width: 4)),
                      child: DecoratedBox(
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Look.gold, spreadRadius: 3), BoxShadow(color: Look.ink, spreadRadius: 5.5)]),
                        child: ClipRRect(borderRadius: BorderRadius.circular(20), child: RawImage(image: img, fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ));
          await t.pump();
          final box = frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await t.runAsync(() async {
            final all = await box.toImage(pixelRatio: ratio), data = (await all.toByteData(format: ui.ImageByteFormat.png))!;
            File('renders/store/$lang/${device}_${i + 1}_$scene.png')
              ..createSync(recursive: true)
              ..writeAsBytesSync(data.buffer.asUint8List());
            all.dispose();
          });
          img.dispose();
        });
      }
    }
  }
}
