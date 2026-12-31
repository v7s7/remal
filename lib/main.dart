import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app/app.dart';
import 'app/away.dart';
import 'app/hook.dart';
import 'app/sfx.dart';
import 'app/store.dart';
import 'app/together.dart' show Guest, roomsAt;
import 'core/faces.dart';
import 'core/profile.dart';
import 'game/art.dart';
import 'ui/collection.dart';
import 'ui/home_screen.dart';
import 'ui/kit.dart';
import 'ui/run_screen.dart';
import 'ui/sheets.dart';

const _wide = [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(_wide);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final store = await Store.open();
  // a new game begins in Arabic on every phone; English is one tap away in the settings
  final profile = store.loadProfile() ?? Profile(seed: DateTime.now().microsecondsSinceEpoch % 0x7fffffff);
  final sfx = Sfx();
  App open(Profile p) => App(
        store: store,
        profile: p,
        sfx: sfx,
        botSkill: double.tryParse(hook['bot'] ?? ''),
        dial: hook['rooms'] == null ? null : roomsAt(hook['rooms']!),
        renew: open,
      );
  final app = open(profile);
  applyHook(app);
  // back from signing in, or a link from a friend: the game opens with his duel
  if (kIsWeb && (app.answer = takeAnswer()) == null) app.openInvite('#${Uri.base.fragment}');
  // at once, so the first sounds are there; a browser waits for the first touch
  if (!kIsWeb) unawaited(app.sfx.unlock());
  runApp(RimalApp(app: app));
}

class RimalApp extends StatefulWidget {
  const RimalApp({super.key, required this.app, this.art});

  final App app;

  /// Already loaded pictures (tests); otherwise they load behind the logo.
  final Art? art;

  @override
  State<RimalApp> createState() => _RimalAppState();
}

class _RimalAppState extends State<RimalApp> with WidgetsBindingObserver {
  late App _app = widget.app;
  late Art? _art = widget.art;
  double _loaded = 0;
  bool _dressing = false, _failed = false;
  Timer? _undress;

