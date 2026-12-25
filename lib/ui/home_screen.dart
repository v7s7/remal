import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import '../core/ladder.dart';
import '../core/levels.dart';
import '../core/sim.dart';
import '../game/air.dart';
import 'collection.dart';
import 'duel.dart';
import 'friends.dart';
import '../game/art.dart';
import 'kit.dart';
import 'level_map.dart';
import 'numbers.dart';
import 'sheets.dart';

/// The place after the last world: the endless road.
final int roadPage = eras.length;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.sheet, this.collection = false, this.page = BagPage.gear, this.map = false});

  /// Test hook: opens with this sheet, or with the collection.
  final SheetKind? sheet;
  final bool collection, map;
  final BagPage page;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  late SheetKind? _sheet = widget.sheet;
  late bool _collection = widget.collection, _map = widget.map;

  /// The level the map opens with, or null for where he is.
  int? _level;

  /// The new weapon being shown, or null.
  int? _reveal;

  /// The world he is looking at, which may still be closed.
  int? _page;

  /// For tests and pictures.
  void show(SheetKind kind) => setState(() => _sheet = kind);

  /// Closes what is open. Returns false when nothing was.
  bool back() {
    final app = AppScope.of(context);
    if (app.invite != null || app.oldInvite || app.groupInvite != null) {
      app.closeInvite();
      return true;
    }
    if (_reveal == null && !_collection && !_map && _sheet == null) return false;
    setState(() {
      if (_reveal != null) {
        _reveal = null;
      } else {
        _sheet = null;
        _collection = _map = false;
      }
    });
    return true;
  }

  void _buy(App app, Upgrade u) {
    final p = app.profile;
    if (!p.canBuy(u)) return;
    final weapon = p.buy(u);
    app.sfx.play(switch (u) { Upgrade.weapon => 'upgrade_weapon', Upgrade.rate => 'upgrade_rate', Upgrade.income => 'upgrade_income' });
    app.buzz(weapon == null ? 1 : 3);
    app.changed();
    if (weapon == null) return;
    app.sfx.play('levelup');
    setState(() => _reveal = weapon);
  }

  void _look(App app, int page) {
    final p = app.profile;
    setState(() => _page = page);
    if (page == roadPage ? !p.roadOpen : page >= p.erasUnlocked) return;
    p.endless = page == roadPage;
    if (page < roadPage && p.era != page) {
      // the last level he can play there, or the one he has not won yet
      var at = page * levelsPerWorld;
      while (at % levelsPerWorld < levelsPerWorld - 1 && p.stars[at] > 0) {
        at++;
      }
      p.chooseLevel(at);
    }
    app.changed();
  }

  void _openMap([int? level]) => setState(() {
        _level = level;
        _collection = false;
        _map = true;
      });

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), stage = Stage.of(context), safe = stage.safe, size = stage.size;
    final p = app.profile, page = _page ?? (p.endless ? roadPage : p.era), open = page == roadPage ? p.roadOpen : page < p.erasUnlocked;
    final left = safe.left + 18, right = safe.right + 18, middle = (left + 312 + size.width - right - 236) / 2, row = math.min(2 * (middle - left - 312) - 18, 400.0);
    final foot = safe.bottom + 72, tall = math.min(size.height - foot - safe.top - 96, 330.0);
    // expand: what opens on top must never decide how big the screen is
    // the logo takes the room that the panel and the buttons below it leave
    final logo = (size.height - safe.vertical - 14 - 54 - 10 - 240 - 9).clamp(76.0, 165.0);
    return PopScope(
      canPop: app.invite == null && !app.oldInvite && app.groupInvite == null && _sheet == null && _reveal == null && !_collection && !_map,
      child: Stack(fit: StackFit.expand, children: [
      const Positioned.fill(child: Pic('bg_home', fit: BoxFit.cover, align: _EveningPainter.align)),
      const Positioned.fill(child: _Evening()),
      // the hero at full draw, breathing
      Positioned(
        left: middle - tall * 0.36,
        bottom: foot,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _collection = true),
          child: HeroView(hero: p.hero, outfit: p.outfits[p.hero], arm: p.arm, height: tall),
        ),
      ),
      Positioned(
        left: middle - 116,
        width: 232,
        bottom: safe.bottom + 14,
        child: _SideButton(pic: 'ic_bag', text: app.s.collection, badge: p.canCollect, onTap: () => setState(() => _collection = true)),
      ),
      // the two games that are the same for everybody, side by side
      Positioned(
        left: middle - row / 2,
        width: row,
        top: safe.top + 12,
        child: Row(children: [
          Expanded(child: _DailyButton(onTap: () => setState(() => _sheet = SheetKind.daily))),
          const SizedBox(width: 9),
          Expanded(child: _SideButton(pic: 'ic_medal', text: app.online == null ? app.s.duel : app.s.friends, height: 50, badge: (app.online?.groups.isNotEmpty ?? false) && p.ladder.triesLeft(app.today) == ladderTries, onTap: () => setState(() => _sheet = app.online == null ? SheetKind.duel : SheetKind.friends))),
        ]),
      ),
      Positioned(left: left + (312 - logo * Logo.shape) / 2, top: safe.top + 5, child: Logo(height: logo)),
      Positioned(left: left, top: safe.top + logo + 9, width: 312, child: _Upgrades(onBuy: (u) => _buy(app, u))),
      Positioned(
        left: left,
        width: 312,
        bottom: safe.bottom + 14,
        child: Row(children: [
          Expanded(child: _SideButton(pic: 'ic_scroll', text: app.s.missions, onTap: () => setState(() => _sheet = SheetKind.missions))),
          const SizedBox(width: 10),
          Expanded(child: _SideButton(pic: 'ic_gift', text: app.s.gift, badge: app.profile.giftReady(app.today), onTap: () => setState(() => _sheet = SheetKind.gift))),
        ]),
      ),
      Positioned(
        right: right,
        top: safe.top + 14,
        child: Row(textDirection: TextDirection.ltr, children: [
          // his own picture opens his profile
          Semantics(
            button: true,
            label: app.s.profile,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                app.tap();
                setState(() => _sheet = SheetKind.profile);
              },
              child: Stack(clipBehavior: Clip.none, children: [
                Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Avatar(hero: p.hero, outfit: p.outfits[p.hero], frame: p.frame, size: 40)),
                if (app.cloud?.calls ?? false) const Positioned(top: -9, right: 1, child: ExcludeSemantics(child: _Bang())),
              ]),
            ),
          ),
          Pill(pad: const EdgeInsets.fromLTRB(8, 4, 14, 4), child: CountingGold(app.profile.gold, size: 24)),
          const SizedBox(width: 10),
          Chunky(
            label: app.s.settings,
            width: 46,
            height: 48,
            radius: 15,
            pad: EdgeInsets.zero,
            colors: Look.teal,
            onTap: () => setState(() => _sheet = SheetKind.settings),
            child: const SignIcon(Sign.gear, size: 25),
          ),
        ]),
      ),
      Positioned(right: right, top: safe.top + 74, width: 236, child: _PlaceChooser(page: page, open: open, onPage: (i) => _look(app, i), onMap: _openMap)),
      Positioned(right: right, bottom: safe.bottom + 14, width: 236, child: _PlayColumn(page: page, open: open, onMap: _openMap)),
      Shown(_sheet == null ? null : SideSheet(kind: _sheet!, onClose: () => setState(() => _sheet = null))),
      Shown(app.invite == null && !app.oldInvite ? null : const DuelInvite()),
      Shown(app.groupInvite == null ? null : GroupInvite(onJoined: () => setState(() => _sheet = SheetKind.friends))),
      Shown(!_collection ? null : Collection(page: widget.page, onLevel: _openMap, onClose: () => setState(() => _collection = false))),
      Shown(!_map ? null : LevelMap(level: _level, onClose: () => setState(() => _map = false))),
      Shown(_reveal == null
          ? null
          : _Reveal(
              arm: _reveal!,
              onClose: () => setState(() => _reveal = null),
              onUse: () {
                p.useArm(_reveal!);
                app.changed();
                setState(() => _reveal = null);
              },
            )),
    ]));
  }
}

