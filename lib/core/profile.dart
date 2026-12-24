import 'dart:math' as math;

import 'balance.dart';
import 'rng.dart';
import 'sim.dart';

enum MissionKind { kills, headshots, streak, distance, bosses, power }

class Mission {
  Mission(this.kind, this.tier, [this.done = 0]);

  final MissionKind kind;
  final int tier;
  int done;

  static const _ladders = {
    MissionKind.kills: [12, 25, 45, 70, 100, 150],
    MissionKind.headshots: [10, 25, 50, 80, 120, 180],
    MissionKind.streak: [5, 8, 12, 16, 20],
    MissionKind.distance: [40, 60, 80, 100],
    MissionKind.bosses: [1, 2, 3, 5, 8],
    MissionKind.power: [3, 4, 5],
  };

  /// These can be done for ever; the others end at their top step.
  static bool endless(MissionKind k) => k == MissionKind.kills || k == MissionKind.headshots || k == MissionKind.bosses;

  static bool exists(MissionKind k, int tier) => endless(k) || tier < _ladders[k]!.length;

  int get target {
    final l = _ladders[kind]!;
    return tier < l.length ? l[tier] : l.last + (tier - l.length + 1) * (l.last - l[l.length - 2]);
  }

  int get reward => (kind == MissionKind.bosses ? 40 : 15) + 12 * tier + (kind == MissionKind.distance ? 5 : 0);
  bool get complete => done >= target;

  /// Counted across runs, or the best of a single run.
  bool get addsUp => endless(kind);

  List<Object> toJson() => [kind.name, tier, done];
  static Mission fromJson(List<dynamic> j) => Mission(MissionKind.values.byName(j[0] as String), j[1] as int, j[2] as int);
}

/// Whole days, so the gift follows the player's own calendar.
int dayNumber(DateTime t) => DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/ 86400000;

/// Everything that is kept between runs.
class Profile {
  Profile({int seed = 1}) : _rng = Rng(seed) {
    _newMissions();
  }

  final Rng _rng;
  int gold = 0;
  final Map<Upgrade, int> levels = {for (final u in Upgrade.values) u: 0};
  List<double> best = List.filled(eras.length, 0);
  List<int> wins = List.filled(eras.length, 0);
  int era = 0;
  List<Mission> missions = [];

  int giftStreak = 0, giftDay = 0;

  String lang = 'ar';
  bool sound = true, vibration = true, aimLine = true, tutorialDone = false, dev = false;

  int level(Upgrade u) => levels[u]!;
  int get erasUnlocked {
    var n = 1;
    while (n < eras.length && wins[n - 1] > 0) {
      n++;
    }
    return n;
  }

  Loadout loadout(int era) => Loadout(
        weapon: level(Upgrade.weapon),
        rate: level(Upgrade.rate),
        income: level(Upgrade.income),
        best: best[era],
        aimLine: aimLine,
        invincible: dev,
      );

  // ---- upgrades ----

  bool maxed(Upgrade u) => u == Upgrade.rate && level(u) >= maxRateLevel;
  int cost(Upgrade u) => upgradeCost(level(u));
  bool canBuy(Upgrade u) => !maxed(u) && gold >= cost(u);

  /// Returns true when the weapon got a new look.
  bool buy(Upgrade u) {
    if (!canBuy(u)) return false;
    final look = weaponLook(level(Upgrade.weapon));
    gold -= cost(u);
    levels[u] = level(u) + 1;
    return u == Upgrade.weapon && weaponLook(level(u)) != look;
  }

  // ---- missions ----

  void _newMissions() {
    final kinds = [...MissionKind.values];
    // always start with one that every run moves forward
    missions = [Mission(kinds.removeAt(_rng.below(2)), 0)];
    while (missions.length < 3) {
      missions.add(Mission(kinds.removeAt(_rng.below(kinds.length)), 0));
    }
  }

