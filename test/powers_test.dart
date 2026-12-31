// The powers for his falcon, his net or his dog, and the pairs of powers that go
// together. In a duel nothing of it may change anything.
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/app/strings.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/sim.dart';

import 'support/harness.dart';

const animals = {falconer: Helper.falcon, nokhatha: Helper.net, hunter: Helper.hound};

Sim road({int hero = 0, int seed = 4, bool duel = false, Loadout? loadout}) =>
    Sim(era: eras[0], loadout: loadout ?? Loadout(hero: hero, fair: duel), seed: seed, endless: true, duel: duel);

/// Past the first cards and the countdown, without powers and enemies.
Sim walking({int hero = 0, Map<Power, int> powers = const {}}) {
  final s = road(hero: hero);
  s.choose(s.offer.first);
  while (s.phase != Phase.running) {
    s.step(1 / 60);
  }
  s.powers
    ..clear()
    ..addAll(powers);
  s.foes.clear();
  s.events.clear();
  s.spawnIn = 999;
  return s;
}

Enemy foe(Sim s, {double at = 400, double hp = 1000, String id = 'hyena'}) {
  final e = Enemy(enemies[id]!, heroX + at, 0, hp, hp, 900 + s.foes.length, 0.1);
  s.foes.add(e);
  return e;
}

/// The offers of the first [n] cards, always taking the first one.
List<List<Power>> offers(Sim s, {int n = 8}) {
  final all = <List<Power>>[];
  while (all.length < n) {
    if (s.phase == Phase.choosing) {
      all.add([...s.offer]);
      s.choose(s.offer.first);
    }
    s.foes.clear();
    s.time = 1;
    if (s.phase == Phase.running) s.xp = s.xpNeed;
    s.step(1 / 60);
  }
  return all;
}