// ---- upgrades ----

class _Upgrades extends StatelessWidget {
  const _Upgrades({required this.onBuy});

  final void Function(Upgrade) onBuy;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, now = p.loadout(p.era);
    // what the row is about, and the hero with one more level of it
    (Stat, Loadout) next(Upgrade u) => switch (u) {
          Upgrade.weapon => (Stat.damage, now.having(weapon: now.weapon + 1)),
          Upgrade.rate => (Stat.speed, now.having(rate: now.rate + 1)),
          Upgrade.income => (Stat.gold, now.having(income: now.income + 1)),
        };
    return Panel(
      pad: const EdgeInsets.fromLTRB(20, 14, 18, 14),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (i, u) in Upgrade.values.indexed) ...[
          if (i > 0) const Padding(padding: EdgeInsets.symmetric(vertical: 3), child: SizedBox(height: 1.4, width: double.infinity, child: ColoredBox(color: Color(0x406B3A1C)))),
          SizedBox(
            height: 66,
            child: Row(children: [
              Pic(switch (u) { Upgrade.weapon => 'ic_weapon', Upgrade.rate => 'ic_rate', Upgrade.income => 'ic_gold' }, width: 50, height: 50),
              const SizedBox(width: 10),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(s.upgradeName(u), size: 21, big: true)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Words('${s.level} ${p.level(u)}', size: 13.5, weight: 600, color: Look.brown),
                      if (u == Upgrade.weapon) ...[const SizedBox(width: 7), _FiveBars(p.level(u))],
                    ]),
                  ),
                  // the number he has now; it jumps when he buys a level
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Words(statName(s, next(u).$1), size: 13.5, weight: 600, color: Look.brown),
                      const SizedBox(width: 5),
                      PopIn(key: ValueKey(p.level(u)), from: 1.6, child: Change(next(u).$1, now, null, size: 16.5)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: s.upgradeName(u),
                child: Chunky(
                  width: 98,
                  height: 52,
                  quiet: true,
                  colors: Look.green,
                  pad: const EdgeInsets.symmetric(horizontal: 7),
                  onTap: p.canBuy(u) ? () => onBuy(u) : null,
                  // what one more level adds, over what it costs
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: p.maxed(u)
                        ? InkWords(s.max, size: 19)
                        : Column(mainAxisSize: MainAxisSize.min, children: [
                            InkWords(gainText(s, next(u).$1, now.stat(next(u).$1), next(u).$2.stat(next(u).$1)), size: 16, width: 3.2, color: const Color(0xFFEFFFC4)),
                            GoldText(p.cost(u), size: 19),
                          ]),
                  ),
                ),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}

/// Five small bars that fill up toward the next bow.
class _FiveBars extends StatelessWidget {
  const _FiveBars(this.level);

