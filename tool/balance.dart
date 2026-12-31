// ignore_for_file: avoid_print
import 'dart:isolate';
import 'dart:math' as math;

import 'package:rimal/core/balance.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/daily.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';

/// How far bots of different skill get. All tables run at the same time.
///
/// dart run tool/balance.dart 0        world 1 (0, 1 or 2; nothing = all)
/// dart run tool/balance.dart weapons  every weapon in the middle of the game
/// dart run tool/balance.dart power    how much health every weapon can beat, against the power it shows
///                                     (power raw: without the ladder, for [WeaponDef.raw]; power 9 12: only these weapons)
/// dart run tool/balance.dart cards    how much more health every power card can beat, at its first, second and third step
///                                     (cards twin pierce: only these)
/// dart run tool/balance.dart heroes   every hero in the middle of the game
/// dart run tool/balance.dart road     metres on the endless road
/// dart run tool/balance.dart daily    metres in every kind of daily challenge
/// dart run tool/balance.dart duel     points of ten players in a duel, clumsy to sharp, and how often they fall
/// dart run tool/balance.dart hard     tries for every hard level, right after its world
/// dart run tool/balance.dart stars    can the goals of every level be reached, weak or strong?
/// dart run tool/balance.dart whole    the whole game: how many tries every level takes
///                                     (whole free: for players who never buy a gun)
///                                     (whole weapon, whole rate, whole income: for players who never buy that upgrade)
///                                     (whole day: for players who take every prize of a day, after every 14 runs)
/// dart run tool/balance.dart endless  the three upgrades far beyond the last level: what a run on the endless road pays,
///                                     what a level costs, and the hours of play to come there
/// dart run tool/balance.dart shuffle  what other cards are worth to somebody who always takes the best one: levels won and metres, with and without
/// dart run tool/balance.dart spend    is every upgrade worth its gold? Twenty hours of play with seven ways to spend it
Future<void> main(List<String> args) async {
  final what = args.isEmpty ? 'all' : args.first;
  if (what == 'duel') {
    print(' player | points: low middle high | stood to the end | beats the one before | letters in the link');
    final rows = await Future.wait([for (var k = 1; k <= trainers; k++) Isolate.run(() => _duel(k))]);
    for (var k = 0; k < rows.length; k++) {
      final r = rows[k], points = [for (final x in r) x.$1]..sort(), letters = [for (final x in r) x.$3]..sort();
      final won = k == 0 ? 0 : [for (var i = 0; i < r.length; i++) if (r[i].$1 > rows[k - 1][i].$1) 1].length;
      print('${'${k + 1}'.padLeft(7)} | ${[0.1, 0.5, 0.9].map((q) => '${points[(points.length * q).floor()]}'.padLeft(6)).join()} | ${(100 * r.where((x) => x.$2).length / r.length).round()}% | ${k == 0 ? '-' : '${(100 * won / r.length).round()}%'} | ${letters[letters.length ~/ 2]}, at most ${letters.last}');
    }
    // the same strength for both, whatever weapon the seed picks
    final arms = <int, List<int>>{};
    for (var i = 0; i < 48; i++) {
      (arms[duelArm(i)] ??= []).add(Rival(playDuel(0.6, i)).finish());
    }
    for (final a in arms.entries) {
      print('weapon ${a.key}: ${a.value.reduce((x, y) => x + y) ~/ a.value.length} points for player 6');
    }
    return;
  }
  if (what == 'power') {
    await _powers(raw: args.contains('raw'), only: {for (final a in args) ?int.tryParse(a)});
    return;
  }
  if (what == 'shuffle') {
    for (final skill in [0.3, 0.7]) {
      final [a, b] = await Future.wait([for (final mixes in [false, true]) Isolate.run(() => _shuffle(skill, mixes, args.length > 1 ? int.parse(args[1]) : 5))]);
      print('skill $skill: levels won ${a.$1.toStringAsFixed(1)}% without, ${b.$1.toStringAsFixed(1)}% with other cards   road ${a.$2.round()} m, ${b.$2.round()} m');
    }
    return;
  }
  if (what == 'cards') {
    await _cards(args.skip(1).toSet());
    return;
  }
  if (what == 'daily') {
    for (var i = 0; i < Daily.kinds; i += 6) {
      final lines = await Future.wait([for (var k = i; k < Daily.kinds && k < i + 6; k++) Isolate.run(() => _daily(k))]);
      lines.forEach(print);
    }
    return;
  }
  if (what == 'hard') {
    for (final lines in await Future.wait([for (final skill in [0.0, 0.3, 0.7, 1.0]) Isolate.run(() => _whole(skill, hard: true))])) {
      print(lines);
    }
    return;
  }
  if (what == 'stars') {
    for (var w = 0; w < eras.length; w++) {
      final lines = await Future.wait([for (var n = 0; n < levelsPerWorld; n++) Isolate.run(() => _stars(allLevels[w * levelsPerWorld + n]))]);
      lines.forEach(print);
    }
    return;
  }
  if (what == 'endless') {
    await _endless();
    return;
  }
  if (what == 'spend') {
    await _spend();
    return;
  }
  if (what == 'whole') {
    final lines = await Future.wait([for (final skill in [0.0, 0.3, 0.7, 1.0]) Isolate.run(() => _whole(skill, free: args.contains('free'), day: args.contains('day'), without: Upgrade.values.where((u) => args.contains(u.name)).firstOrNull))]);
    lines.forEach(print);
    return;
  }
  final jobs = <(String, int, Loadout, bool)>[
    if (what == 'weapons')
      for (final era in [0, 2, 4])
        for (final w in weapons) ('world ${era + 1} weapon ${w.id}', era, Loadout(weapon: 3 + 2 * era, rate: 3 + era, arm: w.id), false)
    else if (what == 'heroes')
      for (final era in [0, 2, 4])
        for (var h = 0; h < heroes.length; h++) ('world ${era + 1} ${heroes[h].id}', era, Loadout(weapon: 3 + 2 * era, rate: 3 + era, hero: h), false)
    else if (what == 'road')
      for (final (w, r, arm) in [(2, 2, 0), (6, 5, 1), (10, 8, 5), (15, 12, 6), (22, 12, 9), (22, 12, 12)]) ('road weapon $w rate $r power ${weaponPower(arm)}', 0, Loadout(weapon: w, rate: r, arm: arm), true)
    else
      for (final era in what == 'all' ? [for (final e in eras) e.id] : [int.parse(what)])
        for (final (w, r) in [(0, 0), (2, 2), (4, 3), (6, 5), (9, 7)]) ('world ${era + 1} weapon $w rate $r', era, Loadout(weapon: w, rate: r, arm: era == 1 ? firstGun : 0), false),
  ];
  for (var i = 0; i < jobs.length; i += 6) {
    final lines = await Future.wait([for (final j in jobs.skip(i).take(6)) Isolate.run(() => _table(j))]);
    lines.forEach(print);
  }
}

