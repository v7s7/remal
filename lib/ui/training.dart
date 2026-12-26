import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import '../core/sim.dart';
import 'figures.dart';
import 'kit.dart';
import 'numbers.dart';
import 'pages.dart';

/// Stands beside a hero who has a falcon, a net or a dog: how far it is trained,
/// and the way to its window.
class TrainButton extends StatelessWidget {
  const TrainButton(this.hero, {super.key, required this.onTap});

  final int hero;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, h = helperOf(hero)!;
    return Stack(clipBehavior: Clip.none, children: [
      Chunky(
        width: 224,
        height: 56,
        colors: Look.amber,
        label: s.trainHelper(h),
        onTap: onTap,
        child: Row(children: [
          Pic(helperPic(h), width: 48, height: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.trainHelper(h), size: 18)),
              const SizedBox(height: 3),
              _Steps(p.trained[hero], size: 12),
            ]),
          ),
        ]),
      ),
      if (p.canTrain(hero))
        PositionedDirectional(
          top: -6,
          end: -6,
          child: Container(
            width: 23,
            height: 23,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Look.green[1], shape: BoxShape.circle, border: Border.all(color: Look.ink, width: 1.8)),
            child: const CustomPaint(size: Size(11, 11), painter: ArrowPainter()),
          ),
        ),
    ]);
  }
}

/// The five steps, those he has in gold.
class _Steps extends StatelessWidget {
  const _Steps(this.done, {required this.size});

  final int done;
  final double size;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < trainSteps; i++)
          Container(
            width: size * 1.7,
            height: size * 0.75,
            margin: EdgeInsetsDirectional.only(end: size * 0.35),
            decoration: BoxDecoration(color: i < done ? Look.gold : const Color(0x553A1D0E), borderRadius: BorderRadius.circular(size), border: Border.all(color: Look.ink, width: 1.5)),
          ),
      ]);
}

/// What his falcon, his net or his dog does by itself, the five things it can
/// learn, and what the next one costs. A hero who is not his yet can be looked at too.
class TrainWindow extends StatelessWidget {
  const TrainWindow(this.hero, {super.key, required this.onClose});

  final int hero;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, h = helperOf(hero)!, price = p.trainPrice(hero);
    final done = p.trained[hero];
    // one line for every step: what it learns there
    Widget line(Lesson l) {
      final has = l.step <= done, next = l.step == done + 1;
      return Container(
        height: 36,
        color: next ? const Color(0x55FFC94A) : null,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          SizedBox(
            width: 25,
            child: Center(child: has ? const SignIcon(Sign.check, size: 19, color: Color(0xFF6FA82C)) : Text('${l.step}', style: lalezar(20, color: next ? Look.ink : const Color(0x996B3A1C)))),
          ),
          const SizedBox(width: 9),
          SizedBox(width: 138, child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(s.lessonName(l), size: 17, weight: 700, color: has || next ? Look.ink : Look.brown))),
          const SizedBox(width: 8),
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(s.lessonText(l), size: 14.5, weight: 600, color: has || next ? Look.ink : Look.brown))),
        ]),
      );
    }

    return SmallWindow(
      width: 560,
      onClose: onClose,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          PopIn(key: ValueKey(p.trained[hero]), from: 0.8, child: Pic(helperPic(h), width: 92, height: 62)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Words(s.helperName(h), size: 26, big: true),
              Words(s.helperJob(h), size: 14.5, weight: 600, color: Look.brown, lines: 2),
            ]),
          ),
          Chunky(width: 44, height: 46, radius: 13, pad: EdgeInsets.zero, colors: Look.teal, label: s.close, onTap: onClose, child: const SignIcon(Sign.close, size: 19)),
        ]),
        const SizedBox(height: 11),
        Slab(child: Column(children: [for (final (i, l) in Lesson.of(h).indexed) ...[if (i > 0) const Seam(), line(l)]])),
        const SizedBox(height: 12),
        if (price == null)
          SizedBox(
            height: 50,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const SignIcon(Sign.check, size: 23, color: Color(0xFF8CC63F)), const SizedBox(width: 9), Words(s.fullyTrained, size: 19, weight: 700, color: Look.green[2])]),
          )
        else if (!p.ownsHero(hero))
          LockLine(s.unlockHeroFirst, height: 50)
        else
          PriceButton(price, height: 50, text: p.gold >= price ? s.trainNow : s.notEnough, label: s.trainHelper(h), onTap: () {
            if (!p.train(hero)) return;
            app.sfx.play('upgrade_weapon');
            app.buzz(2);
            app.changed();
          }),
        const SizedBox(height: 9),
        Words(s.trainNotThere, size: 13, weight: 600, color: Look.brown, align: TextAlign.center, lines: 2),
      ]),
    );
  }
}
