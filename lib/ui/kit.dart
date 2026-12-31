import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/strings.dart';
import '../core/balance.dart';
import '../game/art.dart';
import '../game/shapes.dart';

export '../app/strings.dart' show brief, thousands;
export '../game/shapes.dart';

/// Colours used everywhere. Written down in CLAUDE.md too.
abstract final class Look {
  static const ink = Color(0xFF3A1D0E);
  static const brown = Color(0xFF6B3A1C);
  static const cream = Color(0xFFFFF4DC);
  static const gold = Color(0xFFFFC94A);
  static const paper = [Color(0xFFFDF0D2), Color(0xFFF0D5A3)];
  static const leather = [Color(0xFF93522A), Color(0xFF5E2E15)];

  static const red = [Color(0xFFF0653F), Color(0xFFC5341F), Color(0xFF7E1C12)];
  static const amber = [Color(0xFFFFD968), Color(0xFFF0A32A), Color(0xFF9A5A10)];
  static const teal = [Color(0xFF45BDB2), Color(0xFF1F8785), Color(0xFF0E4F54)];
  static const green = [Color(0xFF9CCB4E), Color(0xFF5E9A2C), Color(0xFF35601A)];
  static const grey = [Color(0xFFD5C4A8), Color(0xFFB09A7A), Color(0xFF75614A)];
}

// ---- the stage ----

/// Size of the screen in game units, and how much of it a notch covers.
class Stage extends InheritedWidget {
  const Stage({super.key, required this.size, required this.safe, this.scale = 1, this.upright = false, required super.child});

  final Size size;
  final EdgeInsets safe;

  /// Screen points in one unit of the stage.
  final double scale;

  /// The phone stands upright and the stage lies sideways on it. The keyboard
  /// then covers the right half of the stage, not the lower one.
  final bool upright;

  static Stage of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<Stage>()!;

  @override
  bool updateShouldNotify(Stage old) => old.size != size || old.safe != safe || old.scale != scale || old.upright != upright;
}

/// Fits the 880 x 440 stage to any screen without black bars: wider or taller
/// screens simply see more. An upright phone gets the stage turned sideways, but not a
/// screen that is nearly square ([square]): there it fits as it is.
class StageFit extends StatelessWidget {
  const StageFit({super.key, required this.child});

  final Widget child;

  /// A phone that folds open, for example.
  static bool square(Size s) => s.shortestSide >= 0.78 * s.longestSide;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return MediaQuery.withNoTextScaling(
      child: LayoutBuilder(builder: (context, box) {
        final upright = box.maxHeight > box.maxWidth && !square(box.biggest);
        final w = upright ? box.maxHeight : box.maxWidth, h = upright ? box.maxWidth : box.maxHeight;
        if (w <= 0 || h <= 0) return const SizedBox();
        final scale = math.min(w / stageW, h / stageH), size = Size(w / scale, h / scale);
        final p = upright ? EdgeInsets.fromLTRB(pad.top, pad.right, pad.bottom, pad.left) : pad;
        return RotatedBox(
          quarterTurns: upright ? 1 : 0,
          child: FittedBox(
            fit: BoxFit.fill,
            child: SizedBox.fromSize(
              size: size,
              child: Stage(size: size, safe: p / scale, scale: scale, upright: upright, child: child),
            ),
          ),
        );
      }),
    );
  }
}

/// Hands the loaded pictures to widgets.
class ArtScope extends InheritedWidget {
  const ArtScope({super.key, required this.art, required super.child});

  final Art art;

  static Art of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<ArtScope>()!.art;

  @override
  bool updateShouldNotify(ArtScope old) => old.art != art;
}

class Pic extends StatelessWidget {
  const Pic(this.name, {super.key, this.width, this.height, this.fit = BoxFit.contain, this.tint, this.align = Alignment.center});

  final String name;
  final double? width, height;
  final BoxFit fit;
  final Alignment align;

  /// Painted over the picture's own shape.
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final art = ArtScope.of(context);
    if (Art.comesLater(name) && !art.has(name)) {
      // asks again the next time it is drawn, should it not arrive
      art.need([name]).ignore();
      return SizedBox(width: width, height: height);
    }
    final pic = RawImage(image: art[name], width: width, height: height, fit: fit, alignment: align, filterQuality: FilterQuality.medium);
    // tinted as a layer: tinting the picture itself gives it a thin frame on Android
    return tint == null ? pic : ColorFiltered(colorFilter: ColorFilter.mode(tint!, BlendMode.srcATop), child: pic);
  }
}

/// Rows of the same height, a little more than three at a time: the next one
/// looks out below, so he sees that there is more. It opens at [at].
class Rows extends StatefulWidget {
  const Rows({super.key, required this.count, required this.row, this.at = 0});

