import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart' show AppleLogoPainter;

import '../app/app.dart';
import '../app/cloud.dart';
import '../app/share.dart';
import '../app/sign_in.dart';
import '../core/profile.dart';
import 'kit.dart';
import 'pages.dart';

const _red = Color(0xFFB3261E);

/// What went wrong, or that it takes a moment. An iPhone without an Apple
/// account gets the way out, not a riddle.
class _Note extends StatelessWidget {
  const _Note(this.cloud);

  final Cloud cloud;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, c = cloud;
    if (c.noApple) {
      return Slab(
        border: _red,
        width: double.infinity,
        colors: const [Color(0xFFFBE0D6), Color(0xFFFBE0D6)],
        pad: const EdgeInsets.fromLTRB(16, 7, 16, 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          FittedBox(fit: BoxFit.scaleDown, child: Words(s.noApple, size: 20, big: true, color: _red)),
          Words(c.ways.contains(Way.google) ? s.noAppleGoogle : s.noAppleHow, size: 14.5, weight: 600, align: TextAlign.center, lines: 2),
        ]),
      );
    }
    final text = c.trouble != null ? s.keepTrouble(c.trouble!) : (c.busy ? s.moment : null);
    return text == null ? const SizedBox() : FittedBox(fit: BoxFit.scaleDown, child: Words(text, size: 16, weight: 700, color: c.trouble != null ? _red : Look.brown));
  }
}

/// The small window over Home after his third level (`Cloud.asks`): now he has something to lose. "Later" is always there.
class KeepWindow extends StatelessWidget {
  const KeepWindow(this.cloud, {super.key});

  final Cloud cloud;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, c = cloud;
    return SmallWindow(
      width: 500,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        FittedBox(fit: BoxFit.scaleDown, child: Words(s.keepIt, size: 28, big: true)),
        const SizedBox(height: 3),
        Words(s.keepStars(app.profile.starTotal), size: 17, weight: 600, color: Look.brown, align: TextAlign.center, lines: 2),
        const SizedBox(height: 12),
        for (final w in c.ways) Padding(padding: const EdgeInsets.fromLTRB(26, 0, 26, 10), child: LoginButton(w, onTap: c.busy ? null : () => c.signIn(w))),
        _Note(c),
        QuietButton(s.notNow, onTap: c.busy ? null : c.later, size: 18),
      ]),
    );
  }
}

/// Behind his profile and the settings: signing in, or what is saved, or the
/// question which of two phones is right.
class AccountPage extends StatefulWidget {
  const AccountPage(this.cloud, {super.key, required this.onBack});

