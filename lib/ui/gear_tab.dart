import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import '../core/gear.dart';
import 'kit.dart';
import 'level_map.dart';
import 'numbers.dart';
import 'pages.dart';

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
  const GearTile(this.id, {super.key, required this.step, this.empty = false, this.chosen = false, this.worn = false, this.fresh = false, this.up = false, this.onTap, this.label});

  final int id, step;

  /// A place on him with nothing on it.
  final bool empty;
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
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: own ? gearColors[gearTier(step)] : (empty ? const [Color(0xC8FFF4DC), Color(0xC8FFF4DC)] : const [Color(0xFFD3BD93), Color(0xFFBCA379)])),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: chosen ? Look.red[1] : Look.ink, width: chosen ? 3.4 : 2),
        boxShadow: [if (chosen) const BoxShadow(color: Color(0xAAFFC94A), blurRadius: 7, spreadRadius: 1)],
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: Padding(padding: const EdgeInsets.all(5), child: Pic(gearPic(id), tint: own ? null : const Color(0xE07A5A38)))),
        if (own) PositionedDirectional(start: 4, bottom: 0, child: InkWords('$step', size: 15)),
        if (!own && !empty) const Positioned.fill(child: Center(child: SignIcon(Sign.lock, size: 20))),
        if (worn) PositionedDirectional(top: -5, end: -5, child: dot(const SignIcon(Sign.check, size: 11), Look.green[1])),
        if (fresh)
          PositionedDirectional(top: -5, end: -5, child: dot(Text('!', style: lalezar(15, color: Look.cream).copyWith(height: 1)), Look.red[1]))
        else if (up)
          PositionedDirectional(bottom: -4, end: -4, child: dot(const CustomPaint(size: Size(10, 10), painter: ArrowPainter()), Look.green[1])),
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

/// The six places around the hero.
class GearSlots extends StatelessWidget {
  const GearSlots({super.key, required this.chosen, required this.onTap});

  final int chosen;
  final void Function(int) onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile;
    Widget slot(Slot s) {
      final id = p.wears[s], fresh = p.newGear.any((i) => gear[i].slot == s);
      // an empty place shows the first piece for it, and where that one is
      return SizedBox(
        width: 62,
        height: 62,
        child: GearTile(id ?? s.index, step: id == null ? 0 : p.gearStep[id], empty: id == null, chosen: gear[chosen].slot == s, fresh: fresh, up: id != null && p.canImprove(id), label: app.s.slotName(s), onTap: () => onTap(id ?? s.index)),
      );
    }

    Widget side(List<Slot> list) => Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (final s in list) slot(s)]);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        side(const [Slot.glass, Slot.vest, Slot.boots]),
        side(const [Slot.quiver, Slot.guard, Slot.skin]),
      ]),
    );
  }
}

/// The seven pieces for one place on him, one from each world. Below them what
/// the chosen one gives, and what it costs to improve or where to get it.
class GearTab extends StatelessWidget {
  const GearTab({super.key, required this.chosen, required this.totals, required this.action, required this.onChoose, required this.onImprove, required this.onApart, required this.onLevel});

  final int chosen;

  /// His six numbers, and the button that puts something on.
  final Widget totals, action;
  final void Function(int) onChoose;
  final VoidCallback onImprove, onApart;

  /// Goes to the level that brings the piece.
  final void Function(int) onLevel;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, g = gear[chosen], step = p.gearStep[chosen], own = step > 0, n = Slot.values.length;
    final (cost, stuff) = gearCost(g, step);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 28,
        child: Row(children: [
          Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: FittedBox(fit: BoxFit.scaleDown, child: Words(s.slotName(g.slot), size: 23, big: true)))),
          // what he has of the material of this set
          Pic(stuffPic(g.world), width: 25, height: 25),
          const SizedBox(width: 6),
          Words('${s.stuffName(g.world)}: ${p.stuff[g.world]}', size: 16, weight: 700, color: Look.brown),
        ]),
      ),
      const SizedBox(height: 7),
      Expanded(
        flex: 10,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var w = 0; w < eras.length; w++) ...[
            if (w > 0) const SizedBox(width: 9),
            Expanded(
              child: Builder(builder: (context) {
                final i = w * n + g.slot.index;
                return GearTile(
                  i,
                  step: p.gearStep[i],
                  chosen: chosen == i,
                  worn: p.wearing(i),
                  fresh: p.newGear.contains(i) && !p.wearing(i),
                  up: p.wearing(i) && p.canImprove(i),
                  label: s.gearName(i),
                  onTap: () => onChoose(i),
                );
              }),
            ),
          ],
        ]),
      ),
      const SizedBox(height: 11),
      Expanded(flex: 15, child: _Chosen(chosen, onApart: onApart)),
      const SizedBox(height: 9),
      totals,
      const SizedBox(height: 11),
      Row(children: [
        Expanded(flex: 5, child: action),
        const SizedBox(width: 12),
        Expanded(
          flex: 6,
          child: !own
              ? Chunky(height: 54, width: double.infinity, colors: Look.amber, onTap: () => onLevel(g.from), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.showLevel, size: 22)))
              : p.gearMaxed(chosen)
                  ? SizedBox(height: 54, child: Center(child: InkWords(s.max, size: 26, color: Look.gold)))
                  : Chunky(
                      height: 54,
                      width: double.infinity,
                      quiet: true,
                      colors: Look.green,
                      onTap: p.canImprove(chosen) ? onImprove : null,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(children: [
                          InkWords(s.improve, size: 23),
                          const SizedBox(width: 13),
                          GoldText(cost, size: 20, color: p.gold >= cost ? Look.cream : const Color(0xFFFFB3A0)),
                          const SizedBox(width: 11),
                          Pic(stuffPic(g.world), width: 25, height: 25),
                          const SizedBox(width: 4),
                          InkWords('$stuff', size: 20, color: p.stuff[g.world] >= stuff ? Look.cream : const Color(0xFFFFB3A0)),
                        ]),
                      ),
                    ),
        ),
      ]),
    ]);
  }
}

