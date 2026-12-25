import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import '../core/gear.dart';
import 'kit.dart';
import 'level_map.dart';

String gearPic(int id) => 'ic_gear$id';

/// Behind a piece of gear: white, green, blue, purple and gold as it improves.
const gearColors = [
  [Color(0xFFFFF9E8), Color(0xFFE6CFA0)],
  [Color(0xFFDDF0B4), Color(0xFF8FBF4E)],
  [Color(0xFFC9ECF2), Color(0xFF58A9C4)],
  [Color(0xFFE6D3F2), Color(0xFFA67BC4)],
  [Color(0xFFFFEFA8), Color(0xFFF2A32B)],
];

/// One piece in its frame, or the shadow of one he does not have yet.
class GearTile extends StatelessWidget {
  const GearTile(this.id, {super.key, required this.step, this.chosen = false, this.worn = false, this.fresh = false, this.up = false, this.onTap, this.label});

  final int id, step;
  final bool chosen, worn, fresh, up;
  final VoidCallback? onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final own = step > 0;
    Widget dot(Widget child, Color color) => Container(
          width: 21,
          height: 21,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Look.ink, width: 1.8)),
          child: child,
        );
    final tile = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: own ? gearColors[gearTier(step)] : const [Color(0xFFD3BD93), Color(0xFFBCA379)]),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: chosen ? Look.red[1] : Look.ink, width: chosen ? 3.4 : 2),
        boxShadow: [if (chosen) const BoxShadow(color: Color(0xAAFFC94A), blurRadius: 7, spreadRadius: 1)],
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: Padding(padding: const EdgeInsets.all(5), child: Pic(gearPic(id), tint: own ? null : const Color(0xE07A5A38)))),
        if (own) PositionedDirectional(start: 4, bottom: 0, child: InkWords('$step', size: 15)),
        if (!own) const Positioned.fill(child: Center(child: SignIcon(Sign.lock, size: 20))),
        if (worn) PositionedDirectional(top: -5, end: -5, child: dot(const SignIcon(Sign.check, size: 11), Look.green[1])),
        if (fresh)
          PositionedDirectional(top: -5, end: -5, child: dot(Text('!', style: lalezar(15, color: Look.cream).copyWith(height: 1)), Look.red[1]))
        else if (up)
          PositionedDirectional(bottom: -4, end: -4, child: dot(const CustomPaint(size: Size(10, 10), painter: _UpPainter()), Look.green[1])),
      ]),
    );
    if (onTap == null) return tile;
    return Semantics(
      button: true,
      selected: chosen,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          AppScope.of(context).tap();
          onTap!();
        },
        child: tile,
      ),
    );
  }
}

/// An arrow that points up: this can be improved now.
class _UpPainter extends CustomPainter {
  const _UpPainter();

  @override
  void paint(Canvas c, Size s) {
    final p = Path()
      ..moveTo(s.width / 2, 0)
      ..lineTo(s.width, s.height * 0.55)
      ..lineTo(s.width * 0.68, s.height * 0.55)
      ..lineTo(s.width * 0.68, s.height)
      ..lineTo(s.width * 0.32, s.height)
      ..lineTo(s.width * 0.32, s.height * 0.55)
      ..lineTo(0, s.height * 0.55)
      ..close();
    c.drawPath(p, Paint()..color = Look.cream);
  }

  @override
  bool shouldRepaint(_UpPainter old) => false;
}

/// The six places around the hero.
class GearSlots extends StatelessWidget {
  const GearSlots({super.key, required this.chosen, required this.onTap});

  final int chosen;
  final void Function(int) onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile;
    Widget slot(Slot s) {
      final id = p.wears[s];
      return SizedBox(
        width: 50,
        height: 50,
        child: id == null
            ? Container(
                decoration: BoxDecoration(color: const Color(0x99FFF4DC), borderRadius: BorderRadius.circular(12), border: Border.all(color: Look.ink, width: 2)),
                padding: const EdgeInsets.all(8),
                child: Pic(gearPic(s.index), tint: const Color(0xCC8A6440)),
              )
            : GearTile(id, step: p.gearStep[id], chosen: chosen == id, up: p.canImprove(id), label: app.s.gearName(id), onTap: () => onTap(id)),
      );
    }

    Widget side(List<Slot> list) => Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (final s in list) slot(s)]);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        side(const [Slot.glass, Slot.vest, Slot.boots]),
        side(const [Slot.quiver, Slot.guard, Slot.skin]),
      ]),
    );
  }
}

/// Every piece there is: a row for each set. Below it, what the chosen one
/// gives, what it costs to improve, or where to get it.
class GearTab extends StatelessWidget {
  const GearTab({super.key, required this.chosen, required this.onChoose, required this.onImprove, required this.onLevel});

  final int chosen;
  final void Function(int) onChoose;
  final VoidCallback onImprove;

