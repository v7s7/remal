import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/art_data.g.dart';
import '../core/balance.dart';
import '../core/gear.dart';

/// The pictures. Scenery, enemies and icons load once behind the logo. The
/// heroes come in 21 outfits, so only those that are needed are kept, and the
/// scenery of the later worlds comes when somebody goes there.
class Art extends ChangeNotifier {
  Art._();

  final Map<String, ui.Image> _images = {};
  final Map<String, Future<void>> _coming = {};

  /// Tests load every picture once and keep them all.
  bool _keepAll = false;

  static const _icons = [
    'bow', 'chest', 'chest_open', 'clothes', 'coin', 'crit', 'eagle', 'gift', 'glove', 'gold', 'heavy', 'journey', 'lock', 'marksman', 'medal', //
    'net', 'pierce', 'quick', 'rate', 'road', 'sandstorm', 'scroll', 'shield', 'spyglass', 'tent', 'thorns', 'trade', 'twin', 'weapon', 'wind',
    'bag', 'buckler', 'flag', 'map', 'star', 'stuff0', 'stuff1', 'stuff2', 'stuff3', 'stuff4', 'stuff5', 'stuff6', //
  ];

  static const _worlds = ['desert', 'coast', 'mountain', 'night', 'dhofar', 'harrat', 'future'], _late = ['prop_n_', 'prop_d_', 'prop_h_', 'prop_f_'];

  /// The painting of a world.
  static String painting(int world) => 'bg_${_worlds[world]}';

  /// The scenery of one of the later worlds. That of the first three is always
  /// there.
  static List<String> world(int w) => w < _worlds.length - _late.length
      ? const []
      : [
          painting(w),
          'sand_${_worlds[w]}',
          for (final k in spriteSize.keys)
            if (k.startsWith(_late[w - _worlds.length + _late.length])) k,
        ];
  static final Set<String> _later = {for (var w = 0; w < _worlds.length; w++) ...world(w)};

  /// A picture that may still have to come. The screens show nothing in its
  /// place for a moment.
  static bool comesLater(String name) => _later.contains(name);

  /// What the game always needs.
  static List<String> get basics => [
        for (final k in _worlds.take(_worlds.length - _late.length)) ...['bg_$k', 'sand_$k'],
        'bg_home',
        for (final k in spriteSize.keys)
          if (!k.startsWith('h_') && !_later.contains(k)) k,
        for (final i in _icons) 'ic_$i',
        for (final k in Strike.values) 'ic_strike_${k.name}',
        'ic_strike_rain_gun',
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
        for (final p in const ['low1', 'aim', 'sleeve', 'fore', 'musket1', 'win', 'hit', 'fall', 'down']) heroPic(hero, outfit, p),
      ];

  static List<String> get allHeroes => [
        for (var h = 0; h < heroes.length; h++)
          for (var o = 0; o < outfitPrices.length; o++) ...[...show(h, o), ...fight(h, o)],
      ];

  static Future<Art> load({void Function(double)? onProgress, Iterable<String> extra = const [], bool everything = false}) async {
    final art = Art._().._keepAll = everything, all = {...basics, if (everything) ...[...allHeroes, ..._later] else ...extra}.toList();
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
