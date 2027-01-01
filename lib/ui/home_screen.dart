import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/online.dart';
import '../core/balance.dart';
import '../core/faces.dart';
import '../core/lands.dart';
import '../core/levels.dart';
import '../core/sim.dart';
import '../game/air.dart';
import 'admin_page.dart';
import 'collection.dart';
import 'duel.dart';
import 'faces.dart';
import 'figures.dart';
import 'friends.dart';
import 'keep_page.dart';
import 'kit.dart';
import 'land_page.dart';
import 'leaders.dart';
import 'level_map.dart';
import 'numbers.dart';
import 'pages.dart';
import 'profile_page.dart';
import 'settings.dart';
import 'sheets.dart';
import 'shop.dart';
import 'together_page.dart';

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
  /// What is open, one on top of the other. Back closes the last one.
  late final List<SheetKind> _open = [?widget.sheet, if (widget.collection) SheetKind.bag];
  late bool _map = widget.map;

  /// The level the map opens with, or null for where he is.
  int? _level;

  /// The new weapon being shown, or null.
  int? _reveal;

  /// The world he is looking at, which may still be closed.
  int? _page;

  /// The part of the bag that opens.
  late BagPage _bag = widget.page;

  /// The window that is open in his bag.
  BagWindow? _window;

  /// Somebody from a list, with his place in his country.
  (Ranked, int)? _who;

  /// The lists of his friends open to add one.
  bool _add = false;

  /// The trainer who brings the prize he tapped, or 0.
  int _goal = 0;

  /// The list he had open before he looked at something else.
  Side? _side;

  /// Opens a sheet or a page on top of what is there.
  void show(SheetKind kind, {bool add = false}) => setState(() {
        _add = add;
        _open
          ..remove(kind)
          ..add(kind);
      });

  void _openBag(BagPage page) {
    _bag = page;
    show(SheetKind.bag);
  }

  void _trainers([int goal = 0]) {
    _goal = goal;
    show(SheetKind.trainers);
  }

  /// Where a picture or a frame is earned.
  void _way(Deed deed, int need) => switch (deed) {
        Deed.trainer => _trainers(need),
        Deed.boss => _openMap(need * levelsPerWorld + levelsPerWorld - 1),
        Deed.stars => _openMap(),
        Deed.road => {_open.clear(), _look(AppScope.read(context), roadPage)},
      };

  final _profile = GlobalKey<ProfilePageState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final app = AppScope.of(context), answer = app.answer;
      app.answer = null;
      if (answer == null || app.cloud == null) return;
      // where he was before the page went to Apple or Google
      show(SheetKind.account);
      app.cloud!.cameBack(answer);
    });
  }

  /// Closes what is open. Returns false when nothing was.
  bool back() {
    final app = AppScope.of(context);
    if (app.invite != null || app.oldInvite || app.groupInvite != null) {
      app.closeInvite();
      return true;
    }
    if (app.together) {
      // to Home, where the sign of his room stands, and not into the window he came from
      _open.remove(SheetKind.duel);
      app.hideTogether();
      return true;
    }
    if (_reveal == null && _who == null && !_map && _open.isEmpty) return false;
    if (_who == null && _open.lastOrNull == SheetKind.profile && (_profile.currentState?.back() ?? false)) return true;
    setState(() {
      if (_reveal != null) {
        _reveal = null;
      } else if (_who != null) {
        _who = null;
      } else if (_map) {
        _map = false;
      } else if (_window != null) {
        _window = null;
      } else {
        if (_open.removeLast() == SheetKind.leaders) _side = null;
      }
    });
    return true;
  }

  void _buy(App app, Upgrade u) {
    final p = app.profile;
    // he may still hold the button when a new weapon is shown
    if (_reveal != null || !p.canBuy(u)) return;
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
        _open.clear();
        _window = null;
        _map = true;
      });

  /// Somebody from a list. His own line opens his own page.
  void _meet(Ranked who, [int place = 0]) => who.id == AppScope.read(context).online!.me ? show(SheetKind.profile) : setState(() => _who = (who, place));

  Widget? _pageOf(App app, SheetKind? kind) => switch (kind) {
        SheetKind.shop => ShopPage(onBack: back, onDeed: _way, onBag: () => setState(() {
              _bag = BagPage.gear;
              _open.last = SheetKind.bag;
            })),
        SheetKind.bag => Collection(key: ValueKey(_bag), page: _bag, window: _window, onWindow: (w) => setState(() => _window = w), onLevel: _openMap, onClose: back),
        SheetKind.profile => ProfilePage(key: _profile, onBack: back, onLand: () => show(SheetKind.land), onKeep: () => show(SheetKind.account), onDeed: _way, onGift: () => show(SheetKind.gift)),
        SheetKind.settings => SettingsPage(onBack: back, onLand: () => show(SheetKind.land), onAccount: () => show(SheetKind.account), onAdmin: () => show(SheetKind.admin)),
        SheetKind.admin when app.live != null => AdminPage(app.live!, onBack: back),
        SheetKind.account when app.cloud != null => AccountPage(app.cloud!, onBack: back),
        SheetKind.land when app.online != null => LandPage(onBack: back),
        SheetKind.leaders when app.online != null => LeadersPage(
            side: _side,
            onBack: back,
            onWho: _meet,
            onLand: () => show(SheetKind.land),
            onFriends: () => show(SheetKind.friends),
            onAdd: () => show(SheetKind.friends, add: true),
            onMatch: () {
              _side = Side.lands;
              show(SheetKind.match);
            },
          ),
        SheetKind.match when app.online?.world?.match != null => MatchPage(app.online!.world!.match!, onBack: back),
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), stage = Stage.of(context), safe = stage.safe, size = stage.size, s = app.s;
    final p = app.profile, page = _page ?? (p.endless ? roadPage : p.era), open = page == roadPage ? p.roadOpen : page < p.erasUnlocked;
    final left = math.max(18.0, safe.left + 6), right = math.max(18.0, safe.right + 6), foot = _Bar.height + safe.bottom * 0.6;
    final logo = (size.height * 0.2).clamp(80.0, 130.0), tall = math.min(size.height - foot - safe.top - logo - 34, 330.0);
    // a page covers everything, a sheet only lies on what is there
    final shown = _open.reversed.where((k) => k.page).map((k) => _pageOf(app, k)).nonNulls.firstOrNull, sheet = _open.isEmpty || _open.last.page ? null : _open.last, covered = shown != null || _who != null || app.together;
    final invited = app.invite != null || app.oldInvite || app.groupInvite != null, idle = !invited && !app.together && _open.isEmpty && _reveal == null && _who == null && !_map;
    // expand: what opens on top must never decide how big the screen is
    return PopScope(
      canPop: idle,
      child: Stack(fit: StackFit.expand, children: [
        // nothing moves and nothing is drawn under a page
        Visibility(
          visible: !covered,
          maintainState: true,
          child: Stack(fit: StackFit.expand, children: [
            const Positioned.fill(child: Pic('bg_home', fit: BoxFit.cover, align: _EveningPainter.align)),
            const Positioned.fill(child: _Evening()),
            Positioned(top: safe.top + 6, left: 0, right: 0, child: Center(child: Logo(height: logo))),
            // the hero at full draw, breathing
            Positioned(
              left: size.width / 2 - tall * 0.36,
              bottom: foot + 13,
              child: Semantics(
                button: true,
                label: s.collection,
                child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _openBag(BagPage.gear), child: HeroView(hero: p.hero, outfit: p.outfits[p.hero], arm: p.arm, dog: true, height: tall)),
              ),
            ),
            PositionedDirectional(
              end: s.ar ? left : right,
              top: safe.top + 14,
              child: Row(children: [
                Pill(pad: const EdgeInsets.fromLTRB(8, 4, 14, 4), color: const Color(0xB3260E06), child: CountingGold(p.gold, size: 24)),
                const SizedBox(width: 11),
                Chunky(label: s.settings, width: 48, height: 50, radius: 15, pad: EdgeInsets.zero, colors: Look.teal, onTap: () => show(SheetKind.settings), child: const SignIcon(Sign.gear, size: 26)),
              ]),
            ),
            // his room waits: beside his picture, up where he begins to read
            if (RoomPill.shows(app))
              PositionedDirectional(
                start: (s.ar ? right : left) + 238,
                top: safe.top + 20,
                width: math.max(96, size.width / 2 - logo * 0.86 - (s.ar ? right : left) - 238),
                height: 46,
                child: const Align(alignment: AlignmentDirectional.centerStart, child: FittedBox(fit: BoxFit.scaleDown, child: PopIn(child: RoomPill(height: 46)))),
              ),
            // the three quick upgrades: one tap, without leaving home
            PositionedDirectional(
              end: s.ar ? left : right,
              bottom: foot + 15,
              width: _Upgrades.width,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                // not in his first minutes
                if (p.stars[2] > 0) ...[const _Caravan(), const SizedBox(height: 9)],
                _Upgrades(onBuy: (u) => _buy(app, u)),
              ]),
            ),
            PositionedDirectional(
              start: s.ar ? right : left,
              top: safe.top + 12,
              bottom: foot + 15,
              width: 270,
              child: LayoutBuilder(builder: (context, box) {
                // the button of a run he left halfway needs room: then the others get lower, or the three tiles would shrink
                final tight = app.saved != null && box.maxHeight < 379;
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Align(alignment: AlignmentDirectional.centerStart, child: _Who(onTap: () => show(SheetKind.profile))),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 9, bottom: 7),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.bottomCenter,
                        child: SizedBox(
                          width: 270,
                          child: Row(children: [
                            _Round('ic_gift', s.gift, bang: p.giftReady(app.today), onTap: () => show(SheetKind.gift)),
                            // a new road every day: the sign stays until he has walked today's
                            _Round('ic_flag', s.daily, bang: p.dailyDay != app.today, onTap: () => show(SheetKind.daily)),
                            _Round('ic_scroll', s.missions, bang: p.chestReady(app.today), onTap: () => show(SheetKind.missions)),
                            // the first game with a friend pays double, every day. Not in his first minutes
                            if (app.canMeet) _Round('ic_twin', s.friends, twice: p.stars[2] > 0 && p.onlineOn(app.today) == 0, onTap: () => show(SheetKind.duel)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                  _Place(page: page, open: open, tight: tight, onPage: (i) => _look(app, i), onMap: _openMap),
                  SizedBox(height: tight ? 8 : 11),
                  _Play(page: page, open: open, tight: tight),
                ]);
              }),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _Bar([
                ('ic_trade', s.shop, false, () => show(SheetKind.shop)),
                ('ic_bag', s.collection, p.canCollect, () => _openBag(BagPage.gear)),
                ('ic_bow', s.weaponsTab, p.armWaits, () => _openBag(BagPage.weapons)),
                if (app.online != null) ('ic_medal', s.leaders, false, () => show(SheetKind.leaders)) else ('ic_crit', s.duel, false, () => show(SheetKind.duel)),
                ('ic_map', s.map, p.starsWait, _openMap),
              ]),
            ),
          ]),
        ),
        Shown(shown),
        Shown(sheet == null ? null : SheetWindow(kind: sheet, onClose: back, onWho: _meet, add: _add, goal: _goal, onTrainers: _trainers, onAdd: () => show(SheetKind.friends, add: true))),
        // from a page or from the sheet of the friends, so it lies above both
        Shown(_who == null ? null : OtherPage(_who!.$1, place: _who!.$2, onBack: back)),
        Shown(!_map ? null : LevelMap(level: _level, onClose: back)),
        Shown(app.cloud != null && idle && app.cloud!.asks ? KeepWindow(app.cloud!) : null),
        Shown(!app.together ? null : TogetherPage(
            onBack: back,
            onGear: () {
              _open.remove(SheetKind.duel);
              app.hideTogether();
              _openBag(BagPage.gear);
            })),
        Shown(app.invite == null && !app.oldInvite ? null : const DuelInvite()),
        Shown(app.groupInvite == null ? null : GroupInvite(onJoined: () => show(SheetKind.friends))),
        Shown(_reveal == null
            ? null
            : _Reveal(
                arm: _reveal!,
                onClose: back,
                onUse: () {
                  p.useArm(_reveal!);
                  app.changed();
                  back();
                },
              )),
      ]),
    );
  }
}

