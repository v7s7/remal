// The falcon, the net and the dog: whom they take when the first one is gone, and the five things each of them can learn.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/app/strings.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/sim.dart';

const heroOf = {Helper.falcon: falconer, Helper.net: nokhatha, Helper.hound: hunter};

Sim run(Helper h, {int step = 0, Map<Power, int> powers = const {}, int arm = 0}) {
  final s = Sim(era: eras[0], loadout: Loadout(hero: heroOf[h]!, arm: arm, trained: List.filled(heroes.length, step)), seed: 4, endless: true);
  s.choose(s.offer.first);
  while (s.phase != Phase.running) {
    s.step(1 / 60);
  }
  return s
    ..powers.clear()
    ..powers.addAll(powers)
    ..foes.clear()
    ..chests.clear()
    ..events.clear()
    ..secondWinds = 0
    ..spawnIn = 999
    ..aim = aimMax
    ..helpIn = 0;
}

Enemy foe(Sim s, double at, {double hp = 1000, String id = 'hyena', double alt = 0}) {
  final e = Enemy(enemies[id]!, heroX + at, alt, hp, hp, 900 + s.foes.length + (s.kills * 50), 0.1);
  s.foes.add(e);
  return e;
}

/// Lets it run without his own shots.
List<SimEvent> go(Sim s, double seconds, {bool Function()? until}) {
  final all = <SimEvent>[];
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    s
      ..reload = 0
      ..step(1 / 60);
    all.addAll(s.events);
    s.events.clear();
    if (until != null && until()) break;
  }
  return all;
}

bool touched(Enemy e) => e.net > 0 || e.hp < e.maxHp;