void main() {
  test('new powers stand at the end, so old duel links keep their meaning', () {
    expect(Power.values.take(11).map((p) => p.name), ['twin', 'pierce', 'thorns', 'crit', 'marksman', 'quick', 'sandstorm', 'heavy', 'trade', 'eagle', 'wind']);
  });

  group('for his animal', () {
    test('only a hero with a falcon, a net or a dog is offered them', () {
      for (var h = 0; h < heroes.length; h++) {
        for (var seed = 1; seed < 12; seed++) {
          final all = offers(road(hero: h, seed: seed));
          final his = [for (final o in all) o.any((p) => p.helps)];
          if (animals.containsKey(h)) {
            // the first, the third and so on have one for certain
            for (var i = 0; i < 6; i += 2) {
              expect(his[i], isTrue, reason: 'hero $h seed $seed card $i');
            }
          } else {
            expect(his, everyElement(isFalse), reason: 'hero $h seed $seed');
          }
          for (final o in all) {
            expect(o.toSet(), hasLength(o.length));
          }
        }
      }
    });

    test('nobody is offered them in a duel', () {
      for (var seed = 1; seed < 12; seed++) {
        expect(offers(road(hero: falconer, seed: seed, duel: true)).expand((o) => o).where((p) => p.helps), isEmpty);
      }
    });

    double harm(int hero, Map<Power, int> powers) {
      final s = walking(hero: hero, powers: powers), e = foe(s, at: 200);
      s.helpIn = 0;
      s.aim = aimMax;
      for (var i = 0; i < 120 && e.hp == e.maxHp; i++) {
        s.step(1 / 60);
      }
      return e.maxHp - e.hp;
    }

    test('stronger: every step adds to the hit of the falcon and the dog', () {
      for (final (h, more) in [(falconer, clawHit), (hunter, leapHit)]) {
        final none = harm(h, {});
        expect(none, greaterThan(0));
        expect(harm(h, {Power.claw: 1}) / none, closeTo(1 + more, 0.01));
        expect(harm(h, {Power.claw: 3}) / none, closeTo(1 + 3 * more, 0.01));
      }
    });

    test('each animal gets something else from them: thorns and width for the net, a longer bite and one more for the dog', () {
      // the net: without the power it only holds
      expect(harm(nokhatha, {}), 0);
      expect(harm(nokhatha, {Power.claw: 1}), greaterThan(0));
      bool beside(int steps) {
        final s = walking(hero: nokhatha, powers: {if (steps > 0) Power.call: steps}), a = foe(s, at: 200), b = foe(s, at: 200 + netWide + 30);
        s
          ..helpIn = 0
          ..aim = aimMax;
        for (var i = 0; i < 60 && a.net <= 0; i++) {
          s.step(1 / 60);
        }
        expect(a.net, greaterThan(0));
        return b.net > 0;
      }

      expect([beside(0), beside(1)], [false, true]);

      double held(int steps) {
        final s = walking(hero: hunter, powers: {if (steps > 0) Power.claw: steps}), e = foe(s, at: 180);
        s
          ..helpIn = 0
          ..aim = aimMax;
        for (var i = 0; i < 90 && e.net <= 0; i++) {
          s.step(1 / 60);
        }
        return e.net / e.def.weight.moved;
      }

      expect(held(0), closeTo(houndHold, 0.1));
      expect(held(2) / held(0), closeTo(1 + 2 * leapHold, 0.05));

      int bitten(int steps) {
        final s = walking(hero: hunter, powers: {if (steps > 0) Power.call: steps}), all = [for (final x in [180.0, 290.0, 520.0]) foe(s, at: x)];
        s
          ..helpIn = 0
          ..aim = aimMax;
        for (var i = 0; i < 60 * 14; i++) {
          s.step(1 / 60);
          s.helpIn = 9;
          // nobody shoots here, so whoever got loose would reach him
          s.foes.removeWhere((e) => e.hp < e.maxHp && e.net <= 0);
        }
        return all.where((e) => e.hp < e.maxHp).length;
      }

      expect([bitten(0), bitten(1), bitten(2)], [1, 2, 3]);
    });

    test('sooner: the falcon comes back in a shorter time, and he sees every one of them at once', () {
      for (final MapEntry(key: h, value: helper) in animals.entries) {
        final s = walking(hero: h), before = s.helpEvery;
        expect(before, switch (helper) { Helper.net => netEvery, Helper.hound => houndEvery, _ => falconEvery });
        s.powers[Power.call] = 1;
        expect(s.helpEvery, closeTo(before * (helper == Helper.falcon ? callShare : 1), 1e-6));
        s
          ..helpIn = 6
          ..phase = Phase.choosing
          ..offer = [Power.call]
          ..choose(Power.call);
        expect(s.helpIn, lessThanOrEqualTo(1));
      }
    });
  });

  test('Twin Shot: the card says exactly how many shots fly, with every weapon', () {
    for (var arm = 0; arm < weapons.length; arm++) {
      for (var steps = 0; steps <= Power.twin.max; steps++) {
        final s = Sim(era: eras[0], loadout: Loadout(arm: arm), seed: 4, endless: true);
        s.choose(s.offer.first);
        while (s.phase != Phase.running) {
          s.step(1 / 60);
        }
        s
          ..powers.clear()
          ..powers[Power.twin] = steps
          ..foes.clear()
          ..shots.clear()
          ..spawnIn = 999
          ..aim = 0.3
          ..reload = 0.9999;
        final seen = <Shot>{};
        // one pull of the trigger, with all balls of a double barrel
        for (var t = 0.0; t < burstGap * 3 + 0.1; t += 1 / 120) {
          s.step(1 / 120);
          s.reload = 0;
          seen.addAll(s.shots);
        }
        expect(seen.length, s.volley(), reason: 'weapon $arm with $steps steps');
        expect(s.volley(1), greaterThan(s.volley()));
      }
    }
  });

  group('a shot is worth less the further it goes (CEO, 27 December 2026)', () {
    /// What the arrows of one pull of the trigger do together, without a headshot.
    test('Twin Shot: 100, 175, 250 and 300%, with every weapon, and the card says so', () {
      for (var arm = 0; arm < weapons.length; arm++) {
        final one = <double>[];
        for (var steps = 0; steps <= Power.twin.max; steps++) {
          final s = Sim(era: eras[0], loadout: Loadout(arm: arm), seed: 4, endless: true);
          s.choose(s.offer.first);
          while (s.phase != Phase.running) {
            s.step(1 / 60);
          }
          s
            ..powers.clear()
            ..powers[Power.twin] = steps
            ..foes.clear()
            ..shots.clear()
            ..spawnIn = 999
            ..aim = 0.3
            ..reload = 0.9999;
          while (s.shots.isEmpty) {
            s.step(1 / 240);
          }
          one.add(s.shots.fold(0.0, (a, x) => a + x.power));
          expect(one.last / one.first, closeTo(const [1, 1.75, 2.5, 3][steps], 1e-9), reason: 'weapon $arm');
          expect(s.volleyShare(), closeTo(const [1, 1.75, 2.5, 3][steps], 1e-9));
          // each may count for the row of headshots, but only the first can end it
          expect(s.shots.where((x) => x.side), isEmpty);
          expect(s.shots.where((x) => !x.extra), hasLength(1), reason: 'weapon $arm, $steps steps');
        }
      }
    });

    test('Piercing: 75% behind the first, then 66%, then 50%', () {
      for (final arm in [0, 1, 4]) {
        final s = Sim(era: eras[0], loadout: Loadout(arm: arm), seed: 4, endless: true);
        s.choose(s.offer.first);
        while (s.phase != Phase.running) {
          s.step(1 / 60);
        }
        s
          ..powers.clear()
          ..powers[Power.pierce] = 3
          ..foes.clear()
          ..shots.clear()
          ..spawnIn = 999
          ..helpIn = 999
          ..aim = aimMax;
        // what the weapon goes through by itself costs it nothing
        final free = weapons[arm].pierce, row = [for (var i = 0; i < free + 4; i++) foe(s, at: 130 + 95.0 * i, id: 'big_ibex', hp: 1e6)];
        for (final e in row) {
          e.act = 99;
        }
        // level through all of them, under their heads
        s.shots.add(Shot(heroX + 40, s.enemyBase(row.first) + row.first.def.h * 0.4, weapons[arm].speed, 0, free + 3));
        for (var t = 0.0; t < 2 && row.last.hp == row.last.maxHp; t += 1 / 240) {
          s
            ..reload = 0
            ..step(1 / 240);
        }
        final lost = [for (final e in row) e.maxHp - e.hp];
        expect(lost.first, greaterThan(0));
        for (var i = 0; i < lost.length; i++) {
          final n = i - free;
          expect(lost[i] / lost.first, closeTo(n <= 0 ? 1 : const [1, 0.75, 0.66, 0.5][n], 0.001), reason: 'weapon $arm, enemy ${i + 1}');
        }
        expect(s.piercing, [0.75, 0.66, 0.5]);
      }
    });

    test('neither helps in a duel to be weaker: old links stay as they were', () {
      final s = road(duel: true)..powers.addAll({Power.twin: 3, Power.pierce: 3});
      expect(s.volleyShare(), 4);
    });
  });

  test('Quick Hands is not offered when his weapon is already at its highest speed', () {
    const l = Loadout(rate: handLevel);
    var without = 0;
    for (var seed = 1; seed < 40; seed++) {
      final s = road(loadout: l, seed: seed);
      for (var i = 0; i < 12 && s.offer.isNotEmpty; i++) {
        if (s.offer.contains(Power.quick)) {
          expect(l.fireRate(s.power(Power.quick) + 1), greaterThan(l.fireRate(s.power(Power.quick)) * 1.05));
        }
        s.powers[Power.quick] = 2;
        without++;
        s.choose(s.offer.first);
        while (s.phase != Phase.choosing) {
          s
            ..foes.clear()
            ..time = 1;
          if (s.phase == Phase.running) s.xp = s.xpNeed;
          s.step(1 / 60);
        }
      }
    }
    expect(without, greaterThan(300));
  });

  group('two together', () {
    test('need both powers, and never count in a duel', () {
      for (final c in Combo.values) {
        final s = walking(hero: falconer, powers: {c.a: 1});
        expect(s.has(c), isFalse);
        expect(s.brings(c.b), contains(c));
        s.powers[c.b] = 1;
        expect(s.has(c), isTrue);
        // already there: a second step brings nothing new
        expect(s.brings(c.b), isEmpty);
        final d = road(duel: true)..powers.addAll({c.a: 1, c.b: 1});
        expect(d.has(c), isFalse);
        expect((road(duel: true)..powers[c.a] = 1).brings(c.b), isEmpty);
      }
    });

    test('are told once, when the second power is chosen', () {
      final s = walking(powers: {Power.twin: 1});
      s
        ..phase = Phase.choosing
        ..offer = [Power.pierce]
        ..choose(Power.pierce);
      expect([for (final e in s.events) if (e.type == Ev.combo) e.id], ['volley']);
      s
        ..events.clear()
        ..phase = Phase.choosing
        ..offer = [Power.pierce]
        ..choose(Power.pierce);
      expect(s.events.where((e) => e.type == Ev.combo), isEmpty);
    });

    test('Two Falcons: two enemies at once', () {
      for (final MapEntry(key: h, value: helper) in animals.entries) {
        int sent(Map<Power, int> powers) {
          final s = walking(hero: h, powers: powers);
          foe(s, at: 180);
          foe(s, at: 240);
          s
            ..helpIn = 0
            ..aim = aimMax
            ..step(1 / 60);
          final all = [for (final e in s.events) if (e.type == Ev.falcon || e.type == Ev.net || e.type == Ev.hound) e.foe!.uid];
          expect(all.toSet(), hasLength(all.length), reason: 'not the same one twice');
          return all.length;
        }

        expect(sent({Power.claw: 1}), 1, reason: helper.name);
        expect(sent({Power.claw: 1, Power.call: 1}), 2, reason: helper.name);
      }
    });

    test('Marked Prey: whoever the animal touched is hurt more, for a while', () {
      final s = walking(hero: falconer, powers: {Power.claw: 1, Power.marksman: 1}), e = foe(s);
      s
        ..helpIn = 0
        ..aim = aimMax;
      for (var i = 0; i < 60 && e.marked <= 0; i++) {
        s.step(1 / 60);
      }
      expect(e.marked, greaterThan(markedTime - 0.1));
      // it is still there after the run was put away and taken out again
      final back = Sim.fromJson(s.toJson(), const Loadout(hero: falconer));
      expect(back.foes.single.marked, closeTo(e.marked, 1e-9));
      for (var i = 0; i < markedTime * 60 + 5; i++) {
        s.helpIn = 9;
        s.step(1 / 60);
      }
      expect(e.marked, lessThanOrEqualTo(0));
    });

    test('Spreading Thorns: they jump from a beaten enemy to the closest one', () {
      for (final on in [false, true]) {
        final s = walking(powers: {Power.thorns: 1, if (on) Power.twin: 1})..aim = aimMax;
        final a = foe(s, hp: 0.0001), near = foe(s, at: 470), far = foe(s, at: 600);
        a
          ..sting = 3
          ..stingDps = 1;
        s.step(1 / 60);
        expect(a.dead, isTrue);
        expect(near.sting > 0, on);
        expect(far.sting > 0, isFalse);
        expect(s.events.any((e) => e.type == Ev.thorn), on);
      }
    });

    test('Thorn Storm: stung enemies are slower', () {
      double way(Map<Power, int> powers, double sting) {
        final s = walking(powers: powers)..aim = aimMax;
        final e = foe(s)
          ..sting = sting
          ..stingDps = 0.001;
        final from = e.x;
        for (var i = 0; i < 60; i++) {
          s.step(1 / 60);
        }
        return from - e.x;
      }

      const both = {Power.thorns: 1, Power.sandstorm: 1};
      expect(way(both, 3) / way(both, 0), closeTo(1 - briarSlow, 0.03));
      expect(way({Power.sandstorm: 1}, 3), closeTo(way({Power.sandstorm: 1}, 0), 1));
    });

    test('Hammer Blow: every fifth shot is one', () {
      final s = walking(powers: {Power.quick: 1, Power.heavy: 1})..aim = aimMax;
      final blows = <bool>[];
      while (blows.length < 20) {
        // nobody may reach him: he shoots into the sky
        s.foes.clear();
        s.step(1 / 60);
        for (final e in s.events) {
          if (e.type == Ev.shot) blows.add(e.value == 2);
        }
        s.events.clear();
      }
      final at = blows.indexOf(true);
      expect(at, inInclusiveRange(0, hammerEvery - 1));
      for (final (i, b) in blows.indexed) {
        expect(b, (i - at) % hammerEvery == 0);
      }
    });
  });

  test('a whole run comes back the same after saving', () {
    for (final h in animals.keys) {
      final a = road(hero: h, seed: 77), bot = Bot(0.6, 3);
      for (var i = 0; i < 60 * 90; i++) {
        bot.play(a, 1 / 60);
        a.step(1 / 60);
      }
      final b = Sim.fromJson(a.toJson(), Loadout(hero: h));
      expect(b.toJson(), a.toJson());
    }
  });

  test('every power and every pair has its words, and those of an animal name it', () {
    for (final ar in [false, true]) {
      final s = S(ar);
      for (final h in [null, ...Helper.values]) {
        final names = {for (final p in Power.values) s.powerName(p, h), for (final c in Combo.values) s.comboName(c, h)};
        expect(names, hasLength(Power.values.length + Combo.values.length), reason: 'no name twice');
        for (final c in Combo.values) {
          expect(s.comboText(c, h), isNotEmpty);
        }
      }
      expect({for (final h in Helper.values) s.powerText(Power.claw, h)}, hasLength(3));
      expect({for (final h in Helper.values) s.comboName(Combo.pair, h)}, hasLength(3));
    }
  });

  testWidgets('the card says what goes together, and the pause screen keeps it', (t) async {
    final p = await Player.open(t, setup: (p) {
      p
        ..lang = 'en'
        ..tutorialDone = true;
    });
    p.app.newRun(seed: 5);
    final sim = p.app.sim!, s = p.app.s;
    sim
      ..powers[Power.twin] = 1
      ..offer = [Power.quick, Power.pierce, Power.wind];
    await p.run(1);
    expect(find.text(s.comboName(Combo.volley)), findsWidgets);
    expect(find.text(s.comboText(Combo.volley)), findsWidgets);
    expect(find.text(s.comboName(Combo.hammer)), findsNothing);
    await t.tapAt(t.getCenter(find.text(s.powerName(Power.pierce))));
    await p.run(0.5);
    expect(sim.has(Combo.volley), isTrue);
    // the big words over the fight
    expect(find.text(s.comboName(Combo.volley)), findsWidgets);
    await p.close();
  });
}
