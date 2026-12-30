import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/duel.dart';
import '../core/faces.dart';
import '../game/art.dart';
import 'duel.dart';
import 'kit.dart';
import 'pages.dart';

/// The ten trainers on one road, from the first to the last, with what waits at some of them. One of
/// them stands below, large: how he is beaten, what it brings, and the button.
class TrainersSheet extends StatefulWidget {
  const TrainersSheet({super.key, this.goal = 0});

  /// He tapped a frame or a picture that this trainer brings. 0 when he came by himself.
  final int goal;

  @override
  State<TrainersSheet> createState() => _TrainersSheetState();
}

class _TrainersSheetState extends State<TrainersSheet> {
  late int _at = math.min(AppScope.read(context).profile.trainer + 1, trainers);

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile;
    final names = [if (trainerFrame(widget.goal) case final f?) s.frameName(f), if (faceOf(trainerFace(widget.goal)) case final f?) s.faceName(f)];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Words(names.isEmpty || p.trainer >= widget.goal ? s.trainersRule : s.trainerGoal(widget.goal, names.join(s.ar ? ' و' : ' and ')), size: 17, weight: 700, color: Look.brown),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 112,
        child: Stack(children: [
          // the road between them: gold as far as he has come
          Positioned.fill(top: 34, bottom: 26, child: CustomPaint(painter: _Road(p.trainer / trainers, s.ar))),
          Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var n = 1; n <= trainers; n++) Expanded(child: _Stop(n, chosen: n == _at, goal: n == widget.goal, onTap: () => setState(() => _at = n))),
          ]),
        ]),
      ),
      const SizedBox(height: 10),
      _Chosen(_at),
    ]);
  }
}

class _Road extends CustomPainter {
  const _Road(this.walked, this.ar);

  final double walked;
  final bool ar;

  @override
  void paint(Canvas c, Size s) {
    // from the middle of the first to the middle of the last
    final one = s.width / trainers, y = s.height / 2, from = one / 2, to = s.width - one / 2, at = math.min(to, from + one * walked * trainers);
    double x(double v) => ar ? s.width - v : v;
    final p = Paint()..strokeCap = StrokeCap.round;
    c.drawLine(Offset(x(from), y), Offset(x(to), y), p..color = Look.ink..strokeWidth = 9);
    c.drawLine(Offset(x(from), y), Offset(x(to), y), p..color = const Color(0xFFD9BC85)..strokeWidth = 5);
    if (walked > 0) c.drawLine(Offset(x(from), y), Offset(x(at), y), p..color = Look.gold..strokeWidth = 5);
  }

  @override
  bool shouldRepaint(_Road old) => old.walked != walked || old.ar != ar;
}

/// What a trainer brings besides gold: his frame, his picture, or the picture in the frame.
class TrainerPrize extends StatelessWidget {
  const TrainerPrize(this.n, {super.key, this.size = 30});

  final int n;
  final double size;

  @override
  Widget build(BuildContext context) {
    final f = trainerFrame(n), face = trainerFace(n);
    if (face == 0) return f == null ? const SizedBox() : Pic('fr_${frameNames[f]}', width: size, height: size);
    return SizedBox.square(dimension: size, child: Center(child: Avatar(hero: 0, outfit: 0, face: face, frame: f ?? 0, size: size * (f == null ? 0.92 : 0.66))));
  }
}

class _Stop extends StatelessWidget {
  const _Stop(this.n, {required this.chosen, required this.goal, required this.onTap});

  final int n;
  final bool chosen, goal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, done = app.profile.trainer, t = trainerRun(n, name: s.trainerName(n)), beaten = n <= done, next = n == done + 1;
    return Semantics(
      container: true,
      button: true,
      selected: chosen,
      label: s.trainerIs(n, t.name),
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          app.tap();
          onTap();
        },
        child: Column(children: [
          SizedBox(height: 34, child: Center(child: goal && !beaten ? PopIn(from: 0.4, child: TrainerPrize(n, size: 40)) : TrainerPrize(n))),
          SizedBox(
            height: 52,
            child: Center(
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                Container(
                  width: chosen ? 52 : 44,
                  height: chosen ? 52 : 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: beaten || next ? const Color(0xFFFFF4DC) : const Color(0xFFD9BC85), boxShadow: [if (chosen) const BoxShadow(color: Look.ink, spreadRadius: 2.5), if (chosen) BoxShadow(color: Look.red[1], spreadRadius: 1)]),
                  child: Opacity(opacity: beaten || next ? 1 : 0.5, child: Avatar.of(t, size: chosen ? 48 : 40)),
                ),
                if (beaten)
                  PositionedDirectional(
                    end: -5,
                    bottom: -3,
                    child: Container(
                      width: 21,
                      height: 21,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: Look.green[1], shape: BoxShape.circle, border: Border.all(color: Look.ink, width: 2)),
                      child: const SignIcon(Sign.check, size: 11),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 3),
          Words('$n', size: chosen ? 20 : 17, big: true, color: beaten || next ? Look.ink : Look.brown),
        ]),
      ),
    );
  }
}

/// The one he looks at.
class _Chosen extends StatelessWidget {
  const _Chosen(this.n);

  final int n;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, done = app.profile.trainer, t = trainerRun(n, name: s.trainerName(n)), beaten = n <= done, next = n == done + 1;
    ArtScope.of(context).need(Art.fight(t.hero, t.outfit)).ignore();
    return Slab(
      height: 116,
      colors: next ? Slab.gold : const [Color(0xFFFFF9EA), Color(0xFFFFF9EA)],
      pad: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        PopIn(key: ValueKey(n), from: 0.8, child: Avatar.of(t, size: 70)),
        const SizedBox(width: 15),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Words(s.trainerIs(n, t.name), size: 25, big: true)),
            FittedBox(fit: BoxFit.scaleDown, child: Words(s.trainerTask(trainerScore(n)), size: 16, weight: 700)),
            FittedBox(fit: BoxFit.scaleDown, child: Words(s.headDouble, size: 14.5, weight: 600, color: Look.brown)),
          ]),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 176,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (beaten)
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [const SignIcon(Sign.check, size: 19, color: Color(0xFF8CC63F)), const SizedBox(width: 7), Words(s.trainerBeaten, size: 17, weight: 700, color: Look.green[2])])
            else
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [GoldText(trainerGold(n), size: 21, plus: true), if (trainerFrame(n) != null || trainerFace(n) > 0) ...[const SizedBox(width: 10), TrainerPrize(n, size: 36)]]),
            const SizedBox(height: 6),
            if (beaten || next)
              Chunky(height: 52, width: double.infinity, colors: next ? Look.red : Look.amber, pulse: next, onTap: () => app.playDuel(step: n), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(next ? s.play : s.playAgain, size: next ? 26 : 21)))
            else
              LockLine(s.trainerFirst(done + 1), height: 48),
          ]),
        ),
      ]),
    );
  }
}
