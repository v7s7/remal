import 'dart:async';
import 'dart:math' as math;

import 'package:flame/game.dart' hide Matrix4;
import 'package:flutter/scheduler.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Banner;

import '../app/app.dart';
import '../app/strings.dart';
import '../core/balance.dart';
import '../core/ladder.dart';
import '../core/sim.dart';
import '../core/team.dart' show Mate;
import '../game/run_game.dart';
import 'duel.dart';
import 'figures.dart' show FoePic, helperPic;
import 'friends.dart';
import 'kit.dart';
import 'level_map.dart';
import 'numbers.dart';
import 'pages.dart' show barColors, seam;
import 'results.dart';
import 'settings.dart';
import 'strike_button.dart';
import 'together_page.dart';

class RunScreen extends StatefulWidget {
  const RunScreen({super.key, required this.sim});

  final Sim sim;

  @override
  State<RunScreen> createState() => RunScreenState();
}

class RunScreenState extends State<RunScreen> with WidgetsBindingObserver {
  late final RunGame game;
  RunResult? _result;
  bool _ready = false;
  int? _finger;

  /// How far his thumbs have slid on the left and on the right half of the screen.
  double _left = 0, _right = 0;
  int _frames = 0, _slow = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_key);
    SchedulerBinding.instance.addTimingsCallback(_timings);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    game = RunGame(app: AppScope.of(context), art: ArtScope.of(context), sim: widget.sim, onEnd: (r) => mounted ? setState(() => _end(r)) : null);
    game.light = game.app.slowPhone;
  }

  /// The button of the big strike lies under the thumb he does not aim with, from the next run on.
  void _end(RunResult r) {
    _result = r;
    if (_left + _right > 300) game.app.profile.leftThumb = _left > _right;
  }

  void _slide(PointerMoveEvent e, double half) {
    if ((_finger ??= e.pointer) != e.pointer) return;
    game.dragAim(-e.localDelta.dy);
    if (e.kind != PointerDeviceKind.touch) return;
    e.localPosition.dx < half ? _left += e.localDelta.dy.abs() : _right += e.localDelta.dy.abs();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_key);
    SchedulerBinding.instance.removeTimingsCallback(_timings);
    game.close();
    super.dispose();
  }

  /// Draws a simpler picture when the phone keeps missing frames.
  void _timings(List<FrameTiming> list) {
    for (final t in list) {
      _frames++;
      if (t.totalSpan.inMilliseconds > 24) _slow++;
    }
    if (_frames < 150) return;
    if (_slow > _frames * 0.3) game.light = game.app.slowPhone = true;
    _frames = _slow = 0;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // inactive too: the notification shade, Control Center or a call
    if (state == AppLifecycleState.resumed) return;
    game.app.saveRun();
    pause();
  }

  bool _key(KeyEvent e) {
    final k = e.logicalKey, down = e is! KeyUpEvent;
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.arrowDown) {
      final dir = k == LogicalKeyboardKey.arrowUp ? 1 : -1;
      if (down) {
        game.keyAim = dir;
      } else if (game.keyAim == dir) {
        game.keyAim = 0;
      }
      return true;
    }
    if (e is KeyDownEvent && k == LogicalKeyboardKey.space) {
      game.strike();
      return true;
    }
    if (e is KeyDownEvent && (k == LogicalKeyboardKey.keyP || k == LogicalKeyboardKey.escape)) {
      game.held ? resume() : pause();
      return true;
    }
    return false;
  }

  void pause() {
    if (!mounted || game.held || game.ended) return;
    game.app.saveRun();
    setState(() => game.held = true);
  }

  void resume() => setState(() => game.held = false);

  /// The Android back button.
  void back() {
    if (_result != null) {
      game.app.closeResults();
    } else {
      game.held ? resume() : pause();
    }
  }

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context), sim = game.sim, app = game.app;
    game
      ..safe = stage.safe
      // Android and iPhone name this setting differently
      ..calm = MediaQuery.disableAnimationsOf(context) || MediaQuery.reduceMotionOf(context);
    // expand: a panel on top must never decide how big the game is
    // PopScope tells Android that the game handles Back itself
    return PopScope(
      canPop: false,
      child: Stack(fit: StackFit.expand, children: [
      Positioned.fill(child: GameWidget(game: game, autofocus: false)),
      // aim by sliding anywhere
      Positioned.fill(
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => _finger ??= e.pointer,
          // a second finger takes over when the first lifts; only its movement
          // counts, so the aim does not jump
          onPointerMove: (e) => _slide(e, stage.size.width / 2),
          onPointerUp: (e) => _finger = e.pointer == _finger ? null : _finger,
          onPointerCancel: (e) => _finger = e.pointer == _finger ? null : _finger,
        ),
      ),
      if (_result == null)
        Positioned.fill(
          child: ListenableBuilder(
            listenable: game.tick,
            builder: (context, _) => Stack(children: [
              if (!game.ended || game.waitsForHim) _Hud(game: game, onPause: pause),
              if (sim.strikes && !game.ended && !game.held && !game.lesson && sim.phase != Phase.choosing)
                Positioned(
                  key: const ValueKey('strike'),
                  left: app.profile.leftThumb ? null : stage.safe.left + 16,
                  right: app.profile.leftThumb ? stage.safe.right + 16 : null,
                  bottom: math.max(6, stage.safe.bottom * 0.5),
                  child: StrikeButton(game),
                ),
              // beside it on the sand, where it hides nobody: when his falcon, his net or his dog comes again
              if (sim.lively && sim.loadout.helper != null && !game.ended && !game.held && !game.lesson && !game.strikeHint && sim.phase != Phase.choosing)
                Positioned(
                  key: const ValueKey('helper'),
                  left: app.profile.leftThumb ? null : stage.safe.left + 16 + (sim.strikes ? StrikeButton.size + 13 : 0),
                  right: app.profile.leftThumb ? stage.safe.right + 16 + (sim.strikes ? StrikeButton.size + 13 : 0) : null,
                  bottom: math.max(6, stage.safe.bottom * 0.5) + 7,
                  child: HelperClock(game),
                ),
              if (game.shared != null && (!game.ended || game.waitsForHim) && !game.held)
                Positioned(key: const ValueKey('news'), left: 0, right: 0, top: stage.size.height * 0.36, child: Center(child: RunNews(game))),
              // a road of his own, and in the room somebody has come
              if (game.shared == null && app.meeting != null && !game.held)
                Positioned(key: const ValueKey('room'), left: 0, right: 0, top: stage.safe.top + 76, height: 60, child: const RoomNews()),
              if (sim.phase == Phase.countdown && !game.held) _Countdown(sim.countdown.ceil()),
              if (game.lesson && !game.held)
                Positioned(key: const ValueKey('lesson'), left: 0, right: 0, top: stage.safe.top + 84, child: IgnorePointer(child: PopIn(child: InkWords(app.s.tutorial, size: 29)))),
              // the key keeps a message alive while things around it come and go
              Positioned(key: const ValueKey('banner'), left: 0, right: 0, top: stage.size.height * 0.24, child: IgnorePointer(child: _BannerView(game))),
              Positioned.fill(
                key: const ValueKey('cards'),
                child: Shown(sim.phase == Phase.choosing && !game.held && (game.shared?.choosing ?? true) ? _Cards(key: ValueKey(sim.level * 100 + sim.picked), game: game) : null),
              ),
            ]),
          ),
        ),
      Shown(game.held ? _PausePanel(game: game, onResume: resume) : null),
      if (_result != null && RoomPill.shows(app)) Positioned(right: stage.safe.right + 14, top: stage.safe.top + 10, child: const RoomPill()),
      if (_result case final r?) r.sim.team ? TeamResult(result: r) : r.duel?.day != null ? DayResult(result: r) : (r.duel != null ? DuelResult(result: r) : Results(result: r)),
    ]));
  }
}

