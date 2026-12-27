import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// A picture on a fine grid, so it can bend like cloth or an arm.
class Flex {
  Flex(Image img, this.box, {this.cols = 11, this.rows = 14})
      : _pos = Float32List((cols + 1) * (rows + 1) * 2),
        _tex = Float32List((cols + 1) * (rows + 1) * 2),
        _idx = Uint16List(cols * rows * 6) {
    var k = 0;
    for (var j = 0; j <= rows; j++) {
      for (var i = 0; i <= cols; i++) {
        _tex[k++] = i / cols * img.width;
        _tex[k++] = j / rows * img.height;
      }
    }
    k = 0;
    for (var j = 0; j < rows; j++) {
      for (var i = 0; i < cols; i++) {
        final a = j * (cols + 1) + i, b = a + 1, c = a + cols + 1, d = c + 1;
        for (final v in [a, b, c, b, d, c]) {
          _idx[k++] = v;
        }
      }
    }
    _paint.shader = ImageShader(img, TileMode.clamp, TileMode.clamp, _same, filterQuality: FilterQuality.medium);
  }

  static final _same = Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);

  /// Where the picture lies when nothing bends it.
  final Rect box;
  final int cols, rows;
  final Float32List _pos, _tex;
  final Uint16List _idx;
  final Paint _paint = Paint();

  /// [move] says how far each point is pushed away from its place.
  void draw(Canvas c, (double, double) Function(double x, double y) move, {double alpha = 1, BlendMode blend = BlendMode.srcOver}) {
    var k = 0;
    for (var j = 0; j <= rows; j++) {
      final y = box.top + box.height * j / rows;
      for (var i = 0; i <= cols; i++) {
        final x = box.left + box.width * i / cols;
        final (dx, dy) = move(x, y);
        _pos[k++] = x + dx;
        _pos[k++] = y + dy;
      }
    }
    final mesh = Vertices.raw(VertexMode.triangles, _pos, textureCoordinates: _tex, indices: _idx);
    c.drawVertices(
      mesh,
      BlendMode.srcOver,
      _paint
        ..color = Color.fromRGBO(255, 255, 255, alpha)
        ..blendMode = blend,
    );
    mesh.dispose();
  }

  /// The same for an arm that turns in its shoulder as one piece: 1 from just beside the shoulder on.
  static double limb(double x, double y, double sx, double sy, double hx, double hy) {
    final vx = hx - sx, vy = hy - sy, long = math.sqrt(vx * vx + vy * vy), t = ((x - sx) * vx + (y - sy) * vy) / long;
    final beside = ((y - sy) * vx - (x - sx) * vy).abs() / long;
    double soft(double k) => k <= 0 ? 0 : (k >= 1 ? 1 : k * k * (3 - 2 * k));
    return soft((t + 2) / 9) * soft((20 - beside) / 6);
  }

  /// How much a point belongs to the arm from [sx],[sy] to the hand at [hx],[hy]:
  /// 0 at the shoulder and far away, 1 at the hand.
  static double arm(double x, double y, double sx, double sy, double hx, double hy) {
    final vx = hx - sx, vy = hy - sy, t = (((x - sx) * vx + (y - sy) * vy) / (vx * vx + vy * vy)).clamp(0.0, 1.0);
    final dx = x - sx - vx * t, dy = y - sy - vy * t, far = math.sqrt(dx * dx + dy * dy);
    if (far > 14) return 0;
    final side = far < 6 ? 1.0 : 1 - (far - 6) / 8;
    return side * side * (3 - 2 * side) * t * t * (3 - 2 * t);
  }
}
