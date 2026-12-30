import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import '../core/faces.dart';
import '../game/art.dart';
import 'faces.dart';
import 'figures.dart';
import 'kit.dart';
import 'numbers.dart';
import 'pages.dart';
import 'strike_button.dart';

enum ShopTab { weapons, heroes, outfits, faces }

/// How to get a weapon that gold cannot buy.
String weaponHow(App app, int i) {
  final w = weapons[i], s = app.s;
  return w.id == firstGun || w.afterEra >= 0 ? s.afterBoss(eras[math.max(0, w.afterEra)].boss) : s.atWeaponLevel(w.atLevel);
}

/// He buys something: the sounds of it.
void bought(App app) {
  app.sfx.play('coins');
  app.sfx.play('levelup', volume: 0.7);
  app.buzz(3);
}

/// Puts a hero on. He goes into a run only when all his pictures are there.
Future<void> wearHero(BuildContext context, int hero, int outfit) async {
  final app = AppScope.read(context), art = ArtScope.of(context);
  await art.need([...Art.show(hero, outfit), ...Art.fight(hero, outfit)]);
  if (!context.mounted) return;
  app.profile.useHero(hero, outfit);
  app.changed();
}

/// What he does not have yet, with what it gives him and what it costs.
class ShopPage extends StatefulWidget {
  const ShopPage({super.key, required this.onBack, required this.onBag, required this.onDeed});

  /// Leads to the place where a picture is earned.
  final void Function(Deed, int) onDeed;