// ---- numbers during the run ----

class _Hud extends StatelessWidget {
  const _Hud({required this.game, required this.onPause});

  final RunGame game;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context), safe = stage.safe, sim = game.sim, s = game.app.s, boss = sim.boss, level = sim.stage;
    // who waits at the end of the way
    final waits = level == null ? sim.era.boss : (level.boss ?? level.giant);
    final top = safe.top + 10;
    final day = game.duel?.day == null ? null : game.duel;
    final mark = sim.endless && sim.daily == null ? sim.loadout.mark(sim.marks) : null;
    // the places of three opponents need the room of the headline
    final many = !(game.live?.pairs ?? true) && game.live!.two.length > 2;
    return Stack(children: [
      Positioned(
        left: safe.left + 14,
        top: top,
        child: Row(textDirection: TextDirection.ltr, crossAxisAlignment: CrossAxisAlignment.start, children: [
          // nothing to pause any more while he waits for his friend to be through
          if (!game.ended) Chunky(onTap: onPause, width: 46, height: 48, radius: 15, pad: EdgeInsets.zero, colors: Look.amber, label: s.paused, child: const SignIcon(Sign.pause, size: 23)),
          const SizedBox(width: 10),
          IgnorePointer(
            child: Container(
              padding: EdgeInsets.only(top: many ? 66 : 0),
              width: sim.duel || sim.team ? 104 : 160,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (!many) FittedBox(fit: BoxFit.scaleDown, child: InkWords(day != null ? (day.attempt > 0 ? s.tryOf(day.attempt, ladderTries) : s.practice) : (level == null ? s.eraName(sim.era.id) : s.levelName(level.index, hard: sim.hard)), size: 20)),
                const SizedBox(height: 3),
                Row(textDirection: TextDirection.ltr, children: [
                  SizedBox(
                    width: 30,
                    height: 30,
                    child: CustomPaint(painter: const _LevelStar(), child: Center(child: InkWords('${sim.level}', size: 16, width: 3.4))),
                  ),
                  const SizedBox(width: 3),
                  Expanded(child: InkBar(value: sim.nextPower, height: 12, colors: const [Color(0xFF6FD3FF), Color(0xFF2A86D9)])),
                ]),
              ]),
            ),
          ),
        ]),
      ),
      if (game.shared != null && !game.shared!.alone && !game.ended && sim.phase != Phase.choosing) Positioned(left: safe.left + 14, top: top + 58, child: TeamSigns(game)),
      if (sim.duel || sim.team)
        Positioned(left: safe.left, right: safe.right, top: top + 3, child: IgnorePointer(child: Center(child: sim.team ? TeamBar(game) : AnimatedOpacity(
          // the headline of the three cards stands in the same place
          opacity: sim.phase == Phase.choosing ? 0 : 1,
          duration: const Duration(milliseconds: 160),
          child: DuelBar(game),
        ))))
      else
      Positioned(
        left: stage.size.width / 2 - 140 + (safe.left - safe.right) / 2,
        width: 280,
        top: top + 6,
        child: IgnorePointer(
          child: Column(children: [
            // it fills the way he reads: from the right in Arabic, from the
            // left in English, toward who waits at the end
            Row(textDirection: s.ar ? TextDirection.ltr : TextDirection.rtl, children: [
              Expanded(
                child: Stack(clipBehavior: Clip.none, children: [
                  InkBar(value: sim.progress, height: 16, colors: Look.amber, fromRight: s.ar, mark: sim.endless || level != null ? null : sim.loadout.best),
                  if (waits != null)
                    Positioned(left: s.ar ? -20 : null, right: s.ar ? null : -20, top: -10, child: FoePic(waits, height: 35))
                  else
                    Positioned(left: s.ar ? -17 : null, right: s.ar ? null : -17, top: -9, child: const Pic('ic_star', width: 34, height: 34)),
                ]),
              ),
              const SizedBox(width: 6),
              SizedBox(width: sim.endless ? 72 : 50, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(sim.endless ? s.metres(sim.metres) : '${(sim.progress * 100).floor()}%', size: 20))),
            ]),
            // what stands next on the road: his best, or a mark that still pays
            if (mark != null && boss == null && (sim.passedBest || sim.loadout.bestRoad <= 20 || mark.$1 <= sim.loadout.bestRoad))
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  InkWords(s.nextMark(mark.$1), size: 13, color: Look.gold, width: 3.2),
                  const SizedBox(width: 6),
                  GoldText(mark.$2, size: 13, plus: true),
                ]),
              )
            else if (sim.endless && sim.loadout.bestRoad > 20 && !sim.passedBest && boss == null)
              Padding(padding: const EdgeInsets.only(top: 1), child: InkWords(s.bestRoad(sim.loadout.bestRoad), size: 13, color: Look.gold, width: 3.2))
            else if (!sim.endless && level == null && sim.loadout.best > 0.02 && sim.loadout.best < 0.995 && boss == null)
              Padding(
                padding: EdgeInsets.only(right: s.ar ? 56 : 0, left: s.ar ? 0 : 56),
                child: Align(
                  alignment: Alignment((1 - 2 * sim.loadout.best) * (s.ar ? 1 : -1), 0),
                  child: InkWords(s.bestMark, size: 13, color: Look.gold, width: 3.2),
                ),
              ),
            // not under the powers he chooses from
            if (boss != null && sim.phase != Phase.choosing)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Column(children: [
                  InkWords(s.enemyName(boss.def.id), size: 19),
                  const SizedBox(height: 2),
                  InkBar(value: boss.hp / boss.maxHp, height: 18, colors: Look.red),
                ]),
              ),
          ]),
        ),
      ),
      Positioned(
        right: safe.right + 14,
        top: top,
        child: IgnorePointer(
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (game.daily case final d?)
              Pill(
                pad: const EdgeInsets.fromLTRB(9, 4, 9, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < 3; i++) Padding(padding: const EdgeInsets.symmetric(horizontal: 1.5), child: StarMark(i < game.stars, size: 25))]),
                  if (game.stars < 3) InkWords(s.nextGoal(d.goals[game.stars]), size: 15),
                ]),
              )
            else if (!sim.duel && !sim.team)
              Transform.scale(
                scale: 1 + 0.12 * game.coinPulse,
                child: Pill(pad: const EdgeInsets.fromLTRB(8, 3, 14, 3), child: GoldText(sim.gold.round(), size: 23)),
              ),
            if (!sim.duel && !sim.team) const SizedBox(height: 5),
            Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < sim.secondWinds; i++) const Padding(padding: EdgeInsets.only(right: 5), child: Pic('ic_wind', width: 28, height: 28)),
              // with a friend the numbers of both stand in the middle
              if (!sim.team) Pill(
                pad: const EdgeInsets.fromLTRB(8, 1, 12, 1),
                child: Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [
                  Pic(level == null ? 'ic_marksman' : 'ic_crit', width: 21, height: 21),
                  const SizedBox(width: 6),
                  // in a level: how many he beat with a headshot, for the second star
                  if (level == null) InkWords('${sim.kills}', size: 18) else Transform.scale(scale: 1 + 0.3 * game.headPulse, child: InkWords('${sim.headKills}/${level.heads}', size: 18, color: sim.headKills >= level.heads || game.headPulse > 0 ? Look.gold : Look.cream)),
                ]),
              ),
            ]),
            if (sim.streak >= 2 && !sim.clash) ...[
              const SizedBox(height: 5),
              Transform.scale(scale: 1 + 0.2 * game.streakPulse, alignment: Alignment.centerRight, child: _Streak(sim: sim)),
            ],
          ]),
        ),
      ),
    ]);
  }
}

