import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/duel.dart' show duelSim;
import 'package:rimal/core/sim.dart';
import 'package:rimal/core/team.dart';
import 'package:rimal/game/run_game.dart';

import '../tool/team_lab.dart';

const two = [Mate(name: 'a'), Mate(name: 'b', hero: 4)];

/// Two bots with one hand each write down a whole run. [each] is called after every step.
(Sim, List<Hand>) write(int seed, {double most = 200, void Function(Sim)? each, int seat = 0, List<Mate> mates = two}) {
  final hands = [Hand(), Hand()], s = teamSim(seed, mates, hands), bots = [Bot(0.7, seed), Bot(0.5, seed + 1)];
  s.asked = (f) => s.stepOf(f.aim);
  for (var i = 0; s.phase != Phase.lost && s.tick * duelStep < most; i++) {
    if (s.phase == Phase.choosing) {
      for (final (w, f) in s.fighters.indexed) {
        if (f.offer.isNotEmpty) hands[w].picks.add(f.offer[(seed + i) % f.offer.length].index);
      }
    } else if (i % 6 == 0) {
      for (var w = 0; w < 2; w++) {
        s.seat = w;
        bots[w].play(s, duelStep * 6);
      }
    }
    s.seat = seat;
    s.step(duelStep);
    each?.call(s);
    s.events.clear();
  }
  return (s, hands);
}

Sim replay(int seed, List<Hand> hands, int ticks, {int seat = 0, void Function(Sim)? each}) {
  final s = teamSim(seed, two, hands, seat: seat);
  while (s.tick < ticks && s.phase != Phase.lost && !s.waits) {
    s.step(duelStep);
    each?.call(s);
    s.events.clear();
  }
  return s;
}

