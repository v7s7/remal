import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/lands.dart';
import 'figures.dart';
import 'kit.dart';
import 'together_page.dart' show RoomPill;

/// The free part of a page: beside a notch, and never right at the edge.
EdgeInsets pageRoom(Stage stage) => EdgeInsets.fromLTRB(math.max(20, stage.safe.left + 6), stage.safe.top, math.max(20, stage.safe.right + 6), math.max(14, stage.safe.bottom + 4));

/// Dark leather behind a bar, with the gold seam of the panels.
const barColors = [Color(0xFF7C4224), Color(0xFF5B2A20)];
const seam = Color(0xFFE9B654);

/// Back, in the direction of the language.
class BackButton extends StatelessWidget {
  const BackButton(this.onTap, {super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Chunky(width: 48, height: 48, radius: 14, pad: EdgeInsets.zero, colors: Look.teal, label: s.back, onTap: onTap, child: SignIcon(s.ar ? Sign.next : Sign.back, size: 24));
  }
}

/// A page that covers the whole screen: a leather bar with the way back, the
/// title and what else belongs to it, and sand paper below.
class GamePage extends StatelessWidget {
  const GamePage({super.key, required this.title, required this.onBack, this.middle, this.end, this.scene, required this.child});

  final String title;
  final VoidCallback onBack;

  /// The tabs, or nothing.
  final Widget? middle;

  /// His gold, or nothing.
  final Widget? end;

  /// A painting below the bar in place of the sand paper. Then [child] has the whole room and looks after the edges itself.
  final Widget? scene;
  final Widget child;

  static const barHeight = 62.0;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context), room = pageRoom(stage);
    return GestureDetector(
      // nothing of the page below may be touched
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: CustomPaint(
        painter: _SandPainter((MediaQuery.maybeDevicePixelRatioOf(context) ?? 1) * stage.scale),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            height: barHeight + room.top,
            padding: EdgeInsets.fromLTRB(room.left, room.top, room.right, 0),
            decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: barColors), border: Border(bottom: BorderSide(color: Look.ink, width: 3))),
            child: Row(children: [
              BackButton(onBack),
              const SizedBox(width: 14),
              ConstrainedBox(constraints: BoxConstraints(maxWidth: middle == null ? 420 : 190), child: FittedBox(fit: BoxFit.scaleDown, child: Semantics(header: true, child: InkWords(title, size: 28)))),
              // his room waits while he looks at something else
              if (RoomPill.shows(AppScope.of(context))) const Padding(padding: EdgeInsetsDirectional.only(start: 12), child: RoomPill(height: 42)),
              const SizedBox(width: 12),
              Expanded(child: Center(child: middle)),
              if (end != null) ...[const SizedBox(width: 12), end!],
            ]),
          ),
          const SizedBox(height: 2, child: ColoredBox(color: seam)),
          Expanded(child: scene == null ? _Rise(child: Padding(padding: EdgeInsets.fromLTRB(room.left, 14, room.right, room.bottom), child: child)) : ClipRect(child: Stack(fit: StackFit.expand, children: [scene!, child]))),
        ]),
      ),
    );
  }
}

/// What is on a page comes up a little when it opens.
class _Rise extends StatelessWidget {
  const _Rise({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        builder: (context, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child)),
        child: child,
      );
}

/// Sand paper with a faint lattice of stars: one small picture, repeated.
class _SandPainter extends CustomPainter {
  const _SandPainter(this.px);

  /// Screen pixels in one unit of the stage.
  final double px;

  static const _step = 34.0;
  static (double, ui.Image)? _made;

  static ui.Image _tile(double px) {
    if (_made case (final at, final img) when at == px) return img;
    final n = (_step * px).ceil(), rec = ui.PictureRecorder(), c = Canvas(rec)..scale(n / _step);
    c.drawRect(const Rect.fromLTWH(0, 0, _step, _step), Paint()..color = const Color(0xFFF8E6BF));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0x1C903F12);
    c.drawPath(star8(const Offset(_step / 2, _step / 2), 13), line);
    final picture = rec.endRecording(), img = picture.toImageSync(n, n);
    picture.dispose();
    _made?.$2.dispose();
    _made = (px, img);
    return img;
  }

  @override
  void paint(Canvas c, Size s) {
    if (px <= 0 || s.isEmpty) return;
    final img = _tile(px), k = _step / img.width;
    c.drawRect(Offset.zero & s, Paint()..shader = ui.ImageShader(img, TileMode.repeated, TileMode.repeated, Matrix4.diagonal3Values(k, k, 1).storage, filterQuality: FilterQuality.low));
  }

  @override
  bool shouldRepaint(_SandPainter old) => old.px != px;
}

/// Turns between the parts of a page.
class PageTabs<T> extends StatelessWidget {
  const PageTabs({super.key, required this.all, required this.now, required this.onTap, this.width = 106, this.height = 44, this.fill = false});

  final List<(T, String, Widget?)> all;
  final T now;
  final void Function(T) onTap;
  final double width, height;