/// Headshots in a row: how many, what they add to the gold of a kill, and how
/// far the next golden chest is. The Daily Challenge pays no gold, so there it
/// only counts.
class _Streak extends StatelessWidget {
  const _Streak({required this.sim});

  final Sim sim;

  @override
  Widget build(BuildContext context) {
    final paid = sim.paid;
    return Pill(
      pad: const EdgeInsets.fromLTRB(8, 2, 11, 3),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [
          const Pic('ic_crit', width: 21, height: 21),
          const SizedBox(width: 5),
          InkWords('×${sim.streak}', size: 19, color: Look.gold),
          if (paid) ...[
            const SizedBox(width: 9),
            const Pic('ic_coin', width: 15, height: 15),
            const SizedBox(width: 3),
            InkWords('+${((sim.streakMul - 1) * 100).round()}%', size: 15),
          ],
        ]),
        if (paid)
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 70, child: InkBar(value: (sim.streak % streakForTreasure) / streakForTreasure, height: 9, colors: Look.amber)),
              const SizedBox(width: 4),
              const Pic('ic_chest', width: 19, height: 19),
            ]),
          ),
      ]),
    );
  }
}

class _LevelStar extends CustomPainter {
  const _LevelStar();

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero);
    c.drawPath(star8(at, 16.5), Paint()..color = Look.ink);
    c.drawPath(star8(at, 13.6), Paint()..color = const Color(0xFF2A86D9));
  }

  @override
  bool shouldRepaint(_LevelStar old) => false;
}

class _Countdown extends StatelessWidget {
  const _Countdown(this.n);

  final int n;

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: IgnorePointer(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            PopIn(key: ValueKey(n), from: 1.7, child: InkWords('${math.max(1, n)}', size: 130, gradient: const [Color(0xFFFFEFA8), Color(0xFFF29A1F)])),
            InkWords(AppScope.of(context).s.aim, size: 38),
          ]),
        ),
      );
}

// ---- big words ----

class _BannerView extends StatefulWidget {
  const _BannerView(this.game);

  final RunGame game;

  @override
  State<_BannerView> createState() => _BannerViewState();
}

