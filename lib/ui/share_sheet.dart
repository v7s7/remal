import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../app/app.dart';
import 'collection.dart';
import 'kit.dart';

/// His result as a picture for friends. He sees it before it goes out, then
/// the phone's own share sheet takes it.
class ShareSheet extends StatefulWidget {
  const ShareSheet({super.key, required this.result, required this.onClose});

  final RunResult result;
  final VoidCallback onClose;

  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> {
  final _card = GlobalKey(), _button = GlobalKey();
  bool _busy = false, _sent = false;

  Future<void> _send() async {
    if (_busy) return;
    final app = AppScope.of(context), text = app.shareText(widget.result);
    setState(() => _busy = true);
    try {
      final box = _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      // 900 dots wide, whatever the size of the phone
      final image = await box.toImage(pixelRatio: 900 / box.size.width), data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      // the words as well: some apps take only the picture
      await Clipboard.setData(ClipboardData(text: text));
      final from = _button.currentContext?.findRenderObject() as RenderBox?;
      var at = from == null ? Rect.zero : MatrixUtils.transformRect(from.getTransformTo(null), Offset.zero & from.size);
      if (at.isEmpty) at = const Rect.fromLTWH(0, 0, 1, 1);
      await app.share(data!.buffer.asUint8List(), text, at);
    } catch (_) {
      // nothing to share with here, or he closed the sheet: the words are copied
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _sent = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (done, _) => done ? null : widget.onClose(),
      child: Stack(alignment: Alignment.center, children: [
        Shade(onTap: widget.onClose, alpha: 0.93),
        PopIn(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            // the frame is not part of the picture: that is a plain square
            Container(
              decoration: BoxDecoration(border: Border.all(color: Look.ink, width: 4), borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 18, offset: Offset(0, 6))]),
              child: ClipRRect(borderRadius: BorderRadius.circular(14), child: RepaintBoundary(key: _card, child: ShareCard(widget.result))),
            ),
            const SizedBox(width: 26),
            SizedBox(
              width: 230,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                InkWords(s.shareTitle, size: 30, gradient: const [Color(0xFFFFF7C2), Color(0xFFF5B93A)]),
                const SizedBox(height: 16),
                Chunky(key: _button, height: 60, width: double.infinity, pulse: !_sent, onTap: _busy ? null : _send, child: InkWords(s.send, size: 28)),
                const SizedBox(height: 10),
                Chunky(height: 50, width: double.infinity, colors: Look.teal, onTap: widget.onClose, child: InkWords(s.close, size: 22)),
                const SizedBox(height: 12),
                SizedBox(height: 44, child: _sent ? PopIn(child: InkWords(s.shareNote, size: 15, width: 3.2)) : null),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// The picture: where he was, how far he came, and where to play.
class ShareCard extends StatelessWidget {
  const ShareCard(this.result, {super.key});

  final RunResult result;

  static const double side = 300;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, sim = result.sim, l = sim.loadout, daily = result.daily, stars = daily?.stars(sim.metres) ?? 0;
    return SizedBox(
      width: side,
      height: side,
      child: Stack(fit: StackFit.expand, children: [
        Pic(const ['bg_desert', 'bg_coast', 'bg_mountain'][sim.era.id], fit: BoxFit.cover, align: const Alignment(0.2, 1)),
        // dark at the top and at the bottom, so the words can be read
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x8C2A0F0A), Color(0x002A0F0A), Color(0x002A0F0A), Color(0xD92A0F0A)], stops: [0, 0.3, 0.52, 0.86]),
          ),
        ),
        const Positioned(top: 8, left: 0, right: 0, child: Center(child: Logo(height: 62))),
        PositionedDirectional(start: 2, bottom: 62, child: HeroView(hero: l.hero, outfit: l.outfit, arm: l.arm, height: 138)),
        PositionedDirectional(
          end: 8,
          top: 82,
          width: 168,
          child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: InkWords(daily == null ? s.road : '${s.daily} ${App.dayText(daily.day)}', size: 19)),
            if (daily != null)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [for (var i = 0; i < 3; i++) Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: StarMark(i < stars, size: 34))]),
              ),
            FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.metres(sim.metres), size: 58, gradient: const [Color(0xFFFFF7C2), Color(0xFFF29A1F)])),
          ]),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 9,
          child: Column(children: [
            InkWords(s.beatMe, size: 23),
            const SizedBox(height: 3),
            Pill(pad: const EdgeInsets.fromLTRB(11, 2, 11, 3), child: Text('v7s7.github.io/remal', textDirection: TextDirection.ltr, style: rubik(13, weight: 700, color: Look.cream))),
          ]),
        ),
      ]),
    );
  }
}
