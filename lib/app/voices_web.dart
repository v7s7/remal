import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

/// The sounds in a browser. All of them share one way to the loudspeaker: `audioplayers` opens one for every player,
/// more than 70 for this game, and a browser gives a page only about 50 of them. The rest stayed silent.
@JS('AudioContext')
extension type _Speaker._(JSObject _) implements JSObject {
  external _Speaker();
  external String get state;
  external JSObject get destination;
  external JSPromise resume();
  external JSPromise<_Sound> decodeAudioData(JSArrayBuffer bytes);
  external _Source createBufferSource();
  external _Volume createGain();
}

extension type _Sound(JSObject _) implements JSObject {}

extension type _Source(JSObject _) implements JSObject {
  external set buffer(_Sound sound);
  external void connect(JSObject to);
  external void start();
  external void stop();
}

extension type _Volume(JSObject _) implements JSObject {
  external _Number get gain;
  external void connect(JSObject to);
}

extension type _Number(JSObject _) implements JSObject {
  external set value(double v);
}

@JS('addEventListener')
external void _on(String what, JSFunction then);

_Speaker? _speaker;

/// A browser lets no page make a sound before a touch, and which part of the touch counts is different in each: some want
/// the finger to go up again. An iPhone also stops it after a call. So every touch tries again until it runs.
Future<void> wake() async {
  if (_speaker != null) return;
  _speaker = _Speaker();
  _start();
  for (final what in const ['pointerup', 'touchend', 'click', 'keydown']) {
    _on(what, ((JSObject _) => _start()).toJS);
  }
}

void _start() {
  final s = _speaker;
  if (s != null && s.state != 'running') unawaited(s.resume().toDart.then((_) {}, onError: (_) {}));
}

/// One sound, heard at most a fixed number of times at once. Then the oldest ends, so a burst of coins never gets too loud.
class Voices {
  Voices._(this._sound, int count) : _playing = List.filled(count, null);

  final _Sound _sound;
  final List<_Source?> _playing;
  final _since = Stopwatch()..start();
  int _next = 0, _last = -1000;

  static Future<Voices> load(String path, int count) async {
    // on a weak connection requests get lost, so each is asked for three times, like the pictures
    for (var left = 2;; left--) {
      try {
        final data = await rootBundle.load('assets/$path');
        // a copy: the browser takes the memory away while it reads the sound
        final bytes = Uint8List.fromList(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
        return Voices._(await _speaker!.decodeAudioData(bytes.buffer.toJS).toDart, count);
      } catch (_) {
        if (left == 0) rethrow;
        await Future<void>.delayed(Duration(seconds: 3 - left));
      }
    }
  }

  Future<void> play(double volume) async {
    final s = _speaker!, now = _since.elapsedMilliseconds;
    // two equal sounds in the same moment are only louder, not better
    if (now - _last < 35) return;
    // what is started while it stands still would all be heard at once later
    if (s.state != 'running') return _start();
    _last = now;
    final i = _next, volumeOf = s.createGain()..connect(s.destination);
    _next = (i + 1) % _playing.length;
    volumeOf.gain.value = volume;
    _playing[i]?.stop();
    _playing[i] = s.createBufferSource()
      ..buffer = _sound
      ..connect(volumeOf)
      ..start();
  }
}