  final VoidCallback onBack, onBag;

  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  ShopTab _tab = ShopTab.weapons;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile;
    final line = PopIn(
      key: ValueKey((_tab, p.arm, p.hero)),
      from: 1.15,
      child: SizedBox(
        height: 26,
        child: Row(children: [
          _tab == ShopTab.weapons ? const CustomPaint(size: Size(17, 15), painter: PinPainter()) : Container(width: 17, height: 17, decoration: BoxDecoration(color: Look.gold, borderRadius: BorderRadius.circular(5), border: Border.all(color: Look.ink, width: 2))),
          const SizedBox(width: 9),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Words(switch (_tab) { ShopTab.weapons => s.armNow(p.arm), ShopTab.heroes => s.heroNow(p.hero), ShopTab.outfits => s.outfitsHow, ShopTab.faces => s.facesHow }, size: 17, weight: 700, color: Look.brown))),
        ]),
      ),
    );
    // under the outfits it is only a note, so the outfits come first
    final below = _tab == ShopTab.outfits;
    return GamePage(
      title: s.shop,
      onBack: widget.onBack,
      end: const GoldSign(),
      middle: PageTabs<ShopTab>(now: _tab, onTap: (t) => setState(() => _tab = t), all: [(ShopTab.weapons, s.weaponsTab, null), (ShopTab.heroes, s.heroesTab, null), (ShopTab.outfits, s.outfits, null), (ShopTab.faces, s.faces, null)], width: 100),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!below) ...[line, const SizedBox(height: 9)],
        Expanded(
          child: switch (_tab) {
            ShopTab.weapons => _weapons(app),
            ShopTab.heroes => _heroes(app),
            ShopTab.outfits => _outfits(app),
            ShopTab.faces => _faces(app),
          },
        ),
        if (below) ...[const SizedBox(height: 9), line],
      ]),
    );
  }

  /// The one he should look at: the best that his gold reaches.
  T? _pick<T>(Iterable<T> all, int Function(T) price, num Function(T) worth) {
    final gold = AppScope.read(context).profile.gold, can = [for (final x in all) if (price(x) > 0 && price(x) <= gold) x];
    return can.isEmpty ? null : can.reduce((a, b) => worth(b) > worth(a) ? b : a);
  }

  Widget _weapons(App app) {
    final p = app.profile, s = app.s, now = weaponPower(p.arm), list = [for (final w in weapons) if (!p.ownsArm(w.id)) w.id]..sort((a, b) => weaponPower(a) - weaponPower(b));
    final best = _pick(list.where((i) => weaponPower(i) > now), (i) => weapons[i].price, weaponPower);
    return _Shelf(
      key: const ValueKey('weapons'),
      onEmpty: widget.onBag,
      children: [
        for (final i in list)
          _Card(
            glow: i == best,
            picture: Stack(fit: StackFit.expand, children: [
              Padding(padding: const EdgeInsets.fromLTRB(8, 12, 8, 6), child: WeaponPic(i)),
              // a weapon points up to the right, so this corner is free in both languages
              if (weaponPower(i) > now) Positioned(top: 6, left: 7, child: Stronger(weaponPower(i) / now - 1, size: 14)),
            ]),
            name: s.weaponName(i),
            text: 13,
            under: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 3),
              StatLines(i, small: true),
              const SizedBox(height: 4),
              Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: Words(s.weaponText(i), size: 14.5, weight: 600, lines: 2, color: Look.brown))),
            ]),
            foot: weapons[i].price > 0
                ? PriceButton(weapons[i].price, label: '${s.buyFor} ${s.weaponName(i)}', onTap: () {
                    if (!p.buyArm(i)) return;
                    p.useArm(i);
                    bought(app);
                    app.changed();
                  })
                : LockLine(weaponHow(app, i)),
          ),
      ],
    );
  }

  Widget _heroes(App app) {
    final p = app.profile, s = app.s, list = [for (var i = 0; i < heroes.length; i++) if (!p.ownsHero(i)) i], best = _pick(list, (i) => heroes[i].price, (i) => heroes[i].price);
    return _Shelf(
      key: const ValueKey('heroes'),
      onEmpty: widget.onBag,
      children: [
        for (final i in list)
          _Card(
            glow: i == best,
            picture: HeroFace(hero: i, outfit: 0),
            name: s.heroName(i),
            text: 7,
            under: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Words(s.heroText(i), size: 15, weight: 600, lines: 3, color: Look.brown),
              const SizedBox(height: 4),
              Expanded(child: Align(alignment: AlignmentDirectional.topStart, child: StrikeLine(i, size: 14, lines: 3))),
            ]),
            foot: heroes[i].price > 0
                ? PriceButton(heroes[i].price, label: '${s.buyFor} ${s.heroName(i)}', onTap: () {
                    if (!p.buyHero(i)) return;
                    bought(app);
                    app.changed();
                    wearHero(context, i, 0);
                  })
                : LockLine(s.afterBoss(eras[heroes[i].afterEra].boss)),
          ),
      ],
    );
  }

  /// Only for heroes he has: his own first.
  Widget _outfits(App app) {
    final p = app.profile, s = app.s;
    final list = [
      for (final h in [p.hero, for (var i = 0; i < heroes.length; i++) if (i != p.hero && p.ownsHero(i)) i])
        for (var o = 1; o < outfitPrices.length; o++)
          if (!p.ownsOutfit(h, o)) (h, o),
    ];
    return _Shelf(
      key: const ValueKey('outfits'),
      onEmpty: widget.onBag,
      children: [
        for (final (h, o) in list)
          _Card(
            picture: HeroFace(hero: h, outfit: o),
            name: s.outfitName(h, o),
            text: 3,
            under: Words(s.heroName(h), size: 15, weight: 600, lines: 2, color: Look.brown),
            foot: PriceButton(outfitPrices[o], label: '${s.buyFor} ${s.outfitName(h, o)}, ${s.heroName(h)}', onTap: () {
              if (!p.buyOutfit(h, o)) return;
              bought(app);
              app.changed();
              wearHero(context, h, o);
            }),
          ),
      ],
    );
  }

  Widget _faces(App app) {
    final list = [for (final n in faceOrder) if (!app.profile.ownsFace(n)) n];
    return list.isEmpty ? _Shelf(onEmpty: widget.onBag, children: const []) : _FaceShelf(list, onDeed: widget.onDeed);
  }
}

/// Pictures for his profile in two rows: what gold buys first, then what he can
/// earn.
class _FaceShelf extends StatelessWidget {
  const _FaceShelf(this.list, {required this.onDeed});