void main() {
  group('when the first one is gone before it arrives', () {
    for (final h in Helper.values) {
      test('${h.name}: it takes the closest one who is still alive', () {
        final s = run(h), first = foe(s, 150), next = foe(s, 220), far = foe(s, 330);
        go(s, 0.2, until: () => s.hounds.any((d) => d.does == Dog.out) || s.helpIn > 1);
        expect(touched(first), isFalse);
        first.dead = true;
        s.foes.remove(first);
        s.helpIn = 99;
        go(s, 1.5, until: () => touched(next) || touched(far));
        expect(touched(next), isTrue);
        if (h != Helper.net) expect(touched(far), isFalse);
      });

      test('${h.name}: with nobody left the visit is not lost', () {
        final s = run(h), first = foe(s, 150);
        go(s, 0.2, until: () => s.helpIn > 1);
        first.dead = true;
        s.foes.remove(first);
        go(s, 0.6);
        // the next one who comes is taken at once, not after the whole pause
        final next = foe(s, 180);
        go(s, 1.4, until: () => touched(next));
        expect(touched(next), isTrue);
      });
    }

    test('the falcon in the picture turns too: the event names whom it came for and whom it takes', () {
      final s = run(Helper.falcon), first = foe(s, 300), next = foe(s, 420);
      go(s, 0.1);
      first.dead = true;
      s.foes.remove(first);
      final turn = go(s, 1).firstWhere((e) => e.type == Ev.turn);
      expect([turn.value.round(), turn.foe], [first.uid, next]);
    });
  });

  test('every step teaches one thing, in both languages, and only its own animal', () {
    for (final h in Helper.values) {
      expect([for (final l in Lesson.of(h)) (l.helper, l.step)], [for (var i = 1; i <= trainSteps; i++) (h, i)]);
      for (final l in Lesson.values) {
        for (var step = 0; step <= trainSteps; step++) {
          expect(Loadout(hero: heroOf[h]!, trained: List.filled(heroes.length, step)).knows(l), l.helper == h && step >= l.step);
        }
      }
    }
    for (final ar in [false, true]) {
      final s = S(ar), all = [for (final l in Lesson.values) ...[s.lessonName(l), s.lessonText(l)]];
      expect(all.toSet(), hasLength(all.length));
      expect(all, everyElement(isNotEmpty));
    }
  });

  group('the falcon learns', () {
    test('to strike one more when its enemy falls', () {
      for (final step in [0, 1]) {
        final s = run(Helper.falcon, step: step), weak = foe(s, 300, hp: 0.1), next = foe(s, 420);
        go(s, 2, until: () => touched(next));
        expect([weak.dead, touched(next)], [true, step > 0]);
      }
    });

    test('to break a shield, to strike harder and to come sooner', () {
      for (final step in [1, 2]) {
        final s = run(Helper.falcon, step: step), e = foe(s, 300)
          ..shield = 500
          ..maxShield = 500;
        final heard = go(s, 1, until: () => touched(e));
        expect([e.shield > 0, heard.any((v) => v.type == Ev.shieldBreak)], [step < 2, step >= 2]);
      }
      Loadout at(int step) => Loadout(hero: falconer, trained: List.filled(heroes.length, step));
      expect(at(3).helpDamage / at(2).helpDamage, closeTo(1 + talonsHit, 1e-9));
      expect([at(3).helpEvery, at(4).helpEvery], [falconEvery, falconEvery - falconSooner]);
    });

    test('to hit everybody around with its wings', () {
      for (final step in [4, 5]) {
        final s = run(Helper.falcon, step: step), a = foe(s, 300), b = foe(s, 350), far = foe(s, 520);
        go(s, 1, until: () => touched(a));
        expect([touched(a), touched(b), touched(far)], [true, step >= 5, false]);
      }
    });
  });

  group('the net learns', () {
    test('to pull a bird down', () {
      for (final step in [0, 1]) {
        final s = run(Helper.net, step: step), e = foe(s, 260, id: 'eagle', alt: 130);
        go(s, 1.8, until: () => e.alt <= 0);
        expect(e.alt <= 0, step >= 1);
      }
    });

    test('to drag them back, and to hold longer', () {
      double back(int step) {
        final s = run(Helper.net, step: step), e = foe(s, 260);
        go(s, 1, until: () => e.net > 0);
        final from = e.x;
        go(s, 0.6);
        return e.x - from;
      }

      expect(back(2), lessThanOrEqualTo(0));
      expect(back(3), closeTo(netDrag, 25));
      Loadout at(int step) => Loadout(hero: nokhatha, trained: List.filled(heroes.length, step));
      expect([at(1).helpEvery, at(2).helpEvery], [netEvery, netEvery - netSooner]);
      expect([at(3).helpHold(), at(4).helpHold()], [netHold, netHold + netLonger]);
    });

    test('to stay on the sand and catch whoever comes after', () {
      for (final step in [4, 5]) {
        final s = run(Helper.net, step: step), e = foe(s, 260);
        go(s, 1, until: () => e.net > 0);
        s.helpIn = 99;
        expect(s.traps, hasLength(step >= 5 ? 1 : 0));
        final late = foe(s, (s.traps.firstOrNull?.x ?? e.x) - heroX + 70);
        go(s, 2.5, until: () => late.net > 0);
        expect(late.net > 0, step >= 5);
        go(s, trapFor + 0.1);
        expect(s.traps, isEmpty);
      }
    });
  });

  group('the dog learns', () {
    test('to bark: everybody near is slower for a while', () {
      for (final step in [0, 1]) {
        final s = run(Helper.hound, step: step), a = foe(s, 180), b = foe(s, 290);
        final heard = go(s, 1, until: () => a.net > 0);
        expect([b.slow > 1, heard.any((v) => v.type == Ev.bark)], [step >= 1, step >= 1]);
      }
    });

    test('to fetch chests, with more gold in them', () {
      double got(int step) {
        final s = run(Helper.hound, step: step), before = s.gold;
        s.chests.add(Chest(heroX + 300, 1));
        go(s, 3, until: () => s.chests.isEmpty);
        go(s, 2, until: () => s.hounds.single.does == Dog.beside);
        expect([s.chests.length, s.hounds.single.does], [0, Dog.beside]);
        return s.gold - before;
      }

      expect(got(2), closeTo(got(1) * (1 + fetchGold), 1.01));
    });

    test('to rest less', () {
      Loadout at(int step) => Loadout(hero: hunter, trained: List.filled(heroes.length, step));
      expect([at(2).helpEvery, at(3).helpEvery], [houndEvery, houndEvery - restLess]);
    });

    test('to catch a stone in the air before it hits him', () {
      for (final step in [3, 4]) {
        final s = run(Helper.hound, step: step);
        final ty = s.groundAt(heroX) + 45, x = heroX + 320.0, y = s.groundAt(heroX) + 90, time = stoneFlight;
        s.rocks.add(Rock(x, y, (heroX + 8 - x) / time, (ty - y) / time + rockGravity * time / 2, small: true));
        final heard = go(s, time + 1);
        expect([for (final v in heard) if (v.type == Ev.leap || v.type == Ev.rockBreak || v.type == Ev.rockLand) v.type], step >= 4 ? [Ev.leap, Ev.rockBreak] : [Ev.rockLand], reason: 'step $step');
      }
    });

    test('to save him once in a run, also after the run was put away', () {
      for (final step in [4, 5]) {
        var s = run(Helper.hound, step: step);
        s.helpIn = 99;
        foe(s, 34);
        final heard = go(s, 0.5, until: () => s.phase != Phase.running || s.rescued);
        expect([s.phase, heard.any((v) => v.type == Ev.rescue)], step >= 5 ? [Phase.running, true] : [Phase.lost, false]);
        if (step < 5) continue;
        s = Sim.fromJson((jsonDecode(jsonEncode(s.toJson())) as Map).cast<String, dynamic>(), s.loadout);
        while (s.phase != Phase.running) {
          s.step(1 / 60);
        }
        expect(s.rescued, isTrue);
        s.foes.clear();
        s.helpIn = 99;
        foe(s, 34);
        go(s, 0.5, until: () => s.phase != Phase.running);
        expect(s.phase, Phase.lost, reason: 'only once');
      }
    });
  });
}
