// The page at the end of a run, with made-up results, so that every case can be seen at once.
//   flutter test tool/ending.dart [--dart-define=ONLY=three,boss] [--dart-define=LANG=en] [--dart-define=SIZE=se,tab,up,fold]
//   flutter test tool/ending.dart --dart-define=FILM=three [--dart-define=TO=3] [--dart-define=STEP=2]
// Pictures go to renders/ending, those of a film to renders/ending/film, 1/60 s apart.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/app.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';

import '../test/support/harness.dart';

const _only = String.fromEnvironment('ONLY'), _lang = String.fromEnvironment('LANG'), _size = String.fromEnvironment('SIZE'), _film = String.fromEnvironment('FILM');
const _to = int.fromEnvironment('TO', defaultValue: 3), _step = int.fromEnvironment('STEP', defaultValue: 1);

/// name: level, headshots over the goal, metres over the goal, and what else he won.
const _won = {
  'three': (1, 2, 12),
  'two': (0, -1, 12),
  'one': (6, -2, -4),
  'boss': (9, 1, -3),
  'hard': (12, 1, 8),
  'later': (23, 3, 5),
};
const _lost = {'loss': 4, 'losseasy': 6, 'lossboss': 9};
const _sizes = {'': Size(844, 390), 'se': Size(667, 375), 'tab': Size(1180, 820), 'up': Size(390, 844), 'fold': Size(707, 823)};

RunResult _result(App app, Sim s, String name) {
  final p = app.profile;
  if (_won[name] case (final at, final heads, final near)) {
    final l = s.stage!;
    s
      ..phase = Phase.won
      ..gold = 45.0 + 40 * at
      ..kills = 15 + at
      ..headKills = l.heads + heads
      ..closest = (l.near + near).clamp(0, 99) * unitsPerMetre + 5.0;
    final first = name != 'hard';
    return RunResult(
      s,
      bonus: 20 + 6 * at,
      missions: name == 'three' ? p.missions.take(1).toList() : const [],
      newBest: false,
      bestBefore: 0,
      opened: name == 'boss' ? [('ic_journey', app.s.eraName(1)), ('ic_road', app.s.road), ('wp_$firstGun', app.s.weaponName(firstGun)), ('ic_medal', app.s.hardLevels), ('ic_medal', app.s.heroName(1))] : const [],
      prize: LevelPrize(gear: name == 'boss' || name == 'later' ? 3 : null, stuff: first ? 10 : 25, stars: s.stars, newStars: 1, first: first, medal: name == 'hard'),
      row: name == 'two' || name == 'hard' ? (0, 0) : (1, 2),
    );
  }
  s
    ..phase = Phase.lost
    ..kills = 23
    ..headKills = 9
    ..gold = 37;
  s.me
    ..headshots = 14
    ..bestStreak = 6;
  return RunResult(s, bonus: 12, missions: const [], newBest: name == 'road', bestBefore: 0.4, starsBefore: 0, week: (0, 0), prize: s.stage == null ? null : const LevelPrize(), row: name == 'losseasy' ? (3, 0) : (0, 0));
}

void main() {
  final names = _film.isNotEmpty ? [_film] : [for (final n in [..._won.keys, ..._lost.keys, 'road', 'daily']) if (_only.isEmpty || _only.split(',').contains(n)) n];
  for (final name in names) {
    for (final lang in _film.isNotEmpty ? [_lang.isEmpty ? 'ar' : _lang] : (_lang.isEmpty ? ['ar', 'en'] : [_lang])) {
      for (final screen in _size.split(',')) {
        testWidgets('ending $name $lang $screen', (t) async {
          final p = await Player.open(t, size: _sizes[screen]!, ratio: _film.isEmpty ? 1.5 : 1.25, setup: (p) {
            p
              ..lang = lang
              ..gold = 900
              ..reach((_won[name]?.$1 ?? _lost[name] ?? 12).clamp(0, 69));
            if (name == 'losseasy' || name == 'lossboss') p.losses[_lost[name]!] = 2;
          });
          if (name == 'daily') {
            p.app.newDaily();
          } else if (name == 'road') {
            p.app.profile.endless = true;
            p.app.newRun(seed: 5);
          } else {
            p.app.playLevel(_won[name]?.$1 ?? _lost[name]!, hard: name == 'hard');
          }
          await p.run(1.2);
          final s = p.app.sim!;
          if (name == 'daily' || name == 'road') s.scroll = 640.0 * unitsPerMetre;
          if (_lost.containsKey(name)) s.time = s.length * 0.75;
          if (name == 'lossboss') s.foes.add(Enemy(enemies['golem'] ?? enemies.values.firstWhere((e) => e.isBoss), 600, 0, 18, 100, 900, 0.1));
          final r = _result(p.app, s, name);
          p.game.onEnd(r);
          Future<void> save(String file) async {
            final box = Player.key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            await t.runAsync(() async {
              final img = await box.toImage(pixelRatio: t.view.devicePixelRatio), data = await img.toByteData(format: ui.ImageByteFormat.png);
              File('renders/ending/$file.png')
                ..createSync(recursive: true)
                ..writeAsBytesSync(data!.buffer.asUint8List());
              img.dispose();
            });
          }

          if (_film.isEmpty) {
            await p.run(5);
            await save('${name}_$lang${screen.isEmpty ? '' : '_$screen'}');
          } else {
            for (var i = 0; i < _to * 60; i++) {
              await t.pump(const Duration(microseconds: 16667));
              if (i % _step == 0) await save('film/${name}_${'${i ~/ _step}'.padLeft(3, '0')}');
            }
          }
          await p.close();
        });
      }
    }
  }
}
