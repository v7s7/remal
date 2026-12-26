import 'dart:math' as math;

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
        // everything that leaves the weapon with one pull of the trigger
        Stat.damage => damage * weaponShots(arm) * 10,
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

/// Thousands with commas, and a million and more in few signs.
String _whole(double v) => v < 1000000 ? thousands(v.round()) : brief(v.round());

String statText(S s, Stat stat, double v) => switch (stat) {
      Stat.damage => _whole(v),
      Stat.speed => v.toStringAsFixed(1),
      Stat.head => '×${v.toStringAsFixed(1)}',
      Stat.gold || Stat.xp => '+${_whole(v * 100)}%',
      Stat.calm => '−${(v * 100).round()}%',
    };

/// How many arrows or bullets fly now and with one more step of Twin Shot, on the card of that power: "2 › 4".
class ShotsChange extends StatelessWidget {
  const ShotsChange(this.now, this.then, {super.key, this.size = 30});

  final int now, then;
  final double size;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$now', textDirection: TextDirection.ltr, style: lalezar(size, color: Look.ink)),
        Padding(padding: EdgeInsets.symmetric(horizontal: size * 0.32), child: SignIcon(AppScope.of(context).s.ar ? Sign.back : Sign.next, size: size * 0.6, color: Look.brown)),
        Text('$then', textDirection: TextDirection.ltr, style: lalezar(size * 1.14, color: Look.green[2])),
      ]);
}

/// The hero as he is now, with one thing changed: another weapon or hero, a
/// piece of gear worn, or a piece one step better. [train]: his falcon, net or
/// dog one step further.
Loadout loadoutWith(Profile p, {int? arm, int? hero, int? wear, int? improve, bool train = false}) {
  final now = p.loadout(p.era);
  var worn = now.worn;
  if (wear != null) worn = Worn.of(p.gearStep, {...p.wears, gear[wear].slot: wear}.values);
  if (improve != null) worn = Worn.of([for (final (i, s) in p.gearStep.indexed) i == improve ? s + 1 : s], p.wears.values);
  final who = hero ?? now.hero;
  return now.wearing(arm: arm ?? now.arm, hero: who, outfit: now.outfit).having(worn: worn, trained: !train ? null : [for (final (i, n) in p.trained.indexed) i == who ? n + 1 : n]);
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
    if (a == b) {
      // from a million on a step is too small for the three digits of the number: then it stands beside it
      final more = next == null || stat != Stat.damage && stat != Stat.gold ? 0 : ((next.stat(stat) - now.stat(stat)) * (stat == Stat.gold ? 100 : 1)).round();
      if (more <= 0) return number(a, Look.ink);
      return Row(mainAxisSize: MainAxisSize.min, children: [number(a, Look.ink), const SizedBox(width: 7), number('+${_whole(more.toDouble())}${stat == Stat.gold ? '%' : ''}', Look.green[2])]);
    }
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

// ---- damage and speed of a weapon, as two lines ----

/// The most damage or speed that any weapon would have in his hands: the end of
/// the bars.
double _most(Profile p, Stat stat) => [for (final w in weapons) loadoutWith(p, arm: w.id).stat(stat)].reduce(math.max);

/// How far a weapon is from the one in his hand, in the digits he reads: "+12",
/// "−0.3", or null when it is the same.
(String, bool better)? _apart(Stat stat, double now, double then) {
  final digits = stat == Stat.speed ? 1 : 0, by = double.parse(then.toStringAsFixed(digits)) - double.parse(now.toStringAsFixed(digits));
  return by.abs() < 0.05 ? null : ('${by > 0 ? '+' : '−'}${digits > 0 ? by.abs().toStringAsFixed(digits) : _whole(by.abs())}', by > 0);
}

/// What a weapon does, in the two numbers that count: damage and speed, each as a
/// bar with its points. The mark on the bar is the weapon in his hand. What he
/// would win is green with an arrow up, what he would lose is red with an arrow
/// down. [small]: for a card in the shop.
class StatLines extends StatelessWidget {
  const StatLines(this.arm, {super.key, this.small = false});

  final int arm;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).profile, now = loadoutWith(p), then = loadoutWith(p, arm: arm);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (final stat in const [Stat.damage, Stat.speed]) ...[
        if (stat == Stat.speed) SizedBox(height: small ? 3 : 6),
        small ? _SmallLine(stat, now.stat(stat), then.stat(stat), _most(p, stat)) : _BigLine(stat, now.stat(stat), then.stat(stat), _most(p, stat), shots: weaponShots(arm), mine: arm == p.arm),
      ],
    ]);
  }
}