  final int count, at;
  final Widget Function(int) row;

  @override
  State<Rows> createState() => _RowsState();
}

class _RowsState extends State<Rows> {
  ScrollController? _scroll;
  static const _seen = 3.32, _gap = 7.0;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final tall = box.maxHeight / _seen, most = math.max(0.0, widget.count * tall - box.maxHeight);
        _scroll ??= ScrollController(initialScrollOffset: (widget.at * tall - tall * 1.1).clamp(0.0, most));
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x33FFFFFF)], stops: [0, 0.93, 1]).createShader(r),
          child: ListView.builder(
            controller: _scroll,
            // room for the marks on the corners of the pictures
            padding: const EdgeInsets.fromLTRB(5, 6, 5, 10),
            itemExtent: tall,
            itemCount: widget.count,
            itemBuilder: (context, i) => Padding(padding: const EdgeInsets.only(bottom: _gap), child: widget.row(i)),
          ),
        );
      });
}

// ---- text ----

TextStyle rubik(double size, {Color color = Look.ink, int weight = 500}) => TextStyle(
      fontFamily: 'Rubik',
      fontSize: size,
      color: color,
      fontWeight: FontWeight.values[(weight ~/ 100) - 1],
      fontVariations: [ui.FontVariation('wght', weight.toDouble())],
      height: 1.25,
      leadingDistribution: TextLeadingDistribution.even,
    );

TextStyle lalezar(double size, {Color color = Look.ink}) => TextStyle(fontFamily: 'Lalezar', fontSize: size, color: color, height: 1.15, leadingDistribution: TextLeadingDistribution.even);

/// Plain text in the player's language and direction.
class Words extends StatelessWidget {
  const Words(this.text, {super.key, this.size = 15, this.color = Look.ink, this.weight = 500, this.align, this.lines, this.big = false});

  final String text;
  final double size;
  final Color color;
  final int weight;
  final TextAlign? align;
  final int? lines;

  /// Uses the headline font.
  final bool big;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: big ? lalezar(size, color: color) : rubik(size, color: color, weight: weight),
        textAlign: align,
        maxLines: lines,
        overflow: lines == null ? null : TextOverflow.ellipsis,
        textDirection: flow(text),
      );
}

/// Headline with a thick ink outline.
class InkWords extends StatelessWidget {
  const InkWords(this.text, {super.key, this.size = 24, this.color = Look.cream, this.gradient, this.outline = Look.ink, this.width, this.align = TextAlign.center});

  final String text;
  final double size;
  final Color color, outline;
  final List<Color>? gradient;

  /// Thickness of the outline.
  final double? width;
  final TextAlign align;

  /// Kept: a new Paint at each build would make the text be laid out again.
  static final _outlines = <(Color, double, double), TextStyle>{};

  @override
  Widget build(BuildContext context) {
    final dir = flow(text), thick = width ?? (size < 24 ? 1.2 + size * 0.12 : size * 0.18);
    Text make(TextStyle s) => Text(text, style: s, textAlign: align, textDirection: dir);
    Widget fill = make(lalezar(size, color: gradient == null ? color : const Color(0xFFFFFFFF)));
    if (gradient != null) {
      fill = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: gradient!, stops: const [0.25, 0.8]).createShader(r),
        child: fill,
      );
    }
    TextStyle line(Color c, double w) => _outlines.putIfAbsent(
          (c, w, size),
          () => lalezar(size).copyWith(
            color: null,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = w
              ..strokeJoin = StrokeJoin.round
              ..color = c,
          ),
        );
    return Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(child: Transform.translate(offset: Offset(0, size * 0.07), child: make(line(outline, thick)))),
        ExcludeSemantics(child: make(line(outline, thick))),
        fill,
      ],
    );
  }
}

// ---- shapes ----

class _PanelPainter extends CustomPainter {
  const _PanelPainter(this.radius, this.leather, this.px);

  final double radius;
  final double leather;

  /// Screen pixels in one unit of the stage.
  final double px;

  /// Frames that are painted already, the newest last. A frame has about a
  /// hundred strokes, and a phone draws everything on the screen again in
  /// every frame of the game: as one picture it costs next to nothing.
  static final _made = <(int, int, int, int, int), ui.Image>{};

  /// Room around a frame for its shadow, and the most pixels to keep.
  static const _room = 20.0, _keep = 8000000;