/// What a weapon is worth: the health of the enemies at which it wins half of the
/// levels, in every world, for two players. The first bow is 40.
Future<void> _powers({required bool raw, required Set<int> only}) async {
  print('weapon | shows | is worth | world 1 to ${eras.length}');
  final all = <List<double>>[];
  for (final arm in [for (final w in weapons) if (w.id == 0 || only.isEmpty || only.contains(w.id)) w.id]) {
    all.add(await Future.wait([for (var w = 0; w < eras.length; w++) Isolate.run(() => _health(arm, w, raw))]));
    String shown(double v) => (40 * v).toStringAsFixed(raw ? 1 : 0).padLeft(4);
    final now = [for (var w = 0; w < eras.length; w++) math.exp(all.last[w] - all.first[w])];
    final mean = math.exp(now.map(math.log).reduce((a, b) => a + b) / now.length);
    print('${'$arm'.padLeft(6)} | ${'${weaponPower(arm)}'.padLeft(5)} | ${shown(mean).padLeft(8)} | ${now.map(shown).join(' ')} | ${mean.toStringAsFixed(3)}');
  }
}

/// What every power is worth in the levels: how many times the health he beats when he has it from the start and never gets
/// another one but a second wind, with a bow, a musket and a late gun.
Future<void> _cards(Set<String> only) async {
  const arms = [(0, 0), (2, 4), (4, 10)];
  final what = <String, List<Map<Power, int>>>{
    for (final p in Power.values)
      if (!p.helps && p != Power.trade && p != Power.eagle) p.name: [for (var n = 1; n <= p.max; n++) {p: n}],
    'twin + pierce': [for (var n = 1; n <= 3; n++) {Power.twin: n, Power.pierce: n}],
  };
  if (only.isNotEmpty) what.removeWhere((name, _) => !only.contains(name));
  Future<double> worth(Map<Power, int> with_) async {
    final all = [for (final (w, arm) in arms) _health(arm, w, false, with_: with_, runs: 150)];
    return all.reduce((a, b) => a + b) / all.length;
  }

  final none = await worth(const {}), names = what.keys.toList();
  print('power          | step 1, 2, 3: times the health');
  for (var i = 0; i < names.length; i += 6) {
    final rows = await Future.wait([for (final n in names.skip(i).take(6)) Isolate.run(() async => [for (final w in what[n]!) await worth(w)])]);
    for (final (k, r) in rows.indexed) {
      print('${names[i + k].padRight(14)} | ${r.map((v) => math.exp(v - none).toStringAsFixed(2)).join('  ')}');
    }
  }
}

