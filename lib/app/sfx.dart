import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Short sounds that start at once and can overlap.
class Sfx {
  Sfx({this.available = true});

  /// False in tests, where there is no sound device.
  final bool available;
  bool enabled = true;
  bool _hidden = false;
  final Map<String, _Voices> _sounds = {};
  final _rng = math.Random();
  Future<void>? _loading;

  static const _voices = {
    'bow_release1': 3, 'bow_release2': 3, 'bow_release3': 3, 'bow_draw': 2, 'bow_nock': 2, 'bow_quiver': 2,
    'musket_shot1': 2, 'musket_shot2': 2, 'pump_back': 2, 'pump_fwd': 2,
    'hit': 3, 'head1': 3, 'head2': 3, 'head3': 3, 'falcon1': 1, 'falcon2': 1, 'dog1': 1, 'dog2': 1, 'combo': 1, 'star1': 1, 'star2': 1, 'star3': 1,
    'levelup': 1, 'pick': 1, 'mission': 1, 'win': 1, 'gameover': 1, 'boss': 1, 'explosion': 1,
    'whoosh': 2, 'grit': 1, 'rock': 2, 'knock': 1, 'clang': 2, 'crack': 1, 'land': 2,
    'coin': 5, 'coins': 2, 'upgrade_weapon': 1, 'upgrade_rate': 1, 'upgrade_income': 1, 'tap': 2,
  };

  /// Loads the sounds. Safe to call many times. Phones call it at the start;
  /// in a browser the first real touch must reach this, as sound is locked
  /// until then.
  Future<void> unlock() => _loading ??= _load();

  Future<void> _load() async {
    if (!available) return;
    try {
      await AudioPlayer.global.setAudioContext(AudioContext(
        // the phone's volume keys work, and the player's own music keeps playing
        android: const AudioContextAndroid(contentType: AndroidContentType.sonification, usageType: AndroidUsageType.game, audioFocus: AndroidAudioFocus.none),
        // the same on iPhone, and the silent switch is respected
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
      ));
    } catch (e) {
      debugPrint('Audio setup: $e');
    }
    await Future.wait([
      for (final v in _voices.entries)
        _Voices.load('sfx/${v.key}.wav', v.value).then<void>((s) {
          _sounds[v.key] = s;
        }).catchError((Object e) => debugPrint('Sound ${v.key}: $e')),
    ]);
  }

  void play(String name, {double volume = 1}) {
    if (!enabled || _hidden || !available) return;
    unawaited(_sounds[name]?.play(volume).catchError((Object e) => debugPrint('Sound $name: $e')));
  }

  void oneOf(String base, int n, {double volume = 1}) => play('$base${1 + _rng.nextInt(n)}', volume: volume);

  /// No sound while the app is in the background.
  // ignore: use_setters_to_change_properties
  void setHidden(bool hidden) => _hidden = hidden;
}

/// A fixed number of players for one sound, used in turn. When all are busy
/// the oldest starts again, so a burst of coins can never use up the phone's
/// players.
class _Voices {
  _Voices(this._players) : _busy = List.filled(_players.length, false);

  final List<AudioPlayer> _players;
  final List<bool> _busy;
  final _since = Stopwatch()..start();
  int _next = 0, _last = -1000;

  static Future<_Voices> load(String path, int count) async {
    final players = [for (var i = 0; i < count; i++) AudioPlayer()];
    for (final p in players) {
      // else it asks the platform for the position on every frame, and with
      // Android's SoundPool it never stops
      p.positionUpdater = null;
      // on Android this mode starts at once; elsewhere it changes nothing
      await p.setPlayerMode(PlayerMode.lowLatency);
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setSource(AssetSource(path));
    }
    return _Voices(players);
  }

  Future<void> play(double volume) async {
    final now = _since.elapsedMilliseconds, i = _next;
    // two equal sounds in the same moment are only louder, not better
    if (now - _last < 35 || _busy[i]) return;
    _last = now;
    _next = (i + 1) % _players.length;
    _busy[i] = true;
    try {
      final p = _players[i];
      await p.stop();
      await p.setVolume(volume);
      await p.resume();
    } finally {
      _busy[i] = false;
    }
  }
}
