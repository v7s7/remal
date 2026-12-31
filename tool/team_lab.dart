import 'dart:convert';
import 'dart:math' as math;

import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/core/team.dart';

/// Two phones with the real code of a run with a friend ([TeamPlay]) and a made-up connection between
/// them, faster than real time. `test/team_test.dart` and `tool/team.dart` use it.
class LabPhone {
  LabPhone(int seat, int seed, List<Mate> two, double skill) : play = TeamPlay(seat: seat, seed: seed, two: two), _bot = Bot(skill, seed * 3 + seat), _pick = math.Random(seed * 7 + seat);

  final TeamPlay play;
  final Bot _bot;
  final math.Random _pick;

  /// Words on their way to this phone, and when they arrive.
  final List<(double, String)> box = [];
  double last = 0, think = 0;
  bool linked = true, held = false;

  /// What was shown: beaten, beaten and alive after all.
  int kills = 0, risen = 0, shotsShown = 0;

  /// Every big strike that began on its screen.
  final List<SimEvent> strikes = [];

  void frame(double dt, int steps) {
    if (held) return;
    if (play.choosing) {
      think += dt;
      if (think > 0.7 + _pick.nextDouble()) {
        final o = play.now.offer;
        play.choose(o[_pick.nextInt(o.length)]);
        think = 0;
      }
    } else if (play.now.phase == Phase.running) {
      _bot.play(play.now, dt);
    }
    play.advance(steps, dt);
    for (final e in play.now.events) {
      if (e.type == Ev.kill) kills++;
      if (e.type == Ev.shot) shotsShown++;
      if (e.type == Ev.strike) strikes.add(e);
    }
    risen += play.risen.length;
    play.risen.clear();
  }
}

class Lab {
  /// The longest time that one picture may take, as in the game.
  static const longest = 0.15;

  Lab(this.seed, {required this.delay, double a = 0.6, double b = 0.6, this.jitter = 0.25, this.lost = 0.01, this.never = 0, this.hz = 60, this.hzB = 60}) : r = math.Random(seed) {
    const two = [Mate(name: 'a', hero: 0), Mate(name: 'b', hero: 4, outfit: 1)];
    phones = [LabPhone(0, seed, two, a), LabPhone(1, seed, two, b)];
    for (final (i, p) in phones.indexed) {
      p.play.send = (m) => _post(i, m);
    }
  }

  final int seed, hz, hzB;

  /// Seconds one way.
  final double delay, jitter, lost;

  /// The share of the words that never arrive. A real line loses none as long as it is open.
  final double never;
  final math.Random r;
  late final List<LabPhone> phones;
  double t = 0;
  int words = 0;
  final List<double> _next = [0, 0.004];

  void _post(int from, Map<String, dynamic> m) {
    if (!phones[from].linked || !phones[1 - from].linked) return;
    words++;
    if (r.nextDouble() < never) return;
    final to = phones[1 - from];
    // the whole way, a shake of a quarter, and now and then one that is sent again
    final at = t + delay * (1 + jitter * r.nextDouble()) + (r.nextDouble() < lost ? 2 * delay + 0.2 : 0);
    to
      ..last = math.max(to.last, at)
      ..box.add((to.last, jsonEncode(m)));
  }

  void cut(int who) {
    phones[who].linked = false;
    // whatever was on its way is gone
    for (final p in phones) {
      p.box.clear();
    }
  }

  void mend(int who) {
    phones[who].linked = true;
    for (final (i, p) in phones.indexed) {
      final has = phones[1 - i].play.haveOf(i);
      p.play.resume(jsonDecode(jsonEncode(has)));
    }
  }

  /// Both phones go on by a hundredth of a second or so.
  void go() {
    final i = _next[0] <= _next[1] ? 0 : 1, p = phones[i], f = i == 0 ? hz : hzB, dt = 1 / f;
    t = _next[i];
    _next[i] += dt;
    while (p.box.isNotEmpty && p.box.first.$1 <= t) {
      p.play.hear((jsonDecode(p.box.removeAt(0).$2) as Map).cast<String, dynamic>());
    }
    // a phone that needs longer than this for a picture shows the run slower (`RunGame.update`)
    p.frame(dt, (math.min(dt, longest) / duelStep).round());
    p.play.beat(dt, linked: p.linked);
  }

  bool get over => phones.every((p) => p.play.ended);

  /// Plays until both have fallen, or for so many seconds.
  void play([double most = 1500]) {
    while (!over && t < most) {
      go();
    }
  }

  /// Shots that really flew.
  int shotsTrue = 0;

  /// The run once more, from nothing but the two hands: this is how it really was.
  Sim truth() {
    shotsTrue = 0;
    final s = teamSim(seed, phones[0].play.two, phones[0].play.hands);
    while (s.phase != Phase.lost && !s.waits) {
      s.step(duelStep);
      shotsTrue += s.events.where((e) => e.type == Ev.shot).length;
      s.events.clear();
    }
    return s;
  }
}
