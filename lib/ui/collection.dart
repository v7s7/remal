import 'dart:math' as math;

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
import 'strike_button.dart';
import 'training.dart';

/// The pages of the collection.
enum BagPage { gear, heroes, weapons, foes }

/// The windows over it: training his falcon, net or dog, and taking a piece of gear apart.
enum BagWindow { train, apart }

/// His bag: gear, heroes with their outfits, and weapons. What they do, what
/// they cost, and how to get them.
class Collection extends StatefulWidget {
  const Collection({super.key, required this.onClose, required this.onLevel, required this.onWindow, this.window, this.page = BagPage.gear});

  final VoidCallback onClose;

  /// Shows a level on the map.
  final void Function(int) onLevel;
  final BagPage page;

  /// The window that is open, for the hero or the piece he looks at. Back closes it, so the screen under this page knows of it.
  final BagWindow? window;
  final void Function(BagWindow) onWindow;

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

  void _takeApart(App app) {
    if (app.profile.takeApart(_piece) == 0) return;
    app.sfx.play('coins');
    app.buzz(2);
    app.changed();
    widget.onClose();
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
    final page = GamePage(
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
        BagPage.gear => _halves(41, SceneCard(hero: _hero, outfit: _outfit, arm: _arm, over: GearSlots(chosen: _piece, onTap: (i) => _choose(app, i))), GearTab(chosen: _piece, totals: _totals(p), onChoose: (i) => _choose(app, i), action: _action(app), onImprove: () => _improve(app), onApart: () => widget.onWindow(BagWindow.apart), onLevel: widget.onLevel)),
        BagPage.heroes => _halves(31, SceneCard(hero: _hero, outfit: _outfit, arm: _arm), _heroes(app)),
        BagPage.foes => _halves(28, Column(children: [Expanded(child: SceneCard(hero: _hero, outfit: _outfit, arm: _arm, instead: BookLook(_foe))), const SizedBox(height: 11), _action(app)]), BookTab(chosen: _foe, onChoose: (id) => setState(() => _foe = id), onTake: () => _takeBook(app))),
      },
    );
    return Stack(fit: StackFit.expand, children: [page, Shown(switch (widget.window) {
        BagWindow.train when helperOf(_hero) != null => TrainWindow(_hero, onClose: widget.onClose),
        BagWindow.apart when p.canTakeApart(_piece) => ApartWindow(_piece, onClose: widget.onClose, onApart: () => _takeApart(app)),
        _ => null,
      })]);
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
    // the hero, and beside him the name of the outfit he looks at
    final name = Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Words(s.heroName(_hero), size: 25, big: true),
      const SizedBox(width: 10),
      Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Words(s.outfitName(_hero, _outfit), size: 17, weight: 700, color: Look.brown))),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        flex: 10,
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
      if (helperOf(_hero) == null) ...[
        name,
        Words(s.heroText(_hero), size: 15, weight: 600, lines: 2, color: Look.brown),
      ] else
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              name,
              Words(s.heroText(_hero), size: 15, weight: 600, lines: 2, color: Look.brown),
            ]),
          ),
          const SizedBox(width: 12),
          TrainButton(_hero, onTap: () => widget.onWindow(BagWindow.train)),
        ]),
      const SizedBox(height: 3),
      StrikeLine(_hero, size: 14.5, icon: 25),
      const SizedBox(height: 6),
      Expanded(
        flex: 13,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var o = 0; o < outfitPrices.length; o++) ...[
            Expanded(
              flex: 4,
              child: _Tile(
                label: s.outfitName(_hero, o),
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

  /// All weapons as small cards, the weakest first, and beside them the one he
  /// looks at with everything it does.
  Widget _weapons(App app) {
    final p = app.profile, s = app.s, best = weaponPower(p.bestArm);
    Widget card(int i) => _ArmCard(
          i,
          chosen: _arm == i,
          own: p.ownsArm(i),
          used: p.arm == i,
          sold: weapons[i].price > 0,
          // a stronger one than all of his, and the gold for it is there
          up: !p.ownsArm(i) && weapons[i].price > 0 && p.gold >= weapons[i].price && weaponPower(i) > best,
          onTap: () => setState(() => _arm = i),
        );
    // what he paid for on the home screen counts for all of them: it stands in the
    // places that are free in the last row
    final note = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Center(child: Words(s.everyWeapon(p.level(Upgrade.weapon), p.level(Upgrade.rate)), size: 14, weight: 600, lines: 3, color: Look.brown, align: TextAlign.center)),
    );
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        flex: 47,
        child: LayoutBuilder(
          builder: (context, box) => Column(children: [
            for (var row = 0; row * 4 < _byPower.length; row++) ...[
              if (row > 0) const SizedBox(height: 9),
              Expanded(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = row * 4; i < math.min(row * 4 + 4, _byPower.length); i++) ...[if (i > row * 4) const SizedBox(width: 9), SizedBox(width: (box.maxWidth - 27) / 4, child: card(_byPower[i]))],
                  if (row * 4 + 4 > _byPower.length) Expanded(child: note),
                ]),
              ),
            ],
          ]),
        ),
      ),
      const SizedBox(width: 18),
      Expanded(flex: 51, child: _ArmLook(_arm, action: _action(app))),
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

/// A small round sign on the corner of a card.
class _Dot extends StatelessWidget {
  const _Dot(this.child, {this.size = 23});

  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Look.green[1], shape: BoxShape.circle, border: Border.all(color: Look.ink, width: 2)),
        child: child,
      );
}