  /// Goes to the level that brings the piece.
  final void Function(int) onLevel;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: Rows(
          count: eras.length,
          at: gear[chosen].world,
          row: (w) => Row(children: [
            SizedBox(
              // wide enough for the longest name, so all of them are one size
              width: 108,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: Words(s.setName(w), size: 16, big: true))),
                const SizedBox(height: 2),
                Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [
                  Pic(stuffPic(w), width: 25, height: 25),
                  const SizedBox(width: 4),
                  Text('${p.stuff[w]}', style: rubik(16, weight: 700, color: Look.brown)),
                ]),
              ]),
            ),
            for (var i = w * 6; i < w * 6 + 6; i++) ...[
              if (i > w * 6) const SizedBox(width: 7),
              Expanded(
                child: GearTile(
                  i,
                  step: p.gearStep[i],
                  chosen: chosen == i,
                  worn: p.wearing(i),
                  fresh: p.newGear.contains(i) && !p.wearing(i),
                  up: p.wearing(i) && p.canImprove(i),
                  label: s.gearName(i),
                  onTap: () => onChoose(i),
                ),
              ),
            ],
          ]),
        ),
      ),
      const SizedBox(height: 9),
      _Chosen(chosen, onImprove: onImprove, onLevel: onLevel),
    ]);
  }
}

class _Chosen extends StatelessWidget {
  const _Chosen(this.id, {required this.onImprove, required this.onLevel});

  final int id;
  final VoidCallback onImprove;
  final void Function(int) onLevel;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, g = gear[id], step = p.gearStep[id], own = step > 0, worn = [for (final i in p.wears.values) if (gear[i].world == g.world) i].length;
    final now = s.gearText(g.slot, g.power(own ? step : 1));
    final (cost, stuff) = gearCost(g, step);
    // compared with what he wears in the same place
    final on = p.wears[g.slot], better = own && on != null && on != id ? g.power(step) - gear[on].power(p.gearStep[on]) : 0.0;
    return Container(
      height: 112,
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      decoration: BoxDecoration(color: const Color(0x2E93522A), borderRadius: BorderRadius.circular(13)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Row(children: [
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Words(s.gearName(id), size: 22, big: true))),
              if (own) ...[const SizedBox(width: 9), Words(s.step(step), size: 14, weight: 600, color: Look.brown)],
            ]),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(children: [
                Words(now, size: 16.5, weight: 700),
                if (own && !p.gearMaxed(id)) ...[
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 7), child: SignIcon(s.ar ? Sign.back : Sign.next, size: 13)),
                  Text('${(g.power(step + 1) * 100).round()}%', textDirection: TextDirection.ltr, style: rubik(16.5, weight: 700, color: Look.green[2])),
                ],
                if (better.abs() >= 0.005) ...[
                  const SizedBox(width: 10),
                  Text('(${better > 0 ? '+' : '−'}${(better.abs() * 100).round()}%)', textDirection: TextDirection.ltr, style: rubik(15, weight: 700, color: better > 0 ? Look.green[2] : Look.red[1])),
                ],
              ]),
            ),
            if (g.slot == Slot.vest) FittedBox(fit: BoxFit.scaleDown, child: Words(s.vestExtra, size: 13, weight: 600, color: step >= vestWind ? Look.green[2] : Look.brown)),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(children: [
                for (final n in const [2, 4, 6]) ...[
                  if (n > 2) const SizedBox(width: 12),
                  Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: worn >= n ? Look.green[1] : const Color(0xFFC4AB7E), border: Border.all(color: Look.ink, width: 1.4))),
                  const SizedBox(width: 5),
                  Words(s.setText(n), size: 14, weight: 600, color: worn >= n ? Look.green[2] : Look.brown),
                ],
              ]),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 158,
          child: !own
              ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Words(s.gearWhere(g.from), size: 13.5, weight: 600, lines: 2, align: TextAlign.center),
                  const SizedBox(height: 5),
                  Chunky(height: 44, width: double.infinity, colors: Look.amber, onTap: () => onLevel(g.from), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.showLevel, size: 18))),
                ])
              : p.gearMaxed(id)
                  ? Center(child: InkWords(s.max, size: 26, color: Look.gold))
                  : Chunky(
                      height: 84,
                      width: double.infinity,
                      quiet: true,
                      colors: Look.green,
                      pad: const EdgeInsets.symmetric(horizontal: 6),
                      onTap: p.canImprove(id) ? onImprove : null,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          InkWords(s.improve, size: 23),
                          const SizedBox(height: 2),
                          Row(textDirection: TextDirection.ltr, children: [
                            GoldText(cost, size: 19, color: p.gold >= cost ? Look.cream : const Color(0xFFFFB3A0)),
                            const SizedBox(width: 11),
                            Pic(stuffPic(g.world), width: 24, height: 24),
                            const SizedBox(width: 4),
                            InkWords('$stuff', size: 19, color: p.stuff[g.world] >= stuff ? Look.cream : const Color(0xFFFFB3A0)),
                          ]),
                        ]),
                      ),
                    ),
        ),
      ]),
    );
  }
}
