import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/app.dart';
import 'package:rimal/app/cloud.dart';
import 'package:rimal/app/online.dart';
import 'package:rimal/app/sfx.dart';
import 'package:rimal/app/share.dart';
import 'package:rimal/app/store.dart';
import 'package:rimal/app/together.dart' show Dial;
import 'package:rimal/core/faces.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/game/art.dart';
import 'package:rimal/game/run_game.dart';
import 'package:rimal/main.dart';
import 'package:rimal/ui/kit.dart';
import 'package:rimal/ui/run_screen.dart';
import 'package:flame/game.dart' show GameWidget;
import 'package:shared_preferences/shared_preferences.dart';

Art? _art;

/// The real app with real pictures and fonts, one frame at a time.
class Player {
  Player(this.t, this.app);

  final WidgetTester t;
  App app;
  static final key = GlobalKey();

  /// Kinds of events since the last clear, see [listen].
  final Set<Ev> heard = {};

  static Future<Player> open(WidgetTester t, {Size size = const Size(844, 390), double ratio = 1.5, EdgeInsets safe = EdgeInsets.zero, void Function(Profile)? setup, double? bot, DateTime? now, bool loading = false, Sharer? share, Online Function(App)? online, Cloud Function(App)? cloud, Dial? dial, Sfx? sfx}) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    t.view
      ..devicePixelRatio = ratio
      ..physicalSize = size * ratio
      ..padding = FakeViewPadding(left: safe.left * ratio, right: safe.right * ratio, top: safe.top * ratio, bottom: safe.bottom * ratio);
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      if (_art != null) return;
      for (final (family, file) in [('Rubik', 'Rubik.ttf'), ('Lalezar', 'Lalezar-Regular.ttf')]) {
        await (FontLoader(family)..addFont(rootBundle.load('assets/fonts/$file'))).load();
      }
      _art = await Art.load(everything: true);
      await _art!.need([for (final f in faces) f.pic]);
    });
    final store = Store(await SharedPreferences.getInstance()), profile = Profile(seed: 3);
    profile.tutorialDone = true;
    setup?.call(profile);
    // a test that begins in a later world has won the levels before it
    if (profile.stage ~/ levelsPerWorld != profile.era) profile.reach(profile.era * levelsPerWorld);
    App make(Profile p) => App(store: store, profile: p, sfx: sfx ?? Sfx(available: false), clock: () => now ?? DateTime(2026, 12, 24), botSkill: bot, share: share ?? (_, _, _) async {}, dial: dial, online: online, cloud: cloud, renew: make);
    final app = make(profile);
    await t.pumpWidget(RepaintBoundary(key: key, child: RimalApp(app: app, art: loading ? null : _art)));
    await t.runAsync(() => precacheImage(Logo.picture, key.currentContext!));
    final p = Player(t, app);
    await p.run(0.6);
    return p;
  }

  RunGame get game => (t.widget(find.byWidgetPredicate((w) => w is GameWidget)) as GameWidget).game! as RunGame;

  RunScreenState get screen => t.state<RunScreenState>(find.byType(RunScreen));

  /// Lets time pass at 60 frames a second, until [until] is true.
  Future<bool> run(double seconds, {bool Function()? until}) async {
    for (var i = 0; i < seconds * 60; i++) {
      if (until?.call() ?? false) return true;
      await t.pump(const Duration(microseconds: 16667));
    }
    return until?.call() ?? false;
  }

  /// Notes what happens in the run, before the game takes it away.
  void listen() => game.onEvent = (e) => heard.add(e.type);

  /// Saves what is on the screen in renders/shots.
  Future<void> shot(String name) async {
    final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final img = await box.toImage(pixelRatio: t.view.devicePixelRatio), data = await img.toByteData(format: ui.ImageByteFormat.png);
      File('renders/shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
      img.dispose();
    });
  }

  /// The game must fill the whole screen, whatever is open on top of it.
  void expectFullGame() {
    final area = t.getRect(find.byWidgetPredicate((w) => w is GameWidget)), screen = t.view.physicalSize / t.view.devicePixelRatio;
    expect(area.width, closeTo(screen.width, 0.5));
    expect(area.height, closeTo(screen.height, 0.5));
  }

  /// The colour near the top left of the screen.
  Future<Color> sky() async {
    final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    late Color c;
    await t.runAsync(() async {
      final img = await box.toImage(), data = (await img.toByteData())!, i = (img.width * 40 + 120) * 4;
      c = Color.fromARGB(255, data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
      img.dispose();
    });
    return c;
  }

  Future<void> close() async {
    app.cloud?.dispose();
    app.cancelRoom();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  }
}
