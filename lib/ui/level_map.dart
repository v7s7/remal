import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import '../core/book.dart';
import '../core/gear.dart';
import '../core/levels.dart';
import '../game/art.dart';
import 'figures.dart' show FoePic;
import 'kit.dart';

/// Pictures of the materials, one for every world.
String stuffPic(int world) => 'ic_stuff$world';

/// The ten levels of a world on a path, and what waits in the chosen one.
class LevelMap extends StatefulWidget {
  const LevelMap({super.key, required this.onClose, this.level});

  final VoidCallback onClose;

  /// Opens with this level, or with the one he is on.
  final int? level;

  @override
  State<LevelMap> createState() => _LevelMapState();
}

class _LevelMapState extends State<LevelMap> {
  bool _ready = false;
  int _world = 0, _at = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    _at = widget.level ?? AppScope.of(context).profile.stage;
    _world = _at ~/ levelsPerWorld;
  }

  /// Shows a world: the level he is on, or the next one he can play there.
  void _look(int world) {
    final p = AppScope.of(context).profile, first = world * levelsPerWorld;
    _world = world;
    if (p.stage ~/ levelsPerWorld == world) {
      _at = p.stage;
      return;
    }
    _at = first;
    for (var i = first; i < first + levelsPerWorld; i++) {
      if (p.levelOpen(i)) _at = i;
    }
  }

  /// Where a level stands, as a share of the painting: two rows, like a road
  /// that turns back once.
  static Offset spot(int n, bool ar) {
    const y = [0.66, 0.79, 0.68, 0.79, 0.70, 0.34, 0.25, 0.39, 0.25, 0.35];
    final along = n < 5 ? 0.10 + 0.195 * n : 0.88 - 0.19 * (n - 5);
    return Offset(ar ? 1 - along : along, y[n]);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, stage = Stage.of(context), first = _world * levelsPerWorld;
    final wide = math.min(900.0, stage.size.width - stage.safe.horizontal - 36), tall = math.min(440.0, stage.size.height - stage.safe.vertical - 40);
    return Stack(children: [
      Shade(onTap: widget.onClose, alpha: 0.72),
      Positioned(
        top: stage.safe.top + 28 + (stage.size.height - stage.safe.vertical - 40 - tall) / 2,
        left: stage.safe.left + (stage.size.width - stage.safe.horizontal - wide) / 2,
        width: wide,
        height: tall,
        child: PopIn(
          from: 0.92,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: Panel(
                title: s.eraName(_world),
                pad: const EdgeInsets.fromLTRB(17, 26, 17, 15),
                child: Row(children: [
                  Expanded(
                    child: _Frame(
                      child: Stack(fit: StackFit.expand, children: [
                        Pic(Art.painting(_world), fit: BoxFit.cover, align: const Alignment(0.2, 0.6)),
                        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x80321208), Color(0x33321208), Color(0x66321208)]))),
                        LayoutBuilder(
                          builder: (context, box) {
                            final size = box.biggest;
                            return Stack(clipBehavior: Clip.none, children: [
                              Positioned.fill(child: CustomPaint(painter: _PathPainter([for (var n = 0; n < levelsPerWorld; n++) spot(n, s.ar)], [for (var n = 0; n < levelsPerWorld - 1; n++) p.levelOpen(first + n + 1)]))),
                              for (var n = 0; n < levelsPerWorld; n++)
                                Positioned(
                                  left: spot(n, s.ar).dx * size.width - 39,
                                  top: spot(n, s.ar).dy * size.height - 34,
                                  width: 78,
                                  height: 84,
                                  child: _Node(
                                    index: first + n,
                                    chosen: _at == first + n,
                                    onTap: () {
                                      app.tap();
                                      setState(() => _at = first + n);
                                    },
                                  ),
                                ),
                            ]);
                          },
                        ),
                        PositionedDirectional(
                          start: 9,
                          top: 8,
                          child: _StarPrize(_world),
                        ),
                        if (p.hardOpen(_world))
                          PositionedDirectional(
                            start: 9,
                            bottom: 8,
                            child: Pill(
                              pad: const EdgeInsets.fromLTRB(7, 3, 11, 3),
                              child: Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [
                                const Pic('ic_medal', width: 23, height: 23),
                                const SizedBox(width: 4),
                                InkWords('${p.medalsIn(_world)}/$levelsPerWorld', size: 17),
                              ]),
                            ),
                          ),
                        for (final by in const [-1, 1])
                          if (_world + by >= 0 && _world + by < eras.length)
                            PositionedDirectional(
                              end: by > 0 ? 8 : 56,
                              top: 8,
                              child: Chunky(
                                width: 42,
                                height: 40,
                                radius: 13,
                                pad: EdgeInsets.zero,
                                colors: Look.amber,
                                label: by < 0 ? s.previousWorld : s.nextWorld,
                                onTap: () => setState(() => _look(_world + by)),
                                child: SignIcon((by > 0) == s.ar ? Sign.back : Sign.next, size: 21),
                              ),
                            ),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 14),
                  SizedBox(width: 268, child: _Details(key: ValueKey(_at), index: _at, onClose: widget.onClose)),
                ]),
              ),
            ),
            PositionedDirectional(
              top: -12,
              end: -10,
              child: Chunky(onTap: widget.onClose, width: 42, height: 44, radius: 21, pad: EdgeInsets.zero, label: s.close, child: const SignIcon(Sign.close, size: 18)),
            ),
          ]),
        ),
      ),
    ]);
  }
}