  @override
  void paint(Canvas c, Size s) {
    final w = ((s.width + 2 * _room) * px).ceil(), h = ((s.height + 2 * _room) * px).ceil();
    if (px <= 0 || s.isEmpty || w * h > _keep ~/ 2) return _draw(c, s);
    final key = ((s.width * 16).round(), (s.height * 16).round(), (radius * 16).round(), (leather * 16).round(), (px * 256).round());
    var made = _made.remove(key);
    if (made == null) {
      final rec = ui.PictureRecorder(), on = Canvas(rec)
        ..scale(px)
        ..translate(_room, _room);
      _draw(on, s);
      final picture = rec.endRecording();
      made = picture.toImageSync(w, h);
      picture.dispose();
      var all = w * h + _made.values.fold(0, (a, i) => a + i.width * i.height);
      while (all > _keep && _made.isNotEmpty) {
        final old = _made.remove(_made.keys.first)!;
        all -= old.width * old.height;
        old.dispose();
      }
    }
    _made[key] = made;
    c.drawImageRect(made, Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Rect.fromLTWH(-_room, -_room, w / px, h / px), Paint()..filterQuality = FilterQuality.low);
  }

  void _draw(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(radius));
    c.drawRRect(
      r.shift(const Offset(0, 6)),
      Paint()
        ..color = const Color(0x66200C04)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    c.drawRRect(r, Paint()..color = Look.ink);
    final hide = r.deflate(2.6);
    c.drawRRect(hide, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), Look.leather));
    c.drawRRect(
      r.deflate(2.6 + leather * 0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = const Color(0xFFE9B654),
    );
    final sheet = r.deflate(2.6 + leather);
    c.drawRRect(sheet.inflate(1.6), Paint()..color = Look.ink);
    c.drawRRect(sheet, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), Look.paper));
    c.save();
    c.clipRRect(sheet);
    // a faint star lattice in the paper
    final faint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x14903F12);
    const step = 34.0;
    for (var y = sheet.top + 10; y < sheet.bottom + step; y += step) {
      for (var x = sheet.left + 10; x < sheet.right + step; x += step) {
        c.drawPath(star8(Offset(x, y), 13), faint);
      }
    }
    // a soft shade along the inner edge: plain strokes on top of each other,
    // because a blurred one is slow on Impeller
    for (final (width, alpha) in const [(30.0, 4), (27.0, 2), (24.0, 3), (21.0, 4), (18.0, 5), (15.0, 6), (12.0, 6), (9.0, 6), (6.0, 5), (3.0, 2)]) {
      c.drawRRect(
        sheet,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = const Color(0x00B87333).withAlpha(alpha),
      );
    }
    c.restore();
    for (final k in [Offset(r.left, r.top), Offset(r.right, r.top), Offset(r.left, r.bottom), Offset(r.right, r.bottom)]) {
      final at = Offset(k.dx + (k.dx < s.width / 2 ? 1 : -1) * radius * 0.52, k.dy + (k.dy < s.height / 2 ? 1 : -1) * radius * 0.52);
      c.drawPath(star8(at, 7.4), Paint()..color = Look.ink);
      c.drawPath(star8(at, 5.4), Paint()..shader = ui.Gradient.linear(at - const Offset(0, 5), at + const Offset(0, 5), const [Color(0xFFFFE28A), Color(0xFFD98E22)]));
    }
  }

  @override
  bool shouldRepaint(_PanelPainter old) => old.radius != radius || old.leather != leather || old.px != px;
}

/// Parchment in a leather frame with gold stitching.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.width, this.height, this.pad = const EdgeInsets.all(18), this.radius = 20, this.title, this.leather = 7});

  final Widget child;
  final double? width, height;
  final EdgeInsets pad;
  final double radius, leather;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final px = (MediaQuery.maybeDevicePixelRatioOf(context) ?? 1) * (context.dependOnInheritedWidgetOfExactType<Stage>()?.scale ?? 1);
    // its own layer: the frame is costly and never changes
    final body = RepaintBoundary(
      child: CustomPaint(
        painter: _PanelPainter(radius, leather, px),
        child: Container(width: width, height: height, padding: pad, child: child),
      ),
    );
    if (title == null) return body;
    return Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [body, Positioned(top: -20, child: Ribbon(title!))]);
  }
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter();

  @override
  void paint(Canvas c, Size s) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeJoin = StrokeJoin.round
      ..color = Look.ink;
    for (final left in [true, false]) {
      c.save();
      if (!left) {
        c.translate(s.width, 0);
        c.scale(-1, 1);
      }
      final tail = Path()
        ..moveTo(12, 8)
        ..lineTo(-20, 8)
        ..lineTo(-10, 8 + s.height / 2)
        ..lineTo(-20, s.height + 7)
        ..lineTo(12, s.height + 7)
        ..close();
      c.drawPath(tail, Paint()..color = Look.red[2]);
      c.drawPath(tail, line);
      c.restore();
    }
    final face = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(7));
    c.drawRRect(face, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), [Look.red[0], Look.red[1]]));
    c.drawRRect(
      face.deflate(4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xCCFFD068),
    );
    c.drawRRect(face, line);
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => false;
}