  final List<int> list;
  final void Function(Deed, int) onDeed;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final app = AppScope.of(context), s = app.s, rows = math.max(2, (box.maxHeight / 160).floor());
        const gap = 10.0;
        // the painting is as high as the card, and beside it stands what it costs
        final tall = (box.maxHeight - 6 - gap * (rows - 1)) / rows, wide = tall + 122;
        final seen = math.max(1, (box.maxWidth / (wide + gap)).floor()), fits = (list.length / rows).ceil() <= seen;
        return GridView.builder(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: const EdgeInsets.all(3),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: rows, mainAxisSpacing: gap, crossAxisSpacing: gap, mainAxisExtent: fits ? wide : (box.maxWidth - 6 - gap * seen) / (seen + 0.25)),
          itemCount: list.length,
          itemBuilder: (context, at) {
            final n = list[at], f = faceOf(n)!;
            return Slab(
              colors: f.price > 0 ? const [Color(0xFFFFF9EA), Color(0xFFFFF9EA)] : const [Color(0xFFF1E0B8), Color(0xFFF1E0B8)],
              pad: EdgeInsets.zero,
              child: Row(children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: const BoxDecoration(border: BorderDirectional(end: BorderSide(color: Look.ink, width: 2.5))),
                    child: FacePic(n),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(9, 8, 9, 10),
                    child: Column(children: [
                      Expanded(child: Center(child: Words(s.faceName(f), size: 20, big: true, lines: 2, align: TextAlign.center))),
                      if (f.price > 0)
                        PriceButton(f.price, height: 42, size: 20, label: '${s.buyFor} ${s.faceName(f)}', onTap: () => buyFace(app, n))
                      else
                        WayButton(s.faceHow(f), height: 46, size: 12.5, arrow: false, onTap: () => onDeed(f.deed!, f.need)),
                    ]),
                  ),
                ),
              ]),
            );
          },
        );
      });
}

/// Cards side by side, about four at a time. More of them can be pushed in.
class _Shelf extends StatelessWidget {
  const _Shelf({super.key, required this.children, required this.onEmpty});

  final List<Widget> children;
  final VoidCallback onEmpty;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    if (children.isEmpty) {
      return Center(
        child: Slab(
          width: 400,
          pad: const EdgeInsets.fromLTRB(24, 18, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Pic('ic_chest_open', height: 78),
            const SizedBox(height: 8),
            Words(s.allYours, size: 25, big: true),
            const SizedBox(height: 14),
            Chunky(height: 50, width: 230, onTap: onEmpty, child: InkWords(s.collection, size: 22)),
          ]),
        ),
      );
    }
    return LayoutBuilder(builder: (context, box) {
      const gap = 14.0;
      // with more than fit, the next one looks in from the side
      final n = children.length, seen = math.max(1.0, (box.maxWidth / 222).floorToDouble()), fits = n <= seen, wide = fits ? math.min(236.0, (box.maxWidth - 8 - gap * (seen - 1)) / seen) : (box.maxWidth - gap * seen) / (seen + 0.28);
      return ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.all(4),
        itemCount: n,
        separatorBuilder: (_, _) => const SizedBox(width: gap),
        itemBuilder: (context, i) => SizedBox(width: wide, child: children[i]),
      );
    });
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.picture, required this.name, required this.under, required this.foot, this.glow = false, this.text = 11});

  final Widget picture, under, foot;

  /// How much of the card the words take, next to ten parts of picture.
  final int text;
  final String name;
  final bool glow;

  @override
  Widget build(BuildContext context) => Slab(
        glow: glow,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            flex: 10,
            child: DecoratedBox(
              decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFBCB8C), Color(0xFFDF8F52)]), border: Border(bottom: BorderSide(color: Look.ink, width: 2.2))),
              child: Padding(padding: const EdgeInsets.fromLTRB(2, 2, 2, 2), child: picture),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 6, 13, 2),
            child: Align(alignment: AlignmentDirectional.centerStart, child: FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 20, big: true))),
          ),
          Expanded(flex: text, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 13), child: under)),
          Padding(padding: const EdgeInsets.fromLTRB(12, 5, 12, 12), child: foot),
        ]),
      );
}
