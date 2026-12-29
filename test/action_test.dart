// What he does himself besides aiming: the big strike of every hero, the rush, the thief with the purse, the spice jars, the
// boulder over a boss's head, and a road that is never empty for long.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/daily.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/game/hero.dart';
import 'package:rimal/game/run_game.dart';
import 'package:rimal/ui/strike_button.dart';

import 'support/harness.dart';

/// A level where nobody comes by himself, and he aims at the sky.
Sim level(int i, {int hero = 0}) {
  final s = Sim.level(allLevels[i], loadout: Loadout(hero: hero, weapon: 6, rate: 5), seed: 7);
  while (s.phase == Phase.choosing) {
    s.choose(s.offer.first);
  }
  for (var n = 0; n < 600 && s.phase != Phase.running; n++) {
    s.step(1 / 60);
  }
  return s
    ..foes.clear()
    ..jars.clear()
    ..shots.clear()
    ..events.clear()
    ..secondWinds = 0
    ..spawnIn = 999
    ..helpIn = 999
    ..xp = -9999
    ..aim = aimMax;
}

Enemy foe(Sim s, double x, {double hp = 100000, String id = 'hyena', double alt = 0}) {
  final e = Enemy(enemies[id]!, x, alt, hp, hp, 900 + s.foes.length, 0.1)..act = 99;
  s.foes.add(e);
  return e;
}

List<SimEvent> go(Sim s, double seconds, {bool alone = false, bool Function()? until}) {
  final all = <SimEvent>[];
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    s.reload = 0;
    if (alone) s.foes.clear();
    s.step(1 / 60);
    all.addAll(s.events);
    s.events.clear();
    if (until != null && until()) break;
  }
  return all;
}