class _BannerViewState extends State<_BannerView> with SingleTickerProviderStateMixin {
  // preserve: else Android's "Remove animations" ends a message in a blink
  late final AnimationController _c = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve);
  Banner? _now;

  @override
  void initState() {
    super.initState();
    widget.game.banner.addListener(_show);
  }

  void _show() {
    final next = widget.game.banner.value;
    if (next == null) return;
    // the boss's name is never cut short by a small message
    if (_now?.shout == Shout.boss && _c.isAnimating && _c.value < 0.8 && next.shout != Shout.wind) return;
    setState(() => _now = next);
    _c.duration = Duration(milliseconds: next.shout == Shout.boss ? 3200 : 2100);
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    widget.game.banner.removeListener(_show);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = _now;
    if (b == null) return const SizedBox();
    final boss = b.shout == Shout.boss;
    final (double size, List<Color>? paint) = switch (b.shout) {
      Shout.boss => (74.0, const [Color(0xFFFFD968), Color(0xFFE5432B)]),
      Shout.best => (42.0, const [Color(0xFFFFF7C2), Color(0xFFF5B93A)]),
      Shout.wind => (48.0, const [Color(0xFFFFFFFF), Color(0xFF7FD7E8)]),
      Shout.world => (54.0, const [Color(0xFFFFF7C2), Color(0xFF7DBB38)]),
      Shout.treasure => (56.0, const [Color(0xFFFFF7C2), Color(0xFFF29A1F)]),
      Shout.mission => (30.0, const [Color(0xFFE6FFC2), Color(0xFF7DBB38)]),
      Shout.head => (32.0, null),
      Shout.combo => (b.under.isEmpty ? 30.0 : 46.0, const [Color(0xFFFFF7C2), Color(0xFFF29A1F)]),
      Shout.fresh => (50.0, const [Color(0xFFFFF4DC), Color(0xFFF29A1F)]),
    };
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value * _c.duration!.inMilliseconds / 1000, left = (1 - _c.value) * _c.duration!.inMilliseconds / 1000;
        if (_c.isCompleted) return const SizedBox();
        return Opacity(opacity: math.min(1, math.min(t * 7, left * 4)), child: Transform.scale(scale: 1 + (boss ? 1.1 : 0.6) * math.pow(math.max(0, 1 - t * 5), 2), child: child));
      },
      child: Column(children: [
        InkWords(b.text, size: size, gradient: paint),
        if (b.under.isNotEmpty) InkWords(b.under, size: b.shout == Shout.treasure ? 36 : 22),
      ]),
    );
  }
}

// ---- power cards ----

String powerPic(Power p, [Helper? h]) => p.helps ? helperPic(h) : 'ic_${p.name}';

/// The picture of a power. Those for his falcon, net or dog show the animal itself,
/// with a sign of what gets better: an arrow up for strength, two for speed.
class PowerPic extends StatelessWidget {
  const PowerPic(this.power, this.helper, this.size, {super.key});

  final Power power;
  final Helper? helper;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: Pic(powerPic(power, helper), width: size, height: size)),
          if (power.helps) Positioned(right: -size * 0.04, bottom: 0, child: CustomPaint(size: Size.square(size * 0.4), painter: _Better(fast: power == Power.call))),
        ]),
      );
}

class _Better extends CustomPainter {
  const _Better({required this.fast});

  final bool fast;

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero), r = s.width / 2;
    c.drawCircle(at, r, Paint()..color = Look.ink);
    c.drawCircle(at, r * 0.84, Paint()..color = fast ? const Color(0xFF1E8C86) : const Color(0xFFC5341F));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.26
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Look.cream;
    Offset p(double x, double y) => at + Offset(x, y) * r;
    if (fast) {
      for (final x in [-0.38, 0.12]) {
        c.drawPath(Path()..addPolygon([p(x, -0.38), p(x + 0.34, 0), p(x, 0.38)], false), line);
      }
    } else {
      c.drawLine(p(0, 0.46), p(0, -0.42), line);
      c.drawPath(Path()..addPolygon([p(-0.36, -0.08), p(0, -0.46), p(0.36, -0.08)], false), line);
    }
  }

  @override
  bool shouldRepaint(_Better old) => old.fast != fast;
}

class _Cards extends StatefulWidget {
  const _Cards({super.key, required this.game});

  final RunGame game;

  @override
  State<_Cards> createState() => _CardsState();
}

class _CardsState extends State<_Cards> with SingleTickerProviderStateMixin {
  /// A thumb that is still sliding must not pick a card by accident.
  bool _awake = false;
  Power? _picked;

  /// The card under his finger, which finger, and where it came down.
  Power? _pressed;
  int _finger = 0;
  Offset _from = Offset.zero;

  /// A tap in a hurry slides a little and still counts. Farther than this, in
  /// screen points, it is the thumb that aims.
  static const _slide = 48.0;

  /// Kept, because the cards are still fading out when the choice is gone.
  late List<Power> _offer = [...widget.game.sim.offer];
  late final int _level = widget.game.sim.level;
  late Map<Power, List<Combo>> _combos = {for (final p in _offer) p: widget.game.sim.brings(p)};
  bool get _anyCombo => _combos.values.any((c) => c.isNotEmpty);

  /// He asked for other cards: the three go together, lie on their faces, are shuffled and dealt again.
  late final AnimationController _mix = AnimationController(vsync: this, duration: const Duration(milliseconds: 1050), animationBehavior: AnimationBehavior.preserve)..addListener(_mixed);
  bool _swapped = true, _plates = false;
  static const _gather = 0.3, _deal = 0.6;
  late final Timer _wake = Timer(const Duration(milliseconds: 300), () => setState(() => _awake = true));
  Timer? _go;

  @override
  void initState() {
    super.initState();
    _wake;
    _plates = _anyCombo;
  }

  @override
  void dispose() {
    _mix.dispose();
    _wake.cancel();
    _go?.cancel();
    super.dispose();
  }