  /// New for every visit, because the old screen is still fading out.
  var _home = GlobalKey<HomeScreenState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _app.addListener(_changed);
    didChangeMetrics();
    if (_art == null) _load();
  }

  bool _open = false;

  /// A phone that folds open is nearly square. When the game asks for a wide screen there, Android gives it only a part of the
  /// screen and leaves a black bar, so then it takes the screen as it is. Folded again it lies on its side as on every phone.
  @override
  void didChangeMetrics() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final size = WidgetsBinding.instance.platformDispatcher.implicitView?.physicalSize ?? Size.zero, open = StageFit.square(size);
    if (size.isEmpty || open == _open) return;
    _open = open;
    SystemChrome.setPreferredOrientations(open ? DeviceOrientation.values : _wide);
  }

  /// Pictures of the chosen hero, and of the hero in the run or the saved run.
  Set<String> get _wanted {
    final p = _app.profile;
    return {
      ...Art.show(p.hero, p.outfits[p.hero]),
      ...Art.fight(p.hero, p.outfits[p.hero]),
      for (final s in [_app.sim, _app.saved])
        if (s != null) ...Art.fight(s.loadout.hero, s.loadout.outfit),
      if (_app.sim case final s?) ...Art.world(s.era.id),
      if (_app.duel?.rival case final r?) ...Art.fight(r.run.hero, r.run.outfit),
      if (_app.sim case final s? when s.team) for (final f in s.fighters) ...Art.fight(f.loadout.hero, f.loadout.outfit),
    };
  }

  /// Normally they are there already; this is the safety net.
  void _dress(Art art) {
    if (_dressing) return;
    _dressing = true;
    art.need(_wanted).then((_) => mounted ? setState(() => _dressing = false) : null, onError: (Object _) {
      _dressing = false;
      _fail();
    });
  }

  /// No connection in a browser: say so. The bar must not stand still for ever.
  void _fail() => mounted ? setState(() => _failed = true) : null;

  void _again() {
    setState(() {
      _failed = false;
      _loaded = 0;
    });
    if (_art == null) _load();
  }

  Future<void> _load() async {
    try {
      final art = await Art.load(extra: {..._wanted, ?faceOf(_app.profile.face)?.pic}, onProgress: (v) => mounted ? setState(() => _loaded = v) : null);
      if (mounted) setState(() => _art = art);
    } catch (_) {
      _fail();
    }
  }

  void _changed() {
    // his progress from another phone: everything is built again with it
    if (_app.next case final next?) {
      _app.removeListener(_changed);
      setState(() => _app = next..addListener(_changed));
      _home = GlobalKey<HomeScreenState>();
    }
    final run = _app.sim != null;
    if (run) _home = GlobalKey<HomeScreenState>();
    if (!run && !(_undress?.isActive ?? false)) return;
    // only when the old screen is gone: StarDoor still draws it for a moment
    _undress?.cancel();
    _undress = Timer(const Duration(seconds: 1), () {
      if (!mounted) return;
      // the friends he meets stand on the page of the room
      _art?.keepHeroes({
        ..._wanted,
        for (final g in _app.meeting?.guests.values ?? const <Guest>[]) ...[...Art.show(g.who.hero, g.who.outfit), ...Art.fight(g.who.hero, g.who.outfit)],
      });
    });
  }

  @override
  void dispose() {
    _undress?.cancel();
    _app.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _app.sfx.setHidden(state != AppLifecycleState.resumed && state != AppLifecycleState.inactive);
    if (state == AppLifecycleState.resumed) _app.wake();
    // the phone may close the game now without a word. A browser says no more than that its tab is hidden
    if (state == (kIsWeb ? AppLifecycleState.hidden : AppLifecycleState.paused)) _app.cloud?.save();
  }

  /// A friend's link opened in a tab where the game already runs: the browser
  /// changes only what stands behind the #. Never a screen of its own.
  @override
  Future<bool> didPushRouteInformation(RouteInformation info) async {
    _app.openInvite('#${info.uri}');
    return true;
  }

  /// The Android back button: close, pause, and only then leave the game.
  @override
  Future<bool> didPopRoute() async {
    final sim = _app.sim;
    if (sim != null) {
      GlobalObjectKey<RunScreenState>(sim).currentState?.back();
      return true;
    }
    return _home.currentState?.back() ?? false;
  }

  @override
  Widget build(BuildContext context) => AppScope(
        key: ObjectKey(_app),
        app: _app,
        child: ListenableBuilder(
          listenable: _app,
          builder: (context, _) {
            final app = _app, sim = app.sim;
            var art = _art;
            if (art != null && !art.hasAll(_wanted)) {
              if (!_failed) _dress(art);
              art = null;
            }
            return WidgetsApp(
              title: 'رمال',
              color: Look.brown,
              debugShowCheckedModeBanner: false,
              home: Directionality(
                textDirection: app.s.ar ? TextDirection.rtl : TextDirection.ltr,
                child: Listener(
                  // sound stays locked on iPhone and in browsers until a touch
                  onPointerDown: (_) => app.sfx.unlock(),
                  child: ColoredBox(
                    color: const Color(0xFF5B2A20),
                    child: StageFit(
                      child: Stack(fit: StackFit.expand, children: [
                        if (art != null)
                          ArtScope(
                            art: art,
                            child: StarDoor(
                              child: sim == null
                                  ? HomeScreen(key: _home, sheet: SheetKind.values.asNameMap()[hook['screen']], collection: hook['screen'] == 'collection' || hook['page'] != null, page: BagPage.values.asNameMap()[hook['page']] ?? BagPage.gear, map: hook['screen'] == 'map')
                                  : RunScreen(key: GlobalObjectKey<RunScreenState>(sim), sim: sim),
                            ),
                          ),
                        // fades away over the first screen
                        Shown(art == null ? _Loading(kIsWeb ? webHead + (1 - webHead) * _loaded : _loaded, onRetry: _failed ? _again : null) : null),
                      ]),
                    ),
                  ),
                ),
              ),
              pageRouteBuilder: <T>(RouteSettings s, WidgetBuilder b) => PageRouteBuilder<T>(settings: s, pageBuilder: (c, _, _) => b(c)),
            );
          },
        ),
      );
}

/// In a browser the page has already filled this much of the bar before the
/// game starts (`web/index.html`), and the game goes on from there.
const webHead = 0.12;

class _Loading extends StatelessWidget {
  const _Loading(this.value, {this.onRetry});

  final double value;

  /// Set when the pictures could not be loaded.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, retry = onRetry;
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8E3B2E), Color(0xFFE08A3C)])),
      // The box is as far above the logo as below the bar, so the logo stays
      // where it is when the message takes the bar's place.
      child: Center(
        child: SizedBox(
          height: 272 + 2 * _room,
          child: Padding(
            padding: const EdgeInsets.only(top: _room),
            child: Column(children: [
              const Logo(height: 230),
              if (retry == null) ...[
                const SizedBox(height: 24),
                SizedBox(width: 260, child: InkBar(value: value, height: 18, colors: Look.amber, fromRight: s.ar)),
              ] else ...[
                const SizedBox(height: 14),
                Words(s.loadFailed, size: 17, weight: 700, color: Look.cream),
                const SizedBox(height: 10),
                Chunky(width: 210, height: 48, colors: Look.amber, onTap: retry, child: InkWords(s.tryAgain, size: 21)),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  static const _room = 56.0;
}
