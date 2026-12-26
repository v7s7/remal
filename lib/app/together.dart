import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../core/team.dart';

/// Where the rooms are in which two friends meet (`--dart-define=ROOMS=wss://…`, see `server/README.md`).
/// While there is none, a player sees nothing of walking together.
const roomsAddress = String.fromEnvironment('ROOMS');

/// The letters of a code: none that look like another one.
const codeLetters = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
const codeLength = 6;

/// The code of a room in whatever he pasted or wrote: a link, a message, or the code alone.
String? roomIn(String text) {
  final link = RegExp('#t=([$codeLetters]{$codeLength})(?![0-9A-Za-z])').firstMatch(text)?.group(1);
  if (link != null) return link;
  final bare = text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  return RegExp('^[$codeLetters]{$codeLength}\$').hasMatch(bare) ? bare : null;
}

String _letters(String of, int n) {
  final r = math.Random.secure();
  return [for (var i = 0; i < n; i++) of[r.nextInt(of.length)]].join();
}

/// A line to a room.
abstract class Line {
  void say(String text);
  void close();
}

typedef Dial = Line Function(String code, void Function(String text) heard, VoidCallback dead);

/// The way to the server at this [address].
Dial roomsAt(String address) => (code, heard, dead) => _Socket(address, code, heard, dead);

class _Socket implements Line {
  _Socket(String address, String code, void Function(String) heard, VoidCallback dead) : _to = WebSocketChannel.connect(Uri.parse('$address/v1/room/$code')) {
    // an error comes at both places, and the stream tells of it too
    _to.ready.catchError((Object _) => dead());
    _to.stream.listen((m) => m is String ? heard(m) : null, onError: (Object _) => dead(), onDone: dead, cancelOnError: true);
  }

  final WebSocketChannel _to;

  @override
  void say(String text) => _to.sink.add(text);
  @override
  void close() => _to.sink.close().ignore();
}

/// Why he is not in the room.
/// [old]: the two phones have different versions of the game.
enum NoRoom { none, full, old }

