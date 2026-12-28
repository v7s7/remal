import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../core/duel.dart';
import '../core/team.dart';
import '../core/versus.dart';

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

/// The rules both phones have to share, whatever they play in the room.
const int roomRules = duelRules * 1000 + teamRules;

/// The room that two friends of one group have for themselves: both phones know its code without telling each other. Whoever only
/// knows their numbers from a list does not, because the [group] is in it.
String pairRoom(String group, String a, String b) {
  final two = [a, b]..sort(), d = sha256.convert(utf8.encode('rimal.room.$group.${two.join('.')}')).bytes;
  return [for (var i = 0; i < codeLength; i++) codeLetters[(d[2 * i] << 8 | d[2 * i + 1]) % codeLetters.length]].join();
}

/// His way back to his seat in the room [code]: always the same for this phone, so he sits down on his own chair again when the
/// phone has closed the game in between.
String roomKey(String secret, String code) => sha256.convert(utf8.encode('$secret.$code')).toString().substring(0, 20);
String newSecret() => _letters('abcdefghijklmnopqrstuvwxyz0123456789', 32);

/// Two friends in one room: they meet, both say that they are ready, and play ([play]): one road together, or against each other.
/// The room stays until one of them gives it up, also while he looks at his gear or walks a road of his own.
///
/// It talks to the server on a clock of its own, so that the friend hears from him also while his game
/// stands still.
class Meeting extends ChangeNotifier {
  Meeting({required this._me, required this.secret, String? code, bool? host, this.pair = false, this._versus = false, Dial? dial, required this.begin, this.halt, this.bestWith, this.back})
      : host = host ?? (pair || code == null),
        _code = code ?? _letters(codeLetters, codeLength),
        _dial = dial ?? roomsAt(roomsAddress) {
    _call();
    _clock = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  /// Who he is, with what he wears and carries at this moment.
  Mate get me => _me;
  Mate _me;

  /// He made the room, the friend came. In the room of a [pair] whoever is first makes it.
  bool host;
  final bool pair;
  final Dial _dial;
  final String secret;

  /// They play against each other, and not together.
  bool get versus => _versus;
  bool _versus;

  /// A run begins, or it is called off because the friend was not there any more when it began.
  final void Function(Shared) begin;
  final VoidCallback? halt;

  /// How far the two have come before.
  final int Function(Mate)? bestWith;

  /// Whether the owner has everybody walk back now. The phone that chooses the road asks it.
  final bool Function()? back;

  String _code;

  /// The code to tell the friend. Null until the server has said that nobody else has it.
  String? get code => seat == null ? null : _code;

  /// The same, also before that.
  String get wanted => _code;
  int? seat;

  /// The friend, as soon as he has been here, and whether he is here now.
  Mate? mate;
  bool there = false;

  /// He has left for good.
  bool left = false;
  bool ready = false, mateReady = false;
  NoRoom? trouble;

  /// How many are in the room now.
  int get count => there && !left ? 2 : 1;

  /// The run they are in, or the last one.
  Shared? play;
  TeamPlay? get team => play is TeamPlay ? play! as TeamPlay : null;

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
      _line!.say(jsonEncode({'k': 'in', 'key': roomKey(secret, _code), 'who': _me.toJson(), 'v': roomRules, if (host) 'new': true}));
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
        final why = j['why'];
        if (why == 'taken') {
          // the friend was faster and has made their room, or somebody else has this code: another one
          pair ? host = false : _code = _letters(codeLetters, codeLength);
          _callIn = 0.1;
          return;
        }
        if (why == 'none' && pair) {
          host = true;
          _callIn = 0.1;
          return;
        }
        trouble = why == 'full' ? NoRoom.full : NoRoom.none;
        _line?.close();
      case 'there':
        _meet(j);
        there = true;
        _hello();
      case 'gone':
        there = false;
        if (!_playing) mateReady = false;
      case 'have':
        left = false;
        if (j['who'] != null) mate = Mate.fromJson(j['who']);
        // the first seat says what they play
        if (seat == 1) _agree(j['m'] == 1);
        mateReady = j['ready'] == true && (j['m'] == 1) == versus;
        final run = j['run'];
        if (p != null && run == p.seed) {
          p.resume(j);
        } else if (run is int && run > 0 && j['two'] != null && ready && seat == 1) {
          _start(run, j);
        }
        _both();
      case 'who':
        mate = Mate.fromJson(j['who']);
      case 'mode':
        _agree(j['m'] == 1);
        // both may have touched it in the same moment: what the first seat says last is what counts
        if (seat == 0) _say({'k': 'mode', 'm': versus ? 1 : 0});
      case 'ready':
        mateReady = j['on'] == true && (j['m'] == 1) == versus;
        _both();
      case 'go':
        if (j['run'] case final int run when seat == 1 && run > 0 && run != p?.seed) {
          // he has just turned away: then nothing begins
          ready ? _start(run, j) : _say({'k': 'halt', 'run': run});
        }
      case 'halt':
        if (p == null || j['run'] != p.seed) return;
        play = null;
        mateReady = false;
        halt?.call();
      case 'quit':
        if (_playing && j['run'] == p!.seed) p.leaves();
      case 'bye':
        left = true;
        there = mateReady = false;
        if (_playing) p!.leaves();
      case _:
        if (p != null && j['r'] == p.seed) p.hear(j);
        return;
    }
    notifyListeners();
  }

  void _meet(Map<String, dynamic> j) {
    mate = Mate.fromJson(j['who']);
    left = false;
    if (j['v'] == roomRules) return;
    trouble = NoRoom.old;
    _line?.close();
  }

  bool get _playing => play != null && !play!.ended && !play!.alone;

  /// The first word to somebody who is there (again): what this phone knows.
  void _hello() => _say({
        'k': 'have',
        'who': _me.toJson(),
        'ready': ready,
        'm': versus ? 1 : 0,
        'run': play == null || ready ? 0 : play!.seed,
        if (_playing && seat == 0) 'two': [for (final m in play!.two) m.toJson()],
        ...?play?.have,
      });

  // ---- what he does in the room ----

  /// He has put on something else, or his weapon has become stronger. A run that is on its way does not change with it.
  void dress(Mate m) {
    if (jsonEncode(m.toJson()) == jsonEncode(_me.toJson())) return;
    _me = m;
    _say({'k': 'who', 'who': m.toJson()});
  }

  /// Together, or against each other. Then both have to say again that they are ready.
  void setVersus(bool v) {
    if (versus == v) return;
    _agree(v);
    _say({'k': 'mode', 'm': v ? 1 : 0});
    notifyListeners();
  }

  void _agree(bool v) {
    if (versus == v) return;
    _versus = v;
    ready = mateReady = false;
  }

  void setReady(bool on) {
    if (ready == on) return;
    ready = on;
    _say({'k': 'ready', 'on': on, 'm': versus ? 1 : 0});
    _both();
    notifyListeners();
  }

  /// Who sits in front chooses the road.
  void _both() {
    if (seat != 0 || !ready || !mateReady || !there || trouble != null) return;
    final r = math.Random(), run = versus ? 1 + r.nextInt(0x7ffffffe) : teamRoad(r, back?.call() ?? false), two = [_me, mate!];
    final go = {'k': 'go', 'run': run, 'm': versus ? 1 : 0, 'two': [for (final m in two) m.toJson()]};
    _say(go);
    _start(run, go);
  }

  /// Both phones begin with exactly what stands in this [word], whatever one of them has put on since.
  void _start(int run, Map<String, dynamic> word) {
    ready = mateReady = false;
    final said = word['two'], two = said is List && said.length == 2 ? [for (final m in said) Mate.fromJson(m)] : [if (seat == 1) mate!, _me, if (seat == 0) mate!];
    final Shared p = word['m'] == 1 ? LiveDuel(seat: seat!, seed: run, two: two) : TeamPlay(seat: seat!, seed: run, two: two, best: bestWith?.call(mate!) ?? 0);
    // the words of an earlier run mean nothing in the next one
    p.send = (w) => _say({...w, 'r': run});
    play = p;
    begin(p);
  }

  /// He leaves the run and stays in the room.
  void quit() {
    final p = play;
    if (p == null) return;
    if (!p.ended) _say({'k': 'quit', 'run': p.seed});
    p.send = null;
    play = null;
    notifyListeners();
  }

  /// The game closes the line, and the room stays: only this object is done.
  void hang() => _close();

  /// He leaves for good.
  void leave() {
    if (_gone) return;
    _say({'k': 'bye'});
    _close();
  }

  void _close() {
    if (_gone) return;
    _gone = true;
    _clock?.cancel();
    final line = _line;
    // the last word should still go out
    Timer(const Duration(milliseconds: 300), () => line?.close());
    dispose();
  }
}
