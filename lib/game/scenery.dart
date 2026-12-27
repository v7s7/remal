import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../core/art_data.g.dart';
import '../core/balance.dart';
import 'air.dart';
import 'art.dart';

/// Random-looking but fixed number 0-1 for a place on the map.
double _hash(int i, double seed) {
  final v = math.sin(i * 127.1 + seed * 311.7) * 43758.5453;
  return v - v.floorToDouble();
}

class _Layer {
  const _Layer({required this.speed, required this.rise, required this.size, required this.haze, required this.spacing, required this.props, required this.wave});

  /// Units per second while he walks (the ground itself moves at 30).
  final double speed;

  /// How far its base line is above the ground line.
  final double rise;
  final double size, haze, spacing, wave;
  final List<String> props;
}

class _Theme {
  const _Theme({
    required this.painting,
    required this.sun,
    required this.sand,
    required this.horizon,
    required this.horizonUp,
    required this.hazeColor,
    required this.dark,
    required this.rim,
    required this.layers,
    required this.near,
    required this.front,
    this.shade = const Color(0xD93A1A12),
    this.lines = false,
  });

  final String painting, sand;

  /// Where the light comes from in the painting, as shares of its size.
  final Offset sun;

  /// Where the horizon is in the painting (share of its height) and how far
  /// above the ground line it goes.
  final double horizon, horizonUp;

  /// [shade] is laid over the plants close to the camera.
  final Color hazeColor, dark, rim, shade;

  /// Thin lines of light in Sadu patterns lie in the sand.
  final bool lines;
  final List<_Layer> layers;
  final List<String> near, front;
}

