import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/strings.dart';
import '../core/balance.dart';
import '../core/gear.dart';
import '../core/profile.dart';
import '../core/sim.dart';
import 'kit.dart';

/// What he brings into a run, as the numbers the player reads. They come from
/// the rules of the run itself ([Loadout]), so a screen can never promise
/// something else than he gets.
enum Stat { damage, speed, head, gold, xp, calm }

extension StatOf on Loadout {
  /// Damage is shown ten times as large: a new player starts at 10, and one
  /// weapon level is worth a whole number.
  double stat(Stat s) => switch (s) {
        Stat.damage => damage * weapons[arm].pellets * 10,
        Stat.speed => fireRate(),
        Stat.head => headMul(),
        Stat.gold => goldMul() - 1,
        Stat.xp => worn.xp,
        Stat.calm => worn.calm,
      };
}

String statName(S s, Stat stat) => switch (stat) {
      Stat.damage => s.damage,
      Stat.speed => s.speed,
      Stat.head => s.headStat,
      Stat.gold => s.goldStat,
      Stat.xp => s.xpStat,
      Stat.calm => s.calmStat,
    };

String statText(S s, Stat stat, double v) => switch (stat) {
      Stat.damage => '${v.round()}',
      Stat.speed => v.toStringAsFixed(1),
      Stat.head => '×${v.toStringAsFixed(1)}',
      Stat.gold || Stat.xp => '+${(v * 100).round()}%',
      Stat.calm => '−${(v * 100).round()}%',
    };

/// What one more level adds, for the button that buys it: "+4", "+0.1".
String gainText(S s, Stat stat, double now, double then) => switch (stat) {
      Stat.damage => '+${then.round() - now.round()}',
      Stat.speed => '+${(double.parse(then.toStringAsFixed(1)) - double.parse(now.toStringAsFixed(1))).toStringAsFixed(1)}',
      _ => '+${((then - now) * 100).round()}%',
    };

/// The hero as he is now, with one thing changed: another weapon or hero, a
/// piece of gear worn, or a piece one step better.
Loadout loadoutWith(Profile p, {int? arm, int? hero, int? wear, int? improve}) {
  final now = p.loadout(p.era);
  var worn = now.worn;
  if (wear != null) worn = Worn.of(p.gearStep, {...p.wears, gear[wear].slot: wear}.values);
  if (improve != null) worn = Worn.of([for (final (i, s) in p.gearStep.indexed) i == improve ? s + 1 : s], p.wears.values);
  return now.wearing(arm: arm ?? now.arm, hero: hero ?? now.hero, outfit: now.outfit).having(worn: worn);
}

/// A number, and what it becomes when the choice on the screen would change
/// it: "42 › 48", green when that is better and red when it is worse.
class Change extends StatelessWidget {
  const Change(this.stat, this.now, this.then, {super.key, this.size = 15.5});

  final Stat stat;
  final Loadout now;
  final Loadout? then;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, next = then;
    var a = statText(s, stat, now.stat(stat));
    var b = next == null ? a : statText(s, stat, next.stat(stat));
    // a small step in speed needs one more digit to be seen
    if (a == b && next != null && stat == Stat.speed && (next.stat(stat) - now.stat(stat)).abs() >= 0.005) {
      a = now.stat(stat).toStringAsFixed(2);
      b = next.stat(stat).toStringAsFixed(2);
    }
    Widget number(String t, Color c) => Text(t, textDirection: TextDirection.ltr, style: lalezar(size, color: c));
    if (a == b) return number(a, Look.ink);
    final better = next!.stat(stat) > now.stat(stat);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      number(a, Look.ink),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: SignIcon(s.ar ? Sign.back : Sign.next, size: size * 0.66, color: Look.brown)),
      number(b, better ? Look.green[2] : Look.red[1]),
    ]);
  }
}

/// Everything he has, added up: six numbers under his picture. [then] is the
/// same hero with what the player is looking at.
class Totals extends StatelessWidget {
  const Totals({super.key, required this.now, this.then});

  final Loadout now;
  final Loadout? then;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget cell(Stat stat) => Expanded(
          child: SizedBox(
            height: 21,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Words(statName(s, stat), size: 12.5, weight: 600, color: Look.brown),
                const SizedBox(width: 5),
                Change(stat, now, then, size: 16),
              ]),
            ),
          ),
        );
    return Semantics(
      container: true,
      label: s.strength,
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 4, 9, 4),
        decoration: BoxDecoration(color: const Color(0x2E93522A), borderRadius: BorderRadius.circular(11)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final row in const [(Stat.damage, Stat.speed), (Stat.head, Stat.gold), (Stat.xp, Stat.calm)]) Row(children: [cell(row.$1), const SizedBox(width: 8), cell(row.$2)]),
        ]),
      ),
    );
  }
}
