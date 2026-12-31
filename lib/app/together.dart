import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../core/balance.dart';
import '../core/duel.dart';
import '../core/team.dart';
import '../core/versus.dart';

/// Where the rooms are in which friends meet (`--dart-define=ROOMS=wss://…`, see `server/README.md`).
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

/// The room of a whole group: whoever of them opens it meets the others there.
String groupRoom(String group) => pairRoom(group, 'all', '');

/// What they play in a room: two on one road, everybody for himself, or two against two.
enum Play { team, solo, sides }

/// One of the others in the room.
class Guest {
  Guest(this.who);

  Mate who;

  /// He is here now, he is ready, and he is in a run at the moment.
  bool there = true, ready = false, plays = false;

  /// How often he (or his pair) has won in this room.
  int wins = 0;

  /// Becoming friends: this one was asked, and what he said. And the list to which he invites: its code and its name.
  bool asked = false;
  bool? agreed;
  (String code, String name)? invites;
}

/// Two to four friends in one room: they meet, all say that they are ready, and play ([play]): two together, everybody for himself,
/// or two against two. The room stays until he gives it up, also while he looks at his gear or walks a road of his own.
///
/// It talks to the server on a clock of its own, so that the friends hear from him also while his game stands still. The one with the
/// lowest seat of all who are here ([leads]) begins the runs.
class Meeting extends ChangeNotifier {
  Meeting({required this._me, required this.secret, String? code, bool? host, this.pair = false, this._mode = Play.team, Dial? dial, required this.begin, this.halt, this.bestWith, this.back, this.agreed, this._arm, double? time})
      : host = host ?? (pair || code == null),
        _code = code ?? _letters(codeLetters, codeLength),
        _time = clashTimes.contains(time) ? time! : clashUsual,
        _dial = dial ?? roomsAt(roomsAddress) {
    _call();
    _clock = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  /// So many have a chair here.
  static const seats = 4;

  /// Seconds after which those who are ready begin without somebody who is not.
  static const lateStart = 12.0;

  /// Who he is, with what he wears and carries at this moment.
  Mate get me => _me;
  Mate _me;

  /// He made the room, the friends came. In the room of a [pair] or a group whoever is first makes it.
  bool host;
  final bool pair;
  final Dial _dial;
  final String secret;

  /// What they play, and for two against two who is with whom: the seats s and s ^ [pairing] are partners. With four seats there are
  /// only three ways, 1 to 3.
  Play get mode => _mode;
  Play _mode;
  int get pairing => _pairing;
  int _pairing = 2;
  bool get versus => _mode != Play.team;

  /// Against each other: the weapon that all of them get, or null when the game chooses one, and how long it takes.
  int? get arm => _arm;
  int? _arm;
  double get time => _time;
  double _time;

  /// A run begins, or it is called off because a friend was not there any more when it began.
  final void Function(Shared) begin;
  final VoidCallback? halt;

  /// Somebody whom he asked has come to his friends.
  final VoidCallback? agreed;

  /// How far the two have come before.
  final int Function(Mate)? bestWith;

  /// Whether the owner has everybody walk back now. The phone that chooses the road asks it.
  final bool Function()? back;

  String _code;

  /// The code to tell the friends. Null until the server has said that nobody else has it.
  String? get code => seat == null ? null : _code;

  /// The same, also before that.
  String get wanted => _code;
  int? seat;

  /// The others by seat, as long as they keep their chair, also when they are not here at the moment.
  final Map<int, Guest> guests = {};
  bool ready = false;
  int wins = 0;
  NoRoom? trouble;

  /// Who has left last, and whoever wanted to come in with an older game. Until somebody comes.
  String? leftName, oldName;

  /// Who has come in last.
  Mate? newest;

  /// The seats of all who are here now.
  List<int> get here => [for (var i = 0; i < seats; i++) if (i == seat || (guests[i]?.there ?? false)) i];
  int get count => math.max(1, here.length);
  bool get there => guests.values.any((g) => g.there);
  bool get leads => seat != null && here.first == seat;
  Guest? get _first => (guests.keys.toList()..sort()).map((k) => guests[k]).firstOrNull;

  /// The friend, when there is only one.
  Mate? get mate => _first?.who;
  bool get mateReady => guests.values.any((g) => g.there && g.ready);

  /// The friend was here and has left for good.
  bool get left => guests.isEmpty && leftName != null;

  /// Who sits there, and whether he is ready.
  Mate? at(int s) => s == seat ? _me : guests[s]?.who;
  bool readyAt(int s) => s == seat ? ready : (guests[s]?.there ?? false) && guests[s]!.ready;
  int winsAt(int s) => s == seat ? wins : guests[s]?.wins ?? 0;
  int partnerOf(int s) => s ^ _pairing;

  /// So many places it has now: as a team two, else four.
  int get places => _mode == Play.team ? 2 : seats;

  /// How many are missing before it can begin.
  int get missing => math.max(0, (_mode == Play.sides ? 4 : 2) - count);

  /// The run they are in, or the last one, and the seats of those who play it.
  Shared? play;
  List<int> _at = const [];
  TeamPlay? get team => play is TeamPlay ? play! as TeamPlay : null;

  // ---- the line ----

  Line? _line;
  Timer? _clock;
  int _try = 0;
  bool _gone = false, _open = false;

  /// He has just come in and does not know yet what they play here.
  bool _fresh = true;
  double _sinceHeard = 0, _sincePing = 0, _callIn = 0;

  /// How long the server has not answered to a ping. A line can be dead in one direction only: then the friends are still heard.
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
      _line!.say(jsonEncode({'k': 'in', 'key': roomKey(secret, _code), 'who': _me.toJson(), 'v': roomRules, 'seats': seats, if (host) 'new': true}));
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
      for (final g in guests.values) {
        g.there = false;
      }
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
    final before = startsIn;
    _some ? _halfFor += dt : _halfFor = 0;
    if (before != startsIn) notifyListeners();
    _both();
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
    final f = j['f'], p = play;
    if (j['k'] == 'in') {
      _enters(j);
      return notifyListeners();
    }
    if (j['k'] == 'no') {
      _refused(j['why']);
      return notifyListeners();
    }
    if (j['k'] == 'old') {
      oldName = Mate.fromJson(j['who']).name;
      return notifyListeners();
    }
    if (f is! int || f < 0 || f >= seats || f == seat) return;
    final player = _at.indexOf(f), mine = p != null && j['run'] == p.seed;
    if (j['k'] == 'there') {
      _comes(f, j['who']);
      _hello(f);
      if (leads && _mode == Play.team && count > 2) setMode(Play.solo);
      return notifyListeners();
    }
    if (j['k'] == 'bye') {
      if (_playing && player >= 0) p!.leaves(player);
      leftName = guests.remove(f)?.who.name;
      return notifyListeners();
    }
    final g = guests[f];
    if (g == null) return;
    switch (j['k']) {
      case 'gone':
        g.there = g.ready = false;
      case 'have':
        _hears(f, g, j);
      case 'who':
        g.who = Mate.fromJson(j['who']);
      case 'mode':
        _agree(j);
        // two may have touched it in the same moment: what the first seat says last is what counts
        if (leads) _sayMode();
      case 'ready':
        g.ready = j['on'] == true && _sameMode(j);
        g.plays = false;
        _both();
      case 'go':
        if (j['run'] case final int run when run > 0 && run != p?.seed) {
          final at = j['at'];
          if (at is! List || !at.contains(seat)) {
            // they have begun without him
            for (final o in at is List ? at : const []) {
              guests[o]
                ?..ready = false
                ..plays = true;
            }
          } else {
            // he has just turned away: then nothing begins
            ready ? _start(run, j) : _say({'k': 'halt', 'run': run});
          }
        }
      case 'halt':
        if (!mine) return;
        play = null;
        g.ready = false;
        halt?.call();
      case 'quit':
        if (mine && _playing && player >= 0) p.leaves(player);
        g.plays = false;
      case 'add':
        final code = j['code'], name = j['g'];
        if (j['to'] != seat || code is! String || roomIn(code) != code) return;
        g.invites = (code, name is String ? cleanGroup(name) : '');
      case 'added':
        if (j['to'] != seat || !g.asked) return;
        g.agreed = j['ok'] == true;
        if (g.agreed!) agreed?.call();
      case _:
        if (p != null && j['r'] == p.seed && player >= 0) p.hear(j, player);
        return;
    }
    notifyListeners();
  }