/// He walks the ten levels of a world again and again. After a win the enemies get
/// a little more health, after a loss a little less, so it settles where he wins
/// every other time. Returns the logarithm of that health.
double _health(int arm, int world, bool raw, {Map<Power, int>? with_, int runs = 300}) {
  const settle = 40;
  var sum = 0.0;
  for (final skill in [0.3, 0.7]) {
    var h = 0.0, seen = 0.0;
    for (var i = 0; i < runs; i++) {
      final l = allLevels[world * levelsPerWorld + i % levelsPerWorld], level = 4 + (l.index * 0.52).round();
      final load = Loadout(weapon: level, rate: math.min(handLevel, level), arm: arm, worn: (Profile()..reach(l.index, step: 2)).worn, lent: raw);
      final sim = Sim.level(l, loadout: load, seed: i * 17 + 3, ease: math.exp(h));
      if (with_ != null) {
        // the card at the start is the same for everybody, and no other comes
        sim
          ..offer = [Power.wind]
          ..choose(Power.wind)
          ..powers.addAll(with_)
          ..xp = -1e9;
      }
      final s = runToEnd(sim, Bot(skill, i * 31 + 5), 1500);
      h += (s.phase == Phase.won ? 1 : -1) * (i < settle ? 0.2 : 0.07);
      if (i >= settle) seen += h;
    }
    sum += seen / (runs - settle) / 2;
  }
  return sum;
}

/// Players after the last level, with all three upgrades equally high. Between two
/// lines the hours are added up with the middle of both.
Future<void> _endless() async {
  print('level | metres | minutes | gold of a run | price | levels a run buys | hours so far (three upgrades) | gift of day 7, a mission');
  const at = [22, 35, 50, 75, 100, 200, 400, 1000, 3000, 10000, 100000];
  final rows = await Future.wait([for (final n in at) Isolate.run(() => _roadPay(n))]);
  var hours = 0.0;
  for (final (i, (metres, seconds, gold)) in rows.indexed) {
    double each(int k) => upgradeCost(at[k]) / rows[k].$3 * rows[k].$2 / 3600;
    if (i > 0) hours += 3 * (at[i] - at[i - 1]) * (each(i) + each(i - 1)) / 2;
    final worth = levelWorth(at[i], at[i], at[i]);
    print('${'${at[i]}'.padLeft(6)} | ${metres.round()} | ${(seconds / 60).toStringAsFixed(1)} | ${gold.round()} | ${upgradeCost(at[i])} | ${(gold / upgradeCost(at[i])).toStringAsFixed(1)} | ${hours.toStringAsFixed(0)} | ${giftAmount(7, eras.length, worth)}, ${Mission(MissionKind.kills, 6).reward(worth)}');
  }
}

(double, double, double) _roadPay(int level) {
  final p = Profile()..reach(allLevels.length, step: 8);
  var metres = 0.0, seconds = 0.0, gold = 0.0;
  const runs = 24;
  for (var i = 0; i < runs; i++) {
    final s = runToEnd(Sim(era: eras[0], loadout: Loadout(weapon: level, rate: level, income: level, arm: [9, 11, 12][i % 3], marks: 999, worn: p.worn), seed: i * 17 + 3, endless: true), Bot([0.3, 0.7][i % 2], i * 31 + 5), 6000);
    metres += s.metres / runs;
    // the clock of a run begins again in every world, the way does not
    seconds += s.scroll / walkSpeed / runs;
    gold += s.gold / runs;
  }
  return (metres, seconds, gold);
}

/// Is every upgrade worth its gold? Players who have finished the last level walk
/// the Endless Road for twenty hours and spend their gold in different ways. Who buys all
/// three evenly has to be among the best, and who leaves one out behind him.
Future<void> _spend() async {
  const ways = {'all three': [1, 1, 1], 'no weapon': [0, 1, 1], 'no fire rate': [1, 0, 1], 'no income': [1, 1, 0], 'twice the weapon': [2, 1, 1], 'twice the fire rate': [1, 2, 1], 'twice the income': [1, 1, 2]};
  final lines = await Future.wait([for (final w in ways.entries) Isolate.run(() => _spent(w.key, w.value))]);
  lines.forEach(print);
}