  final int level;

  @override
  Widget build(BuildContext context) {
    final full = nextBowLevel(level) == null ? 5 : level % 5;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < 5; i++)
        Container(
          width: 11,
          height: 8,
          margin: const EdgeInsetsDirectional.only(end: 3),
          decoration: BoxDecoration(
            color: i < full ? const Color(0xFFF2A32B) : const Color(0xFFD9BE8F),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: Look.ink, width: 1.5),
          ),
        ),
    ]);
  }
}

/// The daily challenge with the stars he has today.
class _DailyButton extends StatelessWidget {
  const _DailyButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), got = app.profile.starsOn(app.today);
    return Stack(clipBehavior: Clip.none, children: [
      Chunky(
        height: 50,
        width: double.infinity,
        radius: 16,
        colors: Look.teal,
        pad: const EdgeInsets.symmetric(horizontal: 9),
        onTap: onTap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            InkWords(app.s.daily, size: 19),
            Transform.translate(offset: const Offset(0, -3), child: Row(children: [for (var i = 0; i < 3; i++) StarMark(i < got, size: 16)])),
          ]),
        ),
      ),
      // a new road every day: the sign stays until he has walked today's
      if (app.profile.dailyDay != app.today) const Positioned(top: -12, right: -9, child: _Bang()),
    ]);
  }
}