// ---- what stands around the hero ----

/// He himself: his picture, his name, and his country with his place in it.
class _Who extends StatelessWidget {
  const _Who({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, land = landOf[p.land], at = app.online?.world?.mine?.at ?? 0;
    return Semantics(
      container: true,
      button: true,
      label: s.profile,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          app.tap();
          onTap();
        },
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            height: 60,
            padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 20, 0),
            decoration: BoxDecoration(color: const Color(0xA6260E06), borderRadius: BorderRadius.circular(30)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              myAvatar(app, size: 38),
              const SizedBox(width: 17),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 132),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, child: InkWords(p.name.isEmpty ? s.profile : p.name, size: 20, width: 3.4)),
                  const SizedBox(height: 1),
                  if (land != null)
                    FittedBox(fit: BoxFit.scaleDown, child: Row(children: [Flag(land.code, size: 19), const SizedBox(width: 7), Words(at > 0 ? s.placeShort(at) : s.landName(land), size: 14.5, weight: 600, color: const Color(0xFFFFE9A0))]))
                  else
                    Stars(p.starTotal, size: 16, color: const Color(0xFFFFE9A0)),
                ]),
              ),
            ]),
          ),
          if (app.cloud?.calls ?? false) const PositionedDirectional(top: -6, start: -4, child: _Bang()),
        ]),
      ),
    );
  }
}