const _themes = [
  _Theme(
    painting: 'bg_desert',
    sun: Offset(0.29, 0.50),
    sand: 'sand_desert',
    horizon: 0.565,
    horizonUp: 112,
    hazeColor: Color(0xFFE9B48C),
    dark: Color(0xFF7A3A22),
    rim: Color(0xFFFFE0AE),
    layers: [
      _Layer(speed: 7, rise: 46, size: 0.52, haze: 0.58, spacing: 330, wave: 11, props: ['prop_tower', 'prop_palm', 'prop_arch', 'prop_palm', 'prop_tent']),
      _Layer(speed: 15, rise: 17, size: 0.80, haze: 0.32, spacing: 410, wave: 10, props: ['prop_palm', 'prop_tent', 'prop_tower', 'prop_rock', 'prop_arch']),
    ],
    near: ['prop_rock', 'prop_bush', 'prop_jars', 'prop_bush', 'prop_well', 'prop_palm'],
    front: ['prop_bush', 'prop_rock'],
  ),
  _Theme(
    painting: 'bg_coast',
    sun: Offset(0.345, 0.597),
    sand: 'sand_coast',
    horizon: 0.607,
    horizonUp: 128,
    hazeColor: Color(0xFFEBD9C0),
    dark: Color(0xFF6B4A35),
    rim: Color(0xFFFFF3D6),
    layers: [
      _Layer(speed: 7, rise: 26, size: 0.55, haze: 0.50, spacing: 390, wave: 7, props: ['prop_c_tower', 'prop_c_palm', 'prop_c_hut', 'prop_c_palm']),
      _Layer(speed: 15, rise: 8, size: 0.84, haze: 0.26, spacing: 450, wave: 7, props: ['prop_c_dhow', 'prop_c_palm', 'prop_c_hut', 'prop_c_dhow', 'prop_c_tower']),
    ],
    near: ['prop_c_crates', 'prop_c_rocks', 'prop_c_nets', 'prop_c_pearls', 'prop_c_rocks', 'prop_c_palm'],
    front: ['prop_c_rocks', 'prop_c_nets'],
  ),
  _Theme(
    painting: 'bg_mountain',
    sun: Offset(0.30, 0.48),
    sand: 'sand_mountain',
    horizon: 0.525,
    horizonUp: 122,
    hazeColor: Color(0xFFBFB9D2),
    dark: Color(0xFF453446),
    rim: Color(0xFFFFEBC8),
    layers: [
      _Layer(speed: 7, rise: 34, size: 0.52, haze: 0.52, spacing: 340, wave: 13, props: ['prop_m_tower', 'prop_m_juniper', 'prop_m_house', 'prop_m_juniper', 'prop_m_wall']),
      _Layer(speed: 15, rise: 12, size: 0.82, haze: 0.26, spacing: 420, wave: 11, props: ['prop_m_juniper', 'prop_m_house', 'prop_m_tree', 'prop_m_wall', 'prop_m_tower']),
    ],
    near: ['prop_m_rocks', 'prop_m_bush', 'prop_m_hives', 'prop_m_bush', 'prop_m_wall', 'prop_m_juniper'],
    front: ['prop_m_bush', 'prop_m_rocks'],
  ),
  _Theme(
    painting: 'bg_night',
    sun: Offset(0.152, 0.147),
    sand: 'sand_night',
    horizon: 0.565,
    horizonUp: 116,
    hazeColor: Color(0xFF6A6DB4),
    dark: Color(0xFF23224E),
    rim: Color(0xFFDDE4FF),
    shade: Color(0xE0161638),
    layers: [
      _Layer(speed: 7, rise: 42, size: 0.52, haze: 0.56, spacing: 350, wave: 12, props: ['prop_n_tower', 'prop_n_ghaf', 'prop_n_arch', 'prop_n_ghaf', 'prop_n_tent']),
      _Layer(speed: 15, rise: 15, size: 0.80, haze: 0.28, spacing: 430, wave: 10, props: ['prop_n_ghaf', 'prop_n_tent', 'prop_n_arch', 'prop_n_rocks', 'prop_n_tower']),
    ],
    near: ['prop_n_rocks', 'prop_n_shrub', 'prop_n_meteor', 'prop_n_shrub', 'prop_n_saddle', 'prop_n_ghaf'],
    front: ['prop_n_shrub', 'prop_n_rocks'],
  ),
  _Theme(
    painting: 'bg_dhofar',
    sun: Offset(0.222, 0.167),
    sand: 'sand_dhofar',
    horizon: 0.66,
    horizonUp: 118,
    hazeColor: Color(0xFFC6DCD6),
    dark: Color(0xFF2C4A2E),
    rim: Color(0xFFF4FFD2),
    shade: Color(0xD91B3420),
    layers: [
      _Layer(speed: 7, rise: 36, size: 0.54, haze: 0.50, spacing: 350, wave: 13, props: ['prop_d_tower', 'prop_d_palm', 'prop_d_hut', 'prop_d_luban', 'prop_d_palm']),
      _Layer(speed: 15, rise: 12, size: 0.82, haze: 0.24, spacing: 420, wave: 11, props: ['prop_d_palm', 'prop_d_luban', 'prop_d_hut', 'prop_d_falls', 'prop_d_tower']),
    ],
    near: ['prop_d_fern', 'prop_d_wall', 'prop_d_baskets', 'prop_d_fern', 'prop_d_falls', 'prop_d_luban'],
    front: ['prop_d_fern', 'prop_d_fern'],
  ),
  _Theme(
    painting: 'bg_harrat',
    sun: Offset(0.248, 0.515),
    sand: 'sand_harrat',
    horizon: 0.585,
    horizonUp: 116,
    hazeColor: Color(0xFFC2735A),
    dark: Color(0xFF38191A),
    rim: Color(0xFFFFB678),
    layers: [
      _Layer(speed: 7, rise: 38, size: 0.52, haze: 0.52, spacing: 350, wave: 13, props: ['prop_h_tower', 'prop_h_columns', 'prop_h_acacia', 'prop_h_columns', 'prop_h_forge']),
      _Layer(speed: 15, rise: 13, size: 0.82, haze: 0.24, spacing: 430, wave: 11, props: ['prop_h_acacia', 'prop_h_columns', 'prop_h_lava', 'prop_h_forge', 'prop_h_tower']),
    ],
    near: ['prop_h_lava', 'prop_h_bush', 'prop_h_cart', 'prop_h_wall', 'prop_h_bush', 'prop_h_acacia'],
    front: ['prop_h_bush', 'prop_h_bush'],
  ),
  _Theme(
    painting: 'bg_future',
    sun: Offset(0.323, 0.43),
    sand: 'sand_future',
    horizon: 0.655,
    horizonUp: 116,
    hazeColor: Color(0xFFF1DDC2),
    dark: Color(0xFF6E4630),
    rim: Color(0xFFFFF6DC),
    shade: Color(0xCC4A3226),
    lines: true,
    layers: [
      _Layer(speed: 7, rise: 32, size: 0.52, haze: 0.50, spacing: 360, wave: 9, props: ['prop_f_tower', 'prop_f_palm', 'prop_f_house', 'prop_f_solar', 'prop_f_palm']),
      _Layer(speed: 15, rise: 10, size: 0.82, haze: 0.22, spacing: 440, wave: 8, props: ['prop_f_solar', 'prop_f_house', 'prop_f_dhow', 'prop_f_palm', 'prop_f_tower']),
    ],
    near: ['prop_f_fountain', 'prop_f_planter', 'prop_f_wall', 'prop_f_palm', 'prop_f_planter', 'prop_f_solar'],
    front: ['prop_f_planter', 'prop_f_planter'],
  ),
];