/// The red sign on a button: something new waits behind it.
class _Bang extends StatelessWidget {
  const _Bang();

  @override
  Widget build(BuildContext context) => Container(
        width: 27,
        height: 27,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Look.red[1], shape: BoxShape.circle, border: Border.all(color: Look.cream, width: 2.4), boxShadow: const [BoxShadow(color: Color(0x66200C04), blurRadius: 3, offset: Offset(0, 2))]),
        child: Text('!', style: lalezar(18, color: Look.cream).copyWith(height: 1)),
      );
}

class _SideButton extends StatelessWidget {
  const _SideButton({required this.pic, required this.text, required this.onTap, this.badge = false, this.height = 54});

  final String pic, text;
  final VoidCallback? onTap;

  /// Something waits there for him.
  final bool badge;
  final double height;

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        Chunky(
          height: height,
          width: double.infinity,
          colors: Look.amber,
          pad: const EdgeInsets.symmetric(horizontal: 8),
          onTap: onTap,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Pic(pic, width: height * 0.67, height: height * 0.67),
            const SizedBox(width: 6),
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: 20))),
          ]),
        ),
        if (badge) const Positioned(top: -12, right: -9, child: _Bang()),
      ]);
}

// ---- worlds and play ----

/// One world at a time, as a painted card with arrows.
class _PlaceChooser extends StatelessWidget {
  const _PlaceChooser({required this.page, required this.open, required this.onPage, required this.onMap});

  final int page;
  final bool open;
  final void Function(int) onPage;
  final VoidCallback onMap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, road = page == roadPage, pages = eras.length + 1;
    final last = road ? 0 : page;
    void go(int by) {
      final next = (page + by).clamp(0, pages - 1);
      if (next != page) onPage(next);
    }