/// The red sign on a button: something new waits behind it.
class _Bang extends StatelessWidget {
  const _Bang();

  @override
  Widget build(BuildContext context) => Container(
        width: 25,
        height: 25,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Look.red[1], shape: BoxShape.circle, border: Border.all(color: Look.ink, width: 2.2)),
        child: Text('!', style: lalezar(17, color: Look.cream).copyWith(height: 1)),
      );
}

/// Sinks a little under the finger.
class _Press extends StatefulWidget {
  const _Press({required this.label, required this.onTap, required this.child});

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;

  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        label: widget.label,
        excludeSemantics: true,
        onTap: widget.onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _set(true),
          onTapCancel: () => _set(false),
          onTapUp: (_) => _set(false),
          onTap: () {
            AppScope.of(context)
              ..tap()
              ..buzz(0);
            widget.onTap();
          },
          child: AnimatedScale(scale: _down ? 0.92 : 1, duration: Duration(milliseconds: _down ? 60 : 220), curve: _down ? Curves.easeOut : Curves.easeOutBack, child: widget.child),
        ),
      );
}

/// A picture on a cream tile with its name below, one of three in a row.
class _Round extends StatelessWidget {
  const _Round(this.pic, this.text, {required this.onTap, this.bang = false, this.twice = false});