/// The painted world behind and under the fight.
class Scenery {
  Scenery(this.art, int era, {this.from = 0})
      : _t = _themes[era],
        air = Air(era);

  final Art art;

  /// How far the road had come when this world began. Every world starts at the
  /// beginning of its painting: further on the painting is mirrored, and there
  /// were two suns in the sky.
  final double from;
  final Air air;
  final _Theme _t;
  final Paint _p = Paint()..filterQuality = FilterQuality.medium;

  static final _same = Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
  final Map<String, Shader> _tiles = {};

  /// Fills a shape with an endlessly repeating painting. The shaders are made
  /// once; only the canvas moves.
  void _fill(Canvas c, Path shape, String name, double scale, double x, double y, {TileMode along = TileMode.repeated, Color? haze}) {
    final area = shape.getBounds();
    final shader = _tiles.putIfAbsent(name, () => ImageShader(art[name], along, TileMode.clamp, _same, filterQuality: FilterQuality.medium));
    c.save();
    c.clipPath(shape);
    c.translate(x, y);
    c.scale(scale);
    c.drawRect(
      Rect.fromLTRB((area.left - x) / scale, (area.top - y) / scale, (area.right - x) / scale, (area.bottom - y) / scale),
      Paint()..shader = shader,
    );
    c.restore();
    // laid over it, because a tinted painting needs an extra canvas every time
    if (haze != null) c.drawPath(shape, Paint()..color = haze);
  }

  /// Clear pixels around every scenery picture, see tool/art/build.js.
  static const _margin = 8;