  final Cloud cloud;
  final VoidCallback onBack;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  /// What the next tap does. Deleting and choosing need two.
  String? _sure;
  Timer? _calm;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? widget.cloud.open() : null);
  }

  @override
  void dispose() {
    _calm?.cancel();
    super.dispose();
  }

  void _twice(String what, VoidCallback act) {
    _calm?.cancel();
    if (_sure == what) {
      setState(() => _sure = null);
      return act();
    }
    setState(() => _sure = what);
    _calm = Timer(const Duration(seconds: 3), () => setState(() => _sure = null));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile, c = widget.cloud, other = c.other;
    if (other != null) {
      return GamePage(
        title: s.whichOne,
        onBack: widget.onBack,
        child: Column(children: [
          Expanded(
            child: Row(children: [
              Expanded(child: _Save(s.hereSaved, p, _sure == 'mine', () => _twice('mine', c.keepMine))),
              const SizedBox(width: 18),
              Expanded(child: _Save(s.thereSaved, other, _sure == 'other', () => _twice('other', c.takeOther))),
            ]),
          ),
          const SizedBox(height: 10),
          Words(s.otherGoes, size: 16, weight: 600, color: Look.brown),
          _Note(c),
        ]),
      );
    }
    return GamePage(
      title: c.on ? s.account : s.keepIt,
      onBack: widget.onBack,
      child: Row(children: [
        Expanded(flex: 32, child: SceneCard(hero: p.hero, outfit: p.outfits[p.hero], arm: p.arm)),
        const SizedBox(width: 22),
        Expanded(flex: 62, child: c.on ? _saved(app, c) : _open(app, c)),
      ]),
    );
  }

  /// What is on this phone only, and how to keep it.
  Widget _open(App app, Cloud c) {
    final s = app.s, p = app.profile, heroesOwn = [for (var i = 0; i < p.outfits.length; i++) if (p.ownsHero(i)) i].length;
    Widget one(String pic, int n, String name) => Expanded(
          child: Slab(
            pad: const EdgeInsets.fromLTRB(6, 7, 6, 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(children: [
                Row(textDirection: TextDirection.ltr, children: [Pic(pic, width: 29, height: 29), const SizedBox(width: 7), Text(thousands(n), textDirection: TextDirection.ltr, style: lalezar(23))]),
                Words(name, size: 14.5, weight: 600, color: Look.brown),
              ]),
            ),
          ),
        );
    return Column(children: [
      FittedBox(fit: BoxFit.scaleDown, child: Words(s.onlyHere, size: 23, big: true)),
      const SizedBox(height: 9),
      SizedBox(
        height: 72,
        child: Row(children: [
          one('ic_star', p.starTotal, s.starsLabel),
          const SizedBox(width: 10),
          one('ic_coin', p.gold, s.goldStat),
          const SizedBox(width: 10),
          one('ic_clothes', heroesOwn, s.heroesTab),
          const SizedBox(width: 10),
          one('ic_road', p.road, s.metresLabel),
        ]),
      ),
      Expanded(
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 430,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final (i, w) in (c.noApple ? c.ways.reversed : c.ways).indexed) ...[if (i > 0) const SizedBox(height: 11), LoginButton(w, onTap: c.busy ? null : () => c.signIn(w))],
                if (c.noApple || c.trouble != null || c.busy) ...[const SizedBox(height: 11), _Note(c)],
              ]),
            ),
          ),
        ),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Words(s.keepPrivate, size: 14.5, weight: 600, color: Look.brown))),
        QuietButton(s.privacy, onTap: () => openLink('$privacyLink#${s.ar ? 'ar' : 'en'}'), size: 14.5, color: Look.teal[2], line: true),
      ]),
    ]);
  }

  Widget _saved(App app, Cloud c) {
    final s = app.s;
    return Column(children: [
      Expanded(
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 72, height: 72, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Look.green[0], Look.green[1]]), border: Border.all(color: Look.ink, width: 2.6)), child: const SignIcon(Sign.check, size: 38)),
              const SizedBox(height: 7),
              Words(s.kept, size: 27, big: true),
              Words(s.keptWith(c.way == Way.apple), size: 16, weight: 600, color: Look.brown),
              Words(s.keptHow, size: 15, weight: 500, color: Look.brown),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 10),
      SizedBox(
        width: 460,
        child: Slab(
          child: Column(children: [
            ListLine(s.lastSaved, end: Words(c.savedAt == null ? s.moment : s.ago(DateTime.now().difference(c.savedAt!)), size: 16, weight: 600, color: Look.brown)),
            const Seam(),
            ListLine(s.signOut, onTap: c.busy ? null : c.signOut),
            const Seam(),
            ListLine(
              _sure == 'others' ? s.sure : s.othersOut,
              onTap: c.busy || c.alone ? null : () => _twice('others', c.outOthers),
              end: c.alone ? Words(s.done, size: 16, weight: 600, color: Look.brown) : null,
            ),
          ]),
        ),
      ),
      if (c.trouble != null || c.busy || c.noApple) Padding(padding: const EdgeInsets.only(top: 7), child: _Note(c)),
      QuietButton(_sure == 'delete' ? s.sure : s.deleteAccount, onTap: c.busy ? null : () => _twice('delete', c.delete), size: 16, color: _red, line: _sure != 'delete'),
    ]);
  }
}

/// One line of a list of things to tap: a name, and what is there now.
class ListLine extends StatelessWidget {
  const ListLine(this.name, {super.key, this.end, this.onTap, this.height = 48});

  final String name;
  final Widget? end;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), line = SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 17),
        child: Row(children: [
          Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 17.5, weight: 600)))),
          if (end != null) ...[const SizedBox(width: 10), end!],
          if (onTap != null) ...[const SizedBox(width: 11), Text(app.s.ar ? '‹' : '›', textDirection: TextDirection.ltr, style: rubik(25, weight: 600, color: Look.brown).copyWith(height: 1))],
        ]),
      ),
    );
    if (onTap == null) return line;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          app.tap();
          onTap!();
        },
        child: line,
      ),
    );
  }
}

/// One of two saves: what he would go on with.
class _Save extends StatelessWidget {
  const _Save(this.title, this.p, this.sure, this.onTap);

