import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import 'kit.dart';
import 'sheets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.sheet});

  /// Test hook: opens with this sheet.
  final SheetKind? sheet;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..repeat(reverse: true);
  late SheetKind? _sheet = widget.sheet;

  /// Look of the weapon being revealed, or null.
  int? _reveal;
  Timer? _revealTimer;

  @override
  void dispose() {
    _breath.dispose();
    _revealTimer?.cancel();
    super.dispose();
  }

  /// Closes what is open. Returns false when nothing was.
  bool back() {
    if (_reveal != null) {
      _endReveal();
      return true;
    }
    if (_sheet == null) return false;
    setState(() => _sheet = null);
    return true;
  }

  void _endReveal() {
    _revealTimer?.cancel();
    setState(() => _reveal = null);
  }

  void _buy(App app, Upgrade u) {
    final p = app.profile;
    if (!p.canBuy(u)) return;
    final newLook = p.buy(u);
    app.sfx.play(switch (u) { Upgrade.weapon => 'upgrade_weapon', Upgrade.rate => 'upgrade_rate', Upgrade.income => 'upgrade_income' });
    app.buzz(newLook ? 3 : 1);
    app.changed();
    if (newLook) {
      app.sfx.play('levelup');
      setState(() => _reveal = weaponLook(p.level(Upgrade.weapon)));
      _revealTimer = Timer(const Duration(seconds: 5), _endReveal);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), stage = Stage.of(context), safe = stage.safe, size = stage.size;
    final era = eras[app.profile.era], kind = era.weapon == Weapon.bow ? 'bow' : 'musket', look = weaponLook(app.profile.level(Upgrade.weapon));
    final left = safe.left + 18, right = safe.right + 18, middle = (left + 312 + size.width - right - 236) / 2;
    final foot = size.height * 0.075 + safe.bottom * 0.5, tall = math.min(size.height * 0.72, 380.0);
    // expand: what opens on top must never decide how big the screen is
    // the logo takes the room that the panel and the buttons below it leave
    final logo = (size.height - safe.vertical - 14 - 54 - 10 - 240 - 9).clamp(76.0, 165.0);
    return PopScope(
      canPop: _sheet == null && _reveal == null,
      child: Stack(fit: StackFit.expand, children: [
      const Positioned.fill(child: Pic('bg_home', fit: BoxFit.cover, align: Alignment(0.3, 1))),
      const Positioned.fill(child: _Motes()),
      // the hero at full draw, breathing
      Positioned(
        left: middle - tall * 0.28 - tall * 0.05,
        bottom: foot - 9,
        child: CustomPaint(size: Size(tall * 0.56, 24), painter: const _GroundShadow()),
      ),
      Positioned(
        left: middle - tall / 2,
        width: tall,
        bottom: foot,
        height: tall,
        child: AnimatedBuilder(
          animation: _breath,
          builder: (context, child) {
            final k = Curves.easeInOut.transform(_breath.value);
            return Transform(alignment: Alignment.bottomCenter, transform: Matrix4.diagonal3Values(1 - 0.004 * k, 1 + 0.013 * k, 1), child: child);
          },
          child: Pic('home_${kind}_$look', align: Alignment.bottomCenter),
        ),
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
          Pill(pad: const EdgeInsets.fromLTRB(8, 4, 14, 4), child: GoldText(app.profile.gold, size: 24)),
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
      Positioned(right: right, top: safe.top + 76, width: 236, child: const _EraChooser()),
      Positioned(right: right, bottom: safe.bottom + 12, width: 236, child: const _PlayColumn()),
      if (_sheet != null) SideSheet(kind: _sheet!, onClose: () => setState(() => _sheet = null)),
      if (_reveal != null) _Reveal(kind: kind, weapon: era.weapon, look: _reveal!, onClose: _endReveal),
    ]));
  }
}

// ---- upgrades ----

class _Upgrades extends StatelessWidget {
  const _Upgrades({required this.onBuy});