  /// Draws a tinted picture that has the clear [_margin]. Half of the margin is
  /// cut off: along the very edge Android's renderer blends in a blurred copy of
  /// the whole picture, which looked like a thin frame.
  void _tinted(Canvas c, Image img, Rect to, Paint p) {
    c.save();
    c.clipRect(to.deflate(_margin / 2 * to.height / img.height), doAntiAlias: false);
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), to, p);
    c.restore();
  }

  void _prop(Canvas c, String name, double x, double y, double size, double haze, {bool flip = false}) {
    final img = art[name];
    final (w, h) = spriteSize[name]!;
    c.save();
    c.translate(x, y);
    if (flip) c.scale(-1, 1);
    _p.colorFilter = haze > 0 ? ColorFilter.mode(_t.hazeColor.withValues(alpha: haze), BlendMode.srcATop) : null;
    _tinted(c, img, Rect.fromLTWH(-w * size / 2, -h * size, w * size, h * size).inflate(_margin * h * size / (img.height - 2 * _margin)), _p);
    _p.colorFilter = null;
    c.restore();
  }

  void _row(double w, double shift, double spacing, double seed, void Function(int i, double x) draw) {
    final first = ((-160 - shift) / spacing).floor(), last = ((w + 160 - shift) / spacing).ceil();
    for (var i = first; i <= last; i++) {
      draw(i, (i + 0.55 * _hash(i, seed)) * spacing + shift);
    }
  }

  static double _ridge(double x, double wave, double seed) => wave * math.sin(x * 0.0083 + seed) + wave * 0.55 * math.sin(x * 0.0197 + seed * 2.7);

  /// The suns in the picture, how much each of them counts, and half the width of the screen.
  final _suns = <(double, double, double)>[];

  /// How strong the light throws shadows in this world: by night only the moon does, and in the rains the sky is grey.
  double get _hard => const [1.0, 0.9, 0.85, 0.5, 0.4, 0.9, 0.9][air.world];

  /// Where the shadow of something at [x] on the screen falls: -1 far to the left, 1 far to the right, and how dark it is.
  /// It never jumps, also when one sun leaves the picture and the next one comes.
  (double, double) shade(double x) {
    var sum = 0.0, all = 0.0;
    for (final (at, weight, half) in _suns) {
      sum += weight * ((x - at) / half).clamp(-1.0, 1.0);
      all += weight;
    }
    return (all > 0 ? sum / all : 0, _hard);
  }

  /// [t] is the time, for everything that moves in the air, and [sun] how much
  /// the sun shines through.
  void behind(Canvas c, double w, double h, double baseY, double scroll, double t, {double sun = 1}) {
    // the painting, sliding very slowly
    final img = art[_t.painting], horizonY = baseY - _t.horizonUp;
    final scale = math.max(w * 1.2 / img.width, horizonY / (_t.horizon * img.height));
    final shift = (scroll - from) / walkSpeed * 1.6;
    _fill(c, Path()..addRect(Rect.fromLTWH(0, 0, w, baseY + 30)), _t.painting, scale, shift - w * 0.1, horizonY - _t.horizon * img.height * scale, along: TileMode.mirror);
    // the painting repeats as in a mirror, and so does the sun in it
    final wide = img.width * scale, left = shift - w * 0.1;
    _suns.clear();
    for (final x in [_t.sun.dx * wide, -_t.sun.dx * wide]) {
      final near = left + x + 2 * wide * ((w / 2 - left - x) / (2 * wide)).round(), weight = math.max(0.0, 1 - (near - w / 2).abs() / wide);
      _suns.add((near, weight * weight, w / 2));
      air.sunlight(c, w, Offset(near, horizonY + (_t.sun.dy - _t.horizon) * img.height * scale), horizonY, t, power: sun);
    }
    air.far(c, w, horizonY, t);

    for (final (n, l) in _t.layers.indexed) {
      final off = scroll * l.speed / walkSpeed, seed = 3.1 + n * 7.7;
      double top(double x) => baseY - l.rise - _ridge(x - off, l.wave, seed);
      _row(w, off, l.spacing, seed, (i, x) {
        final name = l.props[(_hash(i, seed + 5) * l.props.length).floor()];
        _prop(c, name, x, top(x) + 4, l.size * (0.9 + 0.2 * _hash(i, seed + 9)), l.haze, flip: _hash(i, seed + 13) > 0.5);
      });
      final path = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w + 12; x += 12) {
        path.lineTo(x, top(x));
      }
      path
        ..lineTo(w + 12, h)
        ..close();
      _fill(c, path, _t.sand, 0.36, off, baseY - l.rise - 26, haze: _t.hazeColor.withValues(alpha: l.haze));
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = _t.dark.withValues(alpha: 0.5 - l.haze * 0.6),
      );
    }
  }

  void ground(Canvas c, double w, double h, double baseY, double scroll, double ox) {
    double top(double x) => baseY - hill(x - ox - scroll);
    _row(w, scroll, 420, 1.7, (i, x) {
      final name = _t.near[(_hash(i, 2.2) * _t.near.length).floor()];
      _prop(c, name, x, top(x) + 3, 0.80 + 0.16 * _hash(i, 4.4), 0.30, flip: _hash(i, 6.6) > 0.5);
    });
    final path = Path()..moveTo(-8, h + 8);
    for (var x = -8.0; x <= w + 8; x += 8) {
      path.lineTo(x, top(x));
    }
    path
      ..lineTo(w + 8, h + 8)
      ..close();
    // on a tall screen the painting is larger, so it always reaches the bottom
    _fill(c, path, _t.sand, math.max(0.52, (h + 28 - baseY) / art[_t.sand].height), scroll, baseY - 20);
    c.save();
    c.clipPath(path);
    // sunlit edge
    c.drawPath(
      path.shift(const Offset(0, 3)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..color = _t.rim.withValues(alpha: 0.6),
    );
    // darker toward the bottom, so buttons and the thumb stay readable
    c.drawRect(
      Rect.fromLTWH(0, baseY - 20, w, h - baseY + 20),
      Paint()..shader = Gradient.linear(Offset(0, baseY + 6), Offset(0, h), [_t.dark.withValues(alpha: 0), _t.dark.withValues(alpha: 0.42)]),
    );
    // wind ripples and pebbles, fixed to the ground
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.5
      ..color = _t.dark.withValues(alpha: 0.28);
    final stone = Paint()..color = _t.dark.withValues(alpha: 0.45);
    _row(w, scroll, 64, 9.3, (i, x) {
      final deep = 16 + _hash(i, 3.3) * (h - baseY - 14), y = top(x) + deep, len = 16 + 26 * _hash(i, 8.1);
      if (_hash(i, 5.9) < 0.62) {
        c.drawPath(Path()..moveTo(x, y)..quadraticBezierTo(x + len / 2, y - 4.5, x + len, y + 1), line);
      } else {
        c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 5 + 5 * _hash(i, 7.7), height: 3.4), stone);
      }
    });
    if (_t.lines) _row(w, scroll, 390, 12.1, (i, x) => _sadu(c, x, (at) => top(at) + 24 + 14 * _hash(i, 2.9), 5 + (3 * _hash(i, 4.1)).floor(), 0.6 + 0.4 * math.sin(scroll * 0.035 + i * 2.1)));
    c.restore();
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF3A1D0E),
    );
  }

  /// A band of light in the sand: a line, and a row of Bedouin triangles on it.
  void _sadu(Canvas c, double x, double Function(double) at, int n, double power) {
    const wide = 17.0, high = 8.0;
    final path = Path()..moveTo(x, at(x));
    for (var k = 0; k < n; k++) {
      final a = x + k * wide;
      path
        ..lineTo(a + wide / 2, at(a + wide / 2) - high)
        ..lineTo(a + wide, at(a + wide));
    }
    path.moveTo(x - 26, at(x - 26) + 5);
    for (var a = x - 26 + 13; a <= x + n * wide + 26; a += 13) {
      path.lineTo(a, at(a) + 5);
    }
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c.drawPath(path, p..strokeWidth = 6..color = Color.fromRGBO(70, 190, 235, 0.10 + 0.12 * power));
    c.drawPath(path, p..strokeWidth = 1.7..color = Color.fromRGBO(160, 234, 255, 0.35 + 0.35 * power));
  }

  /// A heap of loose sand around the point (0, 0), where somebody digs.
  void mound(Canvas c, double wide, double high) {
    final path = Path()
      ..moveTo(-wide / 2, 3)
      ..quadraticBezierTo(-wide * 0.3, -high * 0.7, -wide * 0.06, -high)
      ..quadraticBezierTo(wide * 0.12, -high * 1.1, wide * 0.24, -high * 0.6)
      ..quadraticBezierTo(wide * 0.38, -high * 0.3, wide / 2, 3)
      ..close();
    // the ground is painted, so its colour comes from the light and the shadow
    c.drawPath(path, Paint()..color = Color.lerp(_t.hazeColor, _t.dark, 0.22)!);
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF3A1D0E),
    );
    c.drawPath(
      Path()
        ..moveTo(-wide * 0.3, -high * 0.45)
        ..quadraticBezierTo(-wide * 0.14, -high * 0.85, wide * 0.02, -high * 0.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.4
        ..color = _t.rim.withValues(alpha: 0.7),
    );
  }

  /// Dark plants and rocks close to the camera.
  void inFront(Canvas c, double w, double h, double scroll, {double alpha = 1}) {
    final off = scroll * 1.75;
    _row(w, off, 760, 5.5, (i, x) {
      final name = _t.front[(_hash(i, 1.1) * _t.front.length).floor()], img = art[name];
      final (pw, ph) = spriteSize[name]!;
      final s = 1.35 + 0.3 * _hash(i, 2.7);
      _tinted(
        c,
        img,
        Rect.fromLTWH(x - pw * s / 2, h - ph * s * 0.52, pw * s, ph * s),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(255, 255, 255, alpha)
          ..colorFilter = ColorFilter.mode(_t.shade, BlendMode.srcATop),
      );
    });
  }
}
