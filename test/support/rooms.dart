import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:rimal/app/together.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/core/team.dart';
import 'package:rimal/core/versus.dart';

/// The server of the rooms inside a test. It does the same as `server/rooms/room.js`, which has tests of its own.
class Rooms {
  Rooms({this.delay = const Duration(milliseconds: 30)});

  /// How long a word takes from a phone to the server, and from there to the other one.
  Duration delay;
  final Map<String, _Room> _rooms = {};

  /// Every line that is open, by who opened it: [cut] makes it dead.
  final List<Line> wires = [];
  bool down = false;

  /// The way in for one phone, called [who].
  Dial dial(String who) => (code, heard, dead) {
        final w = _Wire(this, who, code, heard, dead);
        if (down || silent.contains(who)) {
          Timer(delay, dead);
          w.open = false;
        } else {
          wires.add(w);
        }
        return w;
      };

  /// These have no connection at all.
  final Set<String> silent = {};

  /// The phone called [who] is without a connection until [mend]. The server only notices when [tell].
  void cut(String who, {bool tell = true}) {
    silent.add(who);
    for (final w in wires.whereType<_Wire>().where((w) => w.who == who).toList()) {
      w.lost(tell: tell);
    }
  }

  void mend(String who) => silent.remove(who);
}

class _Room {
  final List<String> keys = [];
  final List<Object?> who = [], v = [];
  final Map<int, _Wire> at = {};
}

class _Wire implements Line {
  _Wire(this.rooms, this.who, this.code, this.heard, this.dead);

  final Rooms rooms;
  final String who, code;
  final void Function(String) heard;
  final VoidCallback dead;
  bool open = true;
  int? seat;

  void _tell(Object word) => Timer(rooms.delay, () => open ? heard(word is String ? word : jsonEncode(word)) : null);

  @override
  void say(String text) {
    if (!open) return;
    Timer(rooms.delay, () {
      if (!open) return;
      if (text == 'ping') return _tell('pong');
      final s = seat, r = rooms._rooms[code];
      if (s != null) return r!.at[1 - s]?._tell(text);
      _enter(jsonDecode(text) as Map);
    });
  }

  void _enter(Map j) {
    if (rooms._rooms[code] == null && j['new'] != true) return _no('none');
    final r = rooms._rooms.putIfAbsent(code, _Room.new);
    var n = r.keys.indexOf(j['key'] as String);
    if (n < 0) {
      if (j['new'] == true && r.keys.isNotEmpty) return _no('taken');
      if (r.keys.length > 1) return _no('full');
      n = r.keys.length;
      r.keys.add(j['key'] as String);
      r.who.add(null);
      r.v.add(null);
    }
    r.at[n]?.lost(tell: false);
    r.who[n] = j['who'];
    r.v[n] = j['v'];
    r.at[n] = this;
    seat = n;
    final other = r.at[1 - n];
    _tell({'k': 'in', 'seat': n, 'there': other != null, 'who': r.who.length > 1 || n == 1 ? r.who[1 - n] : null, 'v': r.v.length > 1 || n == 1 ? r.v[1 - n] : 0});
    other?._tell({'k': 'there', 'who': j['who'], 'v': j['v']});
  }

  void _no(String why) {
    _tell({'k': 'no', 'why': why});
    Timer(rooms.delay * 2, () => lost(tell: false));
  }

  void lost({required bool tell}) {
    if (!open) return;
    open = false;
    rooms.wires.remove(this);
    final r = rooms._rooms[code], s = seat;
    if (r != null && s != null && r.at[s] == this) {
      r.at.remove(s);
      if (tell) r.at[1 - s]?._tell({'k': 'gone'});
    }
    if (tell) Timer(rooms.delay, dead);
  }

  @override
  void close() => lost(tell: true);
}

/// A friend with the real code of the app but without a screen: a bot plays for him.
class BotFriend {
  BotFriend(Rooms rooms, {String? code, bool pair = false, bool versus = false, this.skill = 0.7, String name = 'Abood', int hero = 3, int arm = 0, int weapon = 1, int rate = 1, String id = 'abcdefabcdef', Dial? dial}) {
    room = Meeting(
        me: Mate(id: id, name: name, hero: hero, outfit: 1, arm: arm, weapon: weapon, rate: rate),
        secret: newSecret(),
        code: code,
        pair: pair,
        versus: versus,
        dial: dial ?? rooms.dial('friend'),
        begin: (p) {
          run = p;
          _bot = Bot(skill, 77);
        },
        halt: () => run = null);
    _frames = Timer.periodic(const Duration(microseconds: 16667), (_) => _frame());
  }

  final double skill;
  late final Meeting room;
  Shared? run;
  TeamPlay get team => run! as TeamPlay;
  LiveDuel get live => run! as LiveDuel;
  late Bot _bot;
  late final Timer _frames;
  bool frozen = false;

  /// He chooses a card after so many pictures.
  int _think = 0;

  void _frame() {
    final p = run;
    if (p == null || frozen || p.ended) return;
    if (p.choosing) {
      if (++_think > 30) p.choose(p.now.offer.first);
    } else {
      _think = 0;
      if (p.now.phase == Phase.running) _bot.play(p.now, 1 / 60);
    }
    p.advance(6, 1 / 60);
    p.now.events.clear();
  }

  void close() {
    _frames.cancel();
    room.leave();
  }
}