/// His stars in this world, and the next prize for them. When it is his, it
/// becomes a button.
class _StarPrize extends StatelessWidget {
  const _StarPrize(this.world);

  final int world;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, n = p.starTaken[world], ready = p.starReady(world), all = n >= starGoals.length;
    final row = Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [
      const StarMark(true, size: 21),
      const SizedBox(width: 5),
      InkWords(all ? '${p.starsIn(world)}/${levelsPerWorld * 3}' : '${math.min(p.starsIn(world), starGoals[n])}/${starGoals[n]}', size: 18),
      if (!all) ...[
        const SizedBox(width: 9),
        SignIcon(Sign.next, size: 12, color: ready ? Look.cream : const Color(0xFFD8B98A)),
        const SizedBox(width: 8),
        GoldText(starPrize(world, n).$1, size: 17),
        const SizedBox(width: 8),
        Pic(stuffPic(world), width: 24, height: 24),
        const SizedBox(width: 2),
        InkWords('${starPrize(world, n).$2}', size: 17),
      ],
    ]);
    if (!ready) return Pill(pad: const EdgeInsets.fromLTRB(9, 4, 12, 4), child: row);
    return Chunky(
      height: 40,
      radius: 13,
      pulse: true,
      quiet: true,
      colors: Look.green,
      label: app.s.claim,
      pad: const EdgeInsets.symmetric(horizontal: 10),
      onTap: () {
        if (p.takeStars(world) == null) return;
        app.sfx.play('coins');
        app.sfx.play('levelup', volume: 0.7);
        app.buzz(3);
        app.changed();
      },
      child: row,
    );
  }
}

/// A painting inside a dark line with round corners.
class _Frame extends StatelessWidget {
  const _Frame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: Look.ink, width: 3)),
        child: ClipRRect(borderRadius: BorderRadius.circular(15), child: child),
      );
}

/// The road between the levels: footprints in the sand, bright as far as he
/// has come.
class _PathPainter extends CustomPainter {
  const _PathPainter(this.spots, this.open);

  final List<Offset> spots;
  final List<bool> open;