  /// Whether he may still ask for others. A duel by link has none.
  bool get _canShuffle => _picked == null && (widget.game.shared?.canShuffle ?? widget.game.sim.canShuffle());

  void _shuffle() {
    if (!_awake || _mix.isAnimating || widget.game.held || !_canShuffle) return;
    final game = widget.game, app = game.app, t = game.shared;
    _pressed = null;
    _swapped = false;
    t == null ? game.sim.shuffle() : t.shuffle();
    app
      ..saveRun()
      ..buzz(1);
    app.sfx.play('whoosh', volume: 0.7);
    game.calm ? _swap() : _mix.forward(from: 0);
  }

  /// The new ones are known: from now on these are on the faces.
  void _swap() {
    final now = widget.game.sim.offer;
    if (now.isEmpty || _swapped || now.length == _offer.length && now.every(_offer.contains)) return;
    setState(() {
      _swapped = true;
      _offer = [...now];
      _combos = {for (final p in now) p: widget.game.sim.brings(p)};
    });
  }

  double _was = 0;
  void _mixed() {
    final v = _mix.value;
    if (v >= 0.45 && !_swapped) _swap();
    // the friend's phone has to know it first: so long they are shuffled on
    if (v >= _deal && !_swapped && widget.game.sim.offer.isNotEmpty) _mix.forward(from: _gather);
    if (_was < _gather && v >= _gather) widget.game.app.sfx.play('grit', volume: 0.6);
    if (_was < _deal && v >= _deal) widget.game.app.sfx.play('pick', volume: 0.5);
    _was = v;
    if (_swapped && v >= 0.45) _plates = _anyCombo;
  }

  /// Card [i] of three while they are shuffled: how far it is from its place toward the middle one, how far it lies beside the
  /// others, and how it is turned (0 face up, 1 face down).
  (double, double, double) _lies(int i) {
    final v = _mix.value;
    if (!_mix.isAnimating) return (0, 0, 0);
    if (v < _gather) {
      final k = Curves.easeInOutCubic.transform(v / _gather);
      return (k, 0, smooth(v / _gather));
    }
    if (v < _deal) {
      // out to both sides and in again, twice, the second time the other way round
      final k = (v - _gather) / (_deal - _gather), way = (i - 1) * (k < 0.5 ? 1 : -1);
      return (1, way * math.sin(math.pi * ((k * 2) % 1)), 1);
    }
    final k = ((v - _deal) / (1 - _deal) - 0.12 * i).clamp(0.0, 0.76) / 0.76;
    return (1 - Curves.easeOutCubic.transform(k), 0, 1 - smooth(k / 0.8));
  }

  void _pick(Power p) {
    if (!_awake || _picked != null || _mix.isAnimating || widget.game.held) return;
    final app = widget.game.app;
    app.sfx.play('pick', volume: 0.8);
    app.buzz(1);
    setState(() => _picked = p);
    _go = Timer(const Duration(milliseconds: 220), () {
      final t = widget.game.shared;
      t == null ? widget.game.sim.choose(p) : t.choose(p);
      app.saveRun();
    });
  }

  void _down(Power p, PointerDownEvent e) {
    if (!_awake || _picked != null || _pressed != null || _mix.isAnimating) return;
    _finger = e.pointer;
    _from = e.position;
    setState(() => _pressed = p);
  }