  /// As wide as there is room, instead of [width] each.
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      for (final (it, name, pic) in all)
        Semantics(
          container: true,
          button: true,
          selected: it == now,
          label: name,
          excludeSemantics: true,
          onTap: () => onTap(it),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              AppScope.of(context).tap();
              onTap(it);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              height: height,
              width: fill ? null : width,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: it == now ? [Look.teal[0], Look.teal[1]] : const [Color(0x26FFF4DC), Color(0x26FFF4DC)]),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: it == now ? Look.ink : const Color(0x00000000), width: 2.4),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (pic != null) ...[pic, const SizedBox(width: 8)],
                  Words(name, size: 19, big: true, color: Look.cream),
                ]),
              ),
            ),
          ),
        ),
    ];
    if (fill) return Row(children: [for (final (i, t) in tabs.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: t)]]);
    return FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [for (final (i, t) in tabs.indexed) ...[if (i > 0) const SizedBox(width: 8), t]]));
  }
}

/// His gold, in the corner of a page.
class GoldSign extends StatelessWidget {
  const GoldSign({super.key});

  @override
  Widget build(BuildContext context) => Pill(pad: const EdgeInsets.fromLTRB(8, 4, 13, 4), color: const Color(0xB3260E06), child: CountingGold(AppScope.of(context).profile.gold, size: 22));
}

/// A light card with an ink border.
class Slab extends StatelessWidget {
  const Slab({super.key, required this.child, this.pad = EdgeInsets.zero, this.colors = const [Color(0xFFFFF9EA), Color(0xFFFFF9EA)], this.border = Look.ink, this.width, this.height, this.glow = false, this.radius = 16});

  static const gold = [Color(0xFFFFD766), Color(0xFFFFC23C)];

  final Widget child;
  final EdgeInsets pad;
  final List<Color> colors;
  final Color border;
  final double? width, height;
  final double radius;

  /// A gold ring around it: this one is meant for him.
  final bool glow;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [if (glow) const BoxShadow(color: Look.gold, spreadRadius: 4)],
        ),
        foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), border: Border.all(color: border, width: 2.4)),
        padding: pad,
        child: child,
      );
}

/// A thin line between two rows of a [Slab].
class Seam extends StatelessWidget {
  const Seam({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(height: 1.6, width: double.infinity, child: ColoredBox(color: Color(0xFFEBD7A9)));
}

/// The hero in the evening, as a painted card.
class SceneCard extends StatelessWidget {
  const SceneCard({super.key, required this.hero, required this.outfit, required this.arm, this.over, this.instead});

  final int hero, outfit, arm;

  /// Drawn over him.
  final Widget? over;

  /// Shown in his place.
  final Widget? instead;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: Look.ink, width: 2.6)),
        position: DecorationPosition.foreground,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: instead ??
              Stack(fit: StackFit.expand, children: [
                const Pic('bg_home', fit: BoxFit.cover, align: Alignment(0.35, 1)),
                LayoutBuilder(
                  builder: (context, box) => Align(
                    alignment: const Alignment(0, 0.9),
                    child: HeroView(hero: hero, outfit: outfit, arm: arm, dog: over == null, height: math.min(box.maxHeight * 0.78, box.maxWidth * (over == null ? 1.12 : 0.74))),
                  ),
                ),
                ?over,
              ]),
        ),
      );
}

/// The flag of a country as cloth, about as high as [size].
class Flag extends StatelessWidget {
  const Flag(this.land, {super.key, this.size = 26});

  final String land;
  final double size;

  static const shape = 400 / 288;
  static ImageProvider picture(String land) => AssetImage('assets/flags/$land.webp');

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), l = landOf[land], h = size, w = size * shape;
    if (l == null) return SizedBox(width: w, height: h);
    // no larger in memory than it is on the screen
    final dots = h * Stage.of(context).scale * (MediaQuery.maybeDevicePixelRatioOf(context) ?? 1), keep = dots > 160 ? 288 : (dots > 80 ? 160 : 80);
    return Image(image: ResizeImage(picture(land), height: keep), width: w, height: h, filterQuality: FilterQuality.medium, gaplessPlayback: true, semanticLabel: app.s.landName(l), errorBuilder: (context, _, _) => SizedBox(width: w, height: h));
  }
}

/// A number of stars, large or small.
class Stars extends StatelessWidget {
  const Stars(this.n, {super.key, this.size = 21, this.color = Look.ink});

  final int n;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
        Pic('ic_star', width: size * 1.14, height: size * 1.14),
        SizedBox(width: size * 0.28),
        Text(thousands(n), textDirection: TextDirection.ltr, style: lalezar(size, color: color)),
      ]);
}

/// "17% stronger", in green.
class Stronger extends StatelessWidget {
  const Stronger(this.share, {super.key, this.size = 15});

  final double share;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: size * 0.68, vertical: size * 0.16),
        decoration: BoxDecoration(color: Look.green[2], borderRadius: BorderRadius.circular(size)),
        child: Words(AppScope.of(context).s.stronger((share * 100).round()), size: size, weight: 700, color: const Color(0xFFFFFFFF)),
      );
}

