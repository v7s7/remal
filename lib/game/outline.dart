import 'dart:math' as math;

import '../core/balance.dart';
import 'outlines.g.dart';

/// Where an enemy is really painted. The rules count a hit on a box around him, and a box has empty corners: an arrow that
/// stopped there would hang in the air. All places are in units from the point he stands on, y upwards.
class Outline {
  Outline(this.def) : _bits = outlines[def.id] ?? outlines[def.pic];

  static const n = 32;
  static final _all = <String, Outline>{};
  static Outline of(EnemyDef d) => _all[d.id] ??= Outline(d);

  final EnemyDef def;
  final String? _bits;

  bool at(double x, double y) {
    final all = _bits, u = ((x / def.w + 0.5) * n).floor(), v = ((1 - y / def.h) * n).floor();
    if (all == null || u < 0 || v < 0 || u >= n || v >= n) return false;
    return int.parse(all[v * (n ~/ 4) + (u >> 2)], radix: 16) >> (3 - (u & 3)) & 1 == 1;
  }

  /// An arrow comes to ([x], [y]) with the angle [a]: where it meets him, straight on or a little to the side. Null when it
  /// goes past his body, between his legs or over his back. It looks for a thick place first, so that no arrow hangs on a claw.
  (double, double)? meets(double x, double y, double a) => _meets(x, y, a, 11) ?? _meets(x, y, a, 4);

  (double, double)? _meets(double x, double y, double a, double deep) {
    final c = math.cos(a), s = math.sin(a);
    (double, double)? best;
    var least = double.infinity;
    for (var i = 0; i < 15; i++) {
      final side = (i.isEven ? 1 : -1) * ((i + 1) ~/ 2) * 2.0, more = 5 * side.abs();
      for (var far = 0.0; far < def.w && far + more < least; far += 1.5) {
        final px = x + c * far - s * side, py = y + s * far + c * side;
        if (!at(px, py) || !at(px + deep * c, py + deep * s) || !at(px + deep / 2 * c, py + deep / 2 * s)) continue;
        least = far + more;
        best = (px, py);
        break;
      }
    }
    return best;
  }
}
