import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/art_data.g.dart';
import '../core/balance.dart';
import '../core/gear.dart';

/// The pictures. Scenery, enemies and icons load once behind the logo. The
/// heroes come in 15 outfits, so only those that are needed are kept.
class Art extends ChangeNotifier {
  Art._();

  final Map<String, ui.Image> _images = {};
  final Map<String, Future<void>> _coming = {};

  /// Tests load every picture once and keep them all.
  bool _keepAll = false;

  static const _icons = [
    'bow', 'chest', 'chest_open', 'clothes', 'coin', 'crit', 'eagle', 'gift', 'glove', 'gold', 'heavy', 'journey', 'lock', 'marksman', 'medal', //
    'net', 'pierce', 'quick', 'rate', 'road', 'sandstorm', 'scroll', 'shield', 'spyglass', 'tent', 'thorns', 'trade', 'twin', 'weapon', 'wind',
    'bag', 'buckler', 'map', 'star', 'stuff0', 'stuff1', 'stuff2', //
  ];

  /// What the game always needs.
  static List<String> get basics => [
        for (final k in const ['desert', 'coast', 'mountain']) ...['bg_$k', 'sand_$k'],
        'bg_home',
        for (final k in spriteSize.keys)
          if (!k.startsWith('h_')) k,
        for (final i in _icons) 'ic_$i',
        for (final g in gear) 'ic_gear${g.id}',
        for (final h in heroes)
          for (var o = 0; o < outfitPrices.length; o++) 'av_${h.id}_$o',
        for (final f in frameShape.keys) 'fr_$f',
        for (final w in weapons) ...['wp_${w.id}', if (w.isBow) 'wb_${w.id}'],
      ];

  static String heroPic(int hero, int outfit, String pose) => 'h_${heroes[hero].id}_${outfit}_$pose';

  /// The two large pictures for the menus.
  static List<String> show(int hero, int outfit) => [heroPic(hero, outfit, 'bow'), heroPic(hero, outfit, 'gun')];

  /// Everything a hero needs in a run.
  static List<String> fight(int hero, int outfit) => [
        for (final p in const ['low1', 'draw1', 'draw2', 'draw3', 'draw4', 'musket1', 'musket2', 'musket3', 'win', 'hit', 'fall', 'down']) heroPic(hero, outfit, p),
      ];

  static List<String> get allHeroes => [
        for (var h = 0; h < heroes.length; h++)
          for (var o = 0; o < outfitPrices.length; o++) ...[...show(h, o), ...fight(h, o)],
      ];

  static Future<Art> load({void Function(double)? onProgress, Iterable<String> extra = const [], bool everything = false}) async {
    final art = Art._().._keepAll = everything, all = [...basics, if (everything) ...allHeroes else ...extra];
    var done = 0, next = 0;
    // a few at a time: a browser on a weak connection loses requests when
    // hundreds start together
    Future<void> worker() async {
      while (next < all.length) {
        await art._get(all[next++]);
        onProgress?.call(++done / all.length);
      }
    }

    await Future.wait([for (var i = 0; i < _atOnce; i++) worker()]);
    return art;
  }

  static const _atOnce = 12, _tries = 3;

  Future<void> _get(String name) {
    if (_images.containsKey(name)) return Future.value();
    return _coming.putIfAbsent(name, () async {
      try {
        for (var n = 1; ; n++) {
          try {
            final buffer = await rootBundle.loadBuffer('assets/images/$name.webp'), codec = await ui.instantiateImageCodecFromBuffer(buffer);
            _images[name] = (await codec.getNextFrame()).image;
            codec.dispose();
            return;
          } catch (_) {
            // in a browser a request fails now and then: ask again before giving up
            if (n >= _tries) rethrow;
            await Future<void>.delayed(Duration(milliseconds: 400 * n));
          }
        }
      } finally {
        _coming.remove(name);
      }
    });
  }

  /// Loads what is still missing and tells the screens.
  Future<void> need(Iterable<String> names) async {
    if (hasAll(names)) return;
    await Future.wait([for (final n in names) _get(n)]);
    notifyListeners();
  }

  bool has(String name) => _images.containsKey(name);
  bool hasAll(Iterable<String> names) => names.every(has);

  /// Frees the hero pictures that nobody wears now.
  void keepHeroes(Iterable<String> names) {
    if (_keepAll) return;
    final keep = names.toSet();
    _images.removeWhere((name, image) {
      if (!name.startsWith('h_') || keep.contains(name)) return false;
      image.dispose();
      return true;
    });
  }

  ui.Image operator [](String name) => _images[name] ?? (throw StateError('The picture $name is not loaded'));
}