  @override
  void paint(Canvas c, Size s) {
    Offset at(int i) => Offset(spots[i].dx * s.width, spots[i].dy * s.height);
    bool stars(int level, Offset node, Offset p) => (level == 0 || open[level - 1]) && (p.dx - node.dx).abs() < 37 && p.dy - node.dy > 23 && p.dy - node.dy < 55;
    for (var i = 0; i < open.length; i++) {
      final a = at(i), b = at(i + 1), turn = i == 4;
      final side = a.dx > s.width / 2 ? 1 : -1;
      // the road bends out where it turns back
      final m = Offset((a.dx + b.dx) / 2 + (turn ? side * s.width * 0.10 : 0), (a.dy + b.dy) / 2 + (turn ? 0 : (i.isEven ? 12 : -12)));
      final n = math.max(4, ((b - a).distance + (turn ? s.width * 0.08 : 0)) ~/ 15);
      for (var k = 0; k <= n; k++) {
        final t = k / n, p = a * ((1 - t) * (1 - t)) + m * (2 * t * (1 - t)) + b * (t * t);
        // the road never runs across the stars under a level
        if (stars(i, a, p) || stars(i + 1, b, p)) continue;
        c.drawCircle(p, 5.2, Paint()..color = Look.ink);
        c.drawCircle(p, 3.2, Paint()..color = open[i] ? Look.gold : const Color(0xFFB79E76));
      }
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) => old.spots.first != spots.first || old.open.toString() != open.toString();
}

/// One level on the map: its number and its stars. A giant or a boss shows
/// his own picture.
class _Node extends StatelessWidget {
  const _Node({required this.index, required this.chosen, required this.onTap});

  final int index;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, l = allLevels[index], open = p.levelOpen(index), stars = p.stars[index], big = l.last || l.giant != null, next = open && stars == 0;
    final size = big ? 60.0 : 48.0;
    final node = Column(children: [
      SizedBox(
        height: 60,
        child: Center(
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: !open ? [Look.grey[0], Look.grey[1]] : (next ? [Look.red[0], Look.red[1]] : (big ? [Look.amber[0], Look.amber[1]] : [Look.teal[0], Look.teal[1]])),
              ),
              border: Border.all(color: chosen ? Look.cream : Look.ink, width: chosen ? 4 : 3),
              boxShadow: [const BoxShadow(color: Color(0x88200C04), blurRadius: 4, offset: Offset(0, 3)), if (chosen) const BoxShadow(color: Color(0xCCFFC94A), blurRadius: 12, spreadRadius: 3)],
            ),
            // who waits there can be seen from afar, as a shadow
            child: big
                ? ClipOval(
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: FoePic((l.boss ?? l.giant)!, width: size, height: size, tint: open ? null : const Color(0xD93A1D0E)),
                    ),
                  )
                : (open ? InkWords('${l.n + 1}', size: 25) : const SignIcon(Sign.lock, size: 22)),
          ),
        ),
      ),
      if (open)
        Row(mainAxisAlignment: MainAxisAlignment.center, textDirection: TextDirection.ltr, children: [
          for (var i = 0; i < 3; i++) Transform.translate(offset: Offset(0, i == 1 ? 1 : -2), child: StarMark(i < stars, size: 19)),
        ]),
    ]);
    final all = p.medals[index] == 0 ? node : Stack(clipBehavior: Clip.none, children: [node, const PositionedDirectional(end: 2, top: -2, child: Pic('ic_medal', width: 27, height: 27))]);
    return Semantics(
      button: true,
      selected: chosen,
      label: app.s.levelName(index),
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: all),
    );
  }
}

/// What waits in a level: who comes, three goals, the first prize.
class _Details extends StatefulWidget {
  const _Details({super.key, required this.index, required this.onClose});

  final int index;
  final VoidCallback onClose;

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  bool? _hard;

