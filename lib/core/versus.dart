import 'dart:math' as math;

import 'balance.dart';
import 'duel.dart';
import 'sim.dart';
import 'team.dart';

/// Seconds to choose a power in a live duel, and how long the end of it waits for a friend whose phone is silent, and for one who
/// has paused.
const double liveChoose = 6, livePatience = 15, livePause = 60;

/// So many steps the friend beside him is behind what he does at this moment (a quarter of a second), so that he walks smoothly
/// although his words come in pieces.
const int liveLag = 90;

/// Two friends against each other at the same moment: the same road, weapon and strength for both, 90 seconds, most points win.
///
/// Each has his own road ([Sim.clash]), so nobody ever waits for the line and nobody loses an enemy to a faster phone. But what one
/// does well comes to the other: [clashEvery] headshots in a row send an enemy to him, and with a headshot he sends him back. Whoever is
/// reached does not fall, the other one gets points for it.
///
/// The aim of every shot, the powers, the big strikes and the moment in which each sent enemy came go to the friend, and his phone plays
/// them again beside him ([Rival]). So the points are counted and never told. When an enemy comes to somebody, his own phone decides:
/// it sees in the friend's run that one was sent, and lets him come [clashWarn] later.
class LiveDuel extends Shared {
  LiveDuel({required this.seat, required this.seed, required this.two}) {
    final me = two[seat], m = mate;
    now = duelSim(seed, hero: me.hero, outfit: me.outfit, aimLine: me.aimLine, clash: true);
    rival = Rival(DuelRun(seed: seed, name: m.name, hero: m.hero, outfit: m.outfit, frame: m.frame, picks: <int>[], aims: <int>[]), live: true);
  }

  @override
  final int seat, seed;
  @override
  final List<Mate> two;
  @override
  late final Sim now;
  late final Rival rival;
  @override
  void Function(Map<String, dynamic>)? send;

  // ---- what the screen asks ----

  static bool _over(Sim s) => s.phase == Phase.won || s.phase == Phase.lost;

  /// The points of both: his own, and what he got because enemies reached the other one.
  int get mineNow => now.points + rival.sim.given;
  int get hisNow => rival.sim.points + now.given;

  /// Enemies that are on their way to him, with the seconds until each is there.
  List<(int, double)> get nears => [for (var i = now.came; i < now.comes.length; i++) (now.comes[i].$2, math.max(0, (now.comes[i].$1 - now.tick) * duelStep))];

  /// The friend has sent some: they come one after the other.
  void _meets() {
    final sent = rival.sim.sends;
    for (; !mine && _met < sent.length; _met++) {
      final soon = now.tick + (clashWarn / duelStep).round(), after = now.comes.isEmpty ? 0 : now.comes.last.$1 + (clashApart / duelStep).round();
      now.comes.add((math.max(soon, after), sent[_met]));
    }
  }

  int _met = 0;

  /// His own duel is over: the time is up.
  bool get mine => _over(now);

  /// It is decided: both are over, or the friend is gone.
  @override
  bool get ended => mine && (rival.over || _gone);

  /// He left before it was over.
  bool left = false;
  bool _gone = false;

  /// Nothing is heard of him.
  @override
  bool get alone => _gone;

  /// The line broke and the end of his duel never came: nobody has won.
  bool get cut => _gone && !left && !rival.over;

  @override
  double quiet = 0;
  @override
  bool hisPause = false, paused = false;

  /// He has chosen his first power, and the friend has not: they begin together.
  @override
  bool get hisTurn => now.phase == Phase.running && now.tick == 0 && !_gone && rival.run.picks.isEmpty;

  /// He is over, and the friend still plays: so many seconds are left to him.
  bool get waiting => mine && !ended;
  int get hisSeconds => (duelTime - rival.sim.time).ceil().clamp(0, duelTime.round());