  void _enters(Map<String, dynamic> j) {
    final s = j['seat'];
    // a server that knows only rooms of two
    if (j['all'] is! List || s is! int || s < 0 || s >= seats) {
      trouble = NoRoom.old;
      _line?.close();
      return;
    }
    _open = true;
    _unanswered = _callIn = 0;
    seat = s;
    final now = <int>{};
    for (final o in j['all'] as List) {
      if (o is! Map || o['f'] is! int) continue;
      now.add(o['f'] as int);
      _comes(o['f'] as int, o['who']);
      guests[o['f']]!.there = o['there'] == true;
    }
    // whoever left while this phone was away
    for (final k in [...guests.keys]) {
      if (now.contains(k)) continue;
      leftName = guests.remove(k)!.who.name;
      if (_playing && _at.contains(k)) play!.leaves(_at.indexOf(k));
    }
    if (there) {
      _hello();
    } else {
      _fresh = false;
    }
  }

  void _comes(int f, Object? who) {
    final m = Mate.fromJson(who), old = guests[f];
    // the same one again, or somebody else on his chair
    if (old != null && old.who.id == m.id && old.who.name == m.name) {
      old
        ..who = m
        ..there = true;
    } else {
      guests[f] = Guest(m);
      newest = m;
    }
    leftName = oldName = null;
  }