/// Red cloth ribbon with a title.
class Ribbon extends StatelessWidget {
  const Ribbon(this.text, {super.key, this.size = 23, this.gold = false});

  final String text;
  final double size;

  /// Golden letters, for the best there is.
  final bool gold;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: const _RibbonPainter(),
        child: Padding(padding: EdgeInsets.fromLTRB(26, size * 0.22, 26, size * 0.26), child: InkWords(text, size: size, gradient: gold ? const [Color(0xFFFFF7C2), Color(0xFFF7AE2B)] : null)),
      );
}

// ---- buttons ----

class _ButtonPainter extends CustomPainter {
  const _ButtonPainter(this.colors, this.down, this.radius, this.glow);

  final List<Color> colors;
  final double down, radius, glow;

  static const lip = 5.0;

  @override
  void paint(Canvas c, Size s) {
    final all = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(radius));
    if (glow > 0) {
      c.drawRRect(
        all.inflate(3 + 4 * glow),
        Paint()
          ..color = Look.gold.withValues(alpha: 0.55 * glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
    }
    c.drawRRect(all.shift(const Offset(0, 3)), Paint()..color = const Color(0x55200C04));
    c.drawRRect(all, Paint()..color = Look.ink);
    c.drawRRect(all.deflate(2.6), Paint()..color = colors[2]);
    final face = RRect.fromRectAndRadius(Rect.fromLTWH(2.6, 2.6 + down, s.width - 5.2, s.height - 5.2 - lip), Radius.circular(radius - 2.6));
    c.drawRRect(face, Paint()..shader = ui.Gradient.linear(face.outerRect.topCenter, face.outerRect.bottomCenter, [colors[0], colors[1]]));
    c.save();
    c.clipRRect(face);
    c.drawRRect(
      face.shift(const Offset(0, 2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = const Color(0x88FFFFFF)
        ..shader = ui.Gradient.linear(face.outerRect.topCenter, face.outerRect.center, const [Color(0xA6FFFFFF), Color(0x00FFFFFF)]),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_ButtonPainter old) => old.down != down || old.colors != colors || old.glow != glow;
}

/// A chunky button that sinks when pressed.
class Chunky extends StatefulWidget {
  const Chunky({super.key, required this.child, required this.onTap, this.colors = Look.red, this.width, this.height = 48, this.radius = 14, this.label, this.pulse = false, this.pad = const EdgeInsets.symmetric(horizontal: 12), this.quiet = false, this.hold = false});

  final Widget child;
  final VoidCallback? onTap;
  final List<Color> colors;
  final double? width;
  final double height, radius;
  final EdgeInsets pad;

  /// Read aloud by screen readers.
  final String? label;

  /// Glows softly to attract the eye.
  final bool pulse;

  /// Makes no tap sound (it has its own).
  final bool quiet;

  /// Goes on, faster and faster, as long as the finger stays on it.
  final bool hold;

  @override
  State<Chunky> createState() => _ChunkyState();
}

class _ChunkyState extends State<Chunky> with SingleTickerProviderStateMixin {
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  bool _down = false;

  /// The next time it goes by itself, and how often it did under this finger.
  Timer? _next;
  int _times = 0;

  @override
  void initState() {
    super.initState();
    if (widget.pulse) _glow.repeat(reverse: true);
  }

  void _press() {
    _set(true);
    _times = 0;
    if (widget.hold) _next = Timer(const Duration(milliseconds: 420), _again);
  }

  void _again() {
    if (!mounted || !_down || widget.onTap == null) return;
    _times++;
    widget.onTap!();
    _next = Timer(Duration(milliseconds: math.max(70, 190 - 12 * _times)), _again);
  }

  void _leave() {
    _next?.cancel();
    _set(false);
  }

  @override
  void didUpdateWidget(Chunky old) {
    super.didUpdateWidget(old);
    if (widget.pulse && !_glow.isAnimating) _glow.repeat(reverse: true);
    if (!widget.pulse && _glow.isAnimating) _glow.reset();
  }

  @override
  void dispose() {
    _next?.cancel();
    _glow.dispose();
    super.dispose();
  }

  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null, down = _down ? 3.5 : 0.0;
    return Semantics(
      container: true,
      button: true,
      enabled: on,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: on ? (_) => _press() : null,
        onTapCancel: on || widget.hold ? _leave : null,
        onTapUp: on || widget.hold ? (_) => _leave() : null,
        onTap: on
            ? () {
                // the finger that held it only lets go now
                if (_times > 0) return;
                final app = AppScope.of(context);
                if (!widget.quiet) app.tap();
                app.buzz(0);
                widget.onTap!();
              }
            : null,
        child: AnimatedScale(
          scale: _down ? 0.95 : 1,
          duration: Duration(milliseconds: _down ? 60 : 260),
          curve: _down ? Curves.easeOut : Curves.easeOutBack,
          // the glow repaints only the button, not the screen
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _glow,
              builder: (context, child) => CustomPaint(painter: _ButtonPainter(on ? widget.colors : Look.grey, down, widget.radius, widget.pulse ? 0.35 + 0.65 * _glow.value : 0), child: child),
              child: SizedBox(
                width: widget.width,
                height: widget.height,
                child: Padding(
                  padding: widget.pad.add(EdgeInsets.only(top: down, bottom: _ButtonPainter.lip)),
                  child: Center(widthFactor: widget.width == null ? 1 : null, child: widget.child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum Sign { pause, gear, lock, check, close, play, next, back, edit, plus, flag, talk, shuffle }

/// Simple drawn signs, so no icon font is needed.
class SignIcon extends StatelessWidget {
  const SignIcon(this.sign, {super.key, this.size = 22, this.color = Look.cream});

  final Sign sign;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _SignPainter(sign, color));
}

class _SignPainter extends CustomPainter {
  const _SignPainter(this.sign, this.color);

  final Sign sign;
  final Color color;

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 24);
    final p = Path();
    Path? stroke;
    switch (sign) {
      case Sign.pause:
        p
          ..addRRect(RRect.fromLTRBR(5, 4, 10, 20, const Radius.circular(1.8)))
          ..addRRect(RRect.fromLTRBR(14, 4, 19, 20, const Radius.circular(1.8)));
      case Sign.play:
        p
          ..moveTo(6, 3.6)
          ..lineTo(20.5, 12)
          ..lineTo(6, 20.4)
          ..close();
      case Sign.gear:
        p.fillType = PathFillType.evenOdd;
        for (var i = 0; i < 32; i++) {
          final a = (i + 0.5) * math.pi / 16, r = (i ~/ 2).isEven ? 10.4 : 7.6;
          final q = Offset(12 + r * math.cos(a), 12 + r * math.sin(a));
          i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
        }
        p
          ..close()
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 3.4));
      case Sign.lock:
        p.addRRect(RRect.fromLTRBR(4, 10.5, 20, 21.5, const Radius.circular(2.6)));
        stroke = Path()
          ..moveTo(7.6, 11)
          ..lineTo(7.6, 7.5)
          ..arcToPoint(const Offset(16.4, 7.5), radius: const Radius.circular(4.4))
          ..lineTo(16.4, 11);
      case Sign.check:
        stroke = Path()
          ..moveTo(4.5, 12.5)
          ..lineTo(10, 18)
          ..lineTo(19.5, 6.5);
      case Sign.next || Sign.back:
        final d = sign == Sign.next ? 1 : -1;
        stroke = Path()
          ..moveTo(12.0 - 4 * d, 5)
          ..lineTo(12.0 + 4 * d, 12)
          ..lineTo(12.0 - 4 * d, 19);
      case Sign.close:
        stroke = Path()
          ..moveTo(6, 6)
          ..lineTo(18, 18)
          ..moveTo(18, 6)
          ..lineTo(6, 18);
      case Sign.plus:
        stroke = Path()
          ..moveTo(12, 5)
          ..lineTo(12, 19)
          ..moveTo(5, 12)
          ..lineTo(19, 12);
      case Sign.shuffle:
        // two ways that cross, each with its arrowhead
        stroke = Path()
          ..moveTo(2.5, 7)
          ..lineTo(6, 7)
          ..cubicTo(11, 7, 12, 17, 17, 17)
          ..lineTo(19, 17)
          ..moveTo(2.5, 17)
          ..lineTo(6, 17)
          ..cubicTo(8, 17, 9.2, 15.6, 10.2, 13.9)
          ..moveTo(12.9, 9.9)
          ..cubicTo(13.9, 8.3, 15, 7, 17, 7)
          ..lineTo(19, 7);
        for (final y in const [7.0, 17.0]) {
          p
            ..moveTo(17.6, y - 4.4)
            ..lineTo(23.4, y)
            ..lineTo(17.6, y + 4.4)
            ..close();
        }
      case Sign.talk:
        p.fillType = PathFillType.evenOdd;
        p
          ..moveTo(6, 3.5)
          ..lineTo(18, 3.5)
          ..arcToPoint(const Offset(21.5, 7), radius: const Radius.circular(3.5))
          ..lineTo(21.5, 13)
          ..arcToPoint(const Offset(18, 16.5), radius: const Radius.circular(3.5))
          ..lineTo(12, 16.5)
          ..lineTo(6.6, 21.3)
          ..lineTo(7.2, 16.5)
          ..lineTo(6, 16.5)
          ..arcToPoint(const Offset(2.5, 13), radius: const Radius.circular(3.5))
          ..lineTo(2.5, 7)
          ..arcToPoint(const Offset(6, 3.5), radius: const Radius.circular(3.5))
          ..close();
        for (final x in const [7.6, 12.0, 16.4]) {
          p.addOval(Rect.fromCircle(center: Offset(x, 10), radius: 1.5));
        }
      case Sign.edit:
        p
          ..moveTo(4, 20)
          ..lineTo(5.4, 14.6)
          ..lineTo(15.4, 4.6)
          ..lineTo(19.4, 8.6)
          ..lineTo(9.4, 18.6)
          ..close();
      case Sign.flag:
        p
          ..moveTo(7.4, 4)
          ..lineTo(20, 4)
          ..lineTo(16.6, 8.6)
          ..lineTo(20, 13.2)
          ..lineTo(7.4, 13.2)
          ..close()
          ..addRRect(RRect.fromLTRBR(4, 3, 7, 21.5, const Radius.circular(1.4)));
    }
    Paint line(Color col, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = col;
    c.drawPath(p, line(Look.ink, 4.4));
    if (stroke != null) {
      c.drawPath(stroke, line(Look.ink, 8.2));
      c.drawPath(stroke, line(color, 4));
    }
    c.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SignPainter old) => old.sign != sign || old.color != color;
}

/// A coin and a number.
class GoldText extends StatelessWidget {
  const GoldText(this.amount, {super.key, this.size = 20, this.color = Look.cream, this.plus = false, this.short = false});

  final int amount;
  final double size;
  final Color color;
  final bool plus;

  /// A price on a small button. From ten million on every amount is short.
  final bool short;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.ltr,
        children: [
          Pic('ic_coin', width: size * 1.05, height: size * 1.05),
          SizedBox(width: size * 0.22),
          InkWords('${plus ? '+' : ''}${short || amount >= 10000000 ? brief(amount) : thousands(amount)}', size: size, color: color),
        ],
      );
}

/// One star, won or still open: everywhere the same painted one.
class StarMark extends StatelessWidget {
  const StarMark(this.on, {super.key, this.size = 24});

  final bool on;
  final double size;

  @override
  Widget build(BuildContext context) => on ? Pic('ic_star', width: size, height: size) : CustomPaint(size: Size.square(size), painter: const StarHole());
}

/// The empty place of a star.
class StarHole extends CustomPainter {
  const StarHole();

  /// Paints it with its middle at [at], for a star of the width [size].
  static void draw(Canvas c, Offset at, double size, [double turn = 0]) {
    c.drawPath(star5(at, size, turn), Paint()..color = Look.ink);
    // deeper than what is around it: dark at the top, light on the lower edge
    c.save();
    c.clipPath(star5(at, size * 0.88, turn));
    c.drawPaint(Paint()..color = const Color(0xFFA77F52));
    c.drawPath(star5(at - Offset(0, size * 0.035), size * 0.88, turn), Paint()..color = const Color(0xFF77512F));
    c.restore();
  }

  @override
  void paint(Canvas c, Size s) => draw(c, s.center(Offset.zero), s.width);

  @override
  bool shouldRepaint(StarHole old) => false;
}

/// [GoldText] that counts to its new amount.
class CountingGold extends StatelessWidget {
  const CountingGold(this.amount, {super.key, this.size = 20});

  final int amount;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<int>(
        tween: IntTween(begin: amount, end: amount),
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => GoldText(v, size: size),
      );
}

/// Dark rounded pill behind numbers.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.child, this.pad = const EdgeInsets.symmetric(horizontal: 12, vertical: 3), this.color = const Color(0xD94A2412)});

  final Widget child;
  final EdgeInsets pad;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18), border: Border.all(color: Look.ink, width: 2.2)),
        child: Padding(padding: pad, child: child),
      );
}

/// Inked progress bar. [mark] draws a small flag, for the best distance.
class InkBar extends StatelessWidget {
  const InkBar({super.key, required this.value, required this.colors, this.height = 14, this.fromRight = false, this.mark});