String _spent(String name, List<int> way) {
  final p = Profile()..reach(allLevels.length, step: 8);
  for (final u in Upgrade.values) {
    p.levels[u] = steepLevel;
  }
  var hours = 0.0, seed = 5;
  final metres = <int>[], text = StringBuffer(name.padRight(20));
  final stops = [3, 10, 20];
  while (stops.isNotEmpty) {
    seed += 31;
    final s = runToEnd(Sim(era: eras[0], loadout: p.loadout(0).wearing(arm: 9, hero: 0, outfit: 0), seed: seed, endless: true), Bot([0.3, 0.7][seed % 2], seed * 7 + 13), 6000);
    p.payRun(s);
    metres.add(s.metres);
    hours += s.scroll / walkSpeed / 3600;
    while (true) {
      final u = [for (final (i, u) in Upgrade.values.indexed) if (way[i] > 0) (p.level(u) / way[i], u)].reduce((a, b) => a.$1 <= b.$1 ? a : b).$2;
      if (!p.canBuy(u)) break;
      p.buy(u);
    }
    if (hours < stops.first) continue;
    final last = metres.sublist(metres.length * 2 ~/ 3);
    text.write(' | ${stops.removeAt(0)} h: ${[for (final u in Upgrade.values) p.level(u)].join('/')} ${(last.reduce((a, b) => a + b) / last.length).round()} m');
  }
  return '$text';
}

