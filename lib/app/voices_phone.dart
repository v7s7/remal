import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

/// The sounds on a phone. In a browser `voices_web.dart` stands in its place.
Future<void> wake() async {
  await AudioPlayer.global.setAudioContext(AudioContext(
    // the phone's volume keys work, and the player's own music keeps playing
    android: const AudioContextAndroid(contentType: AndroidContentType.sonification, usageType: AndroidUsageType.game, audioFocus: AndroidAudioFocus.none),
    // the same on iPhone, and the silent switch is respected
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  ));
}

/// A fixed number of players for one sound, used in turn. When all are busy
/// the oldest starts again, so a burst of coins can never use up the phone's
/// players.
class Voices {
  Voices(this._players) : _busy = List.filled(_players.length, false);

  final List<AudioPlayer> _players;
  final List<bool> _busy;
  final _since = Stopwatch()..start();
  int _next = 0, _last = -1000;

  static Future<Voices> load(String path, int count) async {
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
    return Voices(players);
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
