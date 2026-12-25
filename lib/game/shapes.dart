import 'dart:math' as math;
import 'dart:ui';

/// The eight-pointed star of Arabic geometry: two squares laid over each other.
Path star8(Offset at, double r, [double turn = 0]) {
  final p = Path();
  for (var i = 0; i < 16; i++) {
    final a = turn + i * math.pi / 8, k = i.isEven ? r : r * 0.765, q = at + Offset(math.cos(a), math.sin(a)) * k;
    i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
  }
  return p..close();
}

/// Numbers and Latin words always run left to right, also in Arabic. A name
/// between the marks U+2068 and U+2069 does not decide it.
TextDirection flow(String text) => RegExp(r'[\u0600-\u06FF]').hasMatch(text.replaceAll(RegExp('\u2068[^\u2069]*\u2069'), '')) ? TextDirection.rtl : TextDirection.ltr;

/// 0-1 with a soft start and end.
double smooth(double t) => t <= 0 ? 0 : (t >= 1 ? 1 : t * t * (3 - 2 * t));
