import 'dart:math' as math;

import 'balance.dart';
import 'duel.dart';
import 'sim.dart';
import 'team.dart';

/// Seconds to choose a power in a live duel, and how long the end of it waits for a friend whose phone is silent, and for one who
/// has paused. Whoever asks for other cards has at least [liveAgain] seconds to look at them.
const double liveChoose = 6, liveAgain = 3, livePatience = 15, livePause = 60;

/// So many steps the friend beside him is behind what is known of him (an eighth of a second), so that he walks smoothly
/// although his words come in pieces.
const int liveLag = 45;

/// Seconds between two words when nothing happens. A shot, a card, a strike goes out at once.
const double liveBeat = 0.15;

/// Two to four friends against each other at the same moment: the same road, weapon and strength for all, as long as they have chosen
/// ([clashTimes]), most points win. Everybody for himself, or two against two ([sides]).
///
/// Each has his own road ([Sim.clash]), so nobody ever waits for the line and nobody loses an enemy to a faster phone. But what one
/// does well comes to the others: [clashEvery] headshots in a row send an enemy to one of them, each in his turn, and with a headshot
/// he goes back. Whoever is reached does not fall, the others get points for it.
///
/// All choose their powers at the same moment ([clashPicks]), and the game stands still for all of them until they have. So the
/// phones stay together, and partners see what the other one takes: it works for both ([Sim.gifts]).
///
/// The aim of every shot, the powers, the big strikes and the moment in which each sent enemy came go to the friends, and their phones
/// play them again ([Rival]). So the points are counted and never told. When something comes to somebody, his own phone decides:
/// it sees in the friend's run that it was sent, and lets it come.
class LiveDuel extends Shared {
  LiveDuel({required this.seat, required this.seed, required this.two, List<int>? sides, this.time = duelTime}) : sides = sides ?? [for (var i = 0; i < two.length; i++) i] {
    final me = two[seat];
    now = duelSim(seed, hero: me.hero, outfit: me.outfit, aimLine: me.aimLine, lineup: lineupOf(seat, seed, two, this.sides, time));
    for (final (i, m) in two.indexed) {
      if (i != seat) _others[i] = _Other(Rival(DuelRun(seed: seed, name: m.name, hero: m.hero, outfit: m.outfit, frame: m.frame, picks: <int>[], aims: <int>[]), lineup: lineupOf(i, seed, two, this.sides, time)), shown: i == partner || two.length == 2);
    }
  }

  /// The seconds it takes.
  final double time;
  @override
  final int seat, seed;

  /// All who play, by seat, and on which side each of them is.
  @override
  final List<Mate> two;
  final List<int> sides;
  @override
  late final Sim now;
  final Map<int, _Other> _others = {};
  @override
  void Function(Map<String, dynamic>)? send;

  /// Against him play all who are not on his side. His attacks go to the next one first, so not all to the same.
  static Lineup lineupOf(int of, int seed, List<Mate> two, List<int> sides, [double time = duelTime]) {
    final n = two.length, mates = [for (var i = 0; i < n; i++) if (i != of && sides[i] == sides[of]) i];
    return Lineup(
      time: time,
      rivals: [for (var i = 1; i < n; i++) if (sides[(of + i) % n] != sides[of]) (of + i) % n],
      mate: mates.isEmpty ? null : duelKit(seed, hero: two[mates.first].hero, outfit: two[mates.first].outfit),
    );
  }

  /// His partner, when two play against two.
  late final int? partner = [for (var i = 0; i < two.length; i++) if (i != seat && sides[i] == sides[seat]) i].firstOrNull;
  bool get pairs => partner != null;

  /// The one who is seen beside him: his partner, or the only one he plays against. With three opponents nobody is.
  late final Rival? rival = switch (partner ?? (two.length == 2 ? 1 - seat : null)) { final int s => _others[s]!.rival, _ => null };
  @override
  Mate get mate => two[partner ?? now.lineup!.rivals.first];
  String nameOf(int s) => two[s].name;