  void _up(PointerEvent e, {bool meant = true}) {
    final p = _pressed;
    if (p == null || e.pointer != _finger) return;
    setState(() => _pressed = null);
    if (meant && (e.position - _from).distance < _slide) _pick(p);
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game, app = game.app, s = app.s, stage = Stage.of(context), h = stage.size.height, live = game.live, left = app.profile.leftThumb;
    // two against two: what his partner has taken already
    final mate = live?.partner, his = mate == null ? null : live!.takenBy(mate);
    return Stack(children: [
      const Shade(alpha: 0.62),
      Positioned.fill(
        child: AnimatedBuilder(
          animation: _mix,
          builder: (context, _) => TweenAnimationBuilder<double>(
            // the room for the gold plates opens and closes while they are shuffled
            tween: Tween(end: _plates ? 1 : 0),
            duration: const Duration(milliseconds: 180),
            builder: (context, plates, _) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              PopIn(child: InkWords(_level == 1 ? s.chooseTitle : s.levelUp(_level), size: 38, gradient: const [Color(0xFFFFF7C2), Color(0xFFF5B93A)])),
              if (mate != null)
                InkWords(s.bothGet, size: 18)
              else if (_level > 1 && plates < 1)
                ClipRect(child: Align(heightFactor: 1 - plates, child: InkWords(s.chooseTitle, size: 20))),
              // with a friend the run waits for both, but not for ever
              if (game.shared case final t? when t.chooseLeft != null) ...[
                Padding(padding: const EdgeInsets.only(top: 6), child: SizedBox(width: 220, child: InkBar(value: t.chooseLeft! / t.chooseMost, height: 11, colors: Look.amber))),
                InkWords(s.pickIn(t.chooseLeft!.ceil()), size: 16, width: 3.4),
              ],
              SizedBox(height: h * (0.035 - 0.02 * plates)),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final (i, p) in _offer.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    child: PopIn(
                      delay: 0.12 * i,
                      rise: 60,
                      child: _moved(
                        i,
                        AnimatedScale(
                          // it gives way under the finger at once, so he sees the touch
                          scale: _picked == null ? (_pressed == p ? 0.95 : 1) : (_picked == p ? 1.12 : 0.84),
                          duration: Duration(milliseconds: _picked == null ? 80 : 220),
                          curve: _picked == null ? Curves.easeOut : Curves.easeOutBack,
                          child: AnimatedOpacity(
                            opacity: _picked == null || _picked == p ? 1 : 0.35,
                            duration: const Duration(milliseconds: 160),
                            // not a tap recognizer: that one drops a tap whose finger moved a few points
                            child: Semantics(
                              button: true,
                              onTap: () => _pick(p),
                              child: Listener(
                                behavior: HitTestBehavior.opaque,
                                onPointerDown: (e) => _down(p, e),
                                onPointerUp: _up,
                                onPointerCancel: (e) => _up(e, meant: false),
                                child: Column(mainAxisSize: MainAxisSize.min, children: [
                                  Stack(clipBehavior: Clip.none, children: [
                                    _Card(power: p, sim: game.sim, helper: game.sim.loadout.helper, combo: _combos[p]!.isNotEmpty, height: 254 - 16 * plates),
                                    if (his == p) PositionedDirectional(top: -14, end: -8, child: PopIn(child: _Taken(live!.two[mate!]))),
                                  ]),
                                  // the same height for all, so the three cards stay in one line
                                  if (plates > 0) SizedBox(height: 70 * plates, child: plates < 1 || _combos[p]!.isEmpty ? null : _ComboPlate(power: p, combos: _combos[p]!, helper: game.sim.loadout.helper)),
                                ]),
                              ),
                            ),
                          ),
                        ),
                        height: 254 - 16 * plates,
                      ),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
      ),
      // he has shuffled, or his friend: then the friend's card is not one of these three
      if (his != null && !_offer.contains(his))
        Positioned(
          left: 0,
          right: 0,
          bottom: math.max(8, stage.safe.bottom * 0.5),
          child: Center(child: PopIn(child: Pill(pad: const EdgeInsets.fromLTRB(8, 3, 14, 3), child: Row(mainAxisSize: MainAxisSize.min, children: [_Taken(live!.two[mate!], size: 26), const SizedBox(width: 8), PowerPic(his, null, 28), const SizedBox(width: 6), InkWords(s.powerName(his), size: 18, color: Look.gold)])))),
        ),
      // beside the cards on the side of his free thumb, away from where the strike lies
      Positioned(
        left: left ? null : stage.safe.left + 10,
        right: left ? stage.safe.right + 10 : null,
        top: 0,
        bottom: 0,
        width: 88,
        child: Center(
          child: AnimatedOpacity(
            opacity: _canShuffle || _mix.isAnimating && _mix.value < _gather ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: ExcludeSemantics(excluding: !_canShuffle, child: IgnorePointer(
              ignoring: !_canShuffle,
              child: PopIn(
                delay: 0.4,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Chunky(
                    width: 82,
                    height: 82,
                    radius: 20,
                    pad: EdgeInsets.zero,
                    colors: Look.teal,
                    quiet: true,
                    label: s.shuffle,
                    onTap: _shuffle,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const SignIcon(Sign.shuffle, size: 36), FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.shuffle, size: 20))]),
                  ),
                  const SizedBox(height: 5),
                  InkWords(s.shufflesLeft(math.max(1, game.sim.me.shuffles)), size: 15, width: 3.2),
                ]),
              ),
            )),
          ),
        ),
      ),
    ]);
  }

  /// A card on its way: it goes to the middle, turns over, and comes back with another face.
  Widget _moved(int i, Widget card, {required double height}) {
    final (away, beside, turned) = _lies(i);
    final rtl = Directionality.of(context) == TextDirection.rtl ? -1 : 1, down = turned > 0.5;
    if (!_mix.isAnimating) return card;
    final x = (away * (1 - i) * _wide * rtl + beside * 62 * rtl), k = math.cos(math.pi * turned).abs();
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.translationValues(x, away * (i - 1) * -3.0, 0)
        ..rotateZ(0.09 * beside + 0.03 * away * (i - 1))
        ..scaleByDouble(math.max(0.02, k), 1, 1, 1),
      child: Stack(alignment: Alignment.topCenter, children: [
        Visibility.maintain(visible: !down, child: card),
        if (down) CustomPaint(size: Size(_wide - 18, height), painter: const _CardBack()),
      ]),
    );
  }

  /// From one card to the next.
  static const _wide = 212.0;
}

/// Who has taken this card already.
class _Taken extends StatelessWidget {
  const _Taken(this.who, {this.size = 40});

  final Mate who;
  final double size;

  @override
  Widget build(BuildContext context) => Avatar(hero: who.hero, outfit: who.outfit, face: who.face, size: size);
}

/// The back of a card: leather with a gold seam and an eight-point star.
class _CardBack extends CustomPainter {
  const _CardBack();

  @override
  void paint(Canvas c, Size s) {
    final box = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(18)), at = s.center(Offset.zero);
    c.drawRRect(box, Paint()..color = Look.ink);
    c.drawRRect(box.deflate(3), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: barColors).createShader(Offset.zero & s));
    Paint line(double w, [Color color = seam]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = color;
    c.drawRRect(box.deflate(10), line(1.8));
    c.drawRRect(box.deflate(15), line(1.1, seam.withValues(alpha: 0.6)));
    for (final (r, w) in const [(62.0, 2.2), (50.0, 1.4)]) {
      c.drawPath(star8(at, r), line(w));
    }
    c.drawPath(star8(at, 30), Paint()..color = seam);
    c.drawPath(star8(at, 17), Paint()..color = barColors.last);
    for (final x in [-1, 1]) {
      for (final y in [-1, 1]) {
        c.drawPath(star8(at + Offset(x * (s.width / 2 - 32), y * (s.height / 2 - 32)), 9), Paint()..color = seam);
      }
    }
  }

  @override
  bool shouldRepaint(_CardBack old) => false;
}

/// Under a card: this power goes together with one he already has, and what the two
/// do then. With two such pairs only their names; the pause screen says the rest.
class _ComboPlate extends StatelessWidget {
  const _ComboPlate({required this.power, required this.combos, required this.helper});