  void _refused(Object? why) {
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
    trouble = switch (why) { 'full' => NoRoom.full, 'old' => NoRoom.old, _ => NoRoom.none };
    _line?.close();
  }

  bool get _playing => play != null && !play!.ended && !play!.alone;

  /// The first word to everybody, or to one who has just come ([to]): what this phone knows.
  void _hello([int? to]) => _say({
        'k': 'have',
        'to': ?to,
        'who': _me.toJson(),
        'ready': ready,
        ..._modeNow,
        if (_fresh) 'new': true,
        'w': [for (var i = 0; i < seats; i++) winsAt(i)],
        if (_playing) ...{
          'run': play!.seed,
          'at': _at,
          'two': [for (final m in play!.two) m.toJson()],
          'has': {for (final (i, s) in _at.indexed) if (s != seat) '$s': play!.haveOf(i)},
        },
      });

  void _hears(int f, Guest g, Map<String, dynamic> j) {
    if (j['to'] != null && j['to'] != seat) return;
    final p = play, run = j['run'], has = j['has'];
    g
      ..who = Mate.fromJson(j['who'])
      ..there = true
      ..plays = run is int && run != p?.seed;
    // whoever comes in takes what they play here, and after that the first seat says it
    if (j['new'] != true && (_fresh || f < seat! && here[0] == f)) {
      _agree(j);
      if (_fresh && j['w'] is List && (j['w'] as List).length == seats) {
        for (final (i, n) in (j['w'] as List).indexed) {
          if (n is! int) continue;
          i == seat ? wins = n : guests[i]?.wins = n;
        }
      }
      _fresh = false;
    }
    g.ready = j['ready'] == true && _sameMode(j);
    if (run is int && p != null && run == p.seed) {
      p.resume(has is Map ? has['$seat'] : null, math.max(0, _at.indexOf(f)));
    } else if (run is int && run > 0 && ready && j['at'] is List && (j['at'] as List).contains(seat)) {
      // the word that it begins got lost on the way
      _start(run, j);
    }
    _both();
  }

  // ---- what he does in the room ----

  /// He has put on something else, or his weapon has become stronger. A run that is on its way does not change with it.
  void dress(Mate m) {
    if (jsonEncode(m.toJson()) == jsonEncode(_me.toJson())) return;
    _me = m;
    _say({'k': 'who', 'who': m.toJson()});
  }

  // ---- becoming friends ----

  /// Asks the one on this seat to come into the list with this [code]. Once in a room: nobody is asked again and again.
  void askFriend(int s, String code, String name) {
    final g = guests[s];
    if (g == null || g.asked) return;
    g.asked = true;
    _say({'k': 'add', 'to': s, 'code': code, 'g': name});
    notifyListeners();
  }

  /// What he says to the one who asked him.
  void answerFriend(int s, bool yes) {
    guests[s]?.invites = null;
    _say({'k': 'added', 'to': s, 'ok': yes});
    notifyListeners();
  }

  // ---- what they play ----

  Map<String, dynamic> get _modeNow => {'m': _mode.index, 'p': _pairing, 'arm': _arm ?? -1, 'len': _time.round()};
  bool _sameMode(Map j) => j['m'] == _mode.index && (_mode != Play.sides || j['p'] == _pairing) && (!versus || j['arm'] == (_arm ?? -1) && j['len'] == _time.round());
  void _sayMode() => _say({'k': 'mode', ..._modeNow});