/// Buys something. Grey when his gold does not reach.
class PriceButton extends StatelessWidget {
  const PriceButton(this.price, {super.key, required this.onTap, this.text, this.height = 46, this.size = 21, this.label, this.hold = false});

  final int price;
  final VoidCallback onTap;
  final String? text, label;
  final double height, size;

  /// He buys on as long as his finger stays on it.
  final bool hold;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), can = app.profile.gold >= price;
    return Chunky(
      height: height,
      width: double.infinity,
      colors: Look.green,
      quiet: true,
      hold: hold,
      label: label,
      onTap: can ? onTap : null,
      child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [if (text != null) ...[InkWords(text!, size: size), const SizedBox(width: 11)], GoldText(price, size: size, short: true)])),
    );
  }
}

/// How to get what gold cannot buy.
class LockLine extends StatelessWidget {
  const LockLine(this.how, {super.key, this.height = 46});

  final String how;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(color: const Color(0x22B8812F), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFC79A55), width: 1.8)),
        child: Row(children: [
          const Pic('ic_lock', width: 25, height: 25),
          const SizedBox(width: 7),
          Expanded(child: Words(how, size: 14, weight: 600, color: Look.brown, lines: 2)),
        ]),
      );
}

/// How to get what gold cannot buy, and the way there: one tap opens the place where he earns it.
class WayButton extends StatelessWidget {
  const WayButton(this.how, {super.key, required this.onTap, this.height = 46, this.size = 14.5, this.lines = 2, this.arrow = true});

  final String how;
  final VoidCallback onTap;
  final double height, size;
  final int lines;
  final bool arrow;

  /// The largest size in which all words have room.
  double _fits(BuildContext context, double width) {
    var z = size;
    for (; z > size * 0.7; z -= 0.5) {
      final t = TextPainter(text: TextSpan(text: how, style: rubik(z, weight: 700)), maxLines: lines, textDirection: flow(how), textScaler: MediaQuery.textScalerOf(context))..layout(maxWidth: width);
      final ok = !t.didExceedMaxLines && t.minIntrinsicWidth <= width;
      t.dispose();
      if (ok) break;
    }
    return z;
  }

  @override
  Widget build(BuildContext context) => Chunky(
        height: height,
        width: double.infinity,
        radius: 12,
        colors: Look.amber,
        pad: EdgeInsets.symmetric(horizontal: arrow ? 7 : 3),
        label: how,
        onTap: onTap,
        child: Row(children: [
          // the number at the end is what matters, so the words get smaller before anything is cut off
          Expanded(child: LayoutBuilder(builder: (context, box) => Words(how, size: _fits(context, box.maxWidth), weight: 700, lines: lines, align: TextAlign.center))),
          if (arrow) ...[SizedBox(width: height < 40 ? 3 : 5), SignIcon(AppScope.of(context).s.ar ? Sign.back : Sign.next, size: height < 40 ? 12 : 17, color: Look.ink)],
        ]),
      );
}

/// Words that can be tapped, for what should not look like the main thing.
class QuietButton extends StatelessWidget {
  const QuietButton(this.text, {super.key, required this.onTap, this.size = 16, this.color = Look.brown, this.line = false});

  final String text;
  final VoidCallback? onTap;
  final double size;
  final Color color;
  final bool line;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap == null
              ? null
              : () {
                  AppScope.of(context).tap();
                  onTap!();
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Container(
              decoration: line ? BoxDecoration(border: Border(bottom: BorderSide(color: color.withValues(alpha: 0.6), width: 1.4))) : null,
              child: Words(text, size: size, weight: 700, color: color),
            ),
          ),
        ),
      );
}

/// Holds a window in the middle. On an upright phone the keyboard covers the right half of the stage: only so long it goes to the left.
class BesideKeys extends StatelessWidget {
  const BesideKeys({super.key, required this.child, this.high = false});

  final Widget child;

  /// Something is written in it: at the top, over the keyboard.
  final bool high;

  @override
  Widget build(BuildContext context) => AnimatedAlign(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        alignment: Alignment(Stage.of(context).upright && MediaQuery.viewInsetsOf(context).bottom > 0 ? -1 : 0, high ? -1 : 0),
        child: child,
      );
}

/// A small window over what is on the screen, for one question.
class SmallWindow extends StatelessWidget {
  const SmallWindow({super.key, required this.child, this.width = 460, this.onClose, this.top = false});

  final Widget child;

  /// Something is written in it: high up, because the keyboard covers the rest ([BesideKeys]).
  final bool top;
  final double width;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context);
    return Stack(fit: StackFit.expand, children: [
      Shade(alpha: 0.72, onTap: onClose),
      Padding(
        padding: stage.safe + const EdgeInsets.all(12),
        child: BesideKeys(
          high: top,
          child: PopIn(
            from: 0.9,
            child: Container(
              width: width,
              padding: const EdgeInsets.fromLTRB(26, 16, 26, 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: Look.paper),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Look.ink, width: 2.6),
                boxShadow: const [BoxShadow(color: seam, spreadRadius: 2.4), BoxShadow(color: Look.ink, spreadRadius: 4)],
              ),
              child: child,
            ),
          ),
        ),
      ),
    ]);
  }
}
