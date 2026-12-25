import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import '../core/book.dart';
import '../core/profile.dart';
import '../core/sim.dart';
import 'book_tab.dart';
import 'figures.dart';
import 'gear_tab.dart';
import 'kit.dart';
import 'numbers.dart';
import 'pages.dart';
import 'shop.dart';

/// The pages of the collection.
enum BagPage { gear, heroes, weapons, foes }

/// His bag: gear, heroes with their outfits, and weapons. What they do, what
/// they cost, and how to get them.
class Collection extends StatefulWidget {
  const Collection({super.key, required this.onClose, required this.onLevel, this.page = BagPage.gear});

  final VoidCallback onClose;

  /// Shows a level on the map.
  final void Function(int) onLevel;
  final BagPage page;

  @override
  State<Collection> createState() => _CollectionState();
}

class _CollectionState extends State<Collection> {
  bool _ready = false;
  late BagPage _page = widget.page;

  /// What he is looking at now, owned or not.
  int _hero = 0, _outfit = 0, _arm = 0, _piece = 0;
  String _foe = book.first.first;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final p = AppScope.of(context).profile;
    _hero = p.hero;
    _outfit = p.outfits[p.hero];
    _arm = p.arm;
    // something new first, then what he wears
    _piece = p.newGear.isNotEmpty ? p.newGear.last : (p.wears.isEmpty ? 0 : p.wears.values.first);
    // what he wears already needs no mark
    p.newGear.removeWhere((i) => i == _piece || p.wearing(i));
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? AppScope.of(context).changed() : null);
    _foe = p.felled.keys.where(p.bookReady).firstOrNull ?? _foe;
  }

  /// Each page shows its own choice together with what he really wears.
  void _tab(App app, BagPage page) => setState(() {
        _page = page;
        final p = app.profile;
        if (page != BagPage.heroes) {
          _hero = p.hero;
          _outfit = p.outfits[p.hero];
        }
        if (page != BagPage.weapons) _arm = p.arm;
      });

  void _choose(App app, int piece) {
    setState(() => _piece = piece);
    if (app.profile.newGear.remove(piece)) app.changed();
  }

  void _takeBook(App app) {
    if (app.profile.takeBook(_foe) == 0) return;
    app.sfx.play('coins');
    app.buzz(2);
    app.changed();
  }

  void _improve(App app) {
    if (!app.profile.improve(_piece)) return;
    app.sfx.play('upgrade_weapon');
    app.buzz(2);
    app.changed();
  }

  void _wear(App app, VoidCallback what) {
    what();
    app.sfx.play('bow_nock');
    app.buzz(1);
    app.changed();
  }

  void _buyHero(App app) {
    if (!app.profile.buyHero(_hero)) return;
    bought(app);
    app.changed();
    wearHero(context, _hero, _outfit);
  }

  void _buyOutfit(App app) {
    if (!app.profile.buyOutfit(_hero, _outfit)) return;
    bought(app);
    app.changed();
    wearHero(context, _hero, _outfit);
  }

  void _buyArm(App app) {
    if (!app.profile.buyArm(_arm)) return;
    app.profile.useArm(_arm);
    bought(app);
    app.changed();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s;
    return GamePage(
      title: s.collection,
      onBack: widget.onClose,
      end: const GoldSign(),
      middle: PageTabs<BagPage>(
        width: 100,
        now: _page,
        onTap: (page) => _tab(app, page),
        all: [for (final page in BagPage.values) (page, switch (page) { BagPage.gear => s.gearTitle, BagPage.heroes => s.heroesTab, BagPage.weapons => s.weaponsTab, BagPage.foes => s.enemiesHere }, null)],
      ),
      child: switch (_page) {
        BagPage.weapons => _weapons(app),
        BagPage.gear => _halves(41, SceneCard(hero: _hero, outfit: _outfit, arm: _arm, over: GearSlots(chosen: _piece, onTap: (i) => _choose(app, i))), GearTab(chosen: _piece, totals: _totals(p), onChoose: (i) => _choose(app, i), action: _action(app), onImprove: () => _improve(app), onLevel: widget.onLevel)),
        BagPage.heroes => _halves(31, SceneCard(hero: _hero, outfit: _outfit, arm: _arm), _heroes(app)),
        BagPage.foes => _halves(28, Column(children: [Expanded(child: SceneCard(hero: _hero, outfit: _outfit, arm: _arm, instead: BookLook(_foe))), const SizedBox(height: 11), _action(app)]), BookTab(chosen: _foe, onChoose: (id) => setState(() => _foe = id), onTake: () => _takeBook(app))),
      },
    );
  }

  Widget _halves(int part, Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(flex: part, child: a), const SizedBox(width: 18), Expanded(flex: 98 - part, child: b)]);

  Widget _totals(Profile p) => Totals(now: p.loadout(p.era), then: _then(p));

  /// The hero with what he is looking at: another weapon or hero, a piece he
  /// could wear, or the next step of the piece he wears.
  Loadout? _then(Profile p) => switch (_page) {
        BagPage.weapons => _arm == p.arm ? null : loadoutWith(p, arm: _arm),
        BagPage.heroes => _hero == p.hero ? null : loadoutWith(p, hero: _hero),
        BagPage.gear => !p.ownsGear(_piece) ? null : (p.wearing(_piece) ? (p.gearMaxed(_piece) ? null : loadoutWith(p, improve: _piece)) : loadoutWith(p, wear: _piece)),
        BagPage.foes => null,
      };

  // ---- heroes ----

  Widget _heroes(App app) {
    final p = app.profile, s = app.s;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        flex: 12,
        child: Row(children: [
          for (var i = 0; i < heroes.length; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            Expanded(
              child: _Tile(
                label: s.heroName(i),
                chosen: _hero == i,
                used: p.hero == i,
                price: p.ownsHero(i) ? 0 : heroes[i].price,
                locked: !p.ownsHero(i),
                onTap: () => setState(() {
                  _hero = i;
                  _outfit = p.outfits[i];
                }),
                child: HeroFace(hero: i, outfit: p.outfits[i], dim: !p.ownsHero(i)),
              ),
            ),
          ],
        ]),
      ),
      const SizedBox(height: 7),
      Words(s.heroName(_hero), size: 25, big: true),
      SizedBox(height: 40, child: Align(alignment: AlignmentDirectional.centerStart, child: Words(s.heroText(_hero), size: 15, weight: 600, lines: 2, color: Look.brown))),
      const SizedBox(height: 7),
      Expanded(
        flex: 11,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var o = 0; o < outfitPrices.length; o++) ...[
            Expanded(
              flex: 4,
              child: _Tile(
                label: '${s.outfits} ${o + 1}',
                chosen: _outfit == o,
                used: p.hero == _hero && p.outfits[_hero] == o,
                price: p.ownsOutfit(_hero, o) ? 0 : outfitPrices[o],
                locked: !p.ownsOutfit(_hero, o),
                onTap: () => setState(() => _outfit = o),
                child: HeroFace(hero: _hero, outfit: o),
              ),
            ),
            const SizedBox(width: 8),
          ],
          const SizedBox(width: 5),
          Expanded(
            flex: 13,
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 262, child: _totals(p)))),
              const SizedBox(height: 8),
              _action(app),
            ]),
          ),
        ]),
      ),
    ]);
  }

  // ---- weapons ----

  static final List<int> _byPower = [for (final w in weapons) w.id]..sort((a, b) => weaponPower(a) - weaponPower(b));

  /// All weapons as rising steps, the weakest first: a dearer one is always a
  /// stronger one. Below them the one he looks at.
  Widget _weapons(App app) {
    final p = app.profile, s = app.s, now = weaponPower(p.arm);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final most = box.maxHeight - 80, least = most * 0.27, low = weaponPower(_byPower.first);
          return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (n, i) in _byPower.indexed) ...[
              if (n > 0) const SizedBox(width: 9),
              Expanded(
                child: _Step(
                  i,
                  height: least + (most - least) * (weaponPower(i) - low) / (mostPower - low),
                  chosen: _arm == i,
                  own: p.ownsArm(i),
                  used: p.arm == i,
                  onTap: () => setState(() => _arm = i),
                ),
              ),
            ],
          ]);
        }),
      ),
      const SizedBox(height: 2.4, child: ColoredBox(color: Look.ink)),
      const SizedBox(height: 9),
      SizedBox(
        height: 66,
        child: Row(children: [
          SizedBox(width: 118, height: 58, child: WeaponPic(_arm)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(children: [
                  Words(s.weaponName(_arm), size: 23, big: true),
                  if (weaponPower(_arm) > now) ...[const SizedBox(width: 10), Stronger(weaponPower(_arm) / now - 1)],
                ]),
              ),
              FittedBox(fit: BoxFit.scaleDown, child: Words(s.weaponText(_arm), size: 15.5, weight: 600, color: Look.brown)),
              FittedBox(fit: BoxFit.scaleDown, child: Words(s.everyWeapon(p.level(Upgrade.weapon), p.level(Upgrade.rate)), size: 12.5, weight: 500, color: Look.brown)),
            ]),
          ),
          const SizedBox(width: 12),
          SizedBox(width: 220, child: _action(app)),
        ]),
      ),
    ]);
  }

  // ---- the one button ----

  Widget _action(App app) {
    final p = app.profile, s = app.s;
    Widget button(String text, List<Color> colors, VoidCallback? onTap, {Widget? extra}) => Chunky(
          height: 54,
          width: double.infinity,
          colors: colors,
          quiet: extra != null,
          onTap: onTap,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [InkWords(text, size: 23), if (extra != null) ...[const SizedBox(width: 11), extra]]),
          ),
        );
    Widget buy(int price, VoidCallback onTap) => button(p.gold >= price ? s.buyFor : s.notEnough, Look.green, p.gold >= price ? onTap : null, extra: GoldText(price, size: 21));
    Widget closed(String how) => LockLine(how, height: 50);
    final using = button(s.using, Look.grey, null, extra: const SignIcon(Sign.check, size: 22, color: Color(0xFF8CC63F)));
    switch (_page) {
      case BagPage.foes:
        // straight to the level where he is met
        return button(s.showLevel, Look.amber, () => widget.onLevel(firstMet(_foe)));
      case BagPage.gear:
        if (p.ownsGear(_piece) && !p.wearing(_piece)) return button(s.wear, Look.red, () => _wear(app, () => p.wear(_piece)));
        if (p.wearsBest) return p.wears.isEmpty ? closed(s.notYours) : button(s.wearBest, Look.amber, null, extra: const SignIcon(Sign.check, size: 22, color: Color(0xFF8CC63F)));
        return button(s.wearBest, Look.amber, () => _wear(app, p.wearBest));
      case BagPage.weapons:
        final w = weapons[_arm];
        if (p.ownsArm(_arm)) {
          if (p.arm == _arm) return using;
          return button(s.use, Look.red, () {
            p.useArm(_arm);
            app.sfx.play('bow_nock');
            app.changed();
          });
        }
        return w.price > 0 ? buy(w.price, () => _buyArm(app)) : closed(weaponHow(app, _arm));
      case BagPage.heroes:
        if (!p.ownsHero(_hero)) {
          final h = heroes[_hero];
          if (h.price == 0) return closed(s.afterBoss(eras[h.afterEra].boss));
          // an outfit can be looked at before, but the hero comes first
          return _outfit > 0 ? closed(s.unlockHeroFirst) : buy(h.price, () => _buyHero(app));
        }
        if (!p.ownsOutfit(_hero, _outfit)) return buy(outfitPrices[_outfit], () => _buyOutfit(app));
        if (p.hero == _hero && p.outfits[_hero] == _outfit) return using;
        return button(s.use, Look.red, () => wearHero(context, _hero, _outfit));
    }
  }
}