  /// Another game. Then all have to say again that they are ready. One road for more than two there is not.
  void setMode(Play m) {
    if (_mode == m || m == Play.team && count > 2) return;
    _set(m, _pairing, _arm, _time);
    _sayMode();
    notifyListeners();
  }

  /// Another weapon for all of them, or another length.
  void setRules(int? arm, double time) {
    if (_arm == arm && _time == time || !clashTimes.contains(time)) return;
    _set(_mode, _pairing, arm, time);
    _sayMode();
    notifyListeners();
  }

  /// Two against two: this one is his partner.
  void choosePartner(int s) {
    if (seat == null || s == seat || partnerOf(seat!) == s) return;
    _set(_mode, s ^ seat!, _arm, _time);
    _sayMode();
    notifyListeners();
  }

  void _agree(Map j) {
    final m = j['m'], p = j['p'], a = j['arm'], t = j['len'];
    _set(m is int && m >= 0 && m < Play.values.length ? Play.values[m] : _mode, p is int && p > 0 && p < seats ? p : _pairing, a is int ? (a >= 0 && a < duelArms ? a : null) : _arm, _timeOf(t) ?? _time);
  }

  static double? _timeOf(Object? t) => clashTimes.where((c) => c.round() == t).firstOrNull;

  void _set(Play m, int p, int? arm, double time) {
    if (_mode == m && _pairing == p && _arm == arm && _time == time) return;
    _mode = m;
    _pairing = p;
    _arm = arm;
    _time = time;
    ready = false;
    for (final g in guests.values) {
      g.ready = false;
    }
  }

  void setReady(bool on) {
    if (ready == on) return;
    ready = on;
    _say({'k': 'ready', 'on': on, ..._modeNow});
    _both();
    notifyListeners();
  }

  /// Some are ready and others are not: everybody for himself begins without them after a while, so that nobody holds up the rest.
  bool get _some => _mode == Play.solo && [for (final s in here) if (readyAt(s)) s].length > 1 && !here.every(readyAt);
  double _halfFor = 0;
  int? get startsIn => _some ? math.max(0, (lateStart - _halfFor).ceil()) : null;

  /// The first seat chooses the road, when all are ready.
  void _both() {
    if (!_open || !leads || trouble != null || play != null && _playing) return;
    final at = [for (final s in here) if (readyAt(s)) s];
    final all = at.length == here.length || _mode == Play.solo && _halfFor >= lateStart;
    if (!all || at.length < 2 || _mode == Play.team && at.length != 2 || _mode == Play.sides && at.length != 4) return;
    final r = math.Random(), run = versus ? seedWith(8 + r.nextInt(0x7fffff00), _arm) : teamRoad(r, back?.call() ?? false);
    final go = {'k': 'go', 'run': run, 'at': at, ..._modeNow, 'two': [for (final s in at) this.at(s)!.toJson()]};
    _say(go);
    if (at.contains(seat)) return _start(run, go);
    for (final s in at) {
      guests[s]!
        ..ready = false
        ..plays = true;
    }
  }

  /// All phones begin with exactly what stands in this [word], whatever one of them has put on since.
  void _start(int run, Map<String, dynamic> word) {
    final at = [for (final s in word['at'] as List) if (s is int) s], said = word['two'], me = at.indexOf(seat!);
    if (said is! List || said.length != at.length || me < 0 || at.length < 2) return;
    ready = false;
    _halfFor = 0;
    for (final g in guests.values) {
      g.ready = false;
    }
    final two = [for (final m in said) Mate.fromJson(m)], pairs = word['m'] == Play.sides.index && at.length == 4, with_ = word['p'] is int ? word['p'] as int : _pairing;
    final Shared p = word['m'] == Play.team.index
        ? TeamPlay(seat: me, seed: run, two: two, best: bestWith?.call(two[1 - me]) ?? 0)
        : LiveDuel(seat: me, seed: run, two: two, sides: pairs ? [for (final s in at) math.min(s, s ^ with_)] : null, time: _timeOf(word['len']) ?? duelTime);
    // the words of an earlier run mean nothing in the next one
    p.send = (w) => _say({...w, 'r': run});
    _at = at;
    play = p;
    begin(p);
  }

  /// These players of the last run have won it: a star for each.
  void won(Iterable<int> players) {
    for (final i in players) {
      final s = _at[i];
      s == seat ? wins++ : guests[s]?.wins++;
    }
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