  // ---- what the screen asks ----

  static bool _over(Sim s) => s.phase == Phase.won || s.phase == Phase.lost;
  Sim simOf(int s) => s == seat ? now : _others[s]!.rival.sim;

  /// The points of one of them: his own, and what he got because enemies reached the others.
  int pointsOf(int s) => [for (var i = 0; i < two.length; i++) i == s ? simOf(i).points : simOf(i).gave[s]].fold(0, (a, b) => a + b);

  /// The points of a side, and of the best one of the others.
  int sideOf(int side) => [for (final (i, v) in sides.indexed) if (v == side) pointsOf(i)].fold(0, (a, b) => a + b);
  int get mineNow => sideOf(sides[seat]);

  /// Whoever has left does not count any more, unless all of them have.
  int get hisNow {
    final all = {for (final v in sides) if (v != sides[seat]) v}, here = {for (final (i, v) in sides.indexed) if (v != sides[seat] && !leftOf(i)) v};
    return [for (final v in here.isEmpty ? all : here) sideOf(v)].reduce(math.max);
  }

  /// All of them, the best first, and whoever has left at the end. Two with the same points stand as they sit.
  List<int> get ranking => [for (var i = 0; i < two.length; i++) i]..sort((a, b) => leftOf(a) != leftOf(b) ? (leftOf(a) ? 1 : -1) : switch (pointsOf(b) - pointsOf(a)) { 0 => a - b, final d => d });

  /// Enemies that are on their way to him: the kind, the seconds until each is there, and who sent it.
  List<(int, double, int)> get nears => [for (var i = now.came; i < now.comes.length; i++) (now.comes[i].$2, math.max(0, (now.comes[i].$1 - now.tick) * duelStep), now.comes[i].$3)];

  /// What the others did for him or against him comes onto his road, one after the other.
  void _meets() {
    if (mine) return;
    for (final MapEntry(key: from, value: o) in _others.entries) {
      final sent = o.rival.sim.sends;
      for (; o.met < sent.length; o.met++) {
        final (kind, to) = sent[o.met];
        if (to != seat) continue;
        final soon = now.tick + (clashWarn / duelStep).round(), after = now.comes.isEmpty ? 0 : now.comes.last.$1 + (clashApart / duelStep).round();
        now.comes.add((math.max(soon, after), kind, from));
      }
    }
    final p = partner == null ? null : _others[partner]!;
    if (p == null) return;
    // what the partner takes works for both, from the moment in which this one has chosen too
    while (!choosing && p.given < p.taken.length && p.given < _rounds) {
      now.gifts.add((now.tick + 1, p.taken[p.given++].index));
    }
    final s = p.rival.sim;
    if (s.strikesDone > p.aided) {
      p.aided = s.strikesDone;
      if (s.blow case final b?) now.aids.add((now.tick + 1, now.stepOf(b.aim)));
    }
  }

  /// His own duel is over: the time is up.
  bool get mine => _over(now);

  /// It is decided: all are over, or gone.
  @override
  bool get ended => mine && _others.values.every((o) => o.rival.over || o.gone);

  bool goneOf(int s) => _others[s]?.gone ?? false;
  bool leftOf(int s) => _others[s]?.left ?? false;
  List<_Other> get _against => [for (final s in now.lineup!.rivals) _others[s]!];

  /// All opponents left before it was over.
  bool get left => _against.every((o) => o.left);

  /// Nothing is heard of anybody.
  @override
  bool get alone => _others.values.every((o) => o.gone);

  /// The line broke and the end of their duel never came: nobody has won.
  bool get cut => !left && _against.every((o) => o.gone && !o.rival.over);