  final String pic, text;
  final VoidCallback onTap;
  final bool bang, twice;

  @override
  Widget build(BuildContext context) => Expanded(child: _Press(
        label: text,
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 56,
              height: 56,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF7DF), Color(0xFFF1D7A0)]),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: Look.ink, width: 2.6),
                boxShadow: const [BoxShadow(color: Color(0x66200C04), offset: Offset(0, 3))],
              ),
              child: Pic(pic),
            ),
            if (bang) const PositionedDirectional(top: -8, end: -8, child: _Bang()),
            if (twice) const PositionedDirectional(top: -9, end: -11, child: Twice()),
          ]),
          const SizedBox(height: 1),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: 16, width: 3.2))),
        ]),
      ));
}

/// Weapon, fire rate and gold, each with its level and the button that buys it at once. What it is now and what one more
/// level makes of it stands there only when he wants it ([Profile.upNumbers]): most players found it too much.
class _Upgrades extends StatelessWidget {
  const _Upgrades({required this.onBuy});

  static const width = 274.0;

  final void Function(Upgrade) onBuy;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, now = p.loadout(p.era);
    // what the row is about, and the hero with one more level of it
    final quicker = now.having(rate: now.rate + 1);
    (String, Stat, Loadout) of(Upgrade u) => switch (u) {
          Upgrade.weapon => ('ic_weapon', Stat.damage, now.having(weapon: now.weapon + 1)),
          // with as many shots as can fly, every one gets stronger instead
          Upgrade.rate => ('ic_rate', quicker.fireRate() > now.fireRate() + 1e-9 ? Stat.speed : Stat.damage, quicker),
          Upgrade.income => ('ic_gold', Stat.gold, now.having(income: now.income + 1)),
        };
    Widget row(Upgrade u) {
      final (pic, stat, then) = of(u);
      return SizedBox(
        height: 59,
        child: Row(children: [
          SizedBox(
            width: 52,
            child: !p.upNumbers
                ? Pic(pic, width: 44, height: 44)
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [Pic(pic, width: 38, height: 38), FittedBox(fit: BoxFit.scaleDown, child: Words('${s.level} ${p.level(u)}', size: 12.5, weight: 700, color: Look.brown))]),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Words(s.upgradeName(u), size: 18.5, big: true)),
              // the level, or the number he has now and the one he gets; it jumps when he buys
              FittedBox(
                fit: BoxFit.scaleDown,
                child: PopIn(key: ValueKey(p.level(u)), from: 1.4, child: p.upNumbers ? Change(stat, now, then, size: 17.5) : Words('${s.level} ${thousands(p.level(u))}', size: 15.5, weight: 700, color: Look.brown)),
              ),
            ]),
          ),
          const SizedBox(width: 6),
          SizedBox(width: 84, child: PriceButton(p.cost(u), height: 45, size: 19, label: s.upgradeName(u), hold: true, onTap: () => onBuy(u))),
        ]),
      );
    }

    return Panel(
      leather: 5,
      radius: 17,
      pad: const EdgeInsets.fromLTRB(15, 9, 15, 10),
      child: Column(mainAxisSize: MainAxisSize.min, children: [for (final (i, u) in Upgrade.values.indexed) ...[if (i > 0) const Seam(), row(u)]]),
    );
  }
}