/// New players who spend their gold and material after every run: how many
/// tries every level takes, and how far they get on the endless road after it.
/// They take the strongest weapon they own, and buy the next stronger gun as soon
/// as they have the gold, unless they play [free].
String _whole(double skill, {bool hard = false, bool free = false, bool day = false, Upgrade? without}) {
  const players = 16, most = 30;
  final tries = [for (final _ in allLevels) <int>[]], near = [for (final _ in allLevels) <double>[]], stars = [for (final _ in allLevels) <int>[]], heads = [for (final _ in allLevels) <int>[]], arms = [for (final _ in allLevels) <int>[]], power = [for (final _ in allLevels) <int>[]];
  final minutes = <double>[], early = <double>[], first = <int>[], tenth = <int>[], weapon = <int>[];
  var walls = 0;
  for (var i = 0; i < players; i++) {
    final p = Profile(seed: i + 1);
    var seed = i * 977 + 11, time = 0.0, runs = 0;
    Sim run({LevelDef? level, bool hard = false}) {
      final era = level?.world ?? 0;
      p.useArm(p.bestArm);
      final load = p.loadout(era).wearing(arm: p.arm, hero: 0, outfit: 0);
      seed += 31;
      final sim = level != null ? Sim.level(level, loadout: load, seed: seed, ease: p.ease(level.index, hard: hard), hard: hard) : Sim(era: eras[0], loadout: load, seed: seed, endless: true);
      if (level != null) sim.charge = p.chargeAt(level.index, hard: hard);
      final s = runToEnd(sim, Bot(skill, seed * 7 + 13), 1500);
      p.payRun(s);
      if (day && ++runs % 14 == 0) {
        final e = p.erasUnlocked, w = p.dayWorth;
        p.gold += giftAmount(runs ~/ 14, e, w) + dailyReward(1, e, w) + dailyReward(2, e, w) + p.onlineRow.reduce((a, b) => a + b) + 2 * caravanLoad(e, w) + p.chestLoad;
      }
      for (var w = 0; w < eras.length; w++) {
        p.takeStars(w);
      }
      p.felled.keys.forEach(p.takeBook);
      p.advance(MissionKind.kills, s.kills);
      p.advance(MissionKind.headshots, s.headshots);
      p.advance(MissionKind.streak, s.bestStreak);
      p.advance(MissionKind.bosses, s.bossKills);
      if (level != null && s.phase == Phase.won) p.advance(MissionKind.levels, 1);
      p.wearBest();
      while (true) {
        final g = [for (final g in p.wears.values) if (p.canImprove(g)) g];
        final u = [for (final u in Upgrade.values) if (u != without && p.canBuy(u)) u]..sort((a, b) => p.cost(a).compareTo(p.cost(b)));
        final guns = [for (final w in weapons) if (!free && w.price > 0 && w.power > weaponPower(p.bestArm)) w]..sort((a, b) => a.price.compareTo(b.price));
        if (guns.isNotEmpty && p.buyArm(guns.first.id)) continue;
        if (g.isNotEmpty) {
          p.improve(g.first);
        } else if (u.isNotEmpty) {
          p.buy(u.first);
        } else {
          return s;
        }
      }
    }

    // with [hard]: every world once, then its hard levels, then the next world
    final order = [
      for (var w = 0; w < eras.length; w++)
        for (final again in [false, if (hard) true])
          for (final l in allLevels.where((l) => l.world == w)) (l, again),
    ];
    for (final (l, again) in order) {
      for (var n = 1; ; n++) {
        final s = run(level: l, hard: again);
        time += s.time;
        if (s.phase != Phase.won && n < most) continue;
        if (again != hard) break;
        if (s.phase != Phase.won) walls++;
        tries[l.index].add(n);
        near[l.index].add(s.closest / unitsPerMetre);
        stars[l.index].add(s.stars);
        heads[l.index].add(s.headKills);
        arms[l.index].add(p.level(Upgrade.weapon));
        power[l.index].add(weaponPower(p.bestArm));
        if (l.index == 29) early.add(time / 60);
        break;
      }
    }
    minutes.add(time / 60);
    weapon.add(p.level(Upgrade.weapon));
    final road = [for (var k = 0; k < 6; k++) run().metres];
    first.add(road.first);
    tenth.add(road.reduce(math.max));
  }
  T mid<T extends num>(List<T> l) => (l..sort())[l.length ~/ 2];
  double avg(List<num> l) => l.fold<double>(0, (a, b) => a + b) / l.length;
  final out = StringBuffer('skill $skill: ${mid(minutes).toStringAsFixed(0)} min (${mid(early).toStringAsFixed(0)} for the first 30 levels), weapon ${mid(weapon)}, road ${mid(first)} m, best of six ${mid(tenth)} m, not won after $most tries: $walls of ${players * allLevels.length}\n');
  for (var w = 0; w < eras.length; w++) {
    final at = [for (var n = 0; n < levelsPerWorld; n++) w * levelsPerWorld + n];
    out.writeln('  world ${w + 1} tries ${[for (final i in at) avg(tries[i]).toStringAsFixed(1)].join(' ')}  = ${at.fold(0.0, (a, i) => a + avg(tries[i])).toStringAsFixed(0)}, most ${at.map((i) => tries[i].reduce(math.max)).reduce(math.max)}'
        '  | closest m ${[for (final i in at) mid(near[i]).toStringAsFixed(0)].join(' ')}  | weapon ${[for (final i in at) mid(arms[i])].join(' ')}  | power ${[for (final i in at) mid(power[i])].join(' ')}  | headshots ${[for (final i in at) mid(heads[i])].join(' ')}  | stars ${[for (final i in at) avg(stars[i]).toStringAsFixed(1)].join(' ')}');
  }
  return out.toString();
}

/// The two goals of a level, for a player as strong as he is when he comes
/// there, and for one who comes back at the end of the game with any weapon:
/// how many he beats, how many with a headshot, and how often he gets the star.
String _stars(LevelDef l) {
  final line = StringBuffer('level ${l.index + 1} heads ${l.heads} near ${l.near}: ');
  for (final (name, weapon, gearStep) in [('then', 4 + (l.index * 0.52).round(), 2), ('later', 20, 6)]) {
    final p = Profile()..reach(name == 'then' ? l.index : allLevels.length, step: gearStep);
    for (final skill in [0.3, 0.7, 1.0]) {
      final kills = <int>[], heads = <int>[], near = <double>[];
      for (var i = 0; i < 48; i++) {
        final s = runToEnd(Sim.level(l, loadout: Loadout(weapon: weapon, rate: math.min(12, weapon), arm: name == 'then' ? [1, 6, 10, 9, 9, 9, 11][l.world] : i % weapons.length, worn: p.worn), seed: i * 17 + 3), Bot(skill, i * 31 + 5), 1500);
        if (s.phase != Phase.won) continue;
        kills.add(s.kills);
        heads.add(s.headKills);
        near.add(s.closest / unitsPerMetre);
      }
      if (kills.isEmpty) continue;
      kills.sort();
      heads.sort();
      int share(int n) => (n * 100 / kills.length).round();
      line.write('| $name $skill: beat ${kills.first}-${kills.last}, heads ${heads[heads.length ~/ 4]}-${heads[heads.length ~/ 2]}-${heads.last}, stars ${share(heads.where((h) => h >= l.heads).length)}% ${share(near.where((m) => m >= l.near).length)}% ');
    }
  }
  return line.toString();
}