  /// The one he waits for: whoever has been silent for longest.
  _Other get _slowest => _others.values.where((o) => !o.gone).fold(_others.values.first, (a, b) => a.gone || b.quiet > a.quiet ? b : a);
  int get slowest => _others.entries.firstWhere((e) => e.value == _slowest).key;
  @override
  double get quiet => _slowest.quiet;
  @override
  bool get hisPause => _others.values.any((o) => !o.gone && o.pause);
  @override
  bool paused = false;

  // ---- all choose at the same moment ----

  /// How many powers he has chosen, and how many the others.
  int _rounds = 0;
  bool _holds = false;
  double _held = 0;

  /// The power that one of them has taken in this round, while this one still looks at his cards.
  Power? takenBy(int s) => switch (_others[s]) { final o? when choosing && o.taken.length > _rounds => o.taken[_rounds], _ => null };

  bool _waitsFor(_Other o) => !o.gone && !o.rival.over && o.taken.length < _rounds;

  /// He has chosen, and somebody has not: they go on together. The beginning waits for everybody, later nobody waits for long.
  @override
  bool get hisTurn => _holds && !mine && _others.values.any(_waitsFor) && (_rounds == 1 || _held < liveChoose + 4);

  /// Who has not chosen yet.
  List<int> get choosers => hisTurn ? [for (final MapEntry(key: s, value: o) in _others.entries) if (_waitsFor(o)) s] : const [];

  /// He is over, and somebody still plays: so many seconds are left to that one.
  bool get waiting => mine && !ended;
  int get hisSeconds => [for (final o in _others.values) if (!o.gone && !o.rival.over) (time - o.rival.sim.time).ceil().clamp(0, time.round())].fold(0, math.max);

  /// Seconds until he does not wait any longer for a friend who is silent or has paused.
  @override
  double get patience => _patience(_slowest);
  double _patience(_Other o) => math.max(0, (o.pause ? livePause : (_linked ? livePatience : 3 * livePatience)) - o.quiet);
  bool _linked = true;

  double _thought = 0;
  @override
  bool get choosing => now.phase == Phase.choosing;
  @override
  double? get chooseLeft => choosing ? math.max(0, liveChoose - _thought) : null;
  @override
  double get chooseMost => liveChoose;

  @override
  void choose(Power p) {
    if (!choosing || !now.offer.contains(p)) return;
    now.choose(p);
    _thought = _held = 0;
    _rounds++;
    _holds = true;
    speak();
  }

  @override
  bool get canShuffle => choosing && now.canShuffle();
  @override
  void shuffle() {
    if (!canShuffle) return;
    now.shuffle();
    _thought = math.min(_thought, liveChoose - liveAgain);
    speak();
  }

  // ---- time ----

  @override
  int advance(int n, double dt) {
    for (final o in _others.values) {
      _follow(o, n);
    }
    _meets();
    if (choosing) {
      _thought += dt;
      if (_thought >= liveChoose) choose(now.offer.first);
      return 0;
    }
    if (hisTurn) {
      _held += dt;
      return 0;
    }
    _holds = false;
    var went = 0;
    for (; went < n && now.phase == Phase.running; went++) {
      now.step(duelStep);
    }
    // what he has just done is seen by the others as soon as the line allows
    if (_news) speak();
    return went;
  }

  /// The friend goes on as far as his hand is known. Whoever is seen does it smoothly, a little faster when he is behind.
  void _follow(_Other o, int n) {
    final r = o.rival, behind = o.tick - r.sim.tick;
    var go = !o.shown ? behind : (o.end ? n : (behind > 6 * liveLag ? 3 * n : (behind > liveLag ? n + (n + 3) ~/ 4 : (behind > liveLag ~/ 3 ? n : n - n ~/ 4))));
    // whoever waits for him at the end wants to know it
    if (mine && behind > liveLag) go *= 2;
    // after a cut there may be a minute of it: not all in one picture
    for (go = math.min(go, 12 * n); go > 0 && !r.over && !r.waits && r.sim.tick < o.tick; go--) {
      r.step();
    }
  }