    Widget arrow(int by) => PositionedDirectional(
          start: by < 0 ? -7 : null,
          end: by > 0 ? -7 : null,
          top: 0,
          bottom: 14,
          child: Center(
            child: Chunky(
              width: 36,
              height: 44,
              radius: 13,
              pad: EdgeInsets.zero,
              colors: Look.amber,
              label: by < 0 ? s.previousWorld : s.nextWorld,
              onTap: () => go(by),
              child: SignIcon((by > 0) == s.ar ? Sign.back : Sign.next, size: 21),
            ),
          ),
        );
    final String name = road ? s.road : s.eraName(page);
    final String? closed = open ? null : s.beatToOpen(eras[road ? 0 : page - 1].boss);
    return GestureDetector(
      onTap: road || !open ? null : onMap,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 60) go((v < 0) == s.ar ? -1 : 1);
      },
      child: SizedBox(
        height: 152,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            bottom: 16,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(17), border: Border.all(color: Look.ink, width: 3)),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(17), boxShadow: const [BoxShadow(color: Color(0x77200C04), blurRadius: 5, offset: Offset(0, 4))]),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: Stack(key: ValueKey(page), fit: StackFit.expand, children: [
                    Pic(Art.painting(last), fit: BoxFit.cover, align: const Alignment(0.5, 0.3)),
                    PositionedDirectional(
                      end: road ? 10 : 12,
                      bottom: road ? 34 : -8,
                      child: Opacity(opacity: open ? 1 : 0.75, child: road ? const Pic('ic_road', height: 62) : Pic('en_${eras[page].boss}', height: 108, tint: open ? null : const Color(0xCC3A1D0E))),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, colors: [Color.fromRGBO(50, 18, 10, open ? 0.74 : 0.86), Color.fromRGBO(50, 18, 10, open ? 0 : 0.45)]),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(35, 8, 92, 8),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Words(road ? s.roadText : s.eraNumber(page), size: 13, weight: 600, color: Look.gold, lines: 2),
                        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: InkWords(name, size: 22, width: 4)),
                        if (closed != null) ...[
                          const SizedBox(height: 3),
                          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const SignIcon(Sign.lock, size: 21),
                            const SizedBox(width: 6),
                            Expanded(child: Words(closed, size: 13, weight: 600, color: Look.cream, lines: 3)),
                          ]),
                        ] else if (!road)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [
                              const StarMark(true, size: 21),
                              const SizedBox(width: 5),
                              InkWords('${p.starsIn(page)}/${levelsPerWorld * 3}', size: 18),
                              if (p.wins[page] > 0) const Padding(padding: EdgeInsets.only(left: 6), child: Pic('ic_medal', width: 25, height: 25)),
                            ]),
                          ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          if (page > 0) arrow(-1),
          if (page < pages - 1) arrow(1),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < pages; i++) Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: CustomPaint(size: const Size(12, 12), painter: _Dot(i == page))),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Dot extends CustomPainter {
  const _Dot(this.on);

  final bool on;

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero);
    c.drawPath(star8(at, on ? 7.4 : 5), Paint()..color = Look.ink);
    c.drawPath(star8(at, on ? 5.2 : 3), Paint()..color = on ? Look.gold : const Color(0xFFD9BE8F));
  }

  @override
  bool shouldRepaint(_Dot old) => old.on != on;
}

class _PlayColumn extends StatelessWidget {
  const _PlayColumn({required this.page, required this.open, required this.onMap});

  final int page;
  final bool open;
  final VoidCallback onMap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, run = app.saved, road = page == roadPage;
    return Column(children: [
      if (run != null) ...[
        Chunky(
          height: 48,
          width: double.infinity,
          colors: Look.teal,
          pad: const EdgeInsets.symmetric(horizontal: 9),
          onTap: app.continueRun,
          child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(run.daily != null ? s.continueDaily(run.metres) : run.endless ? s.continueRoad(run.metres) : (run.stage != null ? s.continueLevel(run.stage!.index) : s.continueRun(run.era.id, (run.progress * 100).floor())), size: 18)),
        ),
        const SizedBox(height: 8),
      ],
      Chunky(
        height: run == null ? 88 : 74,
        width: double.infinity,
        radius: 20,
        pulse: open,
        onTap: open ? app.newRun : null,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (run == null) ...[SignIcon(open ? Sign.play : Sign.lock, size: 32), const SizedBox(width: 12)],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                InkWords(run == null ? s.play : s.newRun, size: run != null ? 30 : (road || !open ? 44 : 37)),
                if (!road && open) Transform.translate(offset: const Offset(0, -5), child: InkWords(s.levelName(p.stage, hard: p.hard), size: 18, color: const Color(0xFFFFE9A0), width: 3)),
              ]),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 6),
      if (road)
        Pill(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Words(s.bestRoad(p.road), size: 15, weight: 600, color: Look.cream),
            // the next flag that still pays
            if (p.marksTaken < roadMarks.length)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Words(s.nextMark(roadMarks[p.marksTaken].$1), size: 14, weight: 600, color: Look.gold),
                const SizedBox(width: 7),
                GoldText(roadMarks[p.marksTaken].$2, size: 15, plus: true),
              ]),
          ]),
        )
      else
        _SideButton(height: 44, pic: 'ic_map', text: s.map, badge: open && p.starsWait, onTap: open ? onMap : null),
    ]);
  }
}

// ---- a new weapon ----

class _Reveal extends StatelessWidget {
  const _Reveal({required this.arm, required this.onClose, required this.onUse});

