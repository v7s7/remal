import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/core/team.dart';
import 'package:rimal/core/versus.dart';

/// One of two phones in a duel that both play at the same time.
class Phone {
  Phone(int seat, int seed, this.skill) : play = LiveDuel(seat: seat, seed: seed, two: const [Mate(name: 'a', arm: 9, weapon: 80), Mate(name: 'b', hero: 4)]), bot = Bot(skill, seed * 3 + seat);

  final LiveDuel play;
  final double skill;
  final Bot bot;
  final List<(double, String)> box = [];
  double last = 0, think = 0;
  bool linked = true, held = false;

  void frame(double dt) {
    if (held) return;
    if (play.choosing) {
      think += dt;
      if (think > 1.1) {
        play.choose(play.now.offer.last);
        think = 0;
      }
    } else if (play.now.phase == Phase.running && !play.hisTurn) {
      bot.play(play.now, dt);
    }
    play.advance((dt / duelStep).round(), dt);
    play.now.events.clear();
  }
}

/// Both of them, and a made-up line between them.
class Lab {
  Lab(this.seed, {this.delay = 0.08, double a = 0.7, double b = 0.6}) : r = math.Random(seed) {
    phones = [Phone(0, seed, a), Phone(1, seed, b)];
    for (final (i, p) in phones.indexed) {
      p.play.send = (m) => _post(i, m);
    }
  }

  final int seed;
  final double delay;
  final math.Random r;
  late final List<Phone> phones;
  double t = 0;

  void _post(int from, Map<String, dynamic> m) {
    final to = phones[1 - from];
    if (!phones[from].linked || !to.linked) return;
    to
      ..last = math.max(to.last, t + delay * (1 + 0.3 * r.nextDouble()) + (r.nextDouble() < 0.01 ? 2 * delay + 0.2 : 0))
      ..box.add((to.last, jsonEncode(m)));
  }

  void cut(int who) {
    phones[who].linked = false;
    for (final p in phones) {
      p.box.clear();
    }
  }

  void mend(int who) {
    phones[who].linked = true;
    for (final (i, p) in phones.indexed) {
      p.play.resume(jsonDecode(jsonEncode(phones[1 - i].play.have)));
    }
  }

  void play([double most = 200]) {
    while (t < most && !phones.every((p) => p.play.ended)) {
      t += 1 / 60;
      for (final p in phones) {
        while (p.box.isNotEmpty && p.box.first.$1 <= t) {
          p.play.hear((jsonDecode(p.box.removeAt(0).$2) as Map).cast<String, dynamic>());
        }
        p.frame(1 / 60);
        p.play.beat(1 / 60, linked: p.linked);
      }
    }
  }
}

void main() {
  test('each phone comes to the same points for both, however slow the line is', () {
    for (final (ms, seed) in [(30, 1), (90, 2), (250, 3), (500, 4)]) {
      final l = Lab(seed, delay: ms / 1000)..play();
      final [a, b] = [for (final p in l.phones) p.play];
      expect([a.ended, b.ended, a.cut, b.cut, a.left, b.left], [true, true, false, false, false, false], reason: '$ms ms');
      // whoever falls with fewer points knows it at once. All others wait until both are through
      if (a.rival.over && b.rival.over) {
        expect([a.now.points, a.rival.sim.points], [b.rival.sim.points, b.now.points], reason: '$ms ms');
        expect([a.now.points, b.now.points], everyElement(greaterThan(100)));
      }
      expect((a.now.points - a.rival.sim.points).sign, -(b.now.points - b.rival.sim.points).sign, reason: 'one has won and one has lost, $ms ms');
      // both walked the same road with the same weapon, whatever they own
      expect([a.now.loadout.arm, a.now.loadout.damage, a.now.seed], [b.now.loadout.arm, b.now.loadout.damage, b.now.seed]);
    }
  });

  test('they begin together, and the friend beside him is never far behind', () {
    final l = Lab(7, delay: 0.1), a = l.phones[0].play, b = l.phones[1].play;
    l.phones[1].held = true;
    l.play(2.5);
    expect([a.now.tick, a.hisTurn, b.choosing], [0, true, true], reason: 'he has chosen, and waits for the first power of his friend');
    l.phones[1].held = false;
    l.play(6);
    expect(a.now.tick, greaterThan(300));
    for (var t = 8.0; t < 60 && !a.mine && !b.mine; t += 2) {
      l.play(t);
      expect(b.now.tick - a.rival.sim.tick, lessThan(4 * liveLag), reason: 'at $t s');
    }
  });

  test('a cut in the line loses nothing, and a dead one ends it without a winner', () {
    final l = Lab(11)..play(20), a = l.phones[0].play, b = l.phones[1].play;
    l.cut(1);
    l.play(27);
    expect([a.alone, a.now.tick > 5000], [false, true], reason: 'nobody has to stop for the other');
    l.mend(1);
    l.play();
    expect([a.ended, b.ended, a.cut, b.cut], [true, true, false, false]);
    if (a.rival.over && b.rival.over) expect([a.now.points, a.rival.sim.points], [b.rival.sim.points, b.now.points]);
    final dead = Lab(12, a: 0.9, b: 0.9)..play(20);
    dead.cut(1);
    dead.play(170);
    expect([for (final p in dead.phones) p.play.ended], [true, true]);
    expect(dead.phones.any((p) => p.play.cut), true);
  });

  test('who leaves has given it to the other, and who pauses has a minute', () {
    final l = Lab(21, a: 0.9, b: 0.9)..play(15), a = l.phones[0].play;
    a.leaves();
    expect([a.left, a.cut, a.alone, a.ended, a.now.phase], [true, false, true, true, Phase.won]);
    // whoever is through already may go: his points stay, and the other one plays on for more
    final o = Lab(23, a: 0.9, b: 0.02), q = o.phones[0].play, gone = o.phones[1].play;
    while (!gone.mine && o.t < 95) {
      o.play(o.t + 1);
    }
    o.play(o.t + 1);
    if (!q.mine) {
      q.leaves();
      o.cut(1);
      expect([q.left, q.mine], [false, false]);
      o.play();
      expect([q.rival.sim.points, q.rival.over, q.cut], [gone.now.points, true, false]);
    }
    final m = Lab(22, a: 0.9, b: 0.9)..play(10), p = m.phones[0].play;
    m.phones[1]
      ..held = true
      ..play.paused = true;
    m.play(40);
    expect([p.hisPause, p.alone, p.patience < 32, p.patience > 25], [true, false, true, true]);
    m.phones[1]
      ..held = false
      ..play.paused = false;
    m.play();
    expect([p.ended, p.cut], [true, false]);
  });

  test('nonsense from the line changes nothing', () {
    final d = LiveDuel(seat: 0, seed: 5, two: const [Mate(), Mate()])..send = (_) {};
    for (final w in <Map<String, dynamic>>[
      {'k': 's'},
      {'k': 's', 't': 'x', 'n': 0, 'm': 0},
      {'k': 's', 't': 5, 'n': -2, 'm': 0, 'a': [1]},
      {'k': 's', 't': 5, 'n': 0, 'm': 0, 'a': [-1, 4000, 'x'], 'p': [99, null], 'h': 9999},
      {'k': 's', 't': 5, 'n': 40, 'm': 3, 'a': [1]},
      {'k': 'more', 'a': 'x', 'p': -4},
      {'k': 'sign', 'i': 77},
    ]) {
      d.hear(w);
    }
    d.resume('x');
    expect([d.rival.run.aims, d.rival.run.picks, d.said], [[], [], isEmpty]);
  });
}