  // ---- words ----

  /// What the friends' phones need to play his run again, each in its order. What comes to him is written as the step and the rest in
  /// one number.
  static List<(String, String, List<int>, int)> _rows(Sim s, List<int> aims, List<int> picks) => [
        ('n', 'a', aims, 1024),
        ('m', 'p', picks, shuffled + 1),
        ('o', 'g', [for (final (at, kind, from) in s.comes) at * 32 + from * 8 + kind], 32 * _most),
        ('q', 'c', [for (final (at, aim) in s.me.calls) at * 1024 + aim], 1024 * _most),
        if (s.lineup!.rivals.length > 1) ('w', 'l', [for (final (at, who) in s.outs) at * 4 + who], 4 * _most),
        if (s.lineup!.pair) ...[
          ('u', 'i', [for (final (at, power) in s.gifts) at * 32 + power], 32 * _most),
          ('v', 'd', [for (final (at, aim) in s.aids) at * 1024 + aim], 1024 * _most),
        ],
      ];

  /// More steps than the longest duel has.
  static const _most = 80000;
  final _sent = <String, int>{};
  List<(String, String, List<int>, int)> get _ofMine => _rows(now, now.aims, now.picks);
  int get _done => now.aims.length + now.comes.length + now.me.calls.length + now.gifts.length + now.aids.length + now.outs.length;
  bool get _news => _done > _told;
  int _told = 0;
  double _sinceWord = 0;

  @override
  void beat(double dt, {bool linked = true}) {
    ages(dt);
    _sinceWord += dt;
    // when he has paused, he still says so: then the pause itself is counted
    if (_sinceWord >= liveBeat - 0.01) speak();
    _linked = linked;
    for (final o in _others.values) {
      o
        ..quiet += dt
        ..sinceMore += dt;
      if (_patience(o) <= 0 && !o.gone && !o.rival.over && !o.end) o.gone = true;
    }
  }

  void speak() {
    final tell = send;
    if (tell == null) return;
    _sinceWord = 0;
    _told = _done;
    final word = <String, dynamic>{'k': 's', 't': now.tick, 'h': now.stepOf(now.aim)};
    for (final (from, key, row, _) in _ofMine) {
      final n = _sent[key] ?? 0;
      word[from] = n;
      if (n < row.length) word[key] = row.sublist(n);
      _sent[key] = row.length;
    }
    if (paused) word['z'] = 1;
    if (mine) word['e'] = 1;
    tell(word);
  }

  @override
  Map<String, dynamic> haveOf(int s) => s == seat ? const {} : _others[s]!.have;

  void _sayAgain(Map has) {
    for (final (_, key, row, _) in _ofMine) {
      final v = has[key];
      // somebody else may need more than this one
      _sent[key] = math.min(_sent[key] ?? 0, v is int ? v.clamp(0, row.length) : 0);
    }
    speak();
  }

  @override
  void resume(Object? has, [int? from]) {
    _others[from ?? _others.keys.first]?.quiet = 0;
    _sayAgain(has is Map ? has : const {});
  }

  @override
  void hear(Map<String, dynamic> j, [int? from]) {
    final o = _others[from ?? _others.keys.first];
    if (o == null) return;
    switch (j['k']) {
      case 'more':
        if ((j['to'] ?? seat) == seat) _sayAgain(j);
      case 's':
        _hearState(o, j);
      case 'sign':
        o.quiet = 0;
        hearSign(j['i'], from ?? _others.keys.first);
    }
  }

