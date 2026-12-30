import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../core/art_data.g.dart';
import '../core/balance.dart';
import '../core/sim.dart' show Helper;
import '../game/art.dart';
import '../game/creature.dart';
import '../game/hero.dart';
import 'kit.dart';

/// His falcon, his net or his dog.
String helperPic(Helper? h) => switch (h) { Helper.net => 'ic_net', Helper.hound => 'fx_hound1', _ => 'fx_falcon0' };

/// An enemy as a picture, exactly as in the run. Who throws boulders lifts one: without it he would stand there with empty hands
/// in the air. And who has a round shield holds it: without it he looks like the one who has none.
class FoePic extends StatelessWidget {
  const FoePic(this.id, {super.key, this.width, this.height, this.secret = false});

  final String id;
  final double? width, height;

  /// Not met yet: only his shape is seen, all black, and his name is a question mark ([S.unknown]).
  final bool secret;

  @override
  Widget build(BuildContext context) {
    final d = enemies[id]!, tint = secret ? const Color(0xFF160A04) : null;
    if (d.buckler) {
      // it stands out a little in front of him
      final (x, y, size) = d.bucklerAt;
      final wide = size * 0.86, out = math.max(0.0, wide / 2 - x - d.w / 2);
      return SizedBox(
        width: width,
        height: height,
        child: FittedBox(
          child: SizedBox(
            width: d.w + out,
            height: d.h,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(right: 0, bottom: 0, child: Pic(d.art, width: d.w, height: d.h, tint: tint)),
              Positioned(left: out + d.w / 2 + x - wide / 2, top: d.h + y - size / 2, child: Pic('ic_buckler', width: wide, height: size, fit: BoxFit.fill, tint: tint)),
            ]),
          ),
        ),
      );
    }
    if (id != 'chief' && id != 'volcano') return Pic(d.art, width: width, height: height, tint: tint);
    final (w, h) = spriteSize['fx_boulder']!;
    final x = d.w * (id == 'volcano' ? 0.06 : -0.02), over = h * 0.5 - d.h * 0.05;
    return SizedBox(
      width: width,
      height: height,
      child: FittedBox(
        child: SizedBox(
          width: d.w,
          height: d.h + over,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(left: d.w / 2 + x - w / 2, top: 0, child: Pic('fx_boulder', width: w, height: h, tint: tint)),
            Positioned(left: 0, bottom: 0, child: Pic(d.art, width: d.w, height: d.h, tint: tint)),
          ]),
        ),
      ),
    );
  }
}

/// A hero with his weapon, standing. It loads his pictures itself and keeps
/// showing the last one until they are there.
class HeroView extends StatefulWidget {
  const HeroView({super.key, required this.hero, required this.outfit, required this.arm, required this.height, this.dog = false});

  final int hero, outfit, arm;

  /// The hunter's dog stands beside him.
  final bool dog;

  /// From his feet to the top of his head.
  final double height;

  @override
  State<HeroView> createState() => _HeroViewState();
}

class _HeroViewState extends State<HeroView> with SingleTickerProviderStateMixin {
  /// Moves the wind in his clothes.
  final ValueNotifier<double> _t = ValueNotifier(0);
  late final Ticker _ticker = createTicker((d) => _t.value = d.inMicroseconds / 1e6);
  Art? _art;
  HeroPainter? _painter;
  Creature? _dog;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  void _refresh() {
    if (!widget.dog || widget.hero != hunter) {
      _dog = null;
    } else if (_dog == null && _art!.has(houndDef.art)) {
      _dog = Creature(houndDef, _art![houndDef.art]);
    } else if (_dog == null) {
      _art!.need([houndDef.art]);
    }
    final now = _painter;
    if (now != null && now.art == _art && now.hero == widget.hero && now.outfit == widget.outfit && now.arm == weapons[widget.arm]) return;
    final pics = Art.show(widget.hero, widget.outfit);
    if (_art!.hasAll(pics)) {
      _painter = HeroPainter(_art!, hero: widget.hero, outfit: widget.outfit, arm: widget.arm);
    } else {
      _art!.need(pics);
    }
  }