  final void Function(Upgrade) onBuy;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s;
    return Panel(
      pad: const EdgeInsets.fromLTRB(20, 14, 18, 14),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (i, u) in Upgrade.values.indexed) ...[
          if (i > 0) const Padding(padding: EdgeInsets.symmetric(vertical: 3), child: SizedBox(height: 1.4, width: double.infinity, child: ColoredBox(color: Color(0x406B3A1C)))),
          SizedBox(
            height: 66,
            child: Row(children: [
              Pic(switch (u) { Upgrade.weapon => 'ic_weapon', Upgrade.rate => 'ic_rate', Upgrade.income => 'ic_luck' }, width: 50, height: 50),
              const SizedBox(width: 10),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(s.upgradeName(u), size: 21, big: true)),
                  Words('${s.level} ${p.level(u)}', size: 14, weight: 600, color: Look.brown),
                  if (u == Upgrade.weapon) Padding(padding: const EdgeInsets.only(top: 4), child: _FiveBars(p.level(u))),
                ]),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: s.upgradeName(u),
                child: Chunky(
                  width: 98,
                  height: 46,
                  quiet: true,
                  colors: Look.green,
                  pad: const EdgeInsets.symmetric(horizontal: 7),
                  onTap: p.canBuy(u) ? () => onBuy(u) : null,
                  child: FittedBox(fit: BoxFit.scaleDown, child: p.maxed(u) ? InkWords(s.max, size: 19) : GoldText(p.cost(u), size: 21)),
                ),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}

/// Five small bars that fill up toward the next look of the weapon.
class _FiveBars extends StatelessWidget {
  const _FiveBars(this.level);

  final int level;

  @override
  Widget build(BuildContext context) {
    final full = level >= 15 ? 5 : level % 5;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < 5; i++)
        Container(
          width: 15,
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

class _SideButton extends StatelessWidget {
  const _SideButton({required this.pic, required this.text, required this.onTap, this.badge = false});

  final String pic, text;
  final VoidCallback onTap;
  final bool badge;

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        Chunky(
          height: 54,
          width: double.infinity,
          colors: Look.amber,
          pad: const EdgeInsets.symmetric(horizontal: 8),
          onTap: onTap,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Pic(pic, width: 36, height: 36),
            const SizedBox(width: 6),
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: 20))),
          ]),
        ),
        if (badge)
          Positioned(
            top: -9,
            right: -5,
            child: Container(
              width: 27,
              height: 27,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Look.red[1], shape: BoxShape.circle, border: Border.all(color: Look.cream, width: 2.4), boxShadow: const [BoxShadow(color: Color(0x66200C04), blurRadius: 3, offset: Offset(0, 2))]),
              child: Text('1', style: lalezar(16, color: Look.cream).copyWith(height: 1)),
            ),
          ),
      ]);
}

// ---- eras and play ----

class _EraChooser extends StatelessWidget {
  const _EraChooser();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s;
    return Column(children: [
      for (final e in eras)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Builder(builder: (context) {
            final open = e.id < p.erasUnlocked, chosen = e.id == p.era;
            return Semantics(
              button: true,
              selected: chosen,
              child: GestureDetector(
                onTap: () {
                  app.tap();
                  if (!open || chosen) return;
                  p.era = e.id;
                  app.changed();
                },
                child: Container(
                  height: 70,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Look.ink, width: 3),
                    boxShadow: [
                      if (chosen) const BoxShadow(color: Color(0xCCFFC94A), blurRadius: 10, spreadRadius: 2),
                      const BoxShadow(color: Color(0x77200C04), blurRadius: 5, offset: Offset(0, 4)),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Stack(fit: StackFit.expand, children: [
                      Pic(e.id == 0 ? 'bg_desert' : 'bg_coast', fit: BoxFit.cover, align: const Alignment(0.6, 0.35)),
                      PositionedDirectional(end: 4, bottom: -8, child: Opacity(opacity: open ? 1 : 0.55, child: Pic('en_${e.boss}', height: 72, tint: open ? null : const Color(0xCC3A1D0E)))),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, colors: [Color.fromRGBO(50, 18, 10, open ? 0.72 : 0.85), Color.fromRGBO(50, 18, 10, open ? 0 : 0.6)]),
                          border: chosen ? Border.all(color: Look.gold, width: 3) : null,
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        child: Row(children: [
                          if (!open) const Padding(padding: EdgeInsetsDirectional.only(end: 9), child: SignIcon(Sign.lock, size: 25)),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Words(s.eraNumber(e.id), size: 13, weight: 600, color: Look.gold),
                                if (open)
                                  FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: InkWords(s.eraName(e.id), size: 21, width: 4))
                                else
                                  Words(s.locked, size: 13.5, weight: 600, color: Look.cream, lines: 2),
                              ],
                            ),
                          ),
                          SizedBox(width: open ? 56 : 30),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            );
          }),
        ),
    ]);
  }
}