  void _hearState(_Other o, Map<String, dynamic> j) {
    if (o.left) return;
    // somebody who has paused says it again and again: how long that takes is counted from the beginning
    final pause = j['z'] == 1;
    if (!pause || !o.pause) o.quiet = 0;
    o
      ..pause = pause
      ..gone = false;
    final t = j['t'], h = j['h'], fresh = <String, List<int>>{}, his = o.rival.sim;
    if (t is! int || t < 0 || t > _most) return;
    for (final (from, key, row, most) in o.rows) {
      final n = j[from] ?? row.length, list = j[key];
      if (n is! int || n < 0) return;
      if (n > row.length) {
        // a word got lost on the way: he says it again
        if (o.sinceMore < 1) return;
        o.sinceMore = 0;
        send?.call({'k': 'more', 'to': _others.entries.firstWhere((e) => e.value == o).key, ...o.have});
        return;
      }
      if (list is! List) continue;
      final more = <int>[];
      for (final v in list.skip(row.length - n)) {
        if (v is! int || v < 0 || v >= most || row.length + more.length > 20000) return;
        // a power that does not exist, a seat where nobody sits
        if (key == 'i' && v % 32 >= Power.values.length || key == 'g' && (v ~/ 8 % 4 >= two.length || v % 8 > 4)) return;
        more.add(v);
      }
      fresh[key] = more;
    }
    o.rival.run.aims.addAll(fresh['a'] ?? const []);
    for (final p in fresh['p'] ?? const <int>[]) {
      o.rival.run.picks.add(p);
      if (p != shuffled) o.taken.add(Power.values[p]);
    }
    his.comes.addAll([for (final v in fresh['g'] ?? const <int>[]) (v ~/ 32, v % 8, v ~/ 8 % 4)]);
    his.me.calls.addAll([for (final v in fresh['c'] ?? const <int>[]) (v ~/ 1024, v % 1024)]);
    his.outs.addAll([for (final v in fresh['l'] ?? const <int>[]) (v ~/ 4, v % 4)]);
    his.gifts.addAll([for (final v in fresh['i'] ?? const <int>[]) (v ~/ 32, v % 32)]);
    his.aids.addAll([for (final v in fresh['d'] ?? const <int>[]) (v ~/ 1024, v % 1024)]);
    o
      ..tick = math.max(o.tick, t)
      ..end = o.end || j['e'] == 1;
    if (h is int && h >= 0 && h < 1024) his.aim = his.aimOf(h);
  }

  /// He does not wait any longer for whoever is silent. When that phone is there again, he is too.
  @override
  void goOn() {
    for (final o in _others.values) {
      if (!o.rival.over && (o.pause || o.quiet > 2)) o.gone = true;
    }
  }

  /// His run is known to its end: what happens to his phone after that changes nothing. When nobody is left on the other side,
  /// this one has won, at once.
  @override
  void leaves([int? from]) {
    final o = _others[from ?? _others.keys.first];
    if (o == null || o.rival.over || o.end) return;
    o.left = o.gone = true;
    if (mine) return;
    final who = _others.entries.firstWhere((e) => e.value == o).key;
    // nobody sends him anything any more
    if (now.lineup!.rivals.contains(who)) now.outs.add((now.tick + 1, who));
    if (!left) return;
    now
      ..phase = Phase.won
      ..events.add(const SimEvent(Ev.win));
  }
}

/// One of the others, as this phone knows him.
class _Other {
  _Other(this.rival, {required this.shown});

  final Rival rival;

  /// He is seen on the road, so he has to move smoothly.
  final bool shown;

  /// The powers he took, without his shuffles.
  final List<Power> taken = [];

  /// How many of the enemies he sent, his powers and his strikes have come to this road.
  int met = 0, given = 0, aided = 0;

  /// How far his hand is known, whether he is through, has left, is silent for too long, has paused.
  int tick = 0;
  bool end = false, left = false, gone = false, pause = false;
  double quiet = 0, sinceMore = 9;

  List<(String, String, List<int>, int)> get rows => LiveDuel._rows(rival.sim, rival.run.aims, rival.run.picks);
  Map<String, dynamic> get have => {for (final (_, key, row, _) in rows) key: row.length};
}