  /// Moves missions of one kind forward and pays the finished ones.
  List<Mission> advance(MissionKind kind, int value) {
    final finished = <Mission>[];
    for (var i = 0; i < missions.length; i++) {
      final m = missions[i];
      if (m.kind != kind) continue;
      m.done = m.addsUp ? m.done + value : math.max(m.done, value);
      if (!m.complete) continue;
      m.done = m.target;
      finished.add(m);
      gold += m.reward;
      missions[i] = _after(m);
    }
    return finished;
  }

  Mission _after(Mission m) {
    if (Mission.exists(m.kind, m.tier + 1)) return Mission(m.kind, m.tier + 1);
    // the top of a short ladder: make room for a kind that is not shown yet
    final free = [for (final k in MissionKind.values) if (!missions.any((x) => x.kind == k)) k];
    return Mission(free[_rng.below(free.length)], 1);
  }

  // ---- daily gift ----

  bool giftReady(int today) => today > giftDay;
  bool giftMissed(int today) => giftStreak > 0 && today > giftDay + 1;

  /// The day of the streak that today's gift belongs to (1, 2, 3 ...).
  int giftNext(int today) => giftStreak == 0 || giftMissed(today) ? 1 : (giftReady(today) ? giftStreak + 1 : giftStreak);

  int claimGift(int today) {
    if (!giftReady(today)) return 0;
    giftStreak = giftNext(today);
    giftDay = today;
    final amount = giftAmount(giftStreak, erasUnlocked);
    gold += amount;
    return amount;
  }

  int giftTomorrow(int today) => giftAmount(giftNext(today) + 1, erasUnlocked);

  // ---- end of a run ----

  /// Pays a finished run. Returns the bonus on top of the gold it collected.
  int payRun(Sim s) {
    final i = s.era.id;
    best[i] = math.max(best[i], s.distance);
    if (s.phase == Phase.won) wins[i]++;
    final bonus = s.phase == Phase.won ? winBonus(i) : lossBonus(s.progress);
    gold += s.gold.round() + bonus;
    return bonus;
  }

  /// Pays only what was collected (restarting, or replacing a saved run).
  void payCollected(Sim s) {
    best[s.era.id] = math.max(best[s.era.id], s.distance);
    gold += s.gold.round();
  }

  void reset() {
    gold = 0;
    for (final u in Upgrade.values) {
      levels[u] = 0;
    }
    best = List.filled(eras.length, 0);
    wins = List.filled(eras.length, 0);
    era = 0;
    tutorialDone = false;
    _newMissions();
  }

  // ---- saving ----

  Map<String, dynamic> toJson() => {
        'v': 1, 'rng': _rng.state, 'gold': gold,
        'levels': {for (final u in Upgrade.values) u.name: level(u)},
        'best': best, 'wins': wins, 'era': era,
        'missions': [for (final m in missions) m.toJson()],
        'giftStreak': giftStreak, 'giftDay': giftDay,
        'lang': lang, 'sound': sound, 'vibration': vibration, 'aimLine': aimLine, 'tutorial': tutorialDone, 'dev': dev,
      };

  static Profile fromJson(Map<String, dynamic> j) {
    final p = Profile();
    p._rng.state = j['rng'] as int;
    p.gold = j['gold'] as int;
    for (final u in Upgrade.values) {
      p.levels[u] = (j['levels'] as Map)[u.name] as int? ?? 0;
    }
    List<T> fill<T>(List<dynamic> l, T zero) => [for (var i = 0; i < eras.length; i++) i < l.length ? l[i] as T : zero];
    p.best = [for (final v in fill<num>(j['best'] as List, 0)) v.toDouble()];
    p.wins = fill<int>(j['wins'] as List, 0);
    p.missions = [for (final m in j['missions'] as List) Mission.fromJson(m as List)];
    p.giftStreak = j['giftStreak'] as int;
    p.giftDay = j['giftDay'] as int;
    p.lang = j['lang'] as String;
    p.sound = j['sound'] as bool;
    p.vibration = j['vibration'] as bool;
    p.aimLine = j['aimLine'] as bool;
    p.tutorialDone = j['tutorial'] as bool;
    p.dev = j['dev'] as bool;
    p.era = math.min(j['era'] as int, p.erasUnlocked - 1);
    return p;
  }
}