/// Four players on some days with the same hero and weapon: how far a quarter,
/// half and three quarters of their runs get.
String _daily(int kind) {
  // days far ahead, where all kinds take turns
  final from = kind + Daily.kinds * 1800, line = StringBuffer('day $kind hero ${Daily(from).hero} weapon ${Daily(from).arm} world ${Daily(from).era + 1}: ');
  for (final skill in [0.0, 0.3, 0.7, 1.0]) {
    final all = [
      for (var i = 0; i < 60; i++) runToEnd(Daily(from + Daily.kinds * (i ~/ 3)).start(), Bot(skill, i * 31 + 5), 1500).metres,
    ]..sort();
    line.write('| skill $skill: ${all[15]} ${all[30]} ${all[45]} ');
  }
  return line.toString();
}

String _table((String, int, Loadout, bool) job) {
  final (name, era, loadout, endless) = job;
  final line = StringBuffer('$name: ');
  for (final skill in [0.0, 0.3, 0.7]) {
    const n = 150;
    var far = 0.0, wins = 0, cards = 0, gold = 0.0, stuck = 0;
    for (var i = 0; i < n; i++) {
      final s = playRun(era: era, seed: i * 31 + 5, skill: skill, loadout: loadout, endless: endless, maxTime: endless ? 1500 : 400);
      far += endless ? s.metres / 100 : s.distance;
      if (s.phase == Phase.won) wins++;
      if (s.phase == Phase.running) stuck++;
      cards += s.level;
      gold += s.gold;
    }
    line.write('| skill $skill: ${(far / n * 100).toStringAsFixed(0)}${endless ? ' m' : '% win ${(wins / n * 100).toStringAsFixed(0)}%'} cards ${(cards / n).toStringAsFixed(1)} gold ${(gold / n).toStringAsFixed(0)}${stuck > 0 ? ' STILL GOING $stuck' : ''} ');
  }
  return line.toString();
}

/// Points, whether he stood until the end, and the letters of his link.
List<(int, bool, int)> _duel(int step) => [
      for (var i = 0; i < 72; i++)
        () {
          final run = playDuel(0.1 * step, 1000 + i), r = Rival(run), points = r.finish();
          return (points, r.sim.phase == Phase.won, run.code.length);
        }(),
    ];

/// A player who always takes the best card, and with [mixes] asks for others when none of the best three is among them.
(double, double) _shuffle(double skill, bool mixes, int seeds) {
  const best = [Power.twin, Power.quick, Power.pierce, Power.crit, Power.thorns, Power.marksman, Power.heavy, Power.sandstorm, Power.wind];
  int worth(Power p) => best.contains(p) ? best.indexOf(p) : best.length;
  Sim play(Sim s, int seed, double most) {
    final bot = Bot(skill, seed);
    for (var t = 0.0; t < most && s.phase != Phase.won && s.phase != Phase.lost; t += 1 / 60) {
      if (s.phase == Phase.choosing) {
        if (mixes && s.canShuffle() && s.offer.map(worth).reduce(math.min) > 2) s.shuffle();
        s.choose(([...s.offer]..sort((a, b) => worth(a) - worth(b))).first);
        continue;
      }
      bot.play(s, 1 / 60);
      s
        ..step(1 / 60)
        ..events.clear();
    }
    return s;
  }

  // the upgrades and the weapon a player has in each world, a little higher because he wears no gear here, so that the levels are close
  const level = [11, 16, 20, 23, 25, 26, 27], arms = [3, 10, 9, 9, 9, 9, 11];
  var won = 0, all = 0, metres = 0.0;
  for (var g = 0; g < seeds; g++) {
    for (final l in allLevels) {
      if (l.index % 10 < 5) continue;
      final up = level[l.world];
      if (play(Sim.level(l, loadout: Loadout(weapon: up, rate: up, income: up, arm: arms[l.world]), seed: 100 * g + l.index), 7 * g + l.index, 400).phase == Phase.won) won++;
      all++;
    }
    for (var r = 0; r < 4; r++) {
      metres += play(Sim(era: eras[0], loadout: const Loadout(weapon: 18, rate: 18, income: 18, arm: 8), seed: 900 + 10 * g + r, endless: true), g * 10 + r, 900).metres / (4 * seeds);
    }
  }
  return (100 * won / all, metres);
}