/// One weapon on the stairs: the picture, and under it a step as high as its
/// power.
class _Step extends StatelessWidget {
  const _Step(this.id, {required this.height, required this.chosen, required this.own, required this.used, required this.onTap});

  final int id;
  final double height;
  final bool chosen, own, used;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        selected: chosen,
        label: AppScope.of(context).s.weaponName(id),
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            AppScope.of(context).tap();
            onTap();
          },
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: 76, child: TallWeapon(id, dim: !own && !chosen)),
            Container(
              height: height,
              padding: const EdgeInsets.only(top: 3),
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: chosen ? [Look.green[0], Look.green[1]] : (own ? const [Color(0xFFFFD766), Color(0xFFF3A835)] : const [Color(0xFFEFD7A3), Color(0xFFCFA968)])),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                border: Border.all(color: chosen ? Look.red[1] : Look.ink, width: chosen ? 3 : 2.2),
              ),
              child: Column(children: [
                FittedBox(fit: BoxFit.scaleDown, child: Words('${weaponPower(id)}', size: 21, big: true)),
                if (own) Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: SignIcon(Sign.check, size: used ? 21 : 16, color: used ? const Color(0xFFC8F08A) : Look.cream))),
              ]),
            ),
          ]),
        ),
      );
}

/// One thing to choose: picture, name, and its price or a lock.
class _Tile extends StatelessWidget {
  const _Tile({required this.child, required this.chosen, required this.used, required this.locked, required this.price, required this.onTap, required this.label});