  final Power power;
  final List<Combo> combos;
  final Helper? helper;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, one = combos.length == 1;
    return Transform.translate(
      offset: const Offset(0, -7),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        _plate(s, one),
        const Positioned(top: -12, child: CustomPaint(size: Size(24, 24), painter: _Plus())),
      ]),
    );
  }

  Widget _plate(S s, bool one) => Container(
        width: 188,
        height: 70,
        padding: const EdgeInsets.fromLTRB(6, 8, 8, 2),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE28A), Color(0xFFFFB92E)]),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: Look.ink, width: 2.4),
        ),
        child: one
            ? Row(children: [
                PowerPic(combos.first.other(power), helper, 34),
                const SizedBox(width: 5),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    FittedBox(fit: BoxFit.scaleDown, child: Words(s.comboName(combos.first, helper), size: 16.5, big: true)),
                    // two lines, and smaller before anything is cut off
                    Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: SizedBox(width: 128, child: Words(s.comboText(combos.first, helper), size: 12.5, weight: 600, lines: 2, color: Look.brown)))),
                  ]),
                ),
              ])
            : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final c in combos.take(3))
                  Expanded(
                    child: Row(children: [
                      PowerPic(c.other(power), helper, 20),
                      const SizedBox(width: 6),
                      Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(s.comboName(c, helper), size: 16, big: true))),
                    ]),
                  ),
              ]),
      );
}

/// This card and the power below it.
class _Plus extends CustomPainter {
  const _Plus();

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero), line = Paint()
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round
      ..color = Look.cream;
    c.drawCircle(at, 12, Paint()..color = Look.ink);
    c.drawCircle(at, 9.8, Paint()..color = const Color(0xFFC5341F));
    c.drawLine(at - const Offset(5, 0), at + const Offset(5, 0), line);
    c.drawLine(at - const Offset(0, 5), at + const Offset(0, 5), line);
  }

  @override
  bool shouldRepaint(_Plus old) => false;
}

class _Card extends StatelessWidget {
  const _Card({required this.power, required this.sim, required this.height, this.helper, this.combo = false});

  final Power power;
  final Sim sim;
  final double height;
  final Helper? helper;

  /// It goes together with a power he has: its star is gold.
  final bool combo;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, has = sim.power(power);
    return Panel(
      width: 194,
      height: height,
      radius: 18,
      pad: const EdgeInsets.fromLTRB(17, 16, 17, 16),
      child: Column(children: [
        SizedBox(
          height: 96,
          child: Stack(alignment: Alignment.center, children: [
            CustomPaint(size: const Size(96, 96), painter: _CardStar(combo ? 2 : (power.helps ? 1 : 0))),
            PowerPic(power, helper, 80),
          ]),
        ),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, child: Words(s.powerName(power, helper), size: 25, big: true)),
        const SizedBox(height: 2),
        Expanded(
          child: Center(
            child: power == Power.twin
                // how many fly now, and how many then
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      ShotsChange(sim.volley(), sim.volley(1)),
                      Words(s.perShot(bow: sim.arm.isBow), size: 15, color: Look.brown),
                      if (sim.armed) Words(s.volleyPower(sim.volleyShare(), sim.volleyShare(1)), size: 14, weight: 700, color: Look.green[2]),
                    ]),
                  )
                : Words(power == Power.pierce && sim.armed ? s.pierceMore(pierceShare[math.min(has + 1, Power.pierce.max)]) : s.powerText(power, helper), size: 16, align: TextAlign.center, lines: 3, color: Look.brown),
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < power.max; i++)
            CustomPaint(size: const Size(23, 22), painter: _Pip(i < has ? 2 : (i == has ? 1 : 0))),
        ]),
      ]),
    );
  }
}

class _CardStar extends CustomPainter {
  const _CardStar(this.kind);

  /// 0 a power for himself, 1 one for his animal, 2 one that completes a pair.
  final int kind;

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero);
    c.drawPath(star8(at, 50), Paint()..color = const [Color(0x33C98A2E), Color(0x442BA39A), Color(0xB3FFC94A)][kind]);
    c.drawPath(
      star8(at, 50),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = kind == 2 ? 2.4 : 1.6
        ..color = const [Color(0x99A5601E), Color(0x99167670), Color(0xFFA5601E)][kind],
    );
  }

  @override
  bool shouldRepaint(_CardStar old) => old.kind != kind;
}

/// One level of a power: 0 empty, 1 what this card adds, 2 already held.
class _Pip extends CustomPainter {
  const _Pip(this.state);

  final int state;

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero), k = s.width / 23;
    c.drawPath(star8(at, 10 * k), Paint()..color = Look.ink);
    c.drawPath(star8(at, 7.6 * k), Paint()..color = [const Color(0xFFD9BE8F), const Color(0xFFFFC22E), const Color(0xFFC5341F)][state]);
  }

  @override
  bool shouldRepaint(_Pip old) => old.state != state;
}

// ---- pause ----

/// The powers he chose in this run, in the order he chose them. A tap says what
/// a power does; at first it is the last one.
class _Chosen extends StatefulWidget {
  const _Chosen(this.sim);

  final Sim sim;

  @override
  State<_Chosen> createState() => _ChosenState();
}

class _ChosenState extends State<_Chosen> {
  late Power? _shown = widget.sim.powers.keys.last;
  Combo? _pair;
  void _show(Power? p, Combo? c) => setState(() {
        _shown = p;
        _pair = c;
      });

  Helper? get _helper => widget.sim.loadout.helper;

