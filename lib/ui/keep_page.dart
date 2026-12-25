import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart' show AppleLogoPainter;

import '../app/app.dart';
import '../app/cloud.dart';
import '../app/sign_in.dart';
import '../core/profile.dart';
import 'kit.dart';

/// Behind the button in his profile: signing in, or what is saved, or the
/// question which of two phones is right.
class KeepPage extends StatefulWidget {
  const KeepPage(this.cloud, {super.key, required this.onBack});

  final Cloud cloud;
  final VoidCallback onBack;

  @override
  State<KeepPage> createState() => _KeepPageState();
}

class _KeepPageState extends State<KeepPage> {
  /// What the next tap does. Deleting and choosing need two.
  String? _sure;
  Timer? _calm;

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

  Widget _button(String text, VoidCallback? tap, {List<Color> colors = Look.teal, double height = 42, double size = 17}) =>
      Chunky(height: height, width: double.infinity, colors: colors, onTap: widget.cloud.busy ? null : tap, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: size)));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, c = widget.cloud, other = c.other, apple = c.way == Way.apple;
    final note = c.trouble != null ? s.keepTrouble(c.trouble!) : (c.busy ? s.moment : null);
    return SizedBox(
      height: other != null ? 290 : 262,
      child: Column(children: [
        FittedBox(fit: BoxFit.scaleDown, child: Words(other != null ? s.whichOne : (c.on ? s.kept : s.keepIt), size: 23, big: true)),
        const SizedBox(height: 3),
        FittedBox(fit: BoxFit.scaleDown, child: Words(other != null ? s.otherGoes : (c.on ? s.keptWith(apple) : s.keepWhy), size: 16, weight: 600, color: Look.brown)),
        const SizedBox(height: 13),
        if (other != null)
          Expanded(
            child: Row(children: [
              Expanded(child: _Side(s.hereSaved, app.profile, _sure == 'mine', () => _twice('mine', c.keepMine))),
              const SizedBox(width: 14),
              Expanded(child: _Side(s.thereSaved, other, _sure == 'other', () => _twice('other', c.takeOther))),
            ]),
          )
        else
          Expanded(
            child: SizedBox(
              width: 360,
              child: Column(children: [
                if (c.on) ...[
                  _button(s.signOut, c.signOut),
                  const SizedBox(height: 10),
                  _button(_sure == 'delete' ? s.sure : s.deleteAccount, () => _twice('delete', c.delete), colors: _sure == 'delete' ? Look.red : Look.teal),
                ] else ...[
                  for (final w in c.ways) ...[LoginButton(w, onTap: c.busy ? null : () => c.signIn(w)), const SizedBox(height: 11)],
                  Words(s.keepPrivate, size: 14, weight: 600, color: Look.brown),
                ],
                const Spacer(),
                if (note != null) FittedBox(fit: BoxFit.scaleDown, child: Words(note, size: 15, weight: 700, color: c.trouble != null ? const Color(0xFFB3261E) : Look.brown)),
                const SizedBox(height: 7),
                SizedBox(width: 130, child: _button(s.back, widget.onBack, height: 40, size: 18)),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// One of two saves: what he would go on with.
class _Side extends StatelessWidget {
  const _Side(this.title, this.p, this.sure, this.onTap);

  final String title;
  final Profile p;
  final bool sure;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget line(String pic, Widget value) => Row(children: [Pic(pic, width: 30, height: 30), const SizedBox(width: 10), Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: FittedBox(fit: BoxFit.scaleDown, child: value)))]);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 12),
      decoration: BoxDecoration(color: const Color(0x33C98A2E), borderRadius: BorderRadius.circular(14)),
      child: Column(children: [
        FittedBox(fit: BoxFit.scaleDown, child: Words(title, size: 19, big: true, color: Look.brown)),
        const Spacer(),
        line('ic_star', InkWords('${p.starCount}', size: 23, color: const Color(0xFFFFE9A0))),
        const Spacer(),
        line('ic_road', InkWords(s.metres(p.road), size: 23)),
        const Spacer(),
        line('ic_coin', InkWords(thousands(p.gold), size: 23)),
        const Spacer(),
        Chunky(height: 44, width: double.infinity, colors: sure ? Look.red : Look.amber, onTap: onTap, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(sure ? s.sure : s.goOnWithIt, size: 18))),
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
