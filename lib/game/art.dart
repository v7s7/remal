import 'dart:ui' as ui;

import 'package:flame/cache.dart';

import '../core/art_data.g.dart';

/// All pictures, loaded once at the start so nothing pops in later.
class Art {
  Art._(this._images);

  final Images _images;

  static const _fx = ['arrow', 'ball', 'dust', 'flame0', 'flame1', 'flame2', 'flame3', 'hand', 'muzzle', 'smoke0', 'smoke1', 'spark'];
  static const _icons = [
    'burn', 'chest', 'chest_open', 'coin', 'crit', 'eagle', 'gift', 'heavy', 'luck', 'marksman', 'pierce', 'quick', 'rate',
    'sandstorm', 'scroll', 'twin', 'weapon', 'wind', //
  ];

  static List<String> get names => [
        'bg_home', 'bg_desert', 'bg_coast', 'sand_desert', 'sand_coast', //
        for (final k in spriteSize.keys)
          if (!k.startsWith('fx_')) k,
        for (final f in _fx) 'fx_$f',
        for (final i in _icons) 'ic_$i',
        for (final k in heroPart.keys)
          if (k.startsWith('low')) 'hero_$k' else for (var t = 0; t < 4; t++) 'hero_${k}_$t',
        for (final w in ['bow', 'musket'])
          for (var t = 0; t < 4; t++) ...['home_${w}_$t', 'wp_${w}_$t'],
      ];

  static Future<Art> load({void Function(double)? onProgress}) async {
    final images = Images(prefix: 'assets/images/'), all = names;
    var done = 0;
    await Future.wait([
      for (final n in all)
        images.load('$n.webp').then((_) => onProgress?.call(++done / all.length)),
    ]);
    return Art._(images);
  }

  ui.Image operator [](String name) => _images.fromCache('$name.webp');
}