class _PlayColumn extends StatelessWidget {
  const _PlayColumn();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, run = app.saved;
    return Column(children: [
      if (run != null) ...[
        Chunky(
          height: 48,
          width: double.infinity,
          colors: Look.teal,
          pad: const EdgeInsets.symmetric(horizontal: 9),
          onTap: app.continueRun,
          child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.continueRun(run.era.id, (run.progress * 100).floor()), size: 18)),
        ),
        const SizedBox(height: 8),
      ],
      Chunky(
        height: run == null ? 88 : 74,
        width: double.infinity,
        radius: 20,
        pulse: true,
        onTap: app.newRun,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (run == null) ...[const SignIcon(Sign.play, size: 32), const SizedBox(width: 12)],
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(run == null ? s.play : s.newRun, size: run == null ? 44 : 33))),
        ]),
      ),
      const SizedBox(height: 6),
      Pill(child: Words(s.best((p.best[p.era] * 100).floor()), size: 15, weight: 600, color: Look.cream)),
    ]);
  }
}

// ---- weapon reveal ----

class _Reveal extends StatelessWidget {
  const _Reveal({required this.kind, required this.weapon, required this.look, required this.onClose});

  final String kind;
  final Weapon weapon;
  final int look;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, h = Stage.of(context).size.height;
    return Stack(alignment: Alignment.center, children: [
      Shade(onTap: onClose, alpha: 0.78),
      IgnorePointer(
        child: Stack(alignment: Alignment.center, children: [
          const Rays(size: 640),
          Positioned(
            top: h * 0.12,
            bottom: h * 0.24,
            left: 0,
            right: 0,
            child: PopIn(
              from: 0.2,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, textDirection: TextDirection.ltr, children: [
                Pic('home_${kind}_$look', height: h * 0.6),
                const SizedBox(width: 26),
                Transform.rotate(angle: weapon == Weapon.bow ? 0.28 : -0.35, child: weapon == Weapon.bow ? Pic('wp_${kind}_$look', height: h * 0.56) : Pic('wp_${kind}_$look', width: 270)),
              ]),
            ),
          ),
          Positioned(top: h * 0.05, child: PopIn(delay: 0.3, child: InkWords(s.newLook, size: 40, gradient: const [Color(0xFFFFEFA8), Color(0xFFF29A1F)]))),
          Positioned(bottom: h * 0.08, child: PopIn(delay: 0.4, rise: 20, child: Ribbon(s.weaponName(weapon, look), size: 30))),
        ]),
      ),
    ]);
  }
}

class _GroundShadow extends CustomPainter {
  const _GroundShadow();

  @override
  void paint(Canvas c, Size s) => c.drawOval(
        Offset.zero & s,
        Paint()
          ..color = const Color(0x8C200A06)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );

  @override
  bool shouldRepaint(_GroundShadow old) => false;
}

/// Dust floating in the evening light.
class _Motes extends StatefulWidget {
  const _Motes();

  @override
  State<_Motes> createState() => _MotesState();
}

class _MotesState extends State<_Motes> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 40))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _MotePainter(_c))));
}

class _MotePainter extends CustomPainter {
  _MotePainter(this.t) : super(repaint: t);

  final Animation<double> t;

  @override
  void paint(Canvas c, Size s) {
    for (var i = 0; i < 26; i++) {
      final a = (math.sin(i * 91.7) * 4375.5).abs() % 1, b = (math.sin(i * 47.3) * 9437.1).abs() % 1, turns = 1 + (i % 3);
      final x = ((a + t.value * turns) % 1) * (s.width + 40) - 20, y = s.height * (0.25 + 0.7 * b) + 14 * math.sin(2 * math.pi * (t.value * 5 + a));
      c.drawCircle(Offset(x, y), 1 + 1.7 * b, Paint()..color = const Color(0xFFFFE2A0).withValues(alpha: 0.18 + 0.35 * a));
    }
  }

  @override
  bool shouldRepaint(_MotePainter old) => false;
}