  @override
  Widget build(BuildContext context) {
    final index = widget.index;
    final app = AppScope.of(context), p = app.profile, s = app.s, l = allLevels[index], both = p.hardOpen(l.world) && p.levelOpen(index), hard = both && (_hard ??= p.hard), medal = p.medals[index] > 0;
    final open = p.levelOpen(index), stars = p.stars[index], piece = gearFrom(index), fresh = hard ? !medal : stars == 0;
    final who = {if (l.boss != null) l.boss!, if (l.giant != null) l.giant!, if (l.fresh != null) l.fresh!, ...l.foes.keys}.toList(), special = l.boss ?? l.giant ?? l.fresh;
    Widget goal(int i, String text) => GoalLine(text, on: stars > i);
    Widget prize(String pic, String? text) => Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
          Pic(pic, width: text == null ? 40 : 27, height: text == null ? 40 : 27),
          if (text != null) ...[const SizedBox(width: 4), InkWords(text, size: 17)],
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(s.levelName(index), size: 27, big: true))),
        if (both)
          for (final to in const [false, true]) ...[
            const SizedBox(width: 5),
            Chunky(
              width: 68,
              height: 34,
              radius: 11,
              pad: const EdgeInsets.symmetric(horizontal: 5),
              colors: hard == to ? (to ? Look.red : Look.teal) : Look.grey,
              onTap: () => setState(() => _hard = to),
              child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(to ? s.hard : s.normal, size: 17)),
            ),
          ],
        const SizedBox(width: 30),
      ]),
      const SizedBox(height: 3),
      Expanded(
        child: Container(
          decoration: BoxDecoration(color: const Color(0x2E93522A), borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.fromLTRB(6, 5, 6, 4),
          child: Column(children: [
            Expanded(
              child: Row(children: [
                for (final (i, id) in who.take(6).indexed) ...[
                  if (i > 0) const SizedBox(width: 4),
                  // the special one is bigger than the others
                  Expanded(flex: id == special ? 8 : 5, child: FoePic(id, tint: open ? null : const Color(0xB33A1D0E))),
                ],
              ]),
            ),
            if (special != null) FittedBox(fit: BoxFit.scaleDown, child: Words(l.fresh != null ? s.newEnemy(special) : s.enemyName(special), size: 14, weight: 700, color: const Color(0xFFB02B17))),
          ]),
        ),
      ),
      const SizedBox(height: 7),
      if (hard) GoalLine(s.goalHard, on: medal, medal: true) else goal(0, s.goalWin),
      goal(1, s.goalHeads(l.heads)),
      goal(2, s.goalNear(l.near)),
      const SizedBox(height: 6),
      Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          gradient: !fresh ? null : const LinearGradient(colors: [Color(0xFFFFE68F), Color(0xFFF6B540)]),
          color: !fresh ? const Color(0x2693522A) : null,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Look.ink, width: 2),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(children: [
            Words(fresh ? s.firstPrize : s.again, size: 14.5, weight: 700),
            const SizedBox(width: 11),
            if (stars == 0 && piece != null) ...[prize('ic_gear${piece.id}', null), const SizedBox(width: 11)],
            if (hard && fresh) ...[prize('ic_medal', null), const SizedBox(width: 11)],
            prize(stuffPic(l.world), '+${hard ? (fresh ? stuffMedal : stuffHard) : (fresh ? stuffFirst : stuffAgain)}'),
            const SizedBox(width: 11),
            prize('ic_coin', '+${brief(hard ? (fresh ? medalGold(index, p.worth) : levelGold(index, first: false) * 2) : levelGold(index, first: fresh))}'),
          ]),
        ),
      ),
      const SizedBox(height: 9),
      Chunky(
        height: 58,
        width: double.infinity,
        pulse: open,
        onTap: open
            ? () {
                app.playLevel(index, hard: hard);
              }
            : null,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: open ? InkWords(s.play, size: 30) : Row(children: [const SignIcon(Sign.lock, size: 22), const SizedBox(width: 9), InkWords(s.locked, size: 17)]),
        ),
      ),
    ]);
  }
}

/// What a star of a level asks for.
class GoalLine extends StatelessWidget {
  const GoalLine(this.text, {super.key, required this.on, this.gone = false, this.medal = false});

  final String text;

  /// The star is his, or it cannot be won any more in this run.
  final bool on, gone;

  /// For a medal instead of a star.
  final bool medal;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          if (medal) Opacity(opacity: on ? 1 : 0.55, child: const Pic('ic_medal', width: 20, height: 20)) else StarMark(on, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Words(text, size: 14.5, weight: 600, lines: 1, color: gone ? const Color(0x806B3A1C) : Look.ink)),
        ]),
      );
}