/// Gold that gathers while he is away.
class _Caravan extends StatefulWidget {
  const _Caravan();

  @override
  State<_Caravan> createState() => _CaravanState();
}

class _CaravanState extends State<_Caravan> {
  // the gold and the minutes go on while he looks at them
  late final Timer _tick = Timer.periodic(const Duration(seconds: 5), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _tick;
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, now = app.now, fill = p.caravanFill(now), gold = p.caravanGold(now), full = fill >= 1;
    return Container(
      height: 64,
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      decoration: BoxDecoration(color: const Color(0xD94A2412), borderRadius: BorderRadius.circular(16), border: Border.all(color: Look.ink, width: 2.4)),
      child: Row(children: [
        ClipOval(child: SizedBox.square(dimension: 45, child: FacePic(faces.indexWhere((f) => f.id == 'camel') + 1))),
        const SizedBox(width: 8),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(height: 21, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.caravan, size: 17, width: 3.2))),
            if (!full) Padding(padding: const EdgeInsets.only(top: 1, bottom: 2), child: InkBar(value: fill, colors: Look.amber, height: 11, fromRight: s.ar)),
            SizedBox(height: 16, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(full ? s.caravanFull : s.caravanIn(p.caravanLeft(now)), size: 12.5, width: 2.8, color: const Color(0xFFFFE9A0)))),
          ]),
        ),
        const SizedBox(width: 8),
        Chunky(
          height: 44,
          width: 92,
          radius: 13,
          pulse: full,
          quiet: true,
          colors: gold < 1 ? Look.grey : Look.green,
          pad: const EdgeInsets.symmetric(horizontal: 6),
          onTap: gold < 1
              ? null
              : () {
                  p.takeCaravan(app.now);
                  app.sfx.play('coins');
                  app.buzz(2);
                  app.changed();
                },
          child: FittedBox(fit: BoxFit.scaleDown, child: GoldText(gold, size: 19, plus: true, short: true)),
        ),
      ]),
    );
  }
}