  final Widget child;
  final bool chosen, used, locked;
  final int price;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        excludeSemantics: true,
        button: true,
        selected: chosen,
        label: label,
        value: price > 0 ? '$price' : null,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            AppScope.of(context).tap();
            onTap();
          },
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: chosen ? const [Color(0xFFFFE9A0), Color(0xFFF3B548)] : (locked ? const [Color(0xFFDCC9A2), Color(0xFFC4AB7E)] : const [Color(0xFFFFF9E8), Color(0xFFEFD6A4)]),
              ),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Look.ink, width: chosen ? 3.2 : 2),
              boxShadow: [if (chosen) const BoxShadow(color: Color(0xAAFFC94A), blurRadius: 8, spreadRadius: 1)],
            ),
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: Padding(padding: const EdgeInsets.all(3), child: ClipRRect(borderRadius: BorderRadius.circular(9), child: child))),
              if (price > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 3,
                  child: Center(child: Pill(pad: const EdgeInsets.fromLTRB(5, 0, 8, 0), child: GoldText(price, size: 14))),
                )
              else if (locked)
                const Positioned(left: 0, right: 0, bottom: 4, child: Center(child: SignIcon(Sign.lock, size: 24))),
              if (used)
                PositionedDirectional(
                  top: -5,
                  end: -5,
                  child: Container(
                    width: 25,
                    height: 25,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Look.green[1], shape: BoxShape.circle, border: Border.all(color: Look.ink, width: 2)),
                    child: const SignIcon(Sign.check, size: 14),
                  ),
                ),
            ]),
          ),
        ),
      );
}
