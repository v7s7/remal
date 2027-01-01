import 'dart:typed_data';

import 'package:flutter/services.dart';

/// The sounds on a phone. In a browser `voices_web.dart` stands in its place.
///
/// One message for each sound, and nobody waits for an answer: `SoundBank` on the other side (`ios/Runner/AppDelegate.swift`,
/// `MainActivity.kt`) has all of them ready in memory and starts them at once. Before, `audioplayers` needed three questions with
/// three answers, and on an iPhone it first had to wind a sound back that was still playing. So shots were heard late and never equally late.
const sounds = MethodChannel('rimal/sounds');

/// How many are heard at once, whatever they are. The phone has one voice for each.
const voices = 24;

/// Whose voice is free. The phone only does what it is told, so the rules can be tried without one.
class Seats {
  Seats(int count) : _until = List.filled(count, 0), _began = List.filled(count, -1), _who = List.filled(count, null);

  final List<int> _until, _began;
  final List<Object?> _who;

  /// The voice for [who], who is heard for [length] ms. At most [most] of the same at once: then the oldest of them ends. Is
  /// nobody free, the one who began first ends.
  int take(Object who, int now, int length, int most) {
    int? free, mine, first;
    var same = 0;
    for (var i = 0; i < _until.length; i++) {
      if (_until[i] <= now) {
        free ??= i;
        continue;
      }
      if (first == null || _began[i] < _began[first]) first = i;
      if (_who[i] != who) continue;
      same++;
      if (mine == null || _began[i] < _began[mine]) mine = i;
    }
    final i = same >= most ? mine! : free ?? first!;
    _who[i] = who;
    _began[i] = now;
    _until[i] = now + length;
    return i;
  }
}

final _seats = Seats(voices);
final _clock = Stopwatch()..start();

/// The phone's volume keys work, the silent switch is respected, and the player's own music keeps playing.
Future<void> wake() => sounds.invokeMethod('wake', voices);

class Voices {
  Voices._(this._path, this._count, this._length);

  final String _path;
  final int _count, _length;
  int _last = -1000;

  static Future<Voices> load(String path, int count) async {
    final file = await rootBundle.load('assets/$path');
    await sounds.invokeMethod('load', 'assets/$path');
    return Voices._('assets/$path', count, lengthOf(file));
  }

  /// How long a WAV file sounds, in ms. All of ours are 16 bit and have 44 bytes before the sound.
  static int lengthOf(ByteData wav) => (wav.lengthInBytes - 44) * 1000 ~/ wav.getUint32(28, Endian.little);

  Future<void> play(double volume) async {
    final now = _clock.elapsedMilliseconds;
    // two equal sounds in the same moment are only louder, not better
    if (now - _last < 35) return;
    _last = now;
    await sounds.invokeMethod('play', [_path, _seats.take(_path, now, _length, _count), volume]);
  }
}
