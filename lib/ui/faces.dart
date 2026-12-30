import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/faces.dart';
import 'duel.dart';
import 'kit.dart';
import 'pages.dart';
import 'shop.dart';

/// The whole painting of a picture. It is fetched when it is seen for the first
/// time, and appears the moment it is there.
class FacePic extends StatelessWidget {
  const FacePic(this.face, {super.key});

  final int face;

  @override
  Widget build(BuildContext context) {
    final art = ArtScope.of(context), pic = faceOf(face)!.pic;
    return ListenableBuilder(
      listenable: art,
      builder: (context, _) {
        if (!art.has(pic)) {
          art.need([pic]).ignore();
          return const ColoredBox(color: Color(0xFFE8C98F), child: SizedBox.expand());
        }
        return RawImage(image: art[pic], width: double.infinity, height: double.infinity, fit: BoxFit.cover, filterQuality: FilterQuality.medium);
      },
    );
  }
}

/// Buys a picture for his profile and shows it at once.
void buyFace(App app, int n) {
  if (!app.profile.buyFace(n)) return;
  app.profile.useFace(n);
  bought(app);
  app.changed();
}

/// He himself with another picture in his frame.
Avatar myAvatar(App app, {int? face, int? frame, required double size, bool dim = false}) {
  final p = app.profile;
  return Avatar(hero: p.hero, outfit: p.outfits[p.hero], frame: frame ?? p.frame, face: face ?? p.face, size: size, dim: dim);
}

/// Every picture there is, and above them the one he looks at: his own are put on
/// with one tap, the others say what they cost or how to earn them.
class FaceWindow extends StatefulWidget {
  const FaceWindow({super.key, required this.onDone, required this.onDeed});

  final VoidCallback onDone;

  /// Leads to the place where a picture is earned.
  final void Function(Deed, int) onDeed;

  @override
  State<FaceWindow> createState() => _FaceWindowState();
}

class _FaceWindowState extends State<FaceWindow> {
  late int _at = AppScope.read(context).profile.face;

  /// The head of his hero, then his own pictures, then the others. It stays like this while the window is open.
  late final List<int> _all = () {
    final p = AppScope.read(context).profile;
    return [0, for (final n in faceOrder) if (p.ownsFace(n)) n, for (final n in faceOrder) if (!p.ownsFace(n)) n];
  }();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile, f = faceOf(_at), own = p.ownsFace(_at);
    final name = f == null ? s.heroFace : s.faceName(f);
    return SmallWindow(
      width: 716,
      onClose: widget.onDone,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 64,
          child: Row(children: [
            const SizedBox(width: 14),
            PopIn(key: ValueKey(_at), from: 0.8, child: myAvatar(app, face: _at, size: 48)),
            const SizedBox(width: 26),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Words(own ? s.myFace : s.tryFace, size: 14.5, weight: 600, color: Look.brown),
                FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 27, big: true)),
              ]),
            ),
            const SizedBox(width: 12),
            // the page behind does not show his gold
            if (!own && f!.price > 0) ...[const GoldSign(), const SizedBox(width: 12)],
            SizedBox(
              width: 214,
              child: own
                  ? Row(mainAxisAlignment: MainAxisAlignment.end, children: [const SignIcon(Sign.check, size: 23, color: Color(0xFF8CC63F)), const SizedBox(width: 9), Words(s.using, size: 18, weight: 700, color: Look.green[2])])
                  : f!.price > 0
                      ? PriceButton(f.price, height: 50, text: p.gold >= f.price ? s.buyFor : s.notEnough, label: '${s.buyFor} $name', onTap: () => buyFace(app, _at))
                      : WayButton(s.faceHow(f), height: 50, onTap: () => widget.onDeed(f.deed!, f.need)),
            ),
            const SizedBox(width: 14),
            Chunky(width: 44, height: 46, radius: 13, pad: EdgeInsets.zero, colors: Look.teal, label: s.close, onTap: widget.onDone, child: const SignIcon(Sign.close, size: 19)),
          ]),
        ),
        const SizedBox(height: 7),
        // three rows and a piece of the fourth, so he sees that it goes on; less on a low screen
        Flexible(
          child: SizedBox(
            height: 300,
            child: ClipRect(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(3, 7, 7, 7),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 6, mainAxisSpacing: 9, crossAxisSpacing: 9, mainAxisExtent: 76),
                itemCount: _all.length,
                itemBuilder: (context, at) {
                  final i = _all[at];
                  return _Face(
                    i,
                    chosen: _at == i,
                    onTap: () {
                      setState(() => _at = i);
                      if (!p.ownsFace(i) || p.face == i) return;
                      p.useFace(i);
                      app.changed();
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// One picture to choose, with its price, a lock or a tick.
class _Face extends StatelessWidget {
  const _Face(this.n, {required this.chosen, required this.onTap});

  final int n;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile, f = faceOf(n), own = p.ownsFace(n);
    return Semantics(
      container: true,
      button: true,
      selected: chosen,
      label: f == null ? s.heroFace : s.faceName(f),
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          app.tap();
          onTap();
        },
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: chosen ? const [Color(0xFFFFE9A0), Color(0xFFF3B548)] : (own ? const [Color(0xFFFFF9E8), Color(0xFFF0D8A6)] : const [Color(0xFFE2CFA6), Color(0xFFCDB588)])),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: chosen ? Look.red[1] : Look.ink, width: chosen ? 3.4 : 2),
          ),
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            Positioned(top: 5, child: myAvatar(app, face: n, frame: 0, size: own ? 63 : 52)),
            if (!own) Positioned(bottom: 3, child: f!.price > 0 ? Pill(pad: const EdgeInsets.fromLTRB(5, 0, 8, 0), child: GoldText(f.price, size: 14)) : const Pic('ic_lock', width: 25, height: 25)),
            if (p.face == n)
              PositionedDirectional(
                top: -6,
                end: -6,
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Look.green[1], shape: BoxShape.circle, border: Border.all(color: Look.ink, width: 2)),
                  child: const SignIcon(Sign.check, size: 13),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