  final double value, height;
  final List<Color> colors;
  final bool fromRight;
  final double? mark;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0, 1).toDouble()),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => CustomPaint(size: Size(double.infinity, height), painter: _BarPainter(v, colors, fromRight, mark)),
      );
}

class _BarPainter extends CustomPainter {
  const _BarPainter(this.value, this.colors, this.fromRight, this.mark);

  final double value;
  final List<Color> colors;
  final bool fromRight;
  final double? mark;

  @override
  void paint(Canvas c, Size s) {
    final r = Radius.circular(s.height / 2), all = RRect.fromRectAndRadius(Offset.zero & s, r);
    c.drawRRect(all, Paint()..color = Look.ink);
    final inner = all.deflate(2.2);
    c.drawRRect(inner, Paint()..color = const Color(0xFF6E4327));
    c.save();
    c.clipRRect(inner);
    final len = inner.width * value;
    final fill = Rect.fromLTWH(fromRight ? inner.right - len : inner.left, inner.top, len, inner.height);
    c.drawRect(fill, Paint()..shader = ui.Gradient.linear(fill.topCenter, fill.bottomCenter, [colors[0], colors[1]]));
    c.drawRect(Rect.fromLTWH(fill.left, fill.top + 1, fill.width, fill.height * 0.28), Paint()..color = const Color(0x55FFFFFF));
    c.restore();
    if (mark != null && mark! > 0.02 && mark! < 0.995) {
      final x = fromRight ? inner.right - inner.width * mark! : inner.left + inner.width * mark!;
      c.drawLine(Offset(x, -3), Offset(x, s.height + 3), Paint()
        ..color = Look.ink
        ..strokeWidth = 4.6
        ..strokeCap = StrokeCap.round);
      c.drawLine(Offset(x, -3), Offset(x, s.height + 3), Paint()
        ..color = Look.gold
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.value != value || old.mark != mark || old.colors != colors;
}

class Toggle extends StatelessWidget {
  const Toggle({super.key, required this.on, required this.onTap, required this.label});

  final bool on;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        toggled: on,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            AppScope.of(context).tap();
            onTap();
          },
          child: SizedBox(
            width: 60,
            height: 33,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: on ? [Look.green[1], Look.green[0]] : [Look.grey[2], Look.grey[1]]),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: Look.ink, width: 2.6),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 28,
                  height: 28,
                  margin: const EdgeInsets.all(0.4),
                  decoration: BoxDecoration(color: Look.cream, shape: BoxShape.circle, border: Border.all(color: Look.ink, width: 2.4)),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The game's own logo. It needs no [ArtScope], so the loading screen has it too.
class Logo extends StatelessWidget {
  const Logo({super.key, required this.height});

  static const picture = AssetImage('assets/images/logo.webp');
  static const shape = 760 / 421;
  final double height;

  @override
  Widget build(BuildContext context) => Image(
        image: picture,
        width: height * shape,
        height: height,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'رمال Rimal',
        frameBuilder: (context, child, frame, now) => now ? child : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 200), child: child),
      );
}

