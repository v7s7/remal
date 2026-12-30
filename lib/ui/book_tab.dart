import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import '../core/book.dart';
import '../game/art.dart';
import 'figures.dart' show FoePic;
import 'kit.dart';

/// One enemy on a painting of his world, big.
class BookLook extends StatelessWidget {
  const BookLook(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).profile, w = book.indexWhere((l) => l.contains(id)), d = enemies[id]!;
    return Stack(fit: StackFit.expand, children: [
      Pic(Art.painting(w), fit: BoxFit.cover, align: const Alignment(0.2, 1)),
      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00FFF4DC), Color(0x66FFF4DC)]))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
        child: Align(
          alignment: Alignment(0, d.flies ? -0.1 : 0.8),
          child: PopIn(
            key: ValueKey(id),
            from: 0.85,
            child: SizedBox(
              width: isGiant(id) ? 200 : (d.w * 1.7).clamp(90, 170),
              height: isGiant(id) ? 230 : (d.h * 1.7).clamp(90, 190),
              child: FoePic(id, secret: !p.met(id)),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Everybody he can meet: a row for each world. Below it, how many of the
/// chosen one he has beaten, and the next prize.
class BookTab extends StatelessWidget {
  const BookTab({super.key, required this.chosen, required this.onChoose, required this.onTake});

  final String chosen;
  final void Function(String) onChoose;
  final VoidCallback onTake;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Rows(
            count: book.length,
            at: book.indexWhere((l) => l.contains(chosen)),
            row: (w) => Row(children: [
              for (var i = 0; i < 8; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(child: i < book[w].length ? _Face(book[w][i], chosen: chosen == book[w][i], onTap: () => onChoose(book[w][i])) : const SizedBox()),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 9),
        _Page(chosen, onTake: onTake),
      ]);
}

/// One enemy on a small card. The giants and the bosses are larger and stand on gold, like their levels on the map.
class _Face extends StatelessWidget {
  const _Face(this.id, {required this.chosen, required this.onTap});

  final String id;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, met = p.met(id), n = p.bookStep(id), big = isGiant(id);
    return Semantics(
      button: true,
      selected: chosen,
      label: met ? app.s.enemyName(id) : app.s.unknown,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          app.tap();
          onTap();
        },
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: met ? (big ? const [Color(0xFFFFE2A0), Color(0xFFE8A544)] : const [Color(0xFFFFF9E8), Color(0xFFE6CFA0)]) : (big ? const [Color(0xFFCFA766), Color(0xFFB08444)] : const [Color(0xFFD3BD93), Color(0xFFBCA379)])),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: chosen ? Look.red[1] : Look.ink, width: chosen ? 3.4 : 2),
            boxShadow: [if (chosen) const BoxShadow(color: Color(0xAAFFC94A), blurRadius: 7, spreadRadius: 1)],
          ),
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: Padding(padding: big ? const EdgeInsets.fromLTRB(3, 3, 3, 13) : const EdgeInsets.fromLTRB(9, 9, 9, 16), child: FoePic(id, secret: !met))),
            Positioned(
              left: 0,
              right: 0,
              bottom: 1,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, textDirection: TextDirection.ltr, children: [for (var i = 0; i < 3; i++) StarMark(i < n, size: 15)]),
            ),
            if (p.bookReady(id))
              PositionedDirectional(
                top: -5,
                end: -5,
                child: Container(
                  width: 21,
                  height: 21,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Look.red[1], shape: BoxShape.circle, border: Border.all(color: Look.ink, width: 1.8)),
                  child: Text('!', style: lalezar(15, color: Look.cream).copyWith(height: 1)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// How heavy an enemy is: one, two or three weights in a row.
class WeightSign extends StatelessWidget {
  const WeightSign(this.weight, {super.key});

  final Weight weight;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < 3; i++)
          Container(
            width: 7,
            height: 8.0 + 4 * i,
            margin: const EdgeInsetsDirectional.only(end: 2),
            decoration: BoxDecoration(color: i <= weight.index ? Look.gold : const Color(0x333A1D0E), borderRadius: BorderRadius.circular(2.5), border: Border.all(color: Look.ink, width: 1.4)),
          ),
      ]);
}

/// What he knows about one enemy, and the next prize for beating it.
class _Page extends StatelessWidget {
  const _Page(this.id, {required this.onTake});

  final String id;
  final VoidCallback onTake;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, met = p.met(id), n = p.bookStep(id), done = n >= 3, beaten = p.beaten(id), goal = bookGoals(id)[done ? 2 : n];
    return Container(
      height: 112,
      padding: const EdgeInsets.fromLTRB(12, 7, 10, 7),
      decoration: BoxDecoration(color: const Color(0x2E93522A), borderRadius: BorderRadius.circular(13)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(children: [
                Words(met ? s.enemyName(id) : s.unknown, size: 22, big: true),
                if (met) ...[const SizedBox(width: 12), WeightSign(enemies[id]!.weight), const SizedBox(width: 6), Words('${s.weightName(enemies[id]!.weight)} · ${s.weightText(enemies[id]!.weight)}', size: 14.5, weight: 700, color: Look.brown)],
              ]),
            ),
            FittedBox(fit: BoxFit.scaleDown, child: Words(met ? s.enemyTip(id) : s.meetIn(id, firstMet(id)), size: 15, weight: 600, color: Look.brown)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: InkBar(value: done ? 1 : beaten / goal, height: 15, colors: done || beaten >= goal ? Look.green : Look.amber, fromRight: s.ar)),
              const SizedBox(width: 10),
              InkWords(done ? '$beaten' : '${math.min(beaten, goal)}/$goal', size: 17),
            ]),
          ]),
        ),
        const SizedBox(width: 14),
        SizedBox(
          width: 158,
          child: done
              ? Center(child: Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < 3; i++) const StarMark(true, size: 34)]))
              : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (!p.bookReady(id)) Padding(padding: const EdgeInsets.only(bottom: 4), child: Words(s.beatMore(goal - beaten), size: 14, weight: 600, lines: 1)),
                  Chunky(
                    height: 54,
                    width: double.infinity,
                    colors: Look.green,
                    quiet: true,
                    pulse: p.bookReady(id),
                    onTap: p.bookReady(id) ? onTake : null,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(children: [if (p.bookReady(id)) ...[InkWords(s.claim, size: 20), const SizedBox(width: 9)], GoldText(bookGold(id, n), size: 21, plus: true)]),
                    ),
                  ),
                ]),
        ),
      ]),
    );
  }
}
