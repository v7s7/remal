import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/core/team.dart';
import 'package:rimal/core/versus.dart';

/// One of the phones in a duel that all play at the same time.
class Phone {
  Phone(int seat, int seed, this.skill, List<Mate> all, List<int>? sides, double time) : play = LiveDuel(seat: seat, seed: seed, two: all, sides: sides, time: time), bot = Bot(skill, seed * 3 + seat);

  /// He asks for other cards as often as he may.
  bool shuffles = false;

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
        if (shuffles && play.canShuffle) return play.shuffle();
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

/// All of them, and a made-up line between them.
class Lab {
  Lab(int seed, {double delay = 0.08, double a = 0.7, double b = 0.6, int hero = 0}) : this.of(seed, [a, b], heroes: [hero, 4], delay: delay);
  Lab.of(this.seed, List<double> skills, {List<int> heroes = const [0, 4, 1, 5], List<int>? sides, this.delay = 0.08, double time = duelTime}) : r = math.Random(seed) {
    final all = [for (var i = 0; i < skills.length; i++) Mate(name: 'abcd'[i], arm: 9 * (i % 2), weapon: 1 + 79 * (i % 2), hero: heroes[i])];
    phones = [for (final (i, s) in skills.indexed) Phone(i, seed, s, all, sides, time)];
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
    // the server sends it on to all others at once, with the seat it comes from
    final at = t + delay * (1 + 0.3 * r.nextDouble()) + (r.nextDouble() < 0.01 ? 2 * delay + 0.2 : 0);
    for (final (i, to) in phones.indexed) {
      if (i == from || !phones[from].linked || !to.linked) continue;
      to
        ..last = math.max(to.last, at)
        ..box.add((to.last, jsonEncode({...m, 'f': from})));
    }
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
      for (final (o, q) in phones.indexed) {
        if (o != i && p.linked && q.linked) p.play.resume(jsonDecode(jsonEncode(q.play.haveOf(i))), o);
      }
    }
  }