/// Turning rays of light, for prizes.
class Rays extends StatefulWidget {
  const Rays({super.key, required this.size, this.color = const Color(0xFFFFE28A)});

  final double size;
  final Color color;

  @override
  State<Rays> createState() => _RaysState();
}

class _RaysState extends State<Rays> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  // the inner layer is drawn once and only turned; the outer keeps the turning
  // from repainting the screen
  Widget build(BuildContext context) => RepaintBoundary(child: RotationTransition(turns: _c, child: RepaintBoundary(child: CustomPaint(size: Size.square(widget.size), painter: _RayPainter(widget.color)))));
}

class _RayPainter extends CustomPainter {
  const _RayPainter(this.color);

  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero), r = s.width / 2, p = Path();
    for (var i = 0; i < 14; i++) {
      final a = i * math.pi / 7;
      p
        ..moveTo(at.dx, at.dy)
        ..lineTo(at.dx + r * math.cos(a - 0.11), at.dy + r * math.sin(a - 0.11))
        ..lineTo(at.dx + r * math.cos(a + 0.11), at.dy + r * math.sin(a + 0.11))
        ..close();
    }
    c.drawPath(p, Paint()..shader = ui.Gradient.radial(at, r, [color.withValues(alpha: 0.75), color.withValues(alpha: 0)]));
    c.drawCircle(at, r * 0.7, Paint()..shader = ui.Gradient.radial(at, r * 0.7, [color.withValues(alpha: 0.7), color.withValues(alpha: 0)]));
  }

  @override
  bool shouldRepaint(_RayPainter old) => false;
}