void main() {
  group('the big strike', () {
    for (final k in Strike.values) {
      test('${k.name}: it helps against everybody it promises to', () {
        final s = level(12, hero: k.index)..aim = -0.1;
        final near = foe(s, 460), far = foe(s, 700), up = foe(s, 600, id: 'crow', alt: 150)..shield = 50;
        s.charge = 1;
        expect(s.canStrike, isTrue);
        expect(s.strike(), isTrue);
        expect(s.charge, 0);
        expect(s.strike(), isFalse, reason: 'only one at a time');
        final x = near.x, seen = go(s, 0.8);
        if (k == Strike.focus) {
          expect(x - near.x, lessThan(near.def.speed * 0.8 * 1.4), reason: 'they are slow');
        } else {
          seen.addAll(go(s, 2));
          expect(near.hp, lessThan(near.maxHp));
          expect(far.hp, lessThan(far.maxHp));
          expect(seen.where((e) => e.type == Ev.hit).every((e) => e.id == 'strike' && e.value > 0), isTrue);
        }
        if (k == Strike.falcons || k == Strike.push) expect(up.shield, 0, reason: 'it breaks shields');
        if (k == Strike.pack) expect(up.hp, up.maxHp, reason: 'dogs do not fly');
        go(s, 6);
        expect(s.blow, isNull, reason: 'it ends');
      });
    }

    test('only when it is full, somebody is there and the level has it', () {
      final s = level(12);
      foe(s, 500);
      s.charge = 0.99;
      expect(s.strike(), isFalse);
      s.charge = 1;
      s.foes.clear();
      expect(s.strike(), isFalse, reason: 'nobody to strike');
      foe(s, stageW + 60);
      expect(s.strike(), isFalse, reason: 'nobody is to be seen yet');
      expect(level(0).strikes, isFalse, reason: 'the first level teaches how to aim');
      expect(level(strikeFrom).strikes, isTrue);
    });

    test('time, everybody he beats and headshots fill it, and it says once that it is ready', () {
      final s = level(12)..charge = 0;
      final e = foe(s, 700);
      go(s, 3);
      expect(s.charge, closeTo(3 * chargeTime, 0.01));
      final before = s.charge;
      e.hp = 1;
      s.shots.add(Shot(e.x - 60, s.enemyBase(e) + e.def.h * 0.5, 900, 0, 50));
      go(s, 0.3, until: () => e.dead);
      expect(e.dead, isTrue);
      expect(s.charge - before, greaterThan(chargeKill * 0.99));
      s.charge = 0.999;
      final f = foe(s, 700);
      final seen = go(s, 1);
      expect(seen.where((e) => e.type == Ev.ready), hasLength(1));
      expect(s.charge, 1);
      expect(f.dead, isFalse);
    });

    test('the tracker: every hit counts as a headshot while it lasts', () {
      final s = level(12, hero: tracker), e = foe(s, 600);
      s.charge = 1;
      s.strike();
      go(s, 0.1);
      s.shots.add(Shot(e.x - 80, s.enemyBase(e) + e.def.h * 0.3, 900, 0, 50));
      go(s, 0.3, until: () => s.headshots > 0);
      expect(s.headshots, 1);
    });

    test('the push breaks boulders in the air', () {
      final s = level(9, hero: Strike.push.index), boss = foe(s, 700, id: eras[0].boss)..act = 0.3;
      go(s, 6, until: () => s.rocks.isNotEmpty);
      expect(s.rocks, isNotEmpty);
      s.charge = 1;
      expect(s.strike(), isTrue);
      final seen = go(s, 0.8, until: () => s.rocks.isEmpty);
      expect(seen.any((e) => e.type == Ev.rockBreak), isTrue);
      expect(boss.dead, isFalse);
    });
  });

  test('nobody is there: the road goes by faster until somebody comes', () {
    final s = level(12);
    final from = s.scroll;
    go(s, 1.5);
    final fast = s.scroll - from;
    foe(s, 700);
    go(s, 0.8);
    final then = s.scroll;
    go(s, 1.5);
    expect(fast, greaterThan((s.scroll - then) * 2.5));
    expect(s.haste, 0);
  });

  group('his steps (the CEO, 27 December 2026: no quick steps at the start)', () {
    Sim start(int kind, int n, bool back) => (kind < 0 ? (kind == -1 ? Sim(era: eras[0], loadout: const Loadout(weapon: 8, rate: 8), seed: n, endless: true) : Daily(n).start()) : Sim.level(allLevels[kind], loadout: const Loadout(weapon: 8, rate: 8), seed: n))..back = back;

    test('a run begins with a calm walk, and still nobody waits for the first one', () {
      for (final back in [false, true]) {
        for (final kind in [-2, -1, for (var i = 0; i < allLevels.length; i++) i]) {
          for (var n = 1; n <= 3; n++) {
            final s = start(kind, n, back), name = '${kind < 0 ? 'road $kind' : 'level ${kind + 1}'}, $n, $back';
            while (s.phase == Phase.choosing) {
              s.choose(s.offer.first);
            }
            var t = 0.0;
            while (t < 1.5 && !s.foes.any((e) => e.front < stageW)) {
              final was = s.ground;
              s.step(1 / 60);
              t += 1 / 60;
              expect((s.ground - was).abs() * 60, lessThan(groundRun(back).abs() * 1.25), reason: name);
            }
            expect(t, inInclusiveRange(0.2, 0.8), reason: name);
          }
        }
      }
    });

    test('in a level he keeps his pace to the end; on the road it changes softly', () {
      for (final kind in [-2, -1, 0, 3, 14]) {
        for (final back in [false, true]) {
          final s = start(kind, 5, back), bot = Bot(1, 5);
          var speed = 0.0, last = s.fullSpeed, most = 0.0, clock = 0.0;
          for (var t = 0.0; t < 60 && s.phase != Phase.won && s.phase != Phase.lost; t += 1 / 60) {
            bot.play(s, 1 / 60);
            final was = s.ground;
            s
              ..events.clear()
              ..step(1 / 60);
            speed = math.max(speed, (s.ground - was).abs() * 60);
            most = math.max(most, (s.fullSpeed - last).abs() / groundRun(back).abs());
            last = s.fullSpeed;
            clock = math.max(clock, s.haste);
          }
          expect(clock, greaterThan(0.2), reason: 'the next one comes sooner');
          if (kind >= 0) expect([speed, most], [closeTo(groundRun(back).abs(), 1e-6), 0], reason: 'level ${kind + 1}');
          // before it was half of his walk in a sixtieth of a second
          expect(most, lessThan(0.4), reason: 'road $kind');
        }
      }
    });
  });

  test('a rush: many small ones, twice in a level, with little health', () {
    final s = level(12), l = s.stage!;
    s.time = l.length * rushAt[0] - 0.05;
    final seen = go(s, 0.5);
    expect(seen.where((e) => e.type == Ev.rush), hasLength(1));
    expect(s.foes, hasLength(rushMany(12)));
    expect(s.foes.every((e) => e.def.id == eras[1].weak), isTrue);
    s.foes.clear();
    s.time = l.length * rushAt[1] - 0.05;
    expect(go(s, 0.5).where((e) => e.type == Ev.rush), hasLength(1));
    s.foes.clear();
    expect(go(s, 1).where((e) => e.type == Ev.rush), isEmpty);
  });

  group('the thief', () {
    test('who hits the purse gets the gold, and it comes only once', () {
      final s = level(12);
      s.time = s.stage!.length * thiefAt;
      final seen = go(s, 3, alone: true);
      expect(seen.where((e) => e.type == Ev.thief), hasLength(1));
      final gold = s.gold;
      final (x, y) = s.purseOf(s.thief!);
      s.shots.add(Shot(x - 60, y, 900, 0, 50));
      final got = go(s, 0.4);
      expect(got.singleWhere((e) => e.type == Ev.purse).value, s.gold - gold);
      expect(s.gold - gold, greaterThanOrEqualTo(purseGold));
      final after = go(s, 8, alone: true);
      expect(s.thief, isNull);
      expect(after.any((e) => e.type == Ev.gone || e.type == Ev.thief), isFalse);
    });

    test('nobody hits it: it is gone, and he loses nothing', () {
      final s = level(12);
      s.time = s.stage!.length * thiefAt;
      final gold = s.gold, seen = go(s, 12, alone: true);
      expect(seen.where((e) => e.type == Ev.gone), hasLength(1));
      expect(s.gold, gold);
    });
  });

  group('the jar', () {
    test('it falls, and whoever stands under it is hurt and dizzy', () {
      final s = level(12);
      go(s, 0.1);
      s.jars
        ..clear()
        ..add(Jar(600));
      final under = foe(s, 610), away = foe(s, 600 + jarWide * 2.2);
      s.shots.add(Shot(540, s.groundAt(600) + jarHigh, 900, 0, 50));
      final seen = go(s, 0.8);
      expect(seen.map((e) => e.type), containsAllInOrder([Ev.jar, Ev.burst]));
      expect(under.dizzy, greaterThan(0));
      expect(under.hp, lessThan(under.maxHp));
      expect(away.dizzy, 0);
      expect(away.hp, away.maxHp);
      final x = under.x;
      go(s, 0.5);
      expect(x - under.x, lessThan(12), reason: 'he only goes with the ground');
      go(s, 4);
      expect(under.dizzy, lessThanOrEqualTo(0));
    });

    for (final back in [false, true]) {
      test('${back ? 'walking back' : 'walking ahead'}: there is always a next one, and none stays for ever', () {
        final s = Sim(era: eras[1], loadout: const Loadout(), seed: 3, endless: true)..back = back;
        while (s.phase == Phase.choosing) {
          s.choose(s.offer.first);
        }
        final seen = <Jar>{};
        for (var i = 0; i < 60 * 90; i++) {
          s
            ..foes.clear()
            ..spawnIn = 9
            ..xp = -99
            ..step(1 / 60)
            ..events.clear();
          seen.addAll(s.jars);
          expect(s.jars.length, lessThanOrEqualTo(1));
        }
        expect(seen.length, greaterThan(3));
      });
    }
  });

  test('a boulder over a boss: who hits it lets it fall on him', () {
    final s = level(9), b = foe(s, 700, id: eras[0].boss)..act = 0.6;
    go(s, 4, until: () => b.lifting > 0.5);
    expect(b.lifting, greaterThan(0.2));
    final (x, y) = s.rockAt(b);
    s.shots.add(Shot(x - 60, y + 6, 1200, 0, 50));
    final seen = go(s, 0.3);
    expect(seen.where((e) => e.type == Ev.bonk), hasLength(1));
    expect(b.dizzy, greaterThan(0));
    expect(b.maxHp - b.hp, inInclusiveRange(1, b.maxHp * 0.13));
    expect(go(s, 1.5).any((e) => e.type == Ev.rock), isFalse, reason: 'he does not throw it any more');
  });

  test('never in a duel and never with a friend', () {
    final d = duelSim(5, hero: 0, outfit: 0);
    expect(d.lively, isFalse);
    expect(d.strikes, isFalse);
    d.charge = 1;
    expect(d.strike(), isFalse);
  });

  test('a run he left halfway goes on with all of it, and an old save without it still opens', () {
    final s = level(12);
    go(s, 0.1);
    s
      ..charge = 0.7
      ..thief = (Thief(500)..t = 2);
    s.jars
      ..clear()
      ..add(Jar(600));
    foe(s, 600).dizzy = 1.5;
    final json = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>, again = Sim.fromJson(json, s.loadout);
    expect(again.charge, 0.7);
    expect(again.jars.single.x, 600);
    expect(again.thief!.x, 500);
    expect(again.foes.single.dizzy, 1.5);
    expect(again.strikesDone, s.strikesDone);
    // also in the middle of a strike
    s.charge = 1;
    expect(s.strike(), isTrue);
    go(s, 0.7);
    final mid = Sim.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>, s.loadout);
    expect([mid.blow!.kind, mid.blow!.t, mid.blow!.struck], [s.blow!.kind, s.blow!.t, s.blow!.struck]);
    json
      ..remove('self')
      ..remove('jars')
      ..remove('thief');
    final old = Sim.fromJson(json, s.loadout);
    for (var i = 0; i < 300; i++) {
      old.step(1 / 60);
    }
    expect(old.charge, greaterThan(0));
  });

  test('what he was told and which thumb he uses stay', () {
    final p = Profile()
      ..told = Told.strike | Told.jar
      ..leftThumb = true;
    final again = Profile.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
    expect(again.told, Told.strike | Told.jar);
    expect(again.leftThumb, isTrue);
  });

  group('in the app', () {
    Future<Player> start(WidgetTester t, {int stage = 5, int told = 255, int hero = 0, int arm = 0, Size size = const Size(844, 390)}) async {
      final p = await Player.open(t, size: size, setup: (p) {
        p
          ..reach(stage)
          ..grant(arm: arm, hero: hero)
          ..told = told;
      });
      p.app.newRun(seed: 5);
      final s = p.app.sim!;
      while (s.phase == Phase.choosing) {
        s.choose(s.offer.first);
      }
      await p.run(5, until: () => s.phase == Phase.running);
      s
        ..foes.clear()
        ..spawnIn = 999
        ..xp = -9999;
      foe(s, 640);
      return p;
    }

    testWidgets('a tap on the button strikes, and a finger that starts there aims on', (t) async {
      final p = await start(t), s = p.app.sim!;
      await p.run(0.3);
      final button = find.byType(StrikeButton);
      expect(button, findsOneWidget);
      s.charge = 0.5;
      await t.tapAt(t.getCenter(button));
      await p.run(0.1);
      expect(s.blow, isNull);
      s.charge = 1;
      await p.run(0.1);
      final aim = s.aim, finger = await t.startGesture(t.getCenter(button));
      await p.run(0.1);
      expect(s.strikesDone, 1);
      for (var i = 0; i < 8; i++) {
        await finger.moveBy(const Offset(0, -9));
        await p.run(1 / 60);
      }
      expect((s.aim - aim).abs(), greaterThan(0.02), reason: 'the same finger aims');
      await finger.up();
      await p.close();
    });

    for (final k in Strike.values) {
      testWidgets('${k.name}: a strike is seen and heard once, not again while it goes on', (t) async {
        final p = await start(t, hero: k.index), s = p.app.sim!..charge = 1;
        await p.run(0.1);
        p.game.strike();
        await p.run(k.time + 0.5, until: () => s.blow == null);
        expect([s.strikesDone, s.blow, p.game.strikesSeen], [1, null, 1]);
        await p.close();
      });
    }

    testWidgets('the spear stands in the sand where it comes down, goes with the ground, and never jumps or flies on below it', (t) async {
      for (final aim in const [-1.0, -0.5, -0.12, 0.05]) {
        final p = await start(t, hero: knight), s = p.app.sim!
          ..foes.clear()
          ..foes.add(Enemy(enemies['hyena']!, 800, 0, 1e6, 1e6, 700, 0.3)..act = 9)
          ..spawnIn = 99
          ..helpIn = 99
          ..aim = aim
          ..charge = 1;
        await p.run(0.1);
        p.game.strike();
        (double, double, double, double, bool)? before;
        var stood = 0, ground = s.slid;
        for (var f = 0; f < 200; f++) {
          await p.run(1 / 60);
          final now = p.game.spearSeen, why = 'aim $aim, picture $f';
          if (now case (final x, final y, _, final deep, final stands)) {
            expect(deep, lessThan(42), reason: '$why: it is in the ground');
            if (before case (final bx, final by, _, _, final did)) {
              expect(math.sqrt(math.pow(x - bx, 2) + math.pow(y - by, 2)), lessThan(spearSpeed / 60 + 6), reason: '$why: it jumps');
              if (did) {
                expect(stands, isTrue, reason: why);
                expect([x - bx, y - by], [closeTo(s.slid - ground, 0.01), closeTo(0, 0.01)], reason: '$why: it slides over the ground');
                stood++;
              }
            }
          }
          before = now;
          ground = s.slid;
        }
        expect(before, isNull, reason: 'the sand has covered it');
        expect(stood, aim > 0 ? 0 : greaterThan(80), reason: 'aim $aim');
        await p.close();
      }
    });

    testWidgets('the four dogs stay with whom they have bitten until he breaks loose, and then they run on', (t) async {
      final p = await start(t, hero: hunter), s = p.app.sim!..charge = 1;
      s.foes.clear();
      for (final (i, x) in const [430.0, 500.0, 590.0, 680.0].indexed) {
        s.foes.add(Enemy(enemies['hyena']!, x, 0, 1e6, 1e6, 700 + i, 0.3)..act = 9);
      }
      s
        ..spawnIn = 99
        ..helpIn = 99;
      await p.run(0.1);
      p.game.strike();
      await p.run(3, until: () => s.foes.every((e) => e.hound));
      await p.run(0.1);
      expect([for (final e in s.foes) p.game.bitten(e)], [true, true, true, true]);
      await p.run(packHold - 0.8);
      expect([for (final e in s.foes) p.game.bitten(e)], [true, true, true, true], reason: 'they still hold, also when the strike itself is over');
      await p.run(3, until: () => !s.foes.any((e) => e.net > 0));
      await p.run(0.1);
      expect(s.foes.any(p.game.bitten), isFalse);
      await p.close();
    });

    // the owner saw arrows come down while his own were still going up ("please dont make these mistakes"), and then steep ones after a
    // flat shot ("aim up more, so the arrows like real coming from the arrow sent")
    for (final (name, size) in const [('a phone', Size(844, 390)), ('a tablet', Size(1180, 820)), ('an upright phone', Size(390, 844))]) {
      for (final (arm, hero) in const [(0, 0), (4, 0)]) {
        testWidgets('rain, weapon $arm, $name: his arrows go up and out of the picture, and the same ones come down on the same curve', (t) async {
          final p = await start(t, size: size, arm: arm, hero: hero), s = p.app.sim!..charge = 1;
          s.foes.clear();
          for (final (i, x) in const [430.0, 560.0, 700.0, 860.0].indexed) {
            s.foes.add(Enemy(enemies[i == 2 ? 'vulture' : 'hyena']!, x, i == 2 ? 170 : 0, 4000, 4000, 700 + i, 0.3)..act = 9);
          }
          await p.run(0.1);
          final g = p.game..strike();
          // the tip or the end of an arrow in the picture
          bool seen((double, double, double, double) a) => g.baseY - a.$2 > 0 || g.baseY - (a.$2 - HeroPainter.arrowLong * math.sin(a.$3)) > 0;
          var lastUp = -1.0, firstDown = -1.0, most = 0, hits = 0, steep = 9.0, flat = 0.0;
          var tips = <(double, double, double, double)>[], ups = <(double, double, double, double)>[];
          for (var f = 0; f < 170 && s.blow != null; f++) {
            final at = s.blow!.t, before = {for (final e in s.foes) e.uid: e.hp};
            await p.run(1 / 60);
            final now = s.blow?.t ?? at + 1 / 60, up = g.rising, down = g.falling, why = 'at ${now.toStringAsFixed(3)}';
            if (up.any(seen)) lastUp = now;
            if (down.any(seen) && firstDown < 0) firstDown = now;
            expect(up.any(seen) && down.any(seen), isFalse, reason: '$why some go up and some come down');
            // nothing begins in the middle of the sky: whoever is new was sent by him a moment ago, or comes in at the upper edge
            for (final a in down.where(seen)) {
              final near = tips.any((b) => (b.$1 - a.$1).abs() < 26 && b.$2 > a.$2 && b.$2 - a.$2 < 60);
              expect(near, isTrue, reason: '$why an arrow is at $a, and before: $tips');
              steep = math.min(steep, -a.$3);
            }
            for (final a in up.where(seen)) {
              final near = ups.any((b) => (b.$1 - a.$1).abs() < 20 && a.$2 > b.$2 && a.$2 - b.$2 < 60) || a.$4 < 70 && (a.$1 - s.me.x).abs() < 90 && a.$2 < 230;
              expect(near, isTrue, reason: '$why an arrow is at $a, and before: $ups');
              flat = math.max(flat, a.$3);
              // the curve makes them flatter on their way to the top
              expect(a.$3, greaterThan((a.$4 < 70 ? 60 : 40) * math.pi / 180), reason: '$why he sends them up steeply');
            }
            most = math.max(most, up.length);
            for (final e in s.foes) {
              if (e.hp < before[e.uid]! - s.loadout.strength * rainHit * 0.9) {
                hits++;
                // the moment before, the tip of one of them was just over the place where it goes in
                final base = s.enemyBase(e), w = e.def.w * 0.5 + 14;
                expect(tips.any((a) => (a.$1 - e.x).abs() < w && a.$2 > base && a.$2 < base + e.def.h + 45), isTrue, reason: '$why ${e.def.id} is hit, and nothing came down on him: $tips');
              }
            }
            (tips, ups) = (down, up);
          }
          // three bundles went up, and as many come down as steeply as they went up
          expect(most, rainWaves * Throw.bundle.length);
          expect(steep, greaterThan(50 * math.pi / 180));
          expect(flat, greaterThan(80 * math.pi / 180));
          expect(lastUp, greaterThan(rainGo + rainEvery * (rainWaves - 1) + 0.15), reason: 'they have to be seen going up');
          expect(firstDown - lastUp, greaterThan(0.05), reason: 'last up $lastUp, first down $firstDown');
          expect(hits, greaterThanOrEqualTo(10));
          // ignore: avoid_print
          print('$name $arm: last up ${lastUp.toStringAsFixed(3)}, first down ${firstDown.toStringAsFixed(3)}, ${(steep * 57.3).round()} to ${(flat * 57.3).round()} degrees, $hits hits');
          await p.close();
        });
      }
    }

    testWidgets('on a computer the space bar strikes', (t) async {
      final p = await start(t), s = p.app.sim!..charge = 1;
      await p.run(0.1);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await p.run(0.1);
      expect(s.strikesDone, 1);
      await p.close();
    });

    testWidgets('the first time it is shown to him, and then never again', (t) async {
      final p = await start(t, told: 0), s = p.app.sim!..charge = 1;
      await p.run(0.5);
      expect(p.game.strikeHint, isTrue);
      p.game.strike();
      expect(p.app.profile.told & Told.strike, isNot(0));
      await p.run(0.2);
      expect(p.game.strikeHint, isFalse);
      await p.run(3);
      s.charge = 1;
      await p.run(0.5);
      expect(p.game.strikeHint, isFalse);
      await p.close();
    });

    testWidgets('the button stands on the side of the thumb that does not aim', (t) async {
      final p = await start(t);
      await p.run(0.2);
      final left = t.getCenter(find.byType(StrikeButton)).dx;
      p.app.profile.leftThumb = true;
      await p.run(0.3);
      expect(t.getCenter(find.byType(StrikeButton)).dx, greaterThan(left + 400));
      await p.close();
    });

    testWidgets('the first level has no button', (t) async {
      final p = await start(t, stage: 0);
      await p.run(0.2);
      expect(find.byType(StrikeButton), findsNothing);
      await p.close();
    });
  });

  test('every strike has a time to see it, and the numbers of a rush stay small', () {
    expect(Strike.values, hasLength(heroes.length));
    expect(Strike.values.map((k) => k.time).reduce(math.max), lessThan(8));
    expect([for (var i = 0; i < allLevels.length; i++) rushMany(i)].reduce(math.max), lessThanOrEqualTo(8));
  });
}