class _BigLine extends StatelessWidget {
  const _BigLine(this.stat, this.now, this.then, this.most, {required this.shots, required this.mine});

  final Stat stat;
  final double now, then, most;
  final int shots;

  /// This is the weapon in his hand: nothing to compare.
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, apart = _apart(stat, now, then), color = apart == null ? Look.ink : (apart.$2 ? Look.green[2] : Look.red[1]);
    return Semantics(
      container: true,
      label: '${statName(s, stat)} ${statText(s, stat, then)}${apart == null ? '' : ' (${apart.$1})'}',
      excludeSemantics: true,
      child: SizedBox(
        height: 49,
        child: Row(children: [
          Pic(stat == Stat.damage ? 'ic_crit' : 'ic_rate', width: 45, height: 45),
          const SizedBox(width: 9),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Words(statName(s, stat), size: 20, big: true),
                const SizedBox(width: 7),
                // several balls at once: how many, and what each of them does
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: stat == Stat.speed
                          ? Words(s.everySecond, size: 13.5, weight: 600, color: Look.brown)
                          : shots > 1
                              ? Text('$shots × ${_whole(then / shots)}', textDirection: TextDirection.ltr, style: rubik(15, weight: 700, color: Look.brown))
                              : const SizedBox(),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                if (apart != null) ...[
                  CustomPaint(size: const Size(12, 14), painter: ArrowPainter(up: apart.$2, color: color)),
                  const SizedBox(width: 4),
                  Text(apart.$1, textDirection: TextDirection.ltr, style: lalezar(19, color: color)),
                  const SizedBox(width: 5),
                  Words(s.thanYours, size: 13, weight: 600, color: Look.brown),
                ] else if (!mine)
                  Words(s.likeYours, size: 13, weight: 600, color: Look.brown),
              ]),
              StatBar(now: now / most, then: then / most, height: 25),
            ]),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 62, child: FittedBox(fit: BoxFit.scaleDown, child: Text(statText(s, stat, then), textDirection: TextDirection.ltr, style: lalezar(33, color: Look.ink)))),
        ]),
      ),
    );
  }
}

class _SmallLine extends StatelessWidget {
  const _SmallLine(this.stat, this.now, this.then, this.most);

  final Stat stat;
  final double now, then, most;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, apart = _apart(stat, now, then);
    return SizedBox(
      height: 23,
      child: Row(children: [
        SizedBox(width: s.ar ? 43 : 52, child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(statName(s, stat), size: 14, weight: 700, color: Look.brown))),
        const SizedBox(width: 6),
        Expanded(child: StatBar(now: now / most, then: then / most, height: 19)),
        const SizedBox(width: 5),
        SizedBox(width: 11, child: apart == null ? null : CustomPaint(size: const Size(11, 12), painter: ArrowPainter(up: apart.$2, color: apart.$2 ? Look.green[2] : Look.red[1]))),
        const SizedBox(width: 3),
        SizedBox(width: 34, child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: Text(statText(s, stat, then), textDirection: TextDirection.ltr, style: lalezar(20, color: Look.ink)))),
      ]),
    );
  }
}

/// An arrow up for more, down for less.
class ArrowPainter extends CustomPainter {
  const ArrowPainter({this.up = true, this.color = Look.cream});

  final bool up;
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    if (!up) {
      c.translate(s.width, s.height);
      c.rotate(math.pi);
    }
    final p = Path()
      ..moveTo(s.width / 2, 0)
      ..lineTo(s.width, s.height * 0.55)
      ..lineTo(s.width * 0.68, s.height * 0.55)
      ..lineTo(s.width * 0.68, s.height)
      ..lineTo(s.width * 0.32, s.height)
      ..lineTo(s.width * 0.32, s.height * 0.55)
      ..lineTo(0, s.height * 0.55)
      ..close();
    c.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(ArrowPainter old) => old.up != up || old.color != color;
}

/// The bar of one number: gold as far as it goes, then green for what he would
/// win or red stripes for what he would lose, and a mark at the weapon in his
/// hand. It slides when he looks at another one.
class StatBar extends StatelessWidget {
  const StatBar({super.key, required this.now, required this.then, this.height = 20});