/// New levels won one after the other: three marks, and then his strike is ready from the start.
class RowMarks extends StatelessWidget {
  const RowMarks(this.row, {super.key, this.size = 18});

  final int row;
  final double size;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i < rowCharge.length; i++) Opacity(opacity: i <= row ? 1 : 0.3, child: Pic('ic_crit', width: size, height: size)),
      ]);
}

/// His row on top of the button that goes on with it. What it is good for stands on the result.
class _RowSign extends StatelessWidget {
  const _RowSign(this.row);

  final int row;

  @override
  Widget build(BuildContext context) => row < 1
      ? const SizedBox.shrink()
      : Positioned(
          top: -12,
          child: IgnorePointer(
            child: Pill(
              pad: const EdgeInsets.fromLTRB(11, 0, 11, 1),
              child: Row(mainAxisSize: MainAxisSize.min, children: [InkWords(AppScope.of(context).s.winRow(row), size: 14.5, width: 3, color: Look.gold), const SizedBox(width: 7), RowMarks(row, size: 17)]),
            ),
          ),
        );
}

/// The leather bar along the bottom: the way to every page.
class _Bar extends StatelessWidget {
  const _Bar(this.items);

  static const height = 72.0;

  final List<(String pic, String text, bool bang, VoidCallback onTap)> items;

  @override
  Widget build(BuildContext context) {
    final safe = Stage.of(context).safe;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: 2, width: double.infinity, child: ColoredBox(color: Look.ink)),
      const SizedBox(height: 2, width: double.infinity, child: ColoredBox(color: seam)),
      Container(
        height: height - 4 + safe.bottom * 0.6,
        padding: EdgeInsets.fromLTRB(math.max(10, safe.left), 0, math.max(10, safe.right), safe.bottom * 0.6),
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: barColors)),
        child: Row(children: [
          for (final (i, (pic, text, bang, onTap)) in items.indexed) ...[
            if (i > 0) const SizedBox(width: 2, height: 40, child: ColoredBox(color: Color(0x80C98A2E))),
            Expanded(
              child: _Press(
                label: text,
                onTap: onTap,
                child: SizedBox(
                  height: double.infinity,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(children: [
                          Stack(clipBehavior: Clip.none, children: [Pic(pic, width: 46, height: 46), if (bang) const PositionedDirectional(top: -7, end: -7, child: _Bang())]),
                          const SizedBox(width: 9),
                          InkWords(text, size: 20, width: 3.8),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ]),
      ),
    ]);
  }
}

// ---- worlds and play ----

/// The world he plays in, with his stars there. The arrows go to the next one
/// and to the Endless Road; a tap opens the levels.
class _Place extends StatelessWidget {
  const _Place({required this.page, required this.open, required this.tight, required this.onPage, required this.onMap});

  final int page;
  final bool open, tight;
  final void Function(int) onPage;
  final VoidCallback onMap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, road = page == roadPage, pages = eras.length + 1;
    void go(int by) {
      final next = (page + by).clamp(0, pages - 1);
      if (next != page) onPage(next);
    }

    Widget arrow(int by) {
      final can = by < 0 ? page > 0 : page < pages - 1;
      return Opacity(
        opacity: can ? 1 : 0.25,
        child: Semantics(
          button: true,
          enabled: can,
          label: by < 0 ? s.previousWorld : s.nextWorld,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: can
                ? () {
                    app.tap();
                    go(by);
                  }
                : null,
            child: SizedBox(width: 38, height: tight ? 58 : 74, child: Center(child: SignIcon((by > 0) == s.ar ? Sign.back : Sign.next, size: 23, color: Look.gold))),
          ),
        ),
      );
    }

    final String? closed = open ? null : s.beatToOpen(eras[road ? 0 : page - 1].boss);
    final mark = road && open ? p.loadout(0).mark(p.marksTaken) : null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: road || !open ? null : onMap,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 60) go((v < 0) == s.ar ? -1 : 1);
      },
      child: Container(
        height: tight ? 60 : 78,
        decoration: BoxDecoration(color: const Color(0xA6260E06), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x66E9B654), width: 1.6)),
        child: Row(children: [
          arrow(-1),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: InkWords(road ? s.road : s.eraName(page), size: 21, width: 3.6)),
              const SizedBox(height: 1),
              if (closed != null)
                FittedBox(fit: BoxFit.scaleDown, child: Row(children: [const SignIcon(Sign.lock, size: 16), const SizedBox(width: 6), Words(closed, size: 13.5, weight: 600, color: Look.cream)]))
              else if (road) ...[
                FittedBox(fit: BoxFit.scaleDown, child: Words(s.bestRoad(p.road), size: 14, weight: 600, color: Look.cream)),
                // the next flag that still pays
                if (mark != null && !tight) FittedBox(fit: BoxFit.scaleDown, child: Row(children: [Words(s.nextMark(mark.$1), size: 13, weight: 600, color: Look.gold), const SizedBox(width: 6), GoldText(mark.$2, size: 14, plus: true)])),
              ] else
                Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
                  const Pic('ic_star', width: 21, height: 21),
                  const SizedBox(width: 6),
                  InkWords('${p.starsIn(page)}/${levelsPerWorld * 3}', size: 17, width: 3, color: const Color(0xFFFFE9A0)),
                  if (p.wins[page] > 0) const Padding(padding: EdgeInsets.only(left: 7), child: Pic('ic_medal', width: 23, height: 23)),
                ]),
            ]),
          ),
          const SizedBox(width: 6),
          Pic(road ? 'ic_road' : 'ic_map', width: 40, height: 40),
          arrow(1),
        ]),
      ),
    );
  }
}