/// Two friends in one room: they meet, both say that they are ready, and walk one road ([play]).
///
/// It talks to the server on a clock of its own, so that the friend hears from him also while his game
/// stands still.
class Meeting extends ChangeNotifier {
  Meeting({required this.me, String? code, Dial? dial, required this.begin, this.bestWith, this.back}) : host = code == null, _code = code ?? _letters(codeLetters, codeLength), _dial = dial ?? roomsAt(roomsAddress) {
    _call();
    _clock = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  final Mate me;

  /// He made the room, the friend came.
  final bool host;
  final Dial _dial;

  /// A run begins.
  final void Function(TeamPlay) begin;

  /// How far the two have come before.
  final int Function(Mate)? bestWith;

  /// Whether the owner has everybody walk back now. The phone that chooses the road asks it.
  final bool Function()? back;

  String _code;
  final String _key = _letters('abcdefghijklmnopqrstuvwxyz0123456789', 20);

  /// The code to tell the friend. Null until the server has said that nobody else has it.
  String? get code => seat == null ? null : _code;
  int? seat;

  /// The friend, as soon as he has been here, and whether he is here now.
  Mate? mate;
  bool there = false;

  /// He has left for good.
  bool left = false;
  bool ready = false, mateReady = false;
  NoRoom? trouble;

  /// The run they are in, or the last one.
  TeamPlay? play;

  // ---- the line ----

  Line? _line;
  Timer? _clock;
  int _try = 0;
  bool _gone = false, _open = false;
  double _sinceHeard = 0, _sincePing = 0, _callIn = 0;

  /// How long the server has not answered to a ping. A line can be dead in one direction only: then the friend is still heard.
  double _unanswered = 0;
  static final Stopwatch _watch = Stopwatch()..start();

  /// The time in seconds. Tests have their own.
  static double Function() clock = () => _watch.elapsedMicroseconds / 1e6;
  double _last = clock();

  /// The server answers this phone.
  bool get linked => _open && _sinceHeard < 5;

  void _call() {
    _line?.close();
    _open = false;
    _sinceHeard = _sincePing = _unanswered = 0;
    final n = ++_try;
    try {
      _line = _dial(_code, (t) => n == _try ? _heard(t) : null, () => n == _try ? _dead() : null);
      _line!.say(jsonEncode({'k': 'in', 'key': _key, 'who': me.toJson(), 'v': teamRules, if (host) 'new': true}));
    } catch (_) {
      _dead();
    }
  }

  void _dead() {
    if (_gone || trouble != null) return;
    // the first time at once, then every other second
    if (_callIn <= 0) _callIn = _open ? 0.2 : 1.5;
    _try++;
    _line?.close();
    _line = null;
    if (_open) {
      _open = false;
      there = false;
      notifyListeners();
    }
  }

  void _say(Map<String, dynamic> word) {
    if (_open) _line?.say(jsonEncode(word));
  }

  /// A word of the run. Those of an earlier run mean nothing in the next one.
  void _tell(Map<String, dynamic> word) => _say({...word, 'r': play!.seed});

  /// Ten times a second.
  void _tick() {
    if (_gone) return;
    final now = clock(), dt = now - _last;
    _last = now;
    if (trouble != null) return;
    if (_callIn > 0 && (_callIn -= dt) <= 0) _call();
    _sinceHeard += dt;
    _sincePing += dt;
    _unanswered += dt;
    if (_line != null && _sincePing > 1.5) {
      _sincePing = 0;
      if (_open) _line!.say('ping');
    }
    // a line that looks open and is dead: a phone that went from the house to the street
    if (_line != null && _unanswered > 7) _dead();
    play?.beat(dt, linked: linked);
  }

  /// The app is in front again: whoever was in another app has a dead line.
  void wake() {
    if (_gone || trouble != null || linked && _sinceHeard < 2) return;
    _callIn = 0;
    _call();
  }

  void _heard(String text) {
    if (_gone) return;
    _sinceHeard = 0;
    if (text == 'pong') {
      _unanswered = 0;
      return;
    }
    final Map<String, dynamic> j;
    try {
      j = (jsonDecode(text) as Map).cast<String, dynamic>();
    } catch (_) {
      return;
    }
    final p = play;
    switch (j['k']) {
      case 'in':
        _open = true;
        _unanswered = 0;
        _callIn = 0;
        seat = j['seat'] == 1 ? 1 : 0;
        if (j['who'] != null) _meet(j);
        there = j['there'] == true;
        if (there) _hello();
      case 'no':
        // somebody else has this code: another one
        if (j['why'] == 'taken') {
          _code = _letters(codeLetters, codeLength);
          _callIn = 0.1;
          return;
        }
        trouble = j['why'] == 'full' ? NoRoom.full : NoRoom.none;
        _line?.close();
      case 'there':
        _meet(j);
        there = true;
        _hello();
      case 'gone':
        there = false;
        if (!_walking) mateReady = false;
      case 'have':
        left = false;
        mateReady = j['ready'] == true;
        final run = j['run'];
        if (p != null && run == p.seed) {
          p.resume(j);
        } else if (run is int && run > 0 && ready && seat == 1) {
          _start(run);
        }
        _both();
      case 'ready':
        mateReady = j['on'] == true;
        _both();
      case 'go':
        if (j['run'] case final int run when seat == 1 && run > 0 && run != p?.seed) _start(run);
      case 'bye':
        left = true;
        there = mateReady = false;
        if (_walking) p!.goOn();
      case _:
        if (p != null && j['r'] == p.seed) p.hear(j);
        return;
    }
    notifyListeners();
  }

  void _meet(Map<String, dynamic> j) {
    mate = Mate.fromJson(j['who']);
    left = false;
    if (j['v'] == teamRules) return;
    trouble = NoRoom.old;
    _line?.close();
  }

  bool get _walking => play != null && !play!.ended && !play!.alone;

  /// The first word to somebody who is there (again): what this phone knows.
  void _hello() => _say({'k': 'have', 'ready': ready, 'run': play == null || ready ? 0 : play!.seed, ...?play?.have});

  // ---- both ready ----

  void setReady(bool on) {
    if (ready == on) return;
    ready = on;
    _say({'k': 'ready', 'on': on});
    _both();
    notifyListeners();
  }

  /// Who sits in front chooses the road.
  void _both() {
    if (seat != 0 || !ready || !mateReady || !there || trouble != null) return;
    final run = teamRoad(math.Random(), back?.call() ?? false);
    _say({'k': 'go', 'run': run});
    _start(run);
  }

  void _start(int run) {
    ready = mateReady = false;
    final two = seat == 0 ? [me, mate!] : [mate!, me];
    play = TeamPlay(seat: seat!, seed: run, two: two, best: bestWith?.call(mate!) ?? 0)..send = _tell;
    begin(play!);
  }

  /// He leaves for good.
  void leave() {
    if (_gone) return;
    _say({'k': 'bye'});
    _gone = true;
    _clock?.cancel();
    final line = _line;
    // the last word should still go out
    Timer(const Duration(milliseconds: 300), () => line?.close());
    dispose();
  }
}
