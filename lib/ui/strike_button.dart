import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import '../core/sim.dart';
import '../game/run_game.dart';
import 'figures.dart' show helperPic;
import 'kit.dart';

/// The sign of a big strike. With a [gun] the rain is one of balls.
String strikePic(Strike k, {bool gun = false}) => 'ic_strike_${k.name}${gun && k == Strike.rain ? '_gun' : ''}';

/// The one button of a run: his big strike. A ring fills around its picture, and it shines when the strike is ready.
///
/// It never takes a finger away from aiming: whoever slides over it aims on. A touch counts when it comes down.
class StrikeButton extends StatefulWidget {
  const StrikeButton(this.game, {super.key});

  final RunGame game;
  static const size = 82.0;

  @override
  State<StrikeButton> createState() => _StrikeButtonState();
}

class _StrikeButtonState extends State<StrikeButton> with SingleTickerProviderStateMixin {
  // preserve: else Android's "Remove animations" makes it blink
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100), animationBehavior: AnimationBehavior.preserve);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game, sim = game.sim, s = AppScope.of(context).s, full = sim.charge >= 1, hint = game.strikeHint, left = game.app.profile.leftThumb;
    // it moves only while there is something to press
    if (full && !game.held && !game.calm) {
      if (!_c.isAnimating) _c.repeat();
    } else if (_c.isAnimating) {
      _c.stop();
    }
    return Semantics(
      button: true,
      enabled: full,
      label: '${s.bigStrike}: ${s.strikeName(sim.strikeKind, gun: !sim.arm.isBow)}',
      onTap: game.strike,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => game.strike(),
        child: IgnorePointer(
          child: Stack(clipBehavior: Clip.none, children: [
            AnimatedBuilder(
              animation: _c,
              builder: (context, child) => Transform.scale(
                scale: 1 + (full && _c.isAnimating ? 0.035 * math.sin(2 * math.pi * _c.value) : 0) + 0.22 * game.readyPulse * game.readyPulse,
                child: CustomPaint(
                  size: const Size.square(StrikeButton.size),
                  foregroundPainter: _Fill(full ? 1 : sim.charge, sim.blow != null),
                  painter: _Coin(full, _c.value),
                  child: child,
                ),
              ),
              child: SizedBox.square(dimension: StrikeButton.size, child: Center(child: Pic(strikePic(sim.strikeKind, gun: !sim.arm.isBow), width: 52, height: 52))),
            ),
            if (hint) ...[
              Positioned(
                left: left ? null : 4,
                right: left ? 4 : null,
                bottom: StrikeButton.size + 12,
                child: PopIn(child: Column(crossAxisAlignment: left ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [InkWords(s.strikeName(sim.strikeKind, gun: !sim.arm.isBow), size: 30, color: Look.gold), InkWords(s.strikeNow, size: 24)])),
              ),
              Positioned(
                left: left ? null : 52,
                right: left ? 52 : null,
                top: 30,
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, child) => Transform.translate(offset: Offset(0, 7 * math.sin(4 * math.pi * _c.value)), child: child),
                  child: const Pic('fx_hand', width: 58, height: 66),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// When his falcon, his net or his dog comes again: the ring fills, and the seconds count down. It comes by itself, so this is
/// a clock and no button, and a finger goes through it.
class HelperClock extends StatelessWidget {
  const HelperClock(this.game, {super.key});

  final RunGame game;
  static const size = 46.0;

  @override
  Widget build(BuildContext context) {
    final sim = game.sim, s = AppScope.of(context).s, helper = sim.loadout.helper!;
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: game.helpTick,
        builder: (context, child) {
          final left = game.helpTick.value, ready = left == 0, seconds = (left / 10).ceil();
          return Semantics(
            label: '${s.helperName(helper)}: ${ready ? s.ready : s.inSeconds(seconds)}',
            excludeSemantics: true,
            child: SizedBox.square(
              dimension: size,
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                CustomPaint(size: const Size.square(size), painter: _Coin(false, 0, ready: ready), foregroundPainter: _Fill(ready ? 1 : (1 - left / 10 / sim.helpEvery).clamp(0, 1), false, thin: true), child: child),
                if (!ready) Positioned(bottom: -7, child: InkWords('$seconds', size: 19, width: 4)),
              ]),
            ),
          );
        },
        child: SizedBox.square(dimension: size, child: Center(child: Pic(helperPic(helper), width: 31, height: 31))),
      ),
    );
  }
}

/// Leather in a ring of gold, and light around it when the strike is ready.
class _Coin extends CustomPainter {
  const _Coin(this.full, this.t, {bool? ready}) : light = ready ?? full;

  final bool full, light;
  final double t;

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero), r = s.width / 2;
    if (full) {
      final glow = r * (1.42 + 0.1 * math.sin(2 * math.pi * t));
      c.drawCircle(at, glow, Paint()..shader = const RadialGradient(colors: [Color(0xF2FFE28A), Color(0xB3FFC94A), Color(0x00FFC94A)], stops: [0.5, 0.72, 1]).createShader(Rect.fromCircle(center: at, radius: glow)));
      c.drawPath(star8(at, r * 1.16, t * math.pi / 4), Paint()..color = Look.ink);
      c.drawPath(star8(at, r * 1.09, t * math.pi / 4), Paint()..color = const Color(0xFFFFE28A));
    }
    // the ring is thinner on a small one
    final k = math.min(1.0, s.width / 62);
    c.drawCircle(at, r, Paint()..color = Look.ink);
    c.drawCircle(at, r - 2.6 * k, Paint()..color = const Color(0xFF4A2210));
    c.drawCircle(at, r - 9.4 * k, Paint()..color = Look.ink);
    c.drawCircle(at, r - 11 * k, Paint()..shader = RadialGradient(colors: light ? const [Color(0xFFFFF0C4), Color(0xFFF2B54A)] : const [Color(0xFFF0D5A3), Color(0xFFB98A55)]).createShader(Rect.fromCircle(center: at, radius: r - 11 * k)));
  }

  @override
  bool shouldRepaint(_Coin old) => old.full != full || old.light != light || old.t != t;
}