/// What the chosen piece gives now and one step further.
class _Chosen extends StatelessWidget {
  const _Chosen(this.id, {required this.onApart});

  final int id;
  final VoidCallback onApart;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, g = gear[id], step = p.gearStep[id], own = step > 0, worn = [for (final i in p.wears.values) if (gear[i].world == g.world) i].length;
    // compared with what he wears in the same place
    final on = p.wears[g.slot], better = own && on != null && on != id ? g.power(step) - gear[on].power(p.gearStep[on]) : 0.0;
    return Slab(
      pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      child: Row(children: [
        AspectRatio(aspectRatio: 0.9, child: Pic(gearPic(id), tint: own ? null : const Color(0xCC7A5A38))),
        const SizedBox(width: 14),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Words(s.gearName(id), size: 23, big: true), if (own) ...[const SizedBox(width: 11), Words(s.stepOf(step, gearSteps), size: 15, weight: 600, color: Look.brown)]]),
              if (!own)
                Words(s.gearWhere(g.from), size: 16, weight: 700, color: Look.brown)
              else
                Row(children: [
                  Words(s.gearText(g.slot, g.power(step)), size: 18, weight: 700),
                  if (!p.gearMaxed(id)) ...[
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: SignIcon(s.ar ? Sign.back : Sign.next, size: 14)),
                    Text('${(g.power(step + 1) * 100).round()}%', textDirection: TextDirection.ltr, style: rubik(18, weight: 700, color: Look.green[2])),
                  ],
                  if (better.abs() >= 0.005) ...[
                    const SizedBox(width: 11),
                    Text('(${better > 0 ? '+' : '−'}${(better.abs() * 100).round()}%)', textDirection: TextDirection.ltr, style: rubik(16, weight: 700, color: better > 0 ? Look.green[2] : Look.red[1])),
                  ],
                ]),
              if (g.slot == Slot.vest) Words(s.vestExtra, size: 13.5, weight: 600, color: step >= vestWind ? Look.green[2] : Look.brown),
            ]),
              ),
            ),
            const SizedBox(height: 3),
            // the whole set: how much of it he wears, and what the next pieces bring
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(children: [
                Words('${s.setName(g.world)} $worn/6', size: 15, weight: 700, color: worn >= 2 ? Look.green[2] : Look.brown),
                const SizedBox(width: 12),
                Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: worn >= 6 ? Look.green[1] : const Color(0xFFC4AB7E), border: Border.all(color: Look.ink, width: 1.4))),
                const SizedBox(width: 6),
                Words(s.setText(worn >= 4 ? 6 : (worn >= 2 ? 4 : 2)), size: 15, weight: 600, color: worn >= 6 ? Look.green[2] : Look.brown),
              ]),
            ),
          ]),
        ),
        if (p.canTakeApart(id)) ...[
          const SizedBox(width: 10),
          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Chunky(
              width: 96,
              height: 40,
              radius: 12,
              pad: const EdgeInsets.symmetric(horizontal: 8),
              colors: Look.teal,
              onTap: onApart,
              child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.apart, size: 17)),
            ),
            const SizedBox(height: 4),
            GoldText(gearSpent(g, step).$1, size: 16, plus: true),
          ]),
        ],
      ]),
    );
  }
}

/// Taking the upgrades of a piece apart: what comes back, what is used up and what stays, before he does it.
class ApartWindow extends StatelessWidget {
  const ApartWindow(this.id, {super.key, required this.onClose, required this.onApart});

  final int id;
  final VoidCallback onClose, onApart;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, g = gear[id];
    final (gold, stuff) = gearSpent(g, p.gearStep[id]);
    Widget line(Widget sign, String text, Widget? end) => Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            SizedBox(width: 26, child: Center(child: sign)),
            const SizedBox(width: 10),
            Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(text, size: 17, weight: 700))),
            if (end != null) ...[const SizedBox(width: 10), end],
          ]),
        );
    return SmallWindow(
      width: 500,
      onClose: onClose,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          SizedBox(width: 62, height: 62, child: GearTile(id, step: p.gearStep[id])),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Words(s.apart, size: 26, big: true),
              Words('${s.gearName(id)} · ${s.stepOf(p.gearStep[id], gearSteps)}', size: 15.5, weight: 600, color: Look.brown),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Slab(
          child: Column(children: [
            line(const SignIcon(Sign.check, size: 19, color: Color(0xFF6FA82C)), s.apartGold, GoldText(gold, size: 21, plus: true)),
            const Seam(),
            line(SignIcon(Sign.close, size: 16, color: Look.red[1]), s.apartStuff(g.world), Row(children: [Pic(stuffPic(g.world), width: 25, height: 25), const SizedBox(width: 5), InkWords('$stuff', size: 19)])),
            const Seam(),
            line(const SignIcon(Sign.check, size: 19, color: Color(0xFF6FA82C)), s.apartKeeps, null),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: Chunky(height: 52, width: double.infinity, colors: Look.teal, onTap: onClose, child: InkWords(s.keepSo, size: 21))),
          const SizedBox(width: 12),
          Expanded(child: Chunky(height: 52, width: double.infinity, colors: Look.amber, quiet: true, onTap: onApart, child: InkWords(s.apart, size: 21))),
        ]),
      ]),
    );
  }
}
