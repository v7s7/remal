import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/live.dart';
import '../app/online.dart';
import '../app/strings.dart';
import '../core/balance.dart';
import '../game/art.dart';
import '../game/effects.dart';
import '../game/hero.dart';
import '../game/scenery.dart';
import '../game/steps.dart';
import 'duel.dart' show LineField;
import 'kit.dart';
import 'keep_page.dart' show ListLine;
import 'pages.dart';

/// The page of the owner: how the hero walks for everybody, and how many play. Who has not been here before needs the
/// code that `node server/admin.js code` prints.
class AdminPage extends StatefulWidget {
  const AdminPage(this.live, {super.key, required this.onBack});

  final Live live;
  final VoidCallback onBack;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  Live get _live => widget.live;
  late bool _back = _live.back;
  String _code = '';

  /// He has sent a code, so he hears about it when it is wrong. The first question only asks whether this account is the owner.
  bool _sent = false, _done = false;

  @override
  void initState() {
    super.initState();
    _live
      ..trouble = null
      ..manage().then((ok) => mounted ? setState(() => _back = _live.back) : null);
  }

  Future<void> _enter() async {
    if (_code.trim().isEmpty) return;
    _sent = true;
    if (await _live.manage(code: _code) && mounted) setState(() => _back = _live.back);
  }

  Future<void> _set(App app) async {
    if (!await _live.manage(walkBack: _back)) return;
    app.tryBack = null;
    app.sfx.play('levelup', volume: 0.6);
    if (mounted) setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _live,
        builder: (context, _) {
          final app = AppScope.of(context), s = app.s;
          return GamePage(title: s.adminPage, onBack: widget.onBack, child: _live.admin ? _page(app) : _door(app));
        },
      );

  Widget _trouble(S s, Trouble? t) => SizedBox(height: 24, child: t == null ? null : Center(child: FittedBox(fit: BoxFit.scaleDown, child: Words(t == Trouble.offline ? s.offline : s.trouble(t), size: 15, weight: 700, color: const Color(0xFFB3261E)))));

  /// On the left: on an upright phone the keyboard covers the right half.
  Widget _door(App app) {
    final s = app.s;
    return Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 360,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Words(s.adminCode, size: 24, big: true),
          const SizedBox(height: 8),
          LineField(hint: 'ABCDE-23456', letters: 14, onText: (v) => _code = v, onDone: _enter),
          _trouble(s, _sent ? _live.trouble : null),
          Chunky(height: 50, colors: Look.red, onTap: _live.busy ? null : _enter, child: InkWords(s.enter, size: 23)),
        ]),
      ),
    );
  }

  Widget _page(App app) {
    final s = app.s, p = app.profile, n = _live.numbers, same = _back == _live.back;
    Widget way(bool back, String name) => Expanded(
          child: Semantics(
            button: true,
            selected: _back == back,
            label: name,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                app.tap();
                setState(() {
                  _back = back;
                  _done = false;
                });
              },
              child: Slab(
                glow: _back == back,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(
                      child: Stack(fit: StackFit.expand, children: [
                        WalkView(key: ValueKey(back), back: back, hero: p.hero, outfit: p.outfits[p.hero], arm: p.arm),
                        if (_live.back == back)
                          Align(
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(11, 2, 11, 3),
                                decoration: BoxDecoration(color: Look.green[2], borderRadius: BorderRadius.circular(14), border: Border.all(color: Look.ink, width: 2)),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [const SignIcon(Sign.check, size: 14), const SizedBox(width: 6), Words(s.nowForAll, size: 14.5, weight: 700, color: Look.cream)]),
                              ),
                            ),
                          ),
                      ]),
                    ),
                    const SizedBox(height: 2, child: ColoredBox(color: Look.ink)),
                    SizedBox(height: 40, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 21, big: true)))),
                  ]),
                ),
              ),
            ),
          ),
        );
    final line = _live.trouble == null ? (_done ? s.isSet : s.setHow) : null;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        flex: 8,
        child: Column(children: [
          Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [way(false, s.walkAhead), const SizedBox(width: 14), way(true, s.walkBack)])),
          const SizedBox(height: 5),
          if (line == null) _trouble(s, _live.trouble) else SizedBox(height: 24, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Words(line, size: 15, weight: 600, color: _done ? Look.green[2] : Look.brown)))),
          const SizedBox(height: 5),
          Row(children: [
            Expanded(
              flex: 3,
              child: Chunky(
                height: 50,
                colors: Look.teal,
                onTap: () {
                  app.tryBack = _back;
                  app.newRun();
                },
                child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.tryIt, size: 20)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: Chunky(
                height: 50,
                colors: same ? Look.grey : Look.red,
                pulse: !same && !_live.busy,
                onTap: same || _live.busy ? null : () => _set(app),
                child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.setForAll, size: 23)),
              ),
            ),
          ]),
        ]),
      ),
      const SizedBox(width: 16),
      Expanded(flex: 6, child: n == null ? const SizedBox() : _numbers(s, n)),
    ]);
  }

  Widget _numbers(S s, Numbers n) {
    Widget box(String name, int v) => Expanded(
          child: Slab(
            pad: const EdgeInsets.fromLTRB(6, 5, 6, 4),
            child: Column(children: [
              FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 13.5, weight: 600, color: Look.brown)),
              FittedBox(fit: BoxFit.scaleDown, child: Text(thousands(v), textDirection: TextDirection.ltr, style: lalezar(25).copyWith(height: 1.25))),
            ]),
          ),
        );
    Widget number(int v) => Text(thousands(v), textDirection: TextDirection.ltr, style: lalezar(19));
    final most = n.days.reduce(math.max);
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [box(s.playersToday, n.today), const SizedBox(width: 9), box(s.newToday, n.fresh)]),
        const SizedBox(height: 9),
        Row(children: [box(s.thisWeek, n.week), const SizedBox(width: 9), box(s.thisMonth, n.month)]),
        const SizedBox(height: 9),
        Slab(
          pad: const EdgeInsets.fromLTRB(12, 6, 12, 9),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Expanded(child: Words(s.last14, size: 13.5, weight: 600, color: Look.brown)), Text(thousands(most), textDirection: TextDirection.ltr, style: rubik(12.5, weight: 600, color: Look.brown))]),
            const SizedBox(height: 5),
            SizedBox(
              height: 62,
              // time goes on in the direction he reads
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final (i, v) in n.days.indexed)
                  Expanded(
                    child: Semantics(
                      label: '$v',
                      child: Container(
                        height: 3 + 59 * (most == 0 ? 0 : v / most),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(color: i == n.days.length - 1 ? const Color(0xFFD9482B) : const Color(0xFFD9A441), borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
                      ),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 9),
        Slab(
          child: Column(children: [
            for (final (i, (name, end)) in [
              (s.inLists, number(n.players)),
              (s.signedIn, number(n.logins)),
              (s.friendGroups, number(n.groups)),
              if (n.hidden > 0) (s.namesWait, number(n.hidden)),
              for (final (build, phones) in n.builds) (_build(build), number(phones)),
            ].indexed) ...[if (i > 0) const Seam(), ListLine(name, end: end, height: 36)],
          ]),
        ),
      ]),
    );
  }

  static String _build(String name) => name.replaceFirst('ios', 'iPhone').replaceFirst('android', 'Android').replaceFirst('web', 'Web');
}

