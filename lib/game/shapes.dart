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

/// The star of a hit: eight long points and eight short ones between them.
Path spikes(Offset at, double r, [double turn = 0]) {
  final p = Path();
  for (var i = 0; i < 32; i++) {
    final a = turn + i * math.pi / 16, k = i.isOdd ? r * 0.43 : (i % 4 == 0 ? r : r * 0.66), q = at + Offset(math.cos(a), math.sin(a)) * k;
    i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
  }
  return p..close();
}

/// A small star with four points, so small that eight would look like a flower.
Path glint(Offset at, double r, [double turn = 0]) {
  final p = Path();
  for (var i = 0; i < 8; i++) {
    final a = turn + i * math.pi / 4, q = at + Offset(math.cos(a), math.sin(a)) * (i.isEven ? r : r * 0.46);
    i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
  }
  return p..close();
}

/// Numbers and Latin words always run left to right, also in Arabic. A name
/// between the marks U+2068 and U+2069 does not decide it.
TextDirection flow(String text) => RegExp(r'[\u0600-\u06FF]').hasMatch(text.replaceAll(RegExp('\u2068[^\u2069]*\u2069'), '')) ? TextDirection.rtl : TextDirection.ltr;

/// 0-1 with a soft start and end.
double smooth(double t) => t <= 0 ? 0 : (t >= 1 ? 1 : t * t * (3 - 2 * t));

/// The outline of the painted star (`ic_star`): how far it is from the middle of the picture, for every five degrees
/// from the top on, in widths of the picture. Measured on the picture.
const _star = [
  0.467, 0.453, 0.410, 0.368, 0.333, 0.307, 0.286, 0.274, 0.264, 0.281, 0.299, 0.330, 0.365, 0.406, 0.467, 0.497, 0.491, 0.462, //
  0.417, 0.384, 0.358, 0.339, 0.323, 0.316, 0.333, 0.361, 0.401, 0.448, 0.510, 0.543, 0.535, 0.488, 0.438, 0.399, 0.372, 0.349,
  0.333, 0.349, 0.372, 0.399, 0.438, 0.488, 0.535, 0.545, 0.512, 0.448, 0.401, 0.363, 0.336, 0.316, 0.324, 0.340, 0.361, 0.385,
  0.419, 0.463, 0.493, 0.497, 0.467, 0.406, 0.365, 0.329, 0.299, 0.281, 0.264, 0.274, 0.287, 0.307, 0.332, 0.368, 0.410, 0.453,
];

/// The same star as a shape: its empty place, its shadow and its light. [size] is the width of the picture.
Path star5(Offset at, double size, [double turn = 0]) {
  final p = Path();
  for (final (i, r) in _star.indexed) {
    final a = turn - math.pi / 2 + i * math.pi / 36, q = at + Offset(math.cos(a), math.sin(a)) * r * size;
    i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
  }
  return p..close();
}
