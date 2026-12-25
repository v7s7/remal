import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/bot.dart';
import 'package:rimal2/core/duel.dart';
import 'package:rimal2/core/ladder.dart';
import 'package:rimal2/core/profile.dart';
import 'package:rimal2/core/sim.dart';

void main() {
  int day(int y, int m, int d) => dayNumber(DateTime(y, m, d));

  test('the server has the same rules', () {
    final js = File('server/worker.js').readAsStringSync();
    int number(String name) => int.parse(RegExp('$name = (\\d+)').firstMatch(js)!.group(1)!);
    expect(number('RULES'), duelRules);
    expect(number('TRIES'), ladderTries);
    expect(number('COUNTED_DAYS'), countedDays);
    expect(js, contains('Math.floor((day + 4) / 7)'));
  });

  test('weeks, months and how long they last', () {
    final sunday = day(2026, 12, 20);
    expect({for (var i = 0; i < 7; i++) weekOf(sunday + i)}, hasLength(1));
    expect(weekOf(sunday + 7), weekOf(sunday) + 1);
    expect([weekEnds(sunday), weekEnds(sunday + 6)], [7, 1]);
    expect(monthOf(day(2027, 1, 1)), monthOf(day(2026, 12, 31)) + 1);
    expect([monthEnds(day(2026, 12, 1)), monthEnds(day(2026, 12, 31)), monthEnds(day(2027, 2, 1))], [31, 1, 28]);
  });

  test('every day has its own road; weapon and world change', () {
    final from = day(2026, 12, 1), seeds = [for (var i = 0; i < 3650; i++) daySeed(from + i)];
    expect(seeds.toSet(), hasLength(3650));
    // the number has to fit into a link and into JavaScript
    expect(seeds.every((s) => s >= 0 && s <= 0x7fffffff), isTrue);
    expect({for (var i = 0; i < 24; i++) (dayArm(from + i), duelEra(daySeed(from + i)))}, hasLength(24));
    expect(dayArm(from), isNot(dayArm(from + 1)));
    expect({for (var i = 0; i < 24; i++) dayArm(from + i)}, hasLength(weapons.length));
  });

  test('neighbouring days send other enemies', () {
    String first(int d) {
      final s = duelSim(daySeed(d), hero: 0, outfit: 0), bot = Bot(0.9, 5), seen = <String>[];
      while (s.time < 25 && s.phase != Phase.lost) {
        if (s.phase == Phase.choosing) s.choose(s.offer.first);
        bot.play(s, duelStep);
        s.step(duelStep);
        for (final f in s.foes) {
          final k = '${f.uid}${f.def.id}';
          if (!seen.contains(k)) seen.add(k);
        }
      }
      return '$seen ${s.time < 25}';
    }

    // the same weapon and world again after 24 days, but another road
    expect({for (final d in [20812, 20836, 20860, 20884]) first(d)}, hasLength(4));
  });

  test('three tries, the best one counts, the best five days add up', () {
    final l = Ladder(), sunday = day(2026, 12, 20);
    expect([l.begin(sunday), l.begin(sunday), l.begin(sunday), l.begin(sunday)], [true, true, true, false]);
    expect(l.triesLeft(sunday), 0);
    expect(l.triesLeft(sunday + 1), ladderTries);
    expect([l.record(sunday, 500, 'a'), l.record(sunday, 400, 'b'), l.record(sunday, 700, 'c')], [true, false, true]);
    expect([l.pointsOn(sunday), l.days[sunday]!.run, l.unsent], [700, 'c', true]);
    for (var i = 1; i < 7; i++) {
      l.record(sunday + i, i * 100, 'x');
    }
    expect(l.weekOn(sunday + 6), 700 + 600 + 500 + 400 + 300);
    expect(l.weekOn(sunday + 7), 0);
  });

  test('the month keeps the furthest', () {
    final l = Ladder(), last = day(2026, 12, 31);
    expect([l.walked(last, 300), l.walked(last, 200), l.metresOn(last)], [true, false, 300]);
    expect([l.metresOn(last + 1), l.walked(last + 1, 50), l.metresOn(last + 1)], [0, true, 50]);
  });

  test('saved with the profile; starting again brings no tries back', () {
    final p = Profile(seed: 1), d = day(2026, 12, 25);
    p.ladder
      ..id = 'abc'
      ..key = 'secret'
      ..group = 'ABCD23'
      ..begin(d)
      ..record(d, 900, 'run')
      ..walked(d, 640);
    var back = Profile.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
    expect(jsonEncode(back.ladder.toJson()), jsonEncode(p.ladder.toJson()));
    back.reset();
    expect([back.ladder.triesLeft(d), back.ladder.id], [ladderTries - 1, 'abc']);
    // a save from before there were lists
    back = Profile.fromJson((jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>)..remove('ladder'));
    expect([back.ladder.id, back.ladder.days.length], ['', 0]);
  });

  test('old days are forgotten, a day later than on the server', () {
    final l = Ladder(), sunday = day(2026, 12, 27);
    for (var d = sunday - 8; d <= sunday; d++) {
      l.record(d, 100, 'x');
    }
    l.tidy(sunday);
    expect(l.days.keys.reduce((a, b) => a < b ? a : b), sunday - 7, reason: 'on Sunday the old week can still be sent');
    l.tidy(sunday + 1);
    expect(l.days.keys, [sunday]);
    l
      ..record(sunday + 400, 100, 'x')
      ..walked(sunday + 400, 100)
      ..tidy(sunday);
    expect([l.days.keys.length, l.month], [1, 0], reason: 'a wrong clock');
  });
}