  Widget _tile(Power p, S s) => Semantics(
        button: true,
        selected: p == _shown,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            AppScope.of(context).tap();
            _show(p, null);
          },
          child: Container(
            height: 39,
            padding: const EdgeInsets.symmetric(horizontal: 5),
            decoration: BoxDecoration(color: p == _shown ? const Color(0xFFFFE092) : const Color(0x33C98A2E), borderRadius: BorderRadius.circular(9), border: Border.all(color: p == _shown ? Look.ink : const Color(0x00000000), width: 1.8)),
            child: Row(children: [
              PowerPic(p, _helper, 29),
              const SizedBox(width: 6),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Words(s.powerName(p, _helper), size: 14, weight: 700)),
                  Row(children: [for (var i = 0; i < p.max; i++) CustomPaint(size: const Size(13, 12), painter: _Pip(i < widget.sim.power(p) ? 2 : 0))]),
                ]),
              ),
            ]),
          ),
        ),
      );

  Widget _couple(Combo c, S s) => Semantics(
        button: true,
        selected: c == _pair,
        label: s.comboName(c, _helper),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            AppScope.of(context).tap();
            _show(null, c);
          },
          child: Container(
            height: 33,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            decoration: BoxDecoration(color: c == _pair ? const Color(0xFFFFC94A) : const Color(0x88FFC94A), borderRadius: BorderRadius.circular(9), border: Border.all(color: c == _pair ? Look.ink : const Color(0x99A5601E), width: 1.8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [PowerPic(c.a, _helper, 24), const SizedBox(width: 4), PowerPic(c.b, _helper, 24)]),
          ),
        ),
      );

  /// What the chosen power does now, with the numbers of this run.
  String _does(S s, Power p) {
    final sim = widget.sim;
    if (p == Power.twin) return '${s.shotsNow(sim.volley(), bow: sim.arm.isBow)}${sim.armed ? '${s.ar ? '، ' : ', '}${s.volleyNow(sim.volleyShare())}' : ''}';
    return p == Power.pierce && sim.armed ? s.pierceNow(sim.piercing) : s.powerText(p, _helper);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, all = widget.sim.powers.keys.toList(), pairs = [for (final c in Combo.values) if (widget.sim.has(c)) c];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Words(s.myPowers, size: 18, big: true, color: Look.brown),
      const SizedBox(height: 5),
      for (var i = 0; i < all.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(children: [Expanded(child: _tile(all[i], s)), const SizedBox(width: 5), Expanded(child: i + 1 < all.length ? _tile(all[i + 1], s) : const SizedBox())]),
        ),
      // two that go together, as two pictures on gold; a tap says what they do
      if (pairs.isNotEmpty) Wrap(spacing: 5, runSpacing: 4, alignment: WrapAlignment.center, children: [for (final c in pairs) _couple(c, s)]),
      const SizedBox(height: 2),
      SizedBox(height: 36, child: Center(child: Words(_pair == null ? _does(s, _shown!) : '${s.comboName(_pair!, _helper)}: ${s.comboText(_pair!, _helper)}', size: 13.5, weight: 600, color: Look.brown, align: TextAlign.center, lines: 2))),
    ]);
  }
}

class _PausePanel extends StatelessWidget {
  const _PausePanel({required this.game, required this.onResume});

  final RunGame game;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, sim = game.sim, level = sim.stage;
    final near = level != null && sim.closest / unitsPerMetre >= level.near;
    // a try of the road of the day that counts
    final d = game.duel, counted = d != null && d.attempt > 0;
    return Stack(alignment: Alignment.center, children: [
      Shade(onTap: onResume),
      PopIn(
        child: Panel(
          width: sim.powers.isEmpty ? 560 : 800,
          title: s.paused,
          pad: const EdgeInsets.fromLTRB(28, 40, 28, 26),
          child: Row(children: [
            if (sim.powers.isNotEmpty) ...[SizedBox(width: 268, child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 316), child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 268, child: _Chosen(sim))))), const SizedBox(width: 26)],
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                // the stars of this level, as far as they are decided
                if (level != null) ...[
                  GoalLine(sim.hard ? s.goalHard : s.goalWin, on: false, medal: sim.hard),
                  GoalLine(s.goalHeads(level.heads), on: sim.headKills >= level.heads),
                  GoalLine(s.goalNear(level.near), on: near, gone: !near),
                  const SizedBox(height: 9),
                ],
                if (game.shared case final t? when !t.alone) Padding(padding: const EdgeInsets.only(bottom: 9), child: Words((game.live?.two.length ?? 2) > 2 ? s.allWaitAMinute : s.waitsAMinute(mateName(s, t.mate)), size: 15.5, weight: 700, color: const Color(0xFFB02B17), align: TextAlign.center, lines: 3)),
                if (counted) Padding(padding: const EdgeInsets.only(bottom: 9), child: Words(s.tryCounts(d.attempt, ladderTries), size: 14.5, weight: 700, color: const Color(0xFFB02B17), align: TextAlign.center, lines: 3)),
                if (level != null && app.profile.winRow > 0 && app.profile.isNew(level.index, hard: sim.hard)) Padding(padding: const EdgeInsets.only(bottom: 9), child: Words(s.rowEnds(app.profile.winRow), size: 14.5, weight: 700, color: const Color(0xFFB02B17), align: TextAlign.center)),
                const SwitchList(),
              ]),
            ),
            SizedBox(width: sim.powers.isEmpty ? 30 : 24),
            SizedBox(
              width: sim.powers.isEmpty ? 216 : 198,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Chunky(
                  height: 60,
                  width: double.infinity,
                  onTap: onResume,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [const SignIcon(Sign.play, size: 24), const SizedBox(width: 10), InkWords(s.resume, size: 28)]),
                ),
                if (game.shared == null) const SizedBox(height: 10),
                if (game.shared == null) Chunky(height: 48, width: double.infinity, colors: Look.amber, onTap: app.restartRun, child: InkWords(counted && app.profile.ladder.triesLeft(d.day!) == 0 ? s.practice : s.restart, size: 21)),
                const SizedBox(height: 10),
                Chunky(height: 48, width: double.infinity, colors: Look.teal, onTap: app.leaveRun, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(game.shared != null ? s.backToRoom : s.home, size: 21))),
                // his own road is kept for later
                if (RoomPill.shows(app)) ...[const SizedBox(height: 12), const FittedBox(fit: BoxFit.scaleDown, child: RoomPill(height: 48))],
              ]),
            ),
          ]),
        ),
      ),
    ]);
  }
}
