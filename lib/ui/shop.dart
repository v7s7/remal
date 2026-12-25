import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import '../core/sim.dart';
import '../game/art.dart';
import 'figures.dart';
import 'kit.dart';
import 'numbers.dart';
import 'pages.dart';

enum ShopTab { weapons, heroes, outfits }

/// The most power a weapon of the game has.
final int mostPower = [for (final w in weapons) weaponPower(w.id)].reduce(math.max);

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
  const ShopPage({super.key, required this.onBack, required this.onBag});

  final VoidCallback onBack, onBag;

  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  ShopTab _tab = ShopTab.weapons;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile;
    return GamePage(
      title: s.shop,
      onBack: widget.onBack,
      end: const GoldSign(),
      middle: PageTabs<ShopTab>(now: _tab, onTap: (t) => setState(() => _tab = t), all: [(ShopTab.weapons, s.weaponsTab, null), (ShopTab.heroes, s.heroesTab, null), (ShopTab.outfits, s.outfits, null)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        PopIn(
          key: ValueKey((_tab, p.arm, p.hero)),
          from: 1.15,
          child: SizedBox(
            height: 26,
            child: Row(children: [
              Container(width: 17, height: 17, decoration: BoxDecoration(color: Look.gold, borderRadius: BorderRadius.circular(5), border: Border.all(color: Look.ink, width: 2))),
              const SizedBox(width: 9),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Words(_tab == ShopTab.weapons ? s.armNow(p.arm, weaponPower(p.arm)) : (_tab == ShopTab.heroes ? s.heroNow(p.hero) : s.outfitsHow), size: 17, weight: 700, color: Look.brown))),
            ]),
          ),
        ),
        const SizedBox(height: 9),
        Expanded(
          child: switch (_tab) {
            ShopTab.weapons => _weapons(app),
            ShopTab.heroes => _heroes(app),
            ShopTab.outfits => _outfits(app),
          },
        ),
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
            picture: Padding(padding: const EdgeInsets.all(8), child: WeaponPic(i)),
            name: s.weaponName(i),
            under: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                height: 27,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Row(children: [
                    Words(s.power, size: 15.5, weight: 600, color: Look.brown),
                    const SizedBox(width: 8),
                    Words('${weaponPower(i)}', size: 26, big: true),
                    if (weaponPower(i) > now) ...[const SizedBox(width: 9), Stronger(weaponPower(i) / now - 1)],
                  ]),
                ),
              ),
              const SizedBox(height: 5),
              PowerBar(mine: now / mostPower, then: weaponPower(i) / mostPower),
              const SizedBox(height: 5),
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
            under: Words(s.heroText(i), size: 15, weight: 600, lines: 4, color: Look.brown),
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
            name: s.heroName(h),
            text: 3,
            under: Words(s.outfitNo(o + 1), size: 15, weight: 600, lines: 2, color: Look.brown),
            foot: PriceButton(outfitPrices[o], label: '${s.buyFor} ${s.heroName(h)} ${s.outfitNo(o + 1)}', onTap: () {
              if (!p.buyOutfit(h, o)) return;
              bought(app);
              app.changed();
              wearHero(context, h, o);
            }),
          ),
      ],
    );
  }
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

// ---- the three upgrades ----

/// Weapon, fire rate and gold: what they are now, what one more level makes of
/// them, and what it costs.
class UpgradePage extends StatelessWidget {
  const UpgradePage({super.key, required this.onBack, required this.onBuy});

  final VoidCallback onBack;
  final void Function(Upgrade) onBuy;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, now = p.loadout(p.era);
    // what the card is about, and the hero with one more level of it
    (Stat, Loadout) next(Upgrade u) => switch (u) {
          Upgrade.weapon => (Stat.damage, now.having(weapon: now.weapon + 1)),
          Upgrade.rate => (Stat.speed, now.having(rate: now.rate + 1)),
          Upgrade.income => (Stat.gold, now.having(income: now.income + 1)),
        };
    Widget card(Upgrade u) {
      final max = p.maxed(u);
      final (stat, then) = next(u);
      return Expanded(
        child: Slab(
          glow: p.canBuy(u),
          pad: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(children: [
            Expanded(child: Center(child: Pic(switch (u) { Upgrade.weapon => 'ic_weapon', Upgrade.rate => 'ic_rate', Upgrade.income => 'ic_gold' }, height: 108))),
            FittedBox(fit: BoxFit.scaleDown, child: Words(s.upgradeName(u), size: 27, big: true)),
            const SizedBox(height: 2),
            SizedBox(
              height: 21,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(children: [Words('${s.level} ${p.level(u)}', size: 16, weight: 600, color: Look.brown), if (u == Upgrade.weapon) ...[const SizedBox(width: 9), FiveBars(p.level(u))]]),
              ),
            ),
            const SizedBox(height: 7),
            // the number he has now, and the one he gets
            SizedBox(
              height: 32,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(children: [
                  Words(statName(s, stat), size: 16.5, weight: 600, color: Look.brown),
                  const SizedBox(width: 9),
                  PopIn(key: ValueKey(p.level(u)), from: 1.5, child: Change(stat, now, max ? null : then, size: 27)),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            if (max) SizedBox(height: 56, child: Center(child: InkWords(s.max, size: 26, color: Look.gold))) else PriceButton(p.cost(u), height: 56, size: 25, label: s.upgradeName(u), onTap: () => onBuy(u)),
          ]),
        ),
      );
    }

    return GamePage(
      title: s.upgrades,
      onBack: onBack,
      end: const GoldSign(),
      child: Row(children: [for (final (i, u) in Upgrade.values.indexed) ...[if (i > 0) const SizedBox(width: 16), card(u)]]),
    );
  }
}

/// Five small bars that fill up toward the next bow.
class FiveBars extends StatelessWidget {
  const FiveBars(this.level, {super.key});

  final int level;

  @override
  Widget build(BuildContext context) {
    final full = nextBowLevel(level) == null ? 5 : level % 5;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < 5; i++)
        Container(
          width: 15,
          height: 10,
          margin: const EdgeInsetsDirectional.only(end: 3),
          decoration: BoxDecoration(
            color: i < full ? const Color(0xFFF2A32B) : const Color(0xFFD9BE8F),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: Look.ink, width: 1.6),
          ),
        ),
    ]);
  }
}