void main() {
  test('the run is the same on both phones, whoever sits in front', () {
    for (final seed in [3, 17, 29]) {
      final (s, hands) = write(seed);
      expect(s.kills, greaterThan(20));
      expect(s.fighters.map((f) => f.kills).reduce((a, b) => a + b), s.kills, reason: 'every one belongs to one of them');
      final a = replay(seed, hands, s.tick), b = replay(seed, hands, s.tick, seat: 1);
      expect([a.print, b.print], [s.print, s.print], reason: 'road $seed');
    }
  });

  test('take makes an exact copy, at any moment, that goes on in the same way', () {
    final prints = <int, int>{}, copies = <Sim>[];
    final hands = [Hand(), Hand()];
    final (s, all) = write(11, each: (s) {
      prints[s.tick] = s.print;
      if (s.tick % 9001 != 0 || copies.length > 6) return;
      // into a run that is somewhere else entirely
      final c = teamSim(11, two, hands)..take(s);
      expect(c.print, s.print, reason: 'step ${s.tick}');
      copies.add(c);
    });
    for (final (i, h) in hands.indexed) {
      h
        ..aims.addAll(all[i].aims)
        ..picks.addAll(all[i].picks)
        ..calls.addAll(all[i].calls);
    }
    expect(copies.length, greaterThan(4));
    for (final c in copies) {
      final from = c.tick;
      while (c.tick < from + 9000 && c.tick < s.tick && c.phase != Phase.lost) {
        c.step(duelStep);
        c.events.clear();
        if (c.tick % 500 == 0) expect(c.print, prints[c.tick], reason: 'from $from, step ${c.tick}');
      }
    }
  });

  test('take keeps the enemies that are in both, so that their pictures stay', () {
    final (_, hands) = write(5, most: 40);
    // a moment at which somebody is there, and stays for half a second
    final at = [for (var t = 7000; t < 14000; t += 400) t].firstWhere((t) => replay(5, hands, t).foes.length > 1 && replay(5, hands, t + 200).foes.length > 1);
    final a = replay(5, hands, at), b = replay(5, hands, at + 200);
    final had = {for (final e in a.foes) e.uid: e};
    a.take(b);
    expect(a.print, b.print);
    final same = a.foes.where((e) => had.containsKey(e.uid));
    expect(same, isNotEmpty);
    for (final e in same) {
      expect(identical(e, had[e.uid]), true);
    }
    expect(a.foes.any(b.foes.contains), false, reason: 'two runs never share an enemy');
    // the same number, and another kind
    Enemy one(String id) => Enemy(enemies[id]!, 500, 0, 9, 9, 500000, 0.5);
    a.foes.add(one('wolf'));
    b.foes.add(one('ibex'));
    a.take(b);
    expect([a.foes.last.def.id, a.print], ['ibex', b.print]);
  });

  for (final (ms, seeds) in [(30, [41]), (120, [42, 43]), (300, [44, 45])]) {
    test('two phones, $ms ms from one to the other: the same run on both, and all of it is seen', () {
      for (final seed in seeds) {
        final l = Lab(seed, delay: ms / 1000, a: 0.5, b: 0.6, hzB: ms == 120 ? 120 : 60)..play();
        final t = l.truth();
        expect(l.over, true);
        for (final p in l.phones) {
          expect([p.play.sure.print, p.play.now.print, p.play.broken], [t.print, t.print, false], reason: 'road $seed');
          expect(p.shotsShown / l.shotsTrue, inInclusiveRange(0.97, 1.03), reason: 'the shots of the friend are seen too');
          expect(p.kills - p.risen, inInclusiveRange(t.kills - 3, t.kills + 3));
          expect(p.risen, lessThan(t.kills * 0.03), reason: 'hardly anybody stands up again');
        }
      }
    });
  }

  test('a phone that shows few pictures slows nobody down', () {
    // the lab lets a picture stand for as long as the game does
    expect(Lab.longest, RunGame.longestLive);
    for (final hz in [30, 18, 12]) {
      final l = Lab(1037, delay: 0.065, hzB: hz), from = [0, 0], at = [0.0, 0.0], slowest = [9.0, 9.0];
      while (!l.over && l.t < 60) {
        l.go();
        for (final (i, p) in l.phones.indexed) {
          final n = p.play.now;
          if (n.phase != Phase.running || p.play.ended) {
            at[i] = l.t;
            from[i] = n.tick;
          } else if (l.t - at[i] >= 1) {
            slowest[i] = math.min(slowest[i], (n.tick - from[i]) * duelStep / (l.t - at[i]));
            at[i] = l.t;
            from[i] = n.tick;
          }
        }
      }
      expect(slowest, everyElement(greaterThan(0.92)), reason: '$hz pictures a second');
      expect(slowest, everyElement(lessThan(2)));
    }
  });

  test('a short cut in the line: nothing is lost, nobody goes on alone', () {
    final l = Lab(51, delay: 0.08)..play(20);
    l.cut(1);
    l.play(25);
    // he waits: his picture runs ahead a second and a half at most
    expect(l.phones[0].play.waiting, true);
    expect(l.phones[0].play.now.tick - l.phones[1].play.now.tick, lessThan(1200));
    l.mend(1);
    l.play();
    final t = l.truth();
    expect(l.phones[0].play.hands[1].gaps, isEmpty);
    expect([for (final p in l.phones) p.play.sure.print], [t.print, t.print]);
  });

  test('a long one: the friend goes on alone, he comes back into the same run', () {
    for (final (seed, who) in [(52, 1), (53, 0), (54, 1)]) {
      final l = Lab(seed, delay: 0.1)..play(20), stays = l.phones[1 - who].play, goes = l.phones[who].play;
      l.cut(who);
      l.play(34);
      expect([stays.alone, stays.waiting], [true, false], reason: 'road $seed');
      final before = stays.now.tick;
      l.play(45);
      expect(stays.now.tick, greaterThan(before + 2000), reason: 'the run goes on');
      l.mend(who);
      l.play(52);
      expect([stays.alone, goes.outside], [false, false], reason: 'both are there again');
      expect(goes.now.tick, closeTo(stays.now.tick, 400));
      l.play();
      final t = l.truth();
      expect([for (final p in l.phones) p.play.sure.print], [t.print, t.print], reason: 'road $seed');
      expect(l.phones.any((p) => p.play.broken), false);
      expect(stays.hands[who].gaps, hasLength(1));
    }
  });

  test('gone while they choose, and twice', () {
    final l = Lab(55, delay: 0.1);
    // before the first card
    l.cut(1);
    l.play(24);
    expect(l.phones[0].play.alone, true);
    l.mend(1);
    l.play(40);
    expect(l.phones[0].play.alone, false);
    l.cut(1);
    l.play(60);
    expect(l.phones[0].play.alone, true);
    l.mend(1);
    l.play();
    final t = l.truth();
    expect([for (final p in l.phones) p.play.sure.print], [t.print, t.print]);
  });

  test('words that never arrive are said again: the run goes on, and is the same', () {
    for (final seed in [61, 62, 63, 64]) {
      final l = Lab(seed, delay: 0.06, never: 0.03)..play(300);
      expect(l.phones.every((p) => p.play.sure.tick > p.play.now.tick - 1500), true, reason: 'road $seed: nobody is stuck');
      l.play();
      final t = l.truth();
      expect([for (final p in l.phones) (p.play.sure.print, p.play.broken)], [(t.print, false), (t.print, false)], reason: 'road $seed');
      expect([for (final p in l.phones) for (final h in p.play.hands) h.gaps.length], everyElement(0));
    }
  });

  test('cuts at any moment, and words that never arrive: they always end in the same run', () {
    for (var seed = 70; seed < 80; seed++) {
      final l = Lab(seed, delay: 0.05 + 0.02 * (seed % 5), a: 0.2, b: 0.2, never: seed.isOdd ? 0.02 : 0);
      for (var t = 8.0 + seed % 7; t < 200 && !l.over; t += 23.0 + seed % 11) {
        l.play(t);
        l.cut(seed % 3 == 0 ? 0 : 1);
        l.play(t + 3.0 + (seed * 7 + t.round()) % 19);
        l.mend(seed % 3 == 0 ? 0 : 1);
      }
      l.play();
      final t = l.truth();
      expect(l.over, true, reason: 'road $seed: both came to the end');
      expect([for (final p in l.phones) (p.play.sure.print, p.play.broken)], [(t.print, false), (t.print, false)], reason: 'road $seed');
    }
  });

  test('a friend who talks but does not move is not waited for for ever', () {
    final l = Lab(57, delay: 0.05)..play(15);
    l.phones[1].held = true;
    l.play(50);
    expect([l.phones[0].play.alone, l.phones[0].play.waiting || l.phones[0].play.hisTurn], [false, true]);
    l.play(90);
    expect(l.phones[0].play.alone, true);
    l.phones[1].held = false;
    l.play(100);
    expect([l.phones[0].play.alone, l.phones[1].play.outside], [false, false]);
    l.play();
    final t = l.truth();
    expect([for (final p in l.phones) p.play.sure.print], [t.print, t.print]);
  });

  test('gone for good: the other one finishes, against enemies for one', () {
    final l = Lab(56, delay: 0.1)..play(30);
    l.cut(1);
    l.phones[1].held = true;
    while (!l.phones[0].play.ended && l.t < 1200) {
      l.go();
    }
    final p = l.phones[0].play;
    expect([p.ended, p.alone], [true, true]);
    final e = teamSim(56, two, [Hand(), Hand()]);
    expect(e.fighters.any((f) => f.away), false);
  });

  test('whoever does not choose gets the first card after a while', () {
    final hands = TeamPlay(seat: 0, seed: 9, two: two), first = hands.now.offer.first;
    for (var i = 0; i < 60 * (teamChoose + 1); i++) {
      hands.advance(6, 1 / 60);
    }
    expect(hands.hands[0].picks, [first.index]);
    expect([hands.choosing, hands.hisTurn], [false, true], reason: 'the friend has not chosen');
  });

  test('nonsense from the other phone changes nothing', () {
    final p = TeamPlay(seat: 0, seed: 9, two: two), before = p.sure.print;
    for (final Map<String, dynamic> j in [
      {'k': 's'},
      {'k': 's', 't': 'x', 'n': -1, 'a': 5, 'm': 0, 'p': [99, -3]},
      {'k': 's', 't': -4, 'n': 7, 'a': [1, 2]},
      {'k': 's', 't': 1, 'n': 0, 'a': ['x', null, 5000]},
      {'k': 's', 't': 1, 'n': 0, 'q': 0, 'b': [5, 'x', -4, 3]},
      {'k': 's', 't': 1, 'n': 0, 'q': 3, 'b': [5, 5]},
      {'k': 'g', 'i': 5, 'g': [0, 0, 0]},
      {'k': 'g', 'i': 0, 'g': [-1, 0, 0]},
      {'k': 'g'},
      {'k': 'back'},
      {},
    ]) {
      p.hear(j);
      p.advance(6, 1 / 60);
    }
    expect([p.sure.print, p.hands[1].aims, p.hands[1].picks, p.hands[0].gaps], [before, [], [], []]);
    expect(Mate.fromJson({'n': 'a very long name indeed', 'h': 99, 'o': -1, 'f': 'x', 'id': '<b>'}).toJson(), {'id': '', 'n': 'a very long', 'h': 0, 'o': 0, 'f': 0, 'p': 0, 'a': 0, 'w': 0, 'r': 0});
  });

  test('each brings his own weapon and strength, the weaker one is lifted, and there is no gold', () {
    const strong = Mate(name: 'c', arm: 8, weapon: 30, rate: 25, wears: [5, 16 + 3]), weak = Mate(name: 'd');
    final [a, b] = teamLoadouts(const [strong, weak]);
    expect([a.arm, a.weapon, a.rate, a.lift, b.arm], [8, 30, 25, 1, 0]);
    expect(a.damage, Loadout(arm: 8, weapon: 30, rate: 25, worn: a.worn).damage, reason: 'the same as on his own road');
    expect(a.worn.damage, greaterThan(0));
    expect(b.strength, closeTo(teamLift * a.strength, a.strength * 1e-9));
    // two who are about equal get no help
    expect([for (final l in teamLoadouts(const [weak, Mate(weapon: 6)])) l.lift], [1, 1]);
    // whatever he plays with, it is never less than this
    expect(const Mate(weapon: 0, rate: 0).loadout().strength, weak.loadout().strength);
    final (s, _) = write(8, most: 120);
    expect([s.paid, s.gold, s.chests.length, s.thief], [false, 0, 0, null]);
    // a duel is one alone, as ever
    expect(duelSim(4, hero: 0, outfit: 0).team, false);
  });

  test('what he brings goes over the line and back, and nonsense does not get in', () {
    const m = Mate(id: 'abcdefghijkl', name: 'فهد', hero: 5, outfit: 2, frame: 3, face: 7, arm: 12, weapon: 1234567, rate: 999999, wears: [10, 16 * 7 + 10, 16 * 14 + 10, 16 * 21 + 10, 16 * 28 + 10, 16 * 41 + 10]);
    final back = Mate.fromJson(jsonDecode(jsonEncode(m.toJson())));
    expect(back.toJson(), m.toJson());
    expect(back.loadout().strength, m.loadout().strength);
    expect(jsonEncode(m.toJson()).length, lessThan(300), reason: 'the server takes no more');
    expect(Mate.fromJson({'g': [-4, 'x', 16 * 42, 15, 3, 16 * 6 + 2], 'w': -1, 'a': 13}).toJson()..remove('id'), {'n': '', 'h': 0, 'o': 0, 'f': 0, 'p': 0, 'a': 0, 'w': 0, 'r': 0, 'g': [16 * 6 + 2]}, reason: 'one piece for each place');
  });

  test('the big strike of both is the same on both phones, and two at once are stronger', () {
    for (final (ms, seed) in [(40, 81), (150, 82), (300, 83)]) {
      final l = Lab(seed, delay: ms / 1000, a: 0.7, b: 0.7);
      l.play();
      final t = l.truth();
      final done = [for (final f in t.fighters) f.strikesDone];
      expect(done.reduce((a, b) => a + b), greaterThan(3), reason: 'road $seed');
      expect([for (final p in l.phones) (p.play.sure.print, p.play.broken)], [(t.print, false), (t.print, false)], reason: 'road $seed');
      for (final p in l.phones) {
        final all = [for (final e in p.strikes) (e.who, e.n)];
        expect(all.toSet().length, done[0] + done[1], reason: 'both phones show every one, road $seed');
        // what a late word changes may be played again. The screen shows each of them once (RunGame._begun)
        expect([for (final (who, n) in all) if (who == p.play.seat) n].length, done[p.play.seat], reason: 'his own begins once');
      }
    }
    // together
    double hurts(bool both) {
      final hands = [Hand(), Hand()], s = teamSim(3, two, hands);
      hands[0].picks.add(s.fighters[0].offer.first.index);
      hands[1].picks.add(s.fighters[1].offer.first.index);
      s.asked = (f) => 1000;
      while (s.phase == Phase.choosing || s.foes.every((e) => e.front > stageW - 60)) {
        s.step(duelStep);
      }
      final foe = s.foes.firstWhere((e) => e.front < stageW)..hp = 9e9;
      for (final f in s.fighters) {
        f.charge = 1;
      }
      hands[0].calls.add((s.tick + 1, 500));
      if (both) hands[1].calls.add((s.tick + 60, 500));
      s.events.clear();
      for (var i = 0; i < 360 * 3; i++) {
        s.step(duelStep);
      }
      expect(s.events.where((e) => e.type == Ev.joined).length, both ? 1 : 0);
      return s.events.where((e) => e.type == Ev.hit && e.id == 'strike' && e.foe == foe && e.who == 0).fold(0.0, (n, e) => n + e.value);
    }

    expect(hurts(true) / hurts(false), closeTo(1 + joinMore, 0.01));
  });

  test('they walk forward or back together, and the road tells both phones which', () {
    final r = math.Random(4);
    for (var i = 0; i < 200; i++) {
      final ahead = teamRoad(r, false), back = teamRoad(r, true);
      expect([ahead > 0, ahead < teamBack, back > teamBack, back < 0x40000000], everyElement(true));
    }
    final (ahead, _) = write(8, most: 30);
    final (back, hands) = write(teamBack + 8, most: 30);
    expect([ahead.back, back.back], [false, true]);
    expect([ahead.slid < -100, back.slid > 100], [true, true], reason: 'the ground goes the other way');
    expect(replay(teamBack + 8, hands, back.tick, seat: 1).print, back.print);
  });

  /// This number changes when a rule changes that a run with a friend uses. Then raise [teamRules], so
  /// that two phones with different rules do not play together, and write the new one here.
  test('the rules are those of version $teamRules', () {
    var all = 0;
    for (var seed = 0; seed < 24; seed++) {
      // all heroes and weapons, and one who is much stronger
      final mates = [Mate(hero: seed % heroes.length, arm: seed % weapons.length, weapon: 1 + seed), Mate(hero: (seed + 3) % heroes.length, arm: (seed * 5 + 1) % weapons.length, weapon: 12, rate: 9)];
      all = (all * 31 + write(seed, most: seed < 3 ? 150 : 45, mates: mates).$1.print) % 1000000007;
    }
    expect((teamRules, all), (8, 788399751));
  });
}
