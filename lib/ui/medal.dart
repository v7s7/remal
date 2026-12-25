import 'package:flutter/widgets.dart';

import 'kit.dart';

/// One line of a list or of a profile. [gold]: the one that matters most here.
class LineBox extends StatelessWidget {
  const LineBox({super.key, required this.height, this.gold = false, required this.child});

  final double height;
  final bool gold;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: gold ? const [Color(0xFFFFE68F), Color(0xFFF6B540)] : const [Color(0xFFFFF9E8), Color(0xFFF6E4BC)]),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Look.ink, width: gold ? 2.4 : 1.5),
        ),
        child: child,
      );
}

/// Gold, silver or bronze: an eight-point star with a number, his place or how
/// many he has.
class Medal extends StatelessWidget {
  const Medal(this.place, {super.key, this.count, this.size = 28});

  final int place;
  final int? count;
  final double size;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: count == 0 ? 0.45 : 1,
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(painter: _MedalPainter(place), child: Center(child: InkWords('${count ?? place}', size: size * 0.52, width: 2.4))),
        ),
      );
}

class _MedalPainter extends CustomPainter {
  const _MedalPainter(this.place);

  final int place;

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero), r = s.width / 2;
    c.drawPath(star8(at, r), Paint()..color = Look.ink);
    c.drawPath(star8(at, r * 0.8), Paint()..color = const [Color(0xFFFFC22E), Color(0xFFC9CDD2), Color(0xFFCB8147)][place - 1]);
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.place != place;
}