  void _loaded() => mounted ? setState(_refresh) : null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final art = ArtScope.of(context);
    if (art != _art) {
      _art?.removeListener(_loaded);
      _art = art..addListener(_loaded);
    }
    _refresh();
  }

  @override
  void didUpdateWidget(HeroView old) {
    super.didUpdateWidget(old);
    _refresh();
  }

  @override
  void dispose() {
    _art?.removeListener(_loaded);
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  // its own layer: it moves all the time, the screen around it does not
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: Size(widget.height * 0.72, widget.height), painter: _painter == null ? null : _HeroPaint(_painter!, _t, _dog)));
}

class _HeroPaint extends CustomPainter {
  _HeroPaint(this.hero, this.time, this.dog) : super(repaint: time);

  final HeroPainter hero;
  final Creature? dog;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas c, Size s) {
    final k = s.height / 101;
    // the two of them stand in the middle together
    c.translate(s.width / 2 + (dog == null ? -11 : 8) * k, s.height);
    c.scale(k);
    c.drawOval(
      const Rect.fromLTWH(-28, -5, 60, 9),
      Paint()
        ..color = const Color(0x8C200A06)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    hero.stand(c, t: time.value);
    if (dog case final Creature d) {
      c.save();
      // a little before him, so that its head is not behind his thobe
      c.translate(-35, 3);
      c.drawOval(
        const Rect.fromLTWH(-27, -4, 52, 7),
        Paint()
          ..color = const Color(0x73200A06)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
      // painted looking to the left, like everybody who comes toward him
      c.scale(-1, 1);
      d.draw(c, time.value * 1.6, 0, bend: 0.35);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_HeroPaint old) => old.hero != hero || old.dog != dog;
}

/// Head and shoulders, for the cards.
class HeroFace extends StatelessWidget {
  const HeroFace({super.key, required this.hero, required this.outfit, this.dim = false});

  final int hero, outfit;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final art = ArtScope.of(context), name = Art.heroPic(hero, outfit, 'bow');
    return ListenableBuilder(
      listenable: art,
      builder: (context, _) {
        if (!art.has(name)) {
          art.need([name]);
          return const SizedBox.expand();
        }
        return CustomPaint(size: Size.infinite, painter: _FacePaint(art, name, heroPart['${heroes[hero].id}_bow']!, dim));
      },
    );
  }
}

class _FacePaint extends CustomPainter {
  const _FacePaint(this.art, this.name, this.part, this.dim);

  final Art art;
  final String name;
  final (double, double, double, double) part;
  final bool dim;

  @override
  void paint(Canvas c, Size s) {
    // 44 units around his head fill the height of the card
    final img = art[name], k = s.height / 44, px = img.width / part.$3;
    c.clipRect(Offset.zero & s);
    if (dim) c.saveLayer(Offset.zero & s, Paint()..colorFilter = const ColorFilter.mode(Color(0x99C9A878), BlendMode.srcATop));
    c.translate(s.width / 2 - 1.5 * k, 48.5 * k);
    c.scale(k);
    c.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), 60 * px),
      Rect.fromLTWH(part.$1, part.$2, part.$3, 60),
      Paint()..filterQuality = FilterQuality.medium,
    );
    if (dim) c.restore();
  }

  @override
  bool shouldRepaint(_FacePaint old) => old.name != name || old.dim != dim;
}

/// A weapon lying across its card.
class WeaponPic extends StatelessWidget {
  const WeaponPic(this.id, {super.key, this.dim = false});

  final int id;
  final bool dim;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final bow = weapons[id].isBow, shape = weaponShape[id][0], tint = dim ? const Color(0x80C9A878) : null;
        // bows lie almost flat, so all of them can be compared at one size
        if (bow) {
          final long = math.min(box.maxWidth * 0.98, box.maxHeight * 2.4);
          return Center(
            child: OverflowBox(
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              child: Transform.rotate(angle: 1.24, child: Pic('wp_$id', width: long * shape, height: long, tint: tint)),
            ),
          );
        }
        final long = math.min(box.maxWidth * 0.98, box.maxHeight * 2.6);
        return Center(child: Transform.rotate(angle: -0.22, child: Pic('wp_$id', width: long, height: long / shape, tint: tint)));
      });
}
