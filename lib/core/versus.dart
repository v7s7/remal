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
/// Each phone plays its own duel by the rules of every other duel, so nobody ever waits for the line. The aim of every shot and the
/// powers go to the friend, and his phone plays them again beside him ([Rival]). So the points are counted and never told.
class LiveDuel extends Shared {
  LiveDuel({required this.seat, required this.seed, required this.two}) {
    final me = two[seat], m = mate;
    now = duelSim(seed, hero: me.hero, outfit: me.outfit, aimLine: me.aimLine);
    rival = Rival(DuelRun(seed: seed, name: m.name, hero: m.hero, outfit: m.outfit, frame: m.frame, picks: <int>[], aims: <int>[]))..live = true;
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

  /// His own duel is over: he fell, or the time is up.
  bool get mine => _over(now);

  /// It is decided: both are over, the friend is gone, or he fell and the friend has more points already.
  @override
  bool get ended => mine && (rival.over || _gone || now.phase == Phase.lost && rival.sim.points > now.points);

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

  int _aimsSent = 0, _picksSent = 0;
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
    final aims = now.aims, picks = now.picks;
    _sinceWord = 0;
    tell({
      'k': 's',
      't': now.tick,
      'h': aimStep(now.aim),
      'n': _aimsSent,
      if (_aimsSent < aims.length) 'a': aims.sublist(_aimsSent),
      'm': _picksSent,
      if (_picksSent < picks.length) 'p': picks.sublist(_picksSent),
      if (paused) 'z': 1,
      if (mine) 'e': 1,
    });
    _aimsSent = aims.length;
    _picksSent = picks.length;
  }

  @override
  Map<String, dynamic> get have => {'a': rival.run.aims.length, 'p': rival.run.picks.length};

  void _sayAgain(Map has) {
    int n(String k, int most) => has[k] is int ? (has[k] as int).clamp(0, most) : 0;
    _aimsSent = n('a', now.aims.length);
    _picksSent = n('p', now.picks.length);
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
    final aims = rival.run.aims, picks = rival.run.picks, n = j['n'], m = j['m'], t = j['t'], h = j['h'];
    if (n is! int || m is! int || n < 0 || m < 0 || t is! int) return;
    if (n > aims.length || m > picks.length) {
      // a word got lost on the way: he says it again
      if (_sinceMore < 1) return;
      _sinceMore = 0;
      send?.call({'k': 'more', ...have});
      return;
    }
    void more(List<int> to, int from, Object? list, int most) {
      if (list is! List) return;
      for (final v in list.skip(to.length - from)) {
        if (v is! int || v < 0 || v >= most || to.length > 20000) return;
        to.add(v);
      }
    }

    more(aims, n, j['a'], 1024);
    more(picks, m, j['p'], Power.values.length);
    _hisTick = math.max(_hisTick, t);
    _hisEnd = _hisEnd || j['e'] == 1;
    if (h is int && h >= 0 && h < 1024) rival.sim.aim = stepAim(h);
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