/// The one red button, and above it the run he left halfway.
class _Play extends StatelessWidget {
  const _Play({required this.page, required this.open, required this.tight});

  final int page;
  final bool open, tight;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, run = app.saved, road = page == roadPage;
    // a new level that he left half way: his row goes on there, and ends when he begins another run
    final waits = run?.stage != null && p.isNew(run!.stage!.index, hard: run.hard);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (run != null) ...[
        Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
          Chunky(
            height: tight ? 43 : 46,
            width: double.infinity,
            colors: Look.teal,
            pad: const EdgeInsets.symmetric(horizontal: 9),
            onTap: app.continueRun,
            child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(run.daily != null ? s.continueDaily(run.metres) : run.endless ? s.continueRoad(run.metres) : (run.stage != null ? s.continueLevel(run.stage!.index) : s.continueRun(run.era.id, (run.progress * 100).floor())), size: 18)),
          ),
          if (waits) _RowSign(p.winRow),
        ]),
        SizedBox(height: tight ? 7 : 9),
      ],
      Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Chunky(
          height: run == null ? 98 : (tight ? 65 : 80),
          width: double.infinity,
          radius: 20,
          pulse: open,
          onTap: open ? app.newRun : null,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Column(mainAxisSize: MainAxisSize.min, children: [
                InkWords(run == null ? s.play : s.newRun, size: run != null ? (tight ? 26 : 31) : (road || !open ? 46 : 41)),
                if (!road && open) Transform.translate(offset: const Offset(0, -4), child: InkWords(s.levelName(p.stage, hard: p.hard), size: run != null && tight ? 17 : 20, color: const Color(0xFFFFE9A0), width: 3)),
              ]),
              if (run == null) ...[const SizedBox(width: 18), open ? Transform.flip(flipX: s.ar, child: const SignIcon(Sign.play, size: 32)) : const SignIcon(Sign.lock, size: 32)],
            ]),
          ),
        ),
        if (!road && open && p.stage > 1 && p.isNew(p.stage, hard: p.hard) && !waits) _RowSign(p.winRow),
      ]),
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