/// The hero walks through the desert, forward or back: the same steps, dust and footprints as in a run.
class WalkView extends StatefulWidget {
  const WalkView({super.key, required this.back, required this.hero, required this.outfit, required this.arm});

  final bool back;
  final int hero, outfit, arm;

  @override
  State<WalkView> createState() => _WalkViewState();
}

class _WalkViewState extends State<WalkView> with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _t = ValueNotifier(0);
  late final Ticker _ticker = createTicker((d) => _t.value = d.inMicroseconds / 1e6);
  Art? _art;
  _Walk? _walk;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  void _loaded() {
    if (!mounted || _walk != null) return;
    final pics = Art.fight(widget.hero, widget.outfit);
    _art!.hasAll(pics) ? setState(() => _walk = _Walk(_art!, widget, _t)) : _art!.need(pics);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final art = ArtScope.of(context);
    if (art == _art) return;
    _art?.removeListener(_loaded);
    _art = art..addListener(_loaded);
    _walk = null;
    _loaded();
  }

  @override
  void dispose() {
    _art?.removeListener(_loaded);
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: ClipRect(child: CustomPaint(size: Size.infinite, painter: _walk)));
}

class _Walk extends CustomPainter {
  _Walk(Art art, WalkView of, this.time)
      : hero = HeroPainter(art, hero: of.hero, outfit: of.outfit, arm: of.arm),
        scenery = Scenery(art, 0),
        speed = groundRun(of.back),
        super(repaint: time) {
    fx = Effects(art, _ground);
  }

  final HeroPainter hero;
  final Scenery scenery;
  final double speed;
  final ValueNotifier<double> time;
  late final Effects fx;
  late final Steps legs = Steps(speed);
  final Prints prints = Prints();
  double _last = 0, _gone = 0;

  static const _sand = Color(0xFFE2B47E);
  double _ground(double x) => hill(x - _gone);

  void _go(double dt) {
    // what comes toward him goes to the left
    final moved = -speed * dt;
    _gone += moved;
    fx.update(dt, moved);
    prints.update(dt, moved);
    legs.go(moved);
    final (far, near) = hero.feet;
    for (final (foot, down) in legs.changed()) {
      if (foot > 1) continue;
      final x = (foot.isOdd ? near : far) + legs.reach(down), g = _ground(x);
      if (down) {
        fx.footfall(x, g, legs.side, _sand);
        prints.add(x, foot.isOdd);
      } else {
        fx.grains(x, g, legs.side, 2, _sand);
      }
    }
  }

  @override
  void paint(Canvas c, Size s) {
    // small steps, so that nothing is left out after a pause
    var dt = math.min(0.1, time.value - _last);
    _last = time.value;
    while (dt > 0) {
      _go(math.min(dt, 1 / 60));
      dt -= 1 / 60;
    }
    // he is the same size on a small card and on a large one
    final k = s.height / 190, w = s.width / k, h = s.height / k, base = h * 0.80, middle = w * 0.47;
    double sx(double x) => middle + x;
    double sy(double y) => base - y;
    c.scale(k);
    scenery
      ..behind(c, w, h, base, _gone, time.value)
      ..ground(c, w, h, base, _gone, middle);
    prints.draw(c, sx, (x) => sy(_ground(x)));
    fx.renderUnder(c, sx, sy);
    final here = _ground(0);
    c.drawOval(Rect.fromCenter(center: Offset(sx(0), sy(here) + 2), width: 56, height: 9), Paint()..color = Look.ink.withValues(alpha: 0.26));
    c.save();
    c.translate(sx(0), sy(here) + 2 - waistY);
    hero.legs(c, legs.phase, 1, (dx) => _ground(dx) - here, step: legs.stride, way: legs.way);
    final up = Offset(0, 1.2 * math.cos(4 * math.pi * legs.phase));
    c.translate(up.dx, up.dy);
    hero.body(c, hero.arm.isBow ? Arms.bow(1) : Arms.gun(9, 1), t: time.value, up: up);
    c.restore();
    fx.render(c, sx, sy, Offset.zero, w);
  }

  @override
  bool shouldRepaint(_Walk old) => old != this;
}