  final int arm;
  final VoidCallback onClose, onUse;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, h = Stage.of(context).size.height, p = app.profile;
    return Stack(alignment: Alignment.center, children: [
      Shade(onTap: onClose, alpha: 0.88),
      const IgnorePointer(child: OverflowBox(maxWidth: 700, maxHeight: 700, child: Rays(size: 640))),
      IgnorePointer(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          PopIn(delay: 0.3, child: InkWords(s.newWeapon, size: 38, gradient: const [Color(0xFFFFEFA8), Color(0xFFF29A1F)])),
          const SizedBox(height: 18),
          PopIn(from: 0.2, child: HeroView(hero: p.hero, outfit: p.outfits[p.hero], arm: arm, height: h * 0.4)),
          const SizedBox(height: 10),
          PopIn(delay: 0.4, rise: 20, child: Ribbon(s.weaponName(arm), size: 27)),
          const SizedBox(height: 8),
          PopIn(delay: 0.4, child: Words(s.weaponText(arm), size: 17, weight: 600, color: Look.cream)),
          const SizedBox(height: 66),
        ]),
      ),
      Positioned(
        bottom: Stage.of(context).safe.bottom + h * 0.045,
        child: PopIn(
          delay: 0.5,
          child: Row(children: [
            Chunky(width: 190, height: 54, pulse: true, onTap: onUse, child: FittedBox(child: InkWords(s.useIt, size: 25))),
            const SizedBox(width: 14),
            Chunky(width: 190, height: 54, colors: Look.teal, onTap: onClose, child: FittedBox(child: InkWords(s.keepMine, size: 21))),
          ]),
        ),
      ),
    ]);
  }
}

/// The evening light behind the hero: slow beams, birds, sand and dust.
class _Evening extends StatefulWidget {
  const _Evening();

  @override
  State<_Evening> createState() => _EveningState();
}

class _EveningState extends State<_Evening> with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _t = ValueNotifier(0);
  late final Ticker _ticker = createTicker((d) => _t.value = d.inMicroseconds / 1e6);

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _EveningPainter(_t))));
}

class _EveningPainter extends CustomPainter {
  _EveningPainter(this.time) : super(repaint: time);

  final ValueNotifier<double> time;
  final Air _air = Air(0);

  /// Size of the painting, and where the sun is in it.
  static const _picture = Size(1672, 929), _sun = Offset(0.68, 0.405);

  /// The painting fills the screen like this, see [HomeScreenState.build].
  static const align = Alignment(0.3, 1);

  @override
  void paint(Canvas c, Size s) {
    final t = time.value, k = math.max(s.width / _picture.width, s.height / _picture.height), full = _picture * k;
    final at = align.inscribe(full, Offset.zero & s).topLeft + Offset(_sun.dx * full.width, _sun.dy * full.height);
    _air
      ..rays(c, at, t, 1.5, reach: 620, n: 8)
      ..spot(c, at.dx, at.dy, 150, 130, const Color(0xFFFFB45A).withValues(alpha: 0.28 + 0.06 * math.sin(t * 0.8)), blend: BlendMode.plus)
      ..birds(c, s.width, at.dy + 20, t)
      ..sand(c, s.width, s.height - 60, t, 0.22);
    for (var i = 0; i < 26; i++) {
      final a = (math.sin(i * 91.7) * 4375.5).abs() % 1, b = (math.sin(i * 47.3) * 9437.1).abs() % 1, turns = 1 + (i % 3);
      final x = ((a + t / 40 * turns) % 1) * (s.width + 40) - 20, y = s.height * (0.25 + 0.7 * b) + 14 * math.sin(2 * math.pi * (t / 8 + a));
      c.drawCircle(Offset(x, y), 1 + 1.7 * b, Paint()..color = const Color(0xFFFFE2A0).withValues(alpha: 0.18 + 0.35 * a));
    }
  }

  @override
  bool shouldRepaint(_EveningPainter old) => false;
}