/// Fades and pops its child in once.
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child, this.delay = 0, this.from = 0.7, this.rise = 0});

  final Widget child;

  /// Share of the animation spent waiting, 0-0.8.
  final double delay;
  final double from, rise;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 460),
        curve: Interval(delay, 1),
        builder: (context, t, child) {
          final k = Curves.easeOutBack.transform(t);
          return Opacity(opacity: math.min(1, t * 2.5), child: Transform.translate(offset: Offset(0, rise * (1 - k)), child: Transform.scale(scale: from + (1 - from) * k, child: child)));
        },
        // drawn once, then only moved and faded
        child: RepaintBoundary(child: child),
      );
}

/// Whatever opens over a screen: when [child] becomes null it fades away
/// instead of vanishing. While it leaves, taps go to the screen below.
class Shown extends StatelessWidget {
  const Shown(this.child, {super.key});

  final Widget? child;

  static Widget _expand(Widget? now, List<Widget> before) => Stack(fit: StackFit.expand, children: [...before, ?now]);

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: Duration.zero,
        reverseDuration: const Duration(milliseconds: 170),
        layoutBuilder: _expand,
        transitionBuilder: (child, a) => AnimatedBuilder(
          animation: a,
          child: child,
          builder: (context, child) => IgnorePointer(
            ignoring: a.status == AnimationStatus.reverse,
            child: Opacity(opacity: a.value, child: Transform.scale(scale: 0.95 + 0.05 * a.value, child: child)),
          ),
        ),
        child: child ?? const SizedBox.shrink(key: ValueKey('nothing')),
      );
}

