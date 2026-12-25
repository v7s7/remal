import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/art_data.g.dart';
import '../core/balance.dart';
import '../core/book.dart';
import '../core/profile.dart';
import '../core/sim.dart';
import '../game/art.dart';
import '../game/hero.dart';
import 'book_tab.dart';
import 'gear_tab.dart';
import 'kit.dart';
import 'numbers.dart';

/// A hero with his weapon, standing. It loads his pictures itself and keeps
/// showing the last one until they are there.
class HeroView extends StatefulWidget {
  const HeroView({super.key, required this.hero, required this.outfit, required this.arm, required this.height});

  final int hero, outfit, arm;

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

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  void _refresh() {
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
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: Size(widget.height * 0.72, widget.height), painter: _painter == null ? null : _HeroPaint(_painter!, _t)));
}

class _HeroPaint extends CustomPainter {
  _HeroPaint(this.hero, this.time) : super(repaint: time);

  final HeroPainter hero;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas c, Size s) {
    final k = s.height / 101;
    c.translate(s.width / 2 - 11 * k, s.height);
    c.scale(k);
    c.drawOval(
      const Rect.fromLTWH(-28, -5, 60, 9),
      Paint()
        ..color = const Color(0x8C200A06)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    hero.stand(c, t: time.value);
  }

  @override
  bool shouldRepaint(_HeroPaint old) => old.hero != hero;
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
  bool _ready = false, _busy = false;
  late BagPage _page = widget.page;
  bool get _arms => _page == BagPage.weapons;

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

  Future<void> _wear(App app) async {
    if (_busy) return;
    final h = _hero, o = _outfit;
    _busy = true;
    // he goes into a run only when all his pictures are there
    await ArtScope.of(context).need([...Art.show(h, o), ...Art.fight(h, o)]);
    _busy = false;
    if (!mounted) return;
    app.profile.useHero(h, o);
    app.changed();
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

  void _bought(App app) {
    app.sfx.play('coins');
    app.sfx.play('levelup', volume: 0.7);
    app.buzz(3);
  }

  void _buyHero(App app) {
    if (!app.profile.buyHero(_hero)) return;
    _bought(app);
    app.changed();
    _wear(app);
  }

  void _buyOutfit(App app) {
    if (!app.profile.buyOutfit(_hero, _outfit)) return;
    _bought(app);
    app.changed();
    _wear(app);
  }

  void _buyArm(App app) {
    if (!app.profile.buyArm(_arm)) return;
    app.profile.useArm(_arm);
    _bought(app);
    app.changed();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, stage = Stage.of(context);
    final wide = math.min(850.0, stage.size.width - stage.safe.horizontal - 40), tall = math.min(430.0, stage.size.height - stage.safe.vertical - 42);
    return Stack(children: [
      Shade(onTap: widget.onClose, alpha: 0.72),
      Positioned(
        top: stage.safe.top + 28 + (stage.size.height - stage.safe.vertical - 42 - tall) / 2,
        left: stage.safe.left + (stage.size.width - stage.safe.horizontal - wide) / 2,
        width: wide,
        height: tall,
        child: PopIn(
          from: 0.92,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: Panel(
                title: s.collection,
                pad: const EdgeInsets.fromLTRB(20, 32, 20, 16),
                child: Row(children: [
                  SizedBox(width: 226, child: _Look(hero: _hero, outfit: _outfit, arm: _arm, action: _action(app), totals: _page == BagPage.foes ? null : Totals(now: p.loadout(p.era), then: _then(p)), over: _page == BagPage.gear ? GearSlots(chosen: _piece, onTap: (i) => _choose(app, i)) : null, instead: _page == BagPage.foes ? BookLook(_foe) : null)),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        for (final page in BagPage.values) ...[
                          Chunky(
                            height: 42,
                            radius: 12,
                            pad: const EdgeInsets.symmetric(horizontal: 12),
                            colors: _page == page ? Look.teal : Look.grey,
                            onTap: () => _tab(app, page),
                            child: InkWords(switch (page) { BagPage.gear => s.gearTitle, BagPage.heroes => s.heroesTab, BagPage.weapons => s.weaponsTab, BagPage.foes => s.enemiesHere }, size: 19),
                          ),
                          const SizedBox(width: 8),
                        ],
                        const Spacer(),
                        Pill(pad: const EdgeInsets.fromLTRB(8, 3, 13, 3), child: GoldText(p.gold, size: 21)),
                        const SizedBox(width: 14),
                      ]),
                      const SizedBox(height: 9),
                      Expanded(
                        child: switch (_page) {
                          BagPage.gear => GearTab(chosen: _piece, onChoose: (i) => _choose(app, i), onImprove: () => _improve(app), onLevel: widget.onLevel),
                          BagPage.heroes => _heroes(app),
                          BagPage.weapons => _weapons(app),
                          BagPage.foes => BookTab(chosen: _foe, onChoose: (id) => setState(() => _foe = id), onTake: () => _takeBook(app)),
                        },
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
            PositionedDirectional(
              top: -12,
              end: -10,
              child: Chunky(onTap: widget.onClose, width: 42, height: 44, radius: 21, pad: EdgeInsets.zero, label: s.close, child: const SignIcon(Sign.close, size: 18)),
            ),
          ]),
        ),
      ),
    ]);
  }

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
            if (i > 0) const SizedBox(width: 6),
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
      const SizedBox(height: 8),
      Words(s.heroName(_hero), size: 25, big: true),
      SizedBox(height: 40, child: Align(alignment: AlignmentDirectional.centerStart, child: Words(s.heroText(_hero), size: 15, lines: 2, color: Look.brown))),
      const SizedBox(height: 6),
      Expanded(
        flex: 9,
        child: Row(children: [
          Words(s.outfits, size: 18, big: true, color: Look.brown),
          const SizedBox(width: 12),
          for (var o = 0; o < outfitPrices.length; o++) ...[
            SizedBox(
              width: 96,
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
        ]),
      ),
    ]);
  }

  // ---- weapons ----

  /// The bows in the first row, the guns in the second.
  static final List<List<int>> _armRows = [
    [for (final w in weapons) if (w.isBow) w.id],
    [for (final w in weapons) if (!w.isBow) w.id],
  ];

  Widget _weapons(App app) {
    final p = app.profile, s = app.s, w = weapons[_arm], mine = loadoutWith(p, arm: _arm);
    final hit = w.damage * w.pellets, strongest = [for (final x in weapons) x.damage * x.pellets].reduce(math.max), quickest = [for (final x in weapons) x.rate].reduce(math.max);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (r, row) in _armRows.indexed) ...[
        if (r > 0) const SizedBox(height: 8),
        Expanded(
          child: Row(children: [
            for (final (n, i) in row.indexed) ...[
              if (n > 0) const SizedBox(width: 6),
              Expanded(
                child: _Tile(
                  label: s.weaponName(i),
                  chosen: _arm == i,
                  used: p.arm == i,
                  price: p.ownsArm(i) ? 0 : weapons[i].price,
                  locked: !p.ownsArm(i),
                  onTap: () => setState(() => _arm = i),
                  child: WeaponPic(i, dim: !p.ownsArm(i)),
                ),
              ),
            ],
          ]),
        ),
      ],
      const SizedBox(height: 8),
      Words(s.weaponName(_arm), size: 25, big: true),
      Words(s.weaponText(_arm), size: 15, lines: 1, color: Look.brown),
      const SizedBox(height: 5),
      // the bars compare the weapons; the numbers are his own, with his upgrades
      Row(children: [
        Words(s.damage, size: 14.5, weight: 600),
        const SizedBox(width: 8),
        Expanded(child: InkBar(value: hit / strongest, colors: Look.red, fromRight: s.ar)),
        const SizedBox(width: 7),
        SizedBox(width: 34, child: Align(alignment: AlignmentDirectional.centerStart, child: Change(Stat.damage, mine, null, size: 17))),
        const SizedBox(width: 12),
        Words(s.speed, size: 14.5, weight: 600),
        const SizedBox(width: 8),
        Expanded(child: InkBar(value: w.rate / quickest, colors: Look.teal, fromRight: s.ar)),
        const SizedBox(width: 7),
        SizedBox(width: 26, child: Align(alignment: AlignmentDirectional.centerStart, child: Change(Stat.speed, mine, null, size: 17))),
      ]),
      const SizedBox(height: 3),
      FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(s.everyWeapon(p.level(Upgrade.weapon), p.level(Upgrade.rate)), size: 13, weight: 600, color: Look.brown)),
    ]);
  }

  // ---- the one button ----

  Widget _action(App app) {
    final p = app.profile, s = app.s;
    Widget button(String text, List<Color> colors, VoidCallback? onTap, {Widget? extra}) => Chunky(
          height: 52,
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
    Widget closed(String how) => Pill(
          pad: const EdgeInsets.fromLTRB(11, 9, 11, 9),
          child: Row(children: [
            const SignIcon(Sign.lock, size: 22),
            const SizedBox(width: 9),
            Expanded(child: Words(how, size: 15, weight: 600, color: Look.cream, lines: 2)),
          ]),
        );
    final using = button(s.using, Look.grey, null, extra: const SignIcon(Sign.check, size: 22, color: Color(0xFF8CC63F)));
    if (_page == BagPage.foes) {
      // straight to the level where he is met
      return button(s.showLevel, Look.amber, () => widget.onLevel(firstMet(_foe)));
    }
    if (_page == BagPage.gear) {
      void wear(VoidCallback what) {
        what();
        app.sfx.play('bow_nock');
        app.buzz(1);
        app.changed();
      }

      if (!p.ownsGear(_piece)) return p.wearsBest ? closed(s.notYours) : button(s.wearBest, Look.red, () => wear(p.wearBest));
      if (p.wearing(_piece)) return p.wearsBest ? using : button(s.wearBest, Look.red, () => wear(p.wearBest));
      return button(s.wear, Look.red, () => wear(() => p.wear(_piece)));
    }
    if (_arms) {
      final w = weapons[_arm];
      if (p.ownsArm(_arm)) {
        if (p.arm == _arm) return using;
        return button(s.use, Look.red, () {
          p.useArm(_arm);
          app.sfx.play('bow_nock');
          app.changed();
        });
      }
      if (w.price > 0) return buy(w.price, () => _buyArm(app));
      return closed(w.id == firstGun || w.afterEra >= 0 ? s.afterBoss(eras[math.max(0, w.afterEra)].boss) : s.atWeaponLevel(w.atLevel));
    }
    if (!p.ownsHero(_hero)) {
      final h = heroes[_hero];
      if (h.price == 0) return closed(s.afterBoss(eras[h.afterEra].boss));
      // an outfit can be looked at before, but the hero comes first
      return _outfit > 0 ? closed(s.unlockHeroFirst) : buy(h.price, () => _buyHero(app));
    }
    if (!p.ownsOutfit(_hero, _outfit)) return buy(outfitPrices[_outfit], () => _buyOutfit(app));
    if (p.hero == _hero && p.outfits[_hero] == _outfit) return using;
    return button(s.use, Look.red, () => _wear(app));
  }
}

/// The hero as he would go into the next run.
class _Look extends StatelessWidget {
  const _Look({required this.hero, required this.outfit, required this.arm, required this.action, this.totals, this.over, this.instead});

  final int hero, outfit, arm;
  final Widget action;

  /// His numbers, between the picture and the button.
  final Widget? totals;

  /// Drawn over him: the places of his gear.
  final Widget? over;

  /// Shown in his place.
  final Widget? instead;

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: Look.ink, width: 3)),
            position: DecorationPosition.foreground,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: instead ?? Stack(fit: StackFit.expand, children: [
                const Pic('bg_home', fit: BoxFit.cover, align: Alignment(0.35, 1)),
                LayoutBuilder(
                  builder: (context, box) => Align(
                    alignment: const Alignment(0, 0.86),
                    child: HeroView(hero: hero, outfit: outfit, arm: arm, height: math.min(box.maxHeight * 0.78, box.maxWidth * (over == null ? 1.18 : 0.86))),
                  ),
                ),
                ?over,
              ]),
            ),
          ),
        ),
        if (totals != null) ...[const SizedBox(height: 7), totals!],
        SizedBox(height: totals == null ? 10 : 7),
        SizedBox(height: 56, child: Center(child: action)),
      ]);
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
