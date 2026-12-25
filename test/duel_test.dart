import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/bot.dart';
import 'package:rimal2/core/daily.dart';
import 'package:rimal2/core/duel.dart';
import 'package:rimal2/core/exact.dart' as exact;
import 'package:rimal2/core/sim.dart';

/// Plays and writes down who came, world by world.
///
/// Those a boss calls are left out: he does that when he is angry, and that
/// depends on the player. So in a world only the enemies before the boss count,
/// and nobody who came out of another one, like the man off a fallen camel.
List<List<String>> met(Sim s, double skill, {double time = 200}) {
  final bot = Bot(skill, (skill * 1000).round()), seen = <int>{}, worlds = [<String>[]];
  for (var t = 0.0; t < time && s.phase != Phase.lost && s.phase != Phase.won; t += 1 / 60) {
    bot.play(s, 1 / 60);
    final lap = s.lap;
    s.step(1 / 60);
    if (s.lap > lap) {
      worlds.add([]);
      // whoever came in the moment the boss fell still belongs to his world
      seen.addAll([for (final e in s.foes) e.uid]);
    }
    seen.addAll([for (final e in s.events) if (e.type == Ev.leave) e.foe!.uid]);
    s.events.clear();
    for (final e in s.foes) {
      if (seen.add(e.uid) && (!s.bossOut || e.def.isBoss)) worlds.last.add('${e.def.id} ${e.alt.round()} ${(e.seed * 1000).round()}');
    }
  }
  return worlds;
}

DuelRun named(DuelRun r, String name) => DuelRun(seed: r.seed, name: name, hero: r.hero, outfit: r.outfit, picks: r.picks, aims: r.aims);

void main() {
  test('the trainers get stronger, and the first is easy', () {
    final points = [for (var k = 1; k <= trainers; k++) Rival(trainerRun(k)).finish()];
    for (var k = 1; k < trainers; k++) {
      expect(points[k], greaterThan(points[k - 1]), reason: 'trainer ${k + 1}. After a change of the rules run tool/trainers.dart again');
    }
    expect(points.first, inInclusiveRange(250, 500));
    expect(points.last, inInclusiveRange(1600, 2200));
  });

  test('two players meet the same enemies in a duel', () {
    for (var seed = 1; seed <= 24; seed++) {
      final a = met(duelSim(seed, hero: 0, outfit: 0), 0.2).single, b = met(duelSim(seed, hero: 3, outfit: 1), 0.95).single;
      final n = math.min(a.length, b.length);
      expect(n, greaterThan(5), reason: 'road $seed');
      expect(a.take(n), b.take(n), reason: 'road $seed');
    }
  });

  test('the daily challenge is the same road for everybody, also after a boss', () {
    var later = 0;
    // from the day on which all kinds take turns
    const from = Daily.laterFrom;
    for (var day = from; day < from + Daily.kinds; day++) {
      final a = met(Daily(day).start(), 0.75), b = met(Daily(day).start(), 1);
      for (var w = 0; w < math.min(a.length, b.length); w++) {
        final n = math.min(a[w].length, b[w].length);
        expect(a[w].take(n), b[w].take(n), reason: 'day $day, world $w');
        if (w > 0 && n > 3) later++;
      }
    }
    expect(later, greaterThan(3), reason: 'some of them must get past a boss');
  });

  test('a run in a link comes out the same on the other side', () {
    for (var i = 0; i < 20; i++) {
      final run = named(playDuel(0.1 + 0.09 * (i % 11), 5 + i * 104729, hero: i % 5, outfit: i % 3), 'عبدالعزيز');
      final first = Rival(run)..finish();
      final read = DuelRun.read('لعبت ضدك https://example.com/#d=${run.code}\nاغلبني')!, second = Rival(read)..finish();
      expect(read.name, 'عبدالعزيز');
      expect((read.seed, read.hero, read.outfit), (run.seed, run.hero, run.outfit));
      expect((second.sim.points, second.sim.kills, second.sim.headshots, second.sim.time, second.sim.scroll), (first.sim.points, first.sim.kills, first.sim.headshots, first.sim.time, first.sim.scroll));
      expect(run.code.length, lessThan(600));
    }
  });

  test('a broken link is refused, one from another version is named', () {
    final code = playDuel(0.3, 77).code;
    expect(DuelRun.read(code), isNotNull, reason: 'the code alone is enough');
    for (final bad in ['', 'hello', 'd=abc', code.substring(0, code.length - 9), code.replaceRange(30, 31, code[30] == 'A' ? 'B' : 'A')]) {
      expect(DuelRun.read(bad), isNull, reason: bad);
    }
  });

  test('names are short and cannot turn the writing round', () {
    expect(cleanName('  أبو   فهد \n'), 'أبو فهد');
    expect(cleanName('abc\u202Edef<b>'), 'abc def b');
    expect(cleanName('a' * 40).length, 12);
    expect(cleanName('\u200f\u200e'), '');
  });

  test('every hero is equally strong in a duel', () {
    for (var seed = 0; seed < 8; seed++) {
      final all = {for (var h = 0; h < heroes.length; h++) () {
        final l = duelSim(seed, hero: h, outfit: 0);
        return (l.damage, l.fireRate, l.loadout.headMul(), l.secondWinds);
      }()};
      expect(all, hasLength(1), reason: 'road $seed');
    }
  });

  test('a duel ends after its time and pays no gold', () {
    final s = duelSim(3, hero: 0, outfit: 0), bot = Bot(1, 9);
    while (s.phase != Phase.won && s.phase != Phase.lost) {
      bot.play(s, duelStep);
      s.step(duelStep);
    }
    expect(s.gold, 0);
    expect(s.chests, isEmpty);
    expect(s.time, lessThanOrEqualTo(duelTime + duelStep));
    expect(s.points, greaterThan(0));
  });

  test('our own sine and angles are right', () {
    for (var i = -4000; i <= 4000; i++) {
      final a = i * 0.0137;
      expect(exact.sin(a), closeTo(math.sin(a), 1e-11));
      expect(exact.cos(a), closeTo(math.cos(a), 1e-11));
    }
    for (var i = 0; i < 720; i++) {
      final a = i * math.pi / 360, y = math.sin(a) * 7, x = math.cos(a) * 7;
      expect(math.cos(exact.atan2(y, x) - math.atan2(y, x)), closeTo(1, 1e-12), reason: '$a');
      expect(exact.atan2(y, x).abs(), lessThanOrEqualTo(math.pi + 1e-9));
    }
    expect(exact.power(1.5, 0), 1);
    expect(exact.power(1.5, 3), 3.375);
  });

  test('the rules of a duel are still the ones of its version', () {
    final points = [for (var i = 0; i < 8; i++) Rival(playDuel(0.4 + 0.1 * i / 2, 40 + i)).finish()];
    expect([duelRules, ...points], [1, 1204, 150, 1363, 858, 1066, 1445, 1685, 1360], reason: 'A number or a rule of the duel changed. Links that friends already sent would come out differently: raise duelRules in duel.dart, then write the new points here.');
  });
}