/// One of the thirteen weapons: its picture and its power, a tick when it is in
/// his hand. What is not his yet carries a coin when gold buys it, else a lock.
class _ArmCard extends StatelessWidget {
  const _ArmCard(this.id, {required this.chosen, required this.own, required this.used, required this.up, required this.sold, required this.onTap});

  final int id;
  final bool chosen, own, used, up, sold;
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
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: chosen ? const [Color(0xFFFFEDB0), Color(0xFFF6BE55)] : (own ? const [Color(0xFFFFF9E8), Color(0xFFF0D8A6)] : const [Color(0xFFE2CFA6), Color(0xFFCDB588)])),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: chosen ? Look.red[1] : Look.ink, width: chosen ? 3.6 : 2.2),
              boxShadow: [if (chosen) const BoxShadow(color: Color(0xCCFFC94A), blurRadius: 8, spreadRadius: 1.5) else const BoxShadow(color: Color(0x33200C04), offset: Offset(0, 2))],
            ),
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: Padding(padding: const EdgeInsets.fromLTRB(5, 4, 5, 15), child: Opacity(opacity: own || chosen ? 1 : (sold ? 0.8 : 0.55), child: WeaponPic(id)))),
              PositionedDirectional(start: 8, bottom: 1, child: Words('${weaponPower(id)}', size: 21, big: true)),
              if (!own) PositionedDirectional(end: 6, bottom: 5, child: Pic(sold ? 'ic_coin' : 'ic_lock', width: 21, height: 21)),
              if (used)
                const PositionedDirectional(top: -6, end: -6, child: _Dot(SignIcon(Sign.check, size: 13)))
              else if (up)
                const PositionedDirectional(top: -6, end: -6, child: _Dot(CustomPaint(size: Size(11, 11), painter: ArrowPainter()))),
            ]),
          ),
        ),
      );
}

/// The weapon he looks at: large, with damage and speed against the one in his
/// hand, what is special about it and whom it is made for.
class _ArmLook extends StatelessWidget {
  const _ArmLook(this.id, {required this.action});

  final int id;

  /// Use it, buy it, or how to get it.
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, w = weapons[id], now = weaponPower(app.profile.arm), more = weaponPower(id) / now - 1;
    return Slab(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: DecoratedBox(
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Look.ink, width: 2.4))),
            child: Stack(fit: StackFit.expand, children: [
              const Pic('bg_home', fit: BoxFit.cover, align: Alignment(0.45, 0.1)),
              // light behind the weapon, and a darker side for the words
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: s.ar ? Alignment.centerRight : Alignment.centerLeft, end: s.ar ? Alignment.centerLeft : Alignment.centerRight, colors: const [Color(0xCC4A1A0C), Color(0x8C4A1A0C), Color(0x004A1A0C)], stops: const [0, 0.42, 0.85]),
                ),
              ),
              LayoutBuilder(builder: (context, box) {
                final words = Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.weaponName(id), size: 27))),
                  const SizedBox(height: 5),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(children: [
                        _Chip(w.isBow ? s.bowKind : s.gunKind, dark: true),
                        const SizedBox(width: 7),
                        _Chip('${s.power} ${weaponPower(id)}', dark: true),
                        if (more > 0) ...[const SizedBox(width: 7), Stronger(more, size: 14.5)],
                      ]),
                    ),
                  ),
                ]);
                final pic = PopIn(key: ValueKey(id), from: 0.8, child: WeaponPic(id));
                // beside each other, or on a tablet the weapon large under its name
                return box.maxHeight > 170
                    ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Padding(padding: const EdgeInsets.fromLTRB(15, 12, 15, 0), child: SizedBox(height: 68, child: words)),
                        Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 14), child: pic)),
                      ])
                    : Row(children: [
                        Expanded(flex: 10, child: Padding(padding: const EdgeInsetsDirectional.only(start: 15, top: 4, bottom: 6), child: words)),
                        Expanded(flex: 9, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8), child: pic)),
                      ]);
              }),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 3, 14, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            StatLines(id),
            const SizedBox(height: 7),
            const Seam(),
            const SizedBox(height: 5),
            SizedBox(
              height: 24,
              child: Row(children: [
                const Pic('ic_star', width: 22, height: 22),
                const SizedBox(width: 9),
                Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(s.weaponText(id), size: 16, weight: 700))),
              ]),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 26,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(children: [
                  const Pic('ic_marksman', width: 22, height: 22),
                  const SizedBox(width: 9),
                  Words(s.goodAgainst, size: 15, weight: 600, color: Look.brown),
                  for (final f in goodAgainst(w)) ...[const SizedBox(width: 7), _Chip(s.foes(f))],
                ]),
              ),
            ),
            const SizedBox(height: 7),
            action,
          ]),
        ),
      ]),
    );
  }
}

/// A few words in a small frame.
class _Chip extends StatelessWidget {
  const _Chip(this.text, {this.dark = false});

  final String text;

  /// On a painting.
  final bool dark;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(color: dark ? const Color(0xB3260E06) : const Color(0xFFF3DFB2), borderRadius: BorderRadius.circular(12), border: dark ? null : Border.all(color: const Color(0xFFC79A55), width: 1.5)),
        child: Words(text, size: 14.5, weight: 700, color: dark ? Look.cream : Look.ink),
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
                const PositionedDirectional(top: -5, end: -5, child: _Dot(SignIcon(Sign.check, size: 14), size: 25)),
            ]),
          ),
        ),
      );
}