  final String title;
  final Profile p;
  final bool sure;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget line(String pic, String name, String value) => Expanded(
          child: Row(children: [
            Pic(pic, width: 36, height: 36),
            const SizedBox(width: 13),
            Expanded(child: Words(name, size: 16.5, weight: 600, color: Look.brown)),
            Words(value, size: 25, big: true),
          ]),
        );
    return Slab(
      pad: const EdgeInsets.fromLTRB(20, 11, 20, 16),
      child: Column(children: [
        FittedBox(fit: BoxFit.scaleDown, child: Words(title, size: 23, big: true)),
        const SizedBox(height: 6),
        line('ic_star', s.starsLabel, thousands(p.starTotal)),
        const Seam(),
        line('ic_road', s.roadShort, s.metres(p.road)),
        const Seam(),
        line('ic_coin', s.goldStat, thousands(p.gold)),
        const SizedBox(height: 8),
        Chunky(height: 50, width: double.infinity, colors: sure ? Look.red : Look.amber, onTap: onTap, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(sure ? s.sure : s.goOnWithIt, size: 21))),
      ]),
    );
  }
}

/// As Apple and Google want their buttons: their own sign, plain, the same size.
class LoginButton extends StatelessWidget {
  const LoginButton(this.way, {super.key, required this.onTap});

  final Way way;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), apple = way == Way.apple, text = app.s.signWith(apple);
    return Semantics(
      button: true,
      label: text,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                app.tap();
                onTap!();
              },
        child: Opacity(
          opacity: onTap == null ? 0.5 : 1,
          child: Container(
            height: 48,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: apple ? const Color(0xFF000000) : const Color(0xFFFFFFFF), borderRadius: BorderRadius.circular(10), border: Border.all(color: apple ? const Color(0xFF000000) : const Color(0xFF747775))),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: apple ? 18 : 20, height: apple ? 22 : 20, child: CustomPaint(painter: apple ? const AppleLogoPainter(color: Color(0xFFFFFFFF)) : const _GoogleSign())),
                const SizedBox(width: 12),
                Words(text, size: 18, weight: 600, color: apple ? const Color(0xFFFFFFFF) : const Color(0xFF1F1F1F)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Google's G in its four colours, 48 units wide.
class _GoogleSign extends CustomPainter {
  const _GoogleSign();

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 48);
    void part(int color, Path p) => c.drawPath(p..close(), Paint()..color = Color(color));
    part(0xFFEA4335, Path()..moveTo(24, 9.5)..relativeCubicTo(3.54, 0, 6.71, 1.22, 9.21, 3.6)..relativeLineTo(6.85, -6.85)..cubicTo(35.9, 2.38, 30.47, 0, 24, 0)..cubicTo(14.62, 0, 6.51, 5.38, 2.56, 13.22)..relativeLineTo(7.98, 6.19)..cubicTo(12.43, 13.72, 17.74, 9.5, 24, 9.5));
    part(0xFF4285F4, Path()..moveTo(46.98, 24.55)..relativeCubicTo(0, -1.57, -0.15, -3.09, -0.38, -4.55)..lineTo(24, 20)..relativeLineTo(0, 9.02)..relativeLineTo(12.94, 0)..relativeCubicTo(-0.58, 2.96, -2.26, 5.48, -4.78, 7.18)..relativeLineTo(7.73, 6)..relativeCubicTo(4.51, -4.18, 7.09, -10.36, 7.09, -17.65));
    part(0xFFFBBC05, Path()..moveTo(10.53, 28.59)..relativeCubicTo(-0.48, -1.45, -0.76, -2.99, -0.76, -4.59)..relativeCubicTo(0, -1.6, 0.27, -3.14, 0.76, -4.59)..relativeLineTo(-7.98, -6.19)..cubicTo(0.92, 16.46, 0, 20.12, 0, 24)..relativeCubicTo(0, 3.88, 0.92, 7.54, 2.56, 10.78)..relativeLineTo(7.97, -6.19));
    part(0xFF34A853, Path()..moveTo(24, 48)..relativeCubicTo(6.48, 0, 11.93, -2.13, 15.89, -5.81)..relativeLineTo(-7.73, -6)..relativeCubicTo(-2.15, 1.45, -4.92, 2.3, -8.16, 2.3)..relativeCubicTo(-6.26, 0, -11.57, -4.22, -13.47, -9.91)..relativeLineTo(-7.98, 6.19)..cubicTo(6.51, 42.62, 14.62, 48, 24, 48));
  }

  @override
  bool shouldRepaint(_GoogleSign old) => false;
}