  /// Seconds until he does not wait any longer for a friend who is silent or has paused.
  @override
  double get patience => math.max(0, (hisPause ? livePause : (_linked ? livePatience : 3 * livePatience)) - quiet);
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
    _thought = 0;
    speak();
  }

  // ---- time ----

  int _hisTick = 0;

  @override
  int advance(int n, double dt) {
    _follow(n);
    _meets();
    if (choosing) {
      _thought += dt;
      if (_thought >= liveChoose) choose(now.offer.first);
      return 0;
    }
    if (hisTurn) return 0;
    var went = 0;
    for (; went < n && now.phase == Phase.running; went++) {
      now.step(duelStep);
    }
    return went;
  }

  /// The friend beside him goes on as far as his hand is known, a little faster when he is far behind.
  void _follow(int n) {
    final r = rival, behind = _hisTick - r.sim.tick;
    var go = _hisEnd ? n : (behind > 4 * liveLag ? 3 * n : (behind > liveLag ? n + (n + 3) ~/ 4 : (behind > liveLag ~/ 3 ? n : n - n ~/ 4)));
    // whoever waits for him at the end wants to know it
    if (mine && behind > liveLag) go *= 2;
    for (; go > 0 && !r.over && !r.waits && r.sim.tick < _hisTick; go--) {
      r.step();
    }
  }

  // ---- words ----

  /// What the friend's phone needs to play his run again, each in its order. An enemy that comes is written as the step and his kind in
  /// one number, a big strike as the step and the aim.
  List<(String, String, List<int>, int)> _rows(List<int> aims, List<int> picks, List<(int, int)> comes, List<(int, int)> calls) => [
        ('n', 'a', aims, 1024),
        ('m', 'p', picks, Power.values.length),
        ('o', 'g', [for (final (at, kind) in comes) at * 8 + kind], 8 * _most),
        ('q', 'c', [for (final (at, aim) in calls) at * 1024 + aim], 1024 * _most),
      ];

  /// More steps than a duel has.
  static const _most = 40000;
  final _sent = {'a': 0, 'p': 0, 'g': 0, 'c': 0};
  List<(String, String, List<int>, int)> get _ofMine => _rows(now.aims, now.picks, now.comes, now.me.calls);
  List<(String, String, List<int>, int)> get _ofHis => _rows(rival.run.aims, rival.run.picks, rival.sim.comes, rival.sim.me.calls);
  double _sinceWord = 0, _sinceMore = 9;
  bool _hisEnd = false;

  @override
  void beat(double dt, {bool linked = true}) {
    ages(dt);
    _sinceWord += dt;
    _sinceMore += dt;
    quiet += dt;
    // when he has paused, he still says so: then the pause itself is counted
    if (_sinceWord >= 0.12) speak();
    _linked = linked;
    if (patience <= 0 && !_gone && !rival.over && !_hisEnd) goOn();
  }

  void speak() {
    final tell = send;
    if (tell == null) return;
    _sinceWord = 0;
    final word = <String, dynamic>{'k': 's', 't': now.tick, 'h': now.stepOf(now.aim)};
    for (final (from, key, row, _) in _ofMine) {
      final n = _sent[key]!;
      word[from] = n;
      if (n < row.length) word[key] = row.sublist(n);
      _sent[key] = row.length;
    }
    if (paused) word['z'] = 1;
    if (mine) word['e'] = 1;
    tell(word);
  }

  @override
  Map<String, dynamic> get have => {for (final (_, key, row, _) in _ofHis) key: row.length};

  void _sayAgain(Map has) {
    for (final (_, key, row, _) in _ofMine) {
      final v = has[key];
      _sent[key] = v is int ? v.clamp(0, row.length) : 0;
    }
    speak();
  }

  @override
  void resume(Object? has) {
    quiet = 0;
    _sayAgain(has is Map ? has : const {});
  }

  @override
  void hear(Map<String, dynamic> j) {
    switch (j['k']) {
      case 'more':
        _sayAgain(j);
      case 's':
        _hearState(j);
      case 'sign':
        quiet = 0;
        hearSign(j['i']);
    }
  }

  void _hearState(Map<String, dynamic> j) {
    if (left) return;
    // somebody who has paused says it again and again: how long that takes is counted from the beginning
    final pause = j['z'] == 1;
    if (!pause || !hisPause) quiet = 0;
    hisPause = pause;
    _gone = false;
    final t = j['t'], h = j['h'], fresh = <String, List<int>>{};
    if (t is! int || t < 0 || t > _most) return;
    for (final (from, key, row, most) in _ofHis) {
      final n = j[from] ?? row.length, list = j[key];
      if (n is! int || n < 0) return;
      if (n > row.length) {
        // a word got lost on the way: he says it again
        if (_sinceMore < 1) return;
        _sinceMore = 0;
        send?.call({'k': 'more', ...have});
        return;
      }
      if (list is! List) continue;
      final more = <int>[];
      for (final v in list.skip(row.length - n)) {
        if (v is! int || v < 0 || v >= most || row.length + more.length > 20000) return;
        more.add(v);
      }
      fresh[key] = more;
    }
    rival.run.aims.addAll(fresh['a'] ?? const []);
    rival.run.picks.addAll(fresh['p'] ?? const []);
    rival.sim.comes.addAll([for (final v in fresh['g'] ?? const <int>[]) (v ~/ 8, v % 8)]);
    rival.sim.me.calls.addAll([for (final v in fresh['c'] ?? const <int>[]) (v ~/ 1024, v % 1024)]);
    _hisTick = math.max(_hisTick, t);
    _hisEnd = _hisEnd || j['e'] == 1;
    if (h is int && h >= 0 && h < 1024) rival.sim.aim = rival.sim.aimOf(h);
  }

  /// Nothing was heard of the friend for too long. When his phone is there again, he is too.
  @override
  void goOn() => _gone = !rival.over;

  /// His run is known to its end: what happens to his phone after that changes nothing. Else the other one has won, at once.
  @override
  void leaves() {
    if (rival.over || _hisEnd) return;
    left = _gone = true;
    if (mine) return;
    now
      ..phase = Phase.won
      ..events.add(const SimEvent(Ev.win));
  }
}