  void play([double most = 200]) {
    while (t < most && !phones.every((p) => p.play.ended)) {
      t += 1 / 60;
      for (final p in phones) {
        while (p.box.isNotEmpty && p.box.first.$1 <= t) {
          final m = (jsonDecode(p.box.removeAt(0).$2) as Map).cast<String, dynamic>();
          p.play.hear(m, m['f'] as int);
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
      expect([a.mineNow, a.hisNow], [b.hisNow, b.mineNow], reason: '$ms ms');
      expect([a.mineNow, b.mineNow], everyElement(greaterThan(100)));
      // everything that went from one to the other is the same on both phones, and it did go
      for (final (own, seen) in [(a.now, b.rival!.sim), (b.now, a.rival!.sim)]) {
        expect([own.sends, own.returned, own.comes, own.falls, own.given, own.kills, own.strikesDone, own.time >= duelTime], [seen.sends, seen.returned, seen.comes, seen.falls, seen.given, seen.kills, seen.strikesDone, true], reason: '$ms ms');
        expect([own.sends.length > 2, own.comes.length > 1, own.strikesDone > 1], [true, true, true], reason: '$ms ms');
      }
      // both walked the same road with the same weapon, whatever they own
      expect([a.now.loadout.arm, a.now.loadout.damage, a.now.seed], [b.now.loadout.arm, b.now.loadout.damage, b.now.seed]);
    }
  });

  test('longer ones: more powers, the end counts double, and every phone counts the same', () {
    for (final (time, seed) in [(120.0, 5), (180.0, 6)]) {
      final l = Lab.of(seed, const [0.7, 0.6], delay: 0.1, time: time)..play(400);
      final [a, b] = [for (final p in l.phones) p.play];
      expect([a.ended, b.ended, a.cut, b.cut], [true, true, false, false], reason: '$time');
      expect([a.mineNow, a.hisNow], [b.hisNow, b.mineNow], reason: '$time');
      expect([a.now.time >= time, a.now.time < time + 0.1, a.now.level], [true, true, clashPicksOf(time).length + 1], reason: '$time');
      expect(clashPicksOf(time).last < time - clashLast, true, reason: 'nobody chooses while all counts double');
    }
    expect(clashPicksOf(duelTime), clashPicks);
  });

  test('the weapon that they have chosen is the one of the road', () {
    for (var arm = 0; arm < duelArms; arm++) {
      for (final road in [8, 12345, 0x7ffffff0]) {
        final seed = seedWith(road, arm), s = duelSim(seed, hero: 0, outfit: 0);
        expect([s.loadout.arm, seed > 0, (seed - road).abs() < 8], [arm, true, true]);
      }
    }
    expect(seedWith(77, null), 77);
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
      expect(b.now.tick - a.rival!.sim.tick, lessThan(0.6 / duelStep), reason: 'at $t s');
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
    expect([a.mineNow, a.hisNow, a.now.comes.length, b.now.comes.length], [b.hisNow, b.mineNow, b.rival!.sim.comes.length, a.rival!.sim.comes.length]);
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
    final o = Lab(23, a: 0.9, b: 0.02)..play(clashPicks.last + 9), q = o.phones[0].play, gone = o.phones[1].play;
    expect([q.now.picked, gone.now.picked], everyElement(clashPicks.length + 1));
    // after the last cards this one looks away for a moment, so the other one is through before him
    o.phones[0].held = true;
    o.play(o.t + 6);
    o.phones[0].held = false;
    while (!gone.mine && o.t < 120) {
      o.play(o.t + 1);
    }
    o.play(o.t + 1);
    expect([gone.mine, q.mine], [true, false]);
    q.leaves();
    o.cut(1);
    expect([q.left, q.mine], [false, false]);
    o.play();
    expect([q.rival!.sim.points, q.rival!.over, q.cut], [gone.now.points, true, false]);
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

  test('every hero strikes at the same moment and to the same place on both phones', () {
    for (var hero = 0; hero < heroes.length; hero++) {
      final l = Lab(40 + hero, a: 0.8, b: 0.8, hero: hero)..play(), a = l.phones[0].play, b = l.phones[1].play;
      expect([a.now.strikesDone > 1, a.mineNow, a.hisNow, a.now.kills], [true, b.hisNow, b.mineNow, b.rival!.sim.kills], reason: heroes[hero].id);
    }
  });

  group('what one does comes to the other', () {
    Sim start() {
      final s = duelSim(3, hero: 0, outfit: 0, lineup: const Lineup(rivals: [1]));
      while (s.phase == Phase.choosing) {
        s.choose(s.offer.first);
      }
      return s;
    }

    /// One shot from close by: into the head, or into the body.
    void shoot(Sim s, Enemy e, {bool head = true}) {
      final (x, y) = s.headOf(e);
      s.shots
        ..clear()
        ..add(head ? Shot(x - 30, y, 900, 0, 0) : Shot(e.left - 20, s.enemyBase(e) + e.def.h * 0.35, 900, 0, 0));
      final before = s.headshots;
      for (var i = 0; i < 40 && s.shots.isNotEmpty && e.hp == e.hp && s.headshots == before && !e.dead; i++) {
        s.step(duelStep);
      }
      s.shots.clear();
    }

    Enemy first(Sim s) {
      for (var i = 0; i < 6000; i++) {
        s.shots.clear();
        while (s.phase == Phase.choosing) {
          s.choose(s.offer.first);
        }
        s.step(duelStep);
        for (final e in s.foes) {
          if (e.front < stageW - 80 && !e.def.flies && e.shield <= 0) return e;
        }
      }
      return fail('nobody came');
    }

    test('four headshots in a row send one, and three do not', () {
      final s = start(), e = first(s)..hp = 1e9;
      for (var i = 1; i < clashEvery; i++) {
        shoot(s, e);
      }
      expect([s.streak, s.sends.length], [3, 0]);
      shoot(s, e);
      expect([s.streak, s.sends.length, s.returned], [4, 1, 0]);
      expect(s.events.where((e) => e.type == Ev.sends).length, 1);
    });

    test('who was sent brings no points, and goes back only with a headshot', () {
      for (final head in [true, false]) {
        final s = start();
        s.comes.add((s.tick + 1, 1, 1));
        s.step(duelStep);
        final e = s.foes.singleWhere((e) => e.sent == 1);
        expect([e.def.id, e.strong], [s.era.medium, true]);
        s.foes.removeWhere((o) => o != e);
        e
          ..x = 400
          ..hp = 0.01
          ..shield = 0;
        shoot(s, e, head: head);
        expect([e.dead, s.points, s.sends, s.returned], [true, 0, head ? [(1, 1)] : <(int, int)>[], head ? 1 : 0], reason: head ? 'head' : 'body');
      }
    });

    test('whoever is reached goes on, and the other one gets the points, twice as many at the end', () {
      final s = start();
      for (final (at, pay) in [(20.0, clashFall), (duelTime - clashLast + 1, 2 * clashFall)]) {
        s
          ..foes.clear()
          ..time = at;
        final e = first(s), before = s.given, falls = s.falls;
        e.x = heroX + 20;
        s
          ..streak = 2
          ..step(duelStep);
        expect([s.phase, s.falls - falls, s.given - before, s.streak, s.stun > 1, e.x > heroX + 300], [Phase.running, 1, pay, 0, true, true], reason: 'at $at');
      }
    });

    test('a duel by link knows nothing of it', () {
      final s = duelSim(3, hero: 0, outfit: 0);
      expect([s.clash, s.strikes, s.armed, s.secondWinds], [false, false, false, 1]);
    });
  });

  /// Every phone has counted the same points for everybody, and the same runs.
  void same(Lab l, String why) {
    final all = [for (final p in l.phones) p.play];
    for (final p in all) {
      expect([p.ended, p.cut, p.left], [true, false, false], reason: why);
      expect([for (var i = 0; i < all.length; i++) p.pointsOf(i)], [for (var i = 0; i < all.length; i++) all[i].pointsOf(i)], reason: why);
      for (var i = 0; i < all.length; i++) {
        final own = all[i].now, seen = p.simOf(i);
        expect([seen.sends, seen.comes, seen.outs, seen.gifts, seen.aids, seen.gave, seen.kills, seen.me.powers], [own.sends, own.comes, own.outs, own.gifts, own.aids, own.gave, own.kills, own.me.powers], reason: '$why, player $i');
      }
    }
  }

  test('three and four for themselves: every phone counts the same, and the attacks go in turn', () {
    for (final (n, ms) in [(3, 60), (4, 90), (4, 300)]) {
      final l = Lab.of(50 + n, [0.8, 0.75, 0.7, 0.8].sublist(0, n), delay: ms / 1000)
        ..phones[1].shuffles = true
        ..play();
      same(l, '$n players, $ms ms');
      for (final (i, p) in l.phones.indexed) {
        expect([p.play.rival, p.play.partner, p.play.pairs], [null, null, false], reason: 'nobody stands beside him');
        final to = [for (final (_, who) in p.play.now.sends) who];
        expect(to.contains(i), false);
        // what he sends himself goes round, only what goes back has its own address
        if (p.play.now.returned == 0 && to.length > 1) expect([for (var k = 1; k < to.length; k++) to[k] != to[k - 1]], everyElement(true), reason: '$to');
      }
      // everybody chooses at the same moment, so all have as many powers
      expect({for (final p in l.phones) p.play.now.picked}.length, 1);
      expect(l.phones.first.play.now.picked, clashPicks.length + 1);
    }
  });

  test('two against two: a card and a strike of one work for both, and the points of both count together', () {
    for (final sides in [[0, 0, 2, 2], [0, 1, 0, 1], [0, 1, 1, 0]]) {
      final l = Lab.of(70 + sides[1], [0.8, 0.8, 0.8, 0.8], sides: sides)
        ..phones[2].shuffles = true
        ..play();
      same(l, '$sides');
      for (final (i, p) in l.phones.indexed) {
        final mate = p.play.partner!, his = l.phones[mate].play;
        expect([sides[mate] == sides[i], p.play.mineNow, p.play.hisNow], [true, his.mineNow, his.hisNow]);
        expect(p.play.mineNow, p.play.pointsOf(i) + p.play.pointsOf(mate));
        // so many cards each, and those of the partner on top
        expect(p.play.now.picks.where((c) => c != shuffled).length, clashPicks.length + 1);
        expect(p.play.now.gifts.length, clashPicks.length + 1);
        expect(p.play.now.me.powers, his.now.me.powers, reason: 'both have the same powers');
        expect(p.play.now.aids.length, greaterThan(0));
        expect((p.play.now.aids.length - his.now.strikesDone).abs(), lessThan(2));
        expect(p.play.now.sends.every((s) => sides[s.$2] != sides[i]), true, reason: 'nobody attacks his partner');
      }
    }
  });

  test('two partners see the same three cards', () {
    final l = Lab.of(9, [0.8, 0.8, 0.8, 0.8], sides: [0, 0, 2, 2])..play(0.5);
    expect({for (final p in l.phones) p.play.now.offer.join(' ')}.length, 1);
    final [a, b, ...] = [for (final p in l.phones) p.play];
    final card = a.now.offer[1];
    a.choose(card);
    l.play(0.9);
    expect([b.takenBy(0), b.choosing], [card, true], reason: 'his partner sees it while he looks at his own');
  });

  test('somebody leaves: the others go on, and nothing is sent to him any more', () {
    final l = Lab.of(31, [0.9, 0.9, 0.9])..play(20);
    for (final i in [0, 1]) {
      l.phones[i].play.leaves(2);
    }
    l.phones[2].linked = false;
    l.play();
    final [a, b, _] = [for (final p in l.phones) p.play];
    expect([a.left, b.left, a.leftOf(2), a.ended, b.ended, a.cut], [false, false, true, true, true, false]);
    expect([a.now.time >= duelTime, a.pointsOf(1), b.pointsOf(0)], [true, b.pointsOf(1), a.pointsOf(0)]);
    final out = a.now.outs.single.$1;
    expect(a.now.outs.single.$2, 2);
    expect(out, greaterThan(0));
    // the last one of all is alone, and has won at once
    final m = Lab.of(32, [0.9, 0.9, 0.9])..play(15), last = m.phones[0].play;
    last
      ..leaves(1)
      ..leaves(2);
    expect([last.left, last.ended, last.now.phase], [true, true, Phase.won]);
  });

  test('a cut in the line of one of four loses nothing', () {
    final l = Lab.of(33, [0.8, 0.8, 0.8, 0.8], sides: [0, 1, 0, 1])..play(20);
    l
      ..cut(3)
      ..play(26)
      ..mend(3)
      ..play();
    same(l, 'cut');
  });

  test('a shuffle brings three others, once, and the friend whose turn runs out has still time to look', () {
    final l = Lab(5)..play(0.2), a = l.phones[0].play;
    l.phones[0].held = true;
    final first = [...a.now.offer];
    expect([a.canShuffle, a.now.me.shuffles], [true, shuffleFirst]);
    a.shuffle();
    expect(a.now.offer.toSet().intersection(first.toSet()), isEmpty);
    expect([a.canShuffle, a.now.picks, a.chooseLeft! >= liveAgain], [false, [shuffled], true]);
    final now = [...a.now.offer];
    a.shuffle();
    expect(a.now.offer, now, reason: 'only once');
    l.phones[0].held = false;
    l.play();
    same(l, 'shuffle');
  });

  test('nonsense from the line changes nothing', () {
    final d = LiveDuel(seat: 0, seed: 5, two: const [Mate(), Mate()])..send = (_) {};
    for (final w in <Map<String, dynamic>>[
      {'k': 's'},
      {'k': 's', 't': 'x', 'n': 0, 'm': 0},
      {'k': 's', 't': 5, 'n': -2, 'm': 0, 'a': [1]},
      {'k': 's', 't': 5, 'n': 0, 'm': 0, 'a': [-1, 4000, 'x'], 'p': [99, null], 'h': 9999},
      {'k': 's', 't': 5, 'n': 40, 'm': 3, 'a': [1]},
      {'k': 's', 't': 5, 'n': 0, 'm': 0, 'o': 0, 'q': 0, 'g': [-3, 1 << 40, 'x'], 'c': [null]},
      {'k': 's', 't': 1 << 40, 'n': 0, 'm': 0},
      {'k': 'more', 'a': 'x', 'p': -4, 'g': 1e9, 'c': []},
      {'k': 'sign', 'i': 77},
    ]) {
      d.hear(w);
    }
    d.resume('x');
    expect([d.rival!.run.aims, d.rival!.run.picks, d.rival!.sim.comes, d.rival!.sim.me.calls, d.said], [[], [], [], [], isEmpty]);
  });
}