/// The next screen opens inside a growing eight-pointed star.
class StarDoor extends StatelessWidget {
  const StarDoor({super.key, required this.child});

  final Widget child;

  static Widget _expand(Widget? now, List<Widget> before) => Stack(fit: StackFit.expand, children: [...before, ?now]);

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 620),
        layoutBuilder: _expand,
        transitionBuilder: (child, a) => AnimatedBuilder(
          animation: a,
          child: child,
          builder: (context, child) {
            // the old screen stays whole underneath until it is covered
            final leaving = a.status == AnimationStatus.reverse, t = leaving || a.isCompleted ? 1.0 : Curves.easeInOutCubic.transform(a.value);
            return CustomPaint(
              foregroundPainter: _StarEdge(t),
              child: ClipPath(clipper: _StarClip(t), clipBehavior: t < 1 ? Clip.antiAlias : Clip.none, child: IgnorePointer(ignoring: leaving, child: _Still(on: leaving, child: child!))),
            );
          },
        ),
        child: child,
      );
}

/// Holds a screen still, as one picture, while the next one opens over it.
/// Otherwise the phone draws two whole screens in every frame of the door,
/// and that is the heaviest moment of the game.
class _Still extends StatefulWidget {
  const _Still({required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  State<_Still> createState() => _StillState();
}

class _StillState extends State<_Still> {
  late final _shot = SnapshotController(allowSnapshotting: widget.on);

  @override
  void didUpdateWidget(_Still old) {
    super.didUpdateWidget(old);
    _shot.allowSnapshotting = widget.on;
  }

  @override
  void dispose() {
    _shot.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // the picture is taken as sharp as the screen is, not as the stage counts
    final mq = MediaQuery.of(context), scale = context.dependOnInheritedWidgetOfExactType<Stage>()?.scale ?? 1;
    return MediaQuery(
      data: mq.copyWith(devicePixelRatio: mq.devicePixelRatio * scale),
      child: SnapshotWidget(controller: _shot, mode: SnapshotMode.permissive, autoresize: true, child: MediaQuery(data: mq, child: widget.child)),
    );
  }
}

/// The star that covers the whole screen when [t] is 1.
Path _door(Size s, double t) => star8(s.center(Offset.zero), 0.72 * math.sqrt(s.width * s.width + s.height * s.height) * t, 0.5 * (1 - t));

class _StarClip extends CustomClipper<Path> {
  const _StarClip(this.t);

  final double t;

  @override
  Path getClip(Size size) => t >= 1 ? (Path()..addRect(Offset.zero & size)) : _door(size, t);

  @override
  bool shouldReclip(_StarClip old) => old.t != t;
}

class _StarEdge extends CustomPainter {
  const _StarEdge(this.t);

  final double t;

  @override
  void paint(Canvas c, Size s) {
    if (t <= 0 || t >= 1) return;
    final path = _door(s, t);
    for (final (width, color) in const [(15.0, Look.ink), (7.0, Look.gold)]) {
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_StarEdge old) => old.t != t;
}

/// Dark glass behind sheets. Tapping it calls [onTap].
class Shade extends StatelessWidget {
  const Shade({super.key, this.onTap, this.alpha = 0.6});

  final VoidCallback? onTap;
  final double alpha;

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: alpha),
            duration: const Duration(milliseconds: 180),
            builder: (context, a, _) => ColoredBox(color: Color.fromRGBO(30, 12, 14, a)),
          ),
        ),
      );
}