/// How far it is: a ring that fills, and a shade over the picture that goes away.
class _Fill extends CustomPainter {
  const _Fill(this.k, this.on, {this.thin = false});

  final double k;
  final bool thin;

  /// The strike goes on right now.
  final bool on;

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero), r = s.width / 2, turn = 2 * math.pi * k, w = thin ? math.min(1.0, s.width / 62) : 1.0;
    if (k < 1) c.drawArc(Rect.fromCircle(center: at, radius: r - 11 * w), -math.pi / 2 + turn, 2 * math.pi - turn, true, Paint()..color = Color.fromRGBO(58, 29, 14, on ? 0.3 : 0.48));
    if (k <= 0) return;
    c.drawArc(
        Rect.fromCircle(center: at, radius: r - 6 * w),
        -math.pi / 2,
        turn,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.6 * w
          ..color = k >= 1 ? const Color(0xFFFFE28A) : Look.gold);
  }

  @override
  bool shouldRepaint(_Fill old) => old.k != k || old.on != on;
}

/// What his big strike does, in one line, where heroes are chosen and bought.
class StrikeLine extends StatelessWidget {
  const StrikeLine(this.hero, {super.key, this.size = 15, this.lines = 1, this.icon});

  final int hero, lines;
  final double size;

  /// How large its picture is, else twice the words.
  final double? icon;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, k = Strike.values[hero], gun = !weapons[app.profile.arm].isBow;
    return Row(children: [
      Pic(strikePic(k, gun: gun), width: icon ?? size * 2, height: icon ?? size * 2),
      const SizedBox(width: 6),
      Expanded(child: Words('${s.strikeName(k, gun: gun)}: ${s.strikeText(k, gun: gun)}', size: size, weight: 700, lines: lines, color: Look.ink)),
    ]);
  }
}