  /// Shares of the most there is.
  final double now, then;

  /// With the tip of the mark above the bar.
  final double height;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: then),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => CustomPaint(size: Size(double.infinity, height), painter: _BarPainter(now, v, then, AppScope.of(context).s.ar)),
      );
}

class _BarPainter extends CustomPainter {
  const _BarPainter(this.now, this.then, this.to, this.fromRight);

  final double now, then, to;
  final bool fromRight;

  @override
  void paint(Canvas c, Size s) {
    // drawn from the left, and turned round for Arabic
    if (fromRight) {
      c.translate(s.width, 0);
      c.scale(-1, 1);
    }
    final tip = s.height * 0.24, all = RRect.fromLTRBR(0, tip, s.width, s.height, Radius.circular((s.height - tip) * 0.36)), inner = all.deflate(2.2), h = inner.height;
    c.drawRRect(all, Paint()..color = Look.ink);
    c.drawRRect(inner, Paint()..color = const Color(0xFF7A4E30));
    c.save();
    c.clipRRect(inner);
    double at(double v) => inner.left + inner.width * v.clamp(0.0, 1.0);
    void part(double from, double to, List<Color> colors) => c.drawRect(
          Rect.fromLTRB(at(from), inner.top, at(to), inner.bottom),
          Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors).createShader(inner.outerRect),
        );
    part(0, math.min(now, then), const [Color(0xFFFFDC6E), Color(0xFFF3A22C)]);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * 0.2;
    if (then > now) {
      part(now, then, const [Color(0xFFA9DC55), Color(0xFF5E9E25)]);
      // small arrows that point on
      line.color = const Color(0x66FFFFFF);
      c.clipRect(Rect.fromLTRB(at(now), inner.top, at(then), inner.bottom));
      for (var x = at(now) + h * 0.5; x < at(then) + h; x += h * 0.95) {
        c.drawPath(Path()..moveTo(x - h * 0.3, inner.top + h * 0.12)..lineTo(x + h * 0.12, inner.center.dy)..lineTo(x - h * 0.3, inner.bottom - h * 0.12), line);
      }
    } else if (then < now) {
      part(then, now, const [Color(0xFFE2703F), Color(0xFFA9331B)]);
      line.color = const Color(0x59300A04);
      c.clipRect(Rect.fromLTRB(at(then), inner.top, at(now), inner.bottom));
      for (var x = at(then) - h; x < at(now) + h; x += h * 0.62) {
        c.drawLine(Offset(x, inner.bottom), Offset(x + h, inner.top), line);
      }
    }
    c.restore();
    c.drawRect(Rect.fromLTRB(inner.left + 3, inner.top + 1.4, math.max(inner.left + 3, at(math.max(now, then)) - 3), inner.top + 1.4 + h * 0.16), Paint()..color = const Color(0x59FFFFFF));
    if (now == to) return;
    // the weapon in his hand: a pin through the bar
    final x = at(now).clamp(inner.left + 1, inner.right - 1), w = s.height * 0.27;
    c.drawLine(Offset(x, tip), Offset(x, s.height), Paint()..color = Look.ink..strokeWidth = 5.4);
    c.drawLine(Offset(x, tip), Offset(x, s.height - 1.6), Paint()..color = const Color(0xFFFFFFFF)..strokeWidth = 2.2);
    drawPin(c, Rect.fromLTRB(x - w, 0.8, x + w, tip + h * 0.34));
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.now != now || old.then != then || old.to != to || old.fromRight != fromRight;
}

/// The tip of the mark on a [StatBar].
void drawPin(Canvas c, Rect r) {
  final pin = Path()
    ..moveTo(r.left, r.top)
    ..lineTo(r.right, r.top)
    ..lineTo(r.center.dx, r.bottom)
    ..close();
  c.drawPath(pin, Paint()..color = const Color(0xFFFFFFFF));
  c.drawPath(
    pin,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..color = Look.ink,
  );
}

/// The same tip next to words that explain it.
class PinPainter extends CustomPainter {
  const PinPainter();

  @override
  void paint(Canvas c, Size s) => drawPin(c, (Offset.zero & s).deflate(1));

  @override
  bool shouldRepaint(PinPainter old) => false;
}
