import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app/app.dart';
import 'app/hook.dart';
import 'app/sfx.dart';
import 'app/store.dart';
import 'core/profile.dart';
import 'game/art.dart';
import 'ui/collection.dart';
import 'ui/home_screen.dart';
import 'ui/kit.dart';
import 'ui/run_screen.dart';
import 'ui/sheets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final store = await Store.open();
  var profile = store.loadProfile();
  if (profile == null) {
    profile = Profile(seed: DateTime.now().microsecondsSinceEpoch % 0x7fffffff);
    // the first language follows the phone
    profile.lang = WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'ar' ? 'ar' : 'en';
  }
  final app = App(store: store, profile: profile, sfx: Sfx(), botSkill: double.tryParse(hook['bot'] ?? ''));
  applyHook(app);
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
  late Art? _art = widget.art;
  double _loaded = 0;
  bool _dressing = false;
  Timer? _undress;

  /// New for every visit, because the old screen is still fading out.
  var _home = GlobalKey<HomeScreenState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.app.addListener(_changed);
    if (_art == null) _load();
  }

  /// Pictures of the chosen hero, and of the hero in the run or the saved run.
  Set<String> get _wanted {
    final p = widget.app.profile;
    return {
      ...Art.show(p.hero, p.outfits[p.hero]),
      ...Art.fight(p.hero, p.outfits[p.hero]),
      for (final s in [widget.app.sim, widget.app.saved])
        if (s != null) ...Art.fight(s.loadout.hero, s.loadout.outfit),
    };
  }

  /// Normally they are there already; this is the safety net.
  void _dress(Art art) {
    if (_dressing) return;
    _dressing = true;
    art.need(_wanted).then((_) => mounted ? setState(() => _dressing = false) : null);
  }

  Future<void> _load() async {
    final art = await Art.load(extra: _wanted, onProgress: (v) => mounted ? setState(() => _loaded = v) : null);
    if (mounted) setState(() => _art = art);
  }

  void _changed() {
    final run = widget.app.sim != null;
    if (run) _home = GlobalKey<HomeScreenState>();
    if (!run && !(_undress?.isActive ?? false)) return;
    // only when the old screen is gone: StarDoor still draws it for a moment
    _undress?.cancel();
    _undress = Timer(const Duration(seconds: 1), () {
      if (mounted) _art?.keepHeroes(_wanted);
    });
  }

  @override
  void dispose() {
    _undress?.cancel();
    widget.app.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    widget.app.sfx.setHidden(state != AppLifecycleState.resumed && state != AppLifecycleState.inactive);
    if (state == AppLifecycleState.resumed) widget.app.wake();
  }

  /// The Android back button: close, pause, and only then leave the game.
  @override
  Future<bool> didPopRoute() async {
    final sim = widget.app.sim;
    if (sim != null) {
      GlobalObjectKey<RunScreenState>(sim).currentState?.back();
      return true;
    }
    return _home.currentState?.back() ?? false;
  }

  @override
  Widget build(BuildContext context) => AppScope(
        app: widget.app,
        child: ListenableBuilder(
          listenable: widget.app,
          builder: (context, _) {
            final app = widget.app, sim = app.sim;
            var art = _art;
            if (art != null && !art.hasAll(_wanted)) {
              _dress(art);
              art = null;
            }
            return WidgetsApp(
              title: 'رمال 2',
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
                        Shown(art == null ? _Loading(_loaded) : null),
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

class _Loading extends StatelessWidget {
  const _Loading(this.value);

  final double value;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8E3B2E), Color(0xFFE08A3C)])),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Logo(height: 230),
          const SizedBox(height: 24),
          SizedBox(width: 260, child: InkBar(value: value, height: 18, colors: Look.amber, fromRight: AppScope.of(context).s.ar)),
        ]),
      );
}
