import 'dart:math' as math;

import 'balance.dart';
import 'daily.dart';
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

  /// True when the endless road is chosen instead of [era].
  bool endless = false;
  List<Mission> missions = [];

  /// What he takes along: places in [weapons], [heroes] and that hero's outfits.
  int arm = 0, hero = 0;
  final List<int> outfits = List.filled(heroes.length, 0);
  final Set<int> _boughtArms = {}, _boughtHeroes = {};

  /// Outfits he owns, as hero * 10 + outfit.
  final Set<int> _boughtOutfits = {};

  /// Longest way on the endless road, in metres.
  int road = 0;

  int giftStreak = 0, giftDay = 0;

  /// The last day he played the daily challenge, his metres and his stars on it.
  int dailyDay = 0, dailyBest = 0, dailyStars = 0;

  /// Everything he ever did, for the list of records.
  int allStars = 0, allKills = 0, allHeads = 0, allBosses = 0, longestStreak = 0;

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

  bool get roadOpen => wins[0] > 0;

  // ---- weapons, heroes and outfits ----

  bool ownsArm(int i) {
    final w = weapons[i];
    if (w.price > 0) return _boughtArms.contains(i);
    return i == firstGun ? erasUnlocked > 1 : level(Upgrade.weapon) >= w.atLevel;
  }

  bool ownsHero(int i) {
    final h = heroes[i];
    if (h.price > 0) return _boughtHeroes.contains(i);
    return h.afterEra < 0 || wins[h.afterEra] > 0;
  }

  bool ownsOutfit(int hero, int outfit) => outfit == 0 || _boughtOutfits.contains(hero * 10 + outfit);

  bool _pay(int price) {
    if (price <= 0 || gold < price) return false;
    gold -= price;
    return true;
  }

  bool buyArm(int i) => !ownsArm(i) && _pay(weapons[i].price) && _boughtArms.add(i);
  bool buyHero(int i) => !ownsHero(i) && _pay(heroes[i].price) && _boughtHeroes.add(i);
  bool buyOutfit(int hero, int outfit) => ownsHero(hero) && !ownsOutfit(hero, outfit) && _pay(outfitPrices[outfit]) && _boughtOutfits.add(hero * 10 + outfit);

  void useArm(int i) {
    if (ownsArm(i)) arm = i;
  }

  void useHero(int i, [int? outfit]) {
    if (!ownsHero(i)) return;
    hero = i;
    if (outfit != null && ownsOutfit(i, outfit)) outfits[i] = outfit;
  }

  /// For the developer switch and the tests: gives and wears it at once.
  void grant({int? arm, int? hero, int outfit = 0}) {
    if (arm != null) {
      if (weapons[arm].price > 0) _boughtArms.add(arm);
      if (weapons[arm].atLevel > level(Upgrade.weapon)) levels[Upgrade.weapon] = weapons[arm].atLevel;
      if (arm == firstGun) wins[0] = math.max(1, wins[0]);
      useArm(arm);
    }
    if (hero != null) {
      if (heroes[hero].price > 0) _boughtHeroes.add(hero);
      for (var i = 0; i <= heroes[hero].afterEra; i++) {
        wins[i] = math.max(1, wins[i]);
      }
      if (outfit > 0) _boughtOutfits.add(hero * 10 + outfit);
      useHero(hero, outfit);
    }
  }

  /// Something new that his gold could buy now, for the mark on the button.
  bool get canCollect =>
      [for (var i = 0; i < weapons.length; i++) if (!ownsArm(i) && weapons[i].price > 0) weapons[i].price, for (var i = 0; i < heroes.length; i++) if (!ownsHero(i) && heroes[i].price > 0) heroes[i].price].any((p) => gold >= p);

  Loadout loadout(int era) => Loadout(
        weapon: level(Upgrade.weapon),
        rate: level(Upgrade.rate),
        income: level(Upgrade.income),
        best: best[era],
        bestRoad: road,
        aimLine: aimLine,
        invincible: dev,
        arm: arm,
        hero: hero,
        outfit: outfits[hero],
      );

  // ---- upgrades ----

  bool maxed(Upgrade u) => u == Upgrade.rate && level(u) >= maxRateLevel;
  int cost(Upgrade u) => upgradeCost(level(u));
  bool canBuy(Upgrade u) => !maxed(u) && gold >= cost(u);

  /// Returns the weapon that came with this level, if there is one.
  int? buy(Upgrade u) {
    if (!canBuy(u)) return null;
    gold -= cost(u);
    levels[u] = level(u) + 1;
    if (u != Upgrade.weapon) return null;
    for (final w in weapons) {
      if (w.atLevel > 0 && w.atLevel == level(u)) return w.id;
    }
    return null;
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

  /// A phone clock that was once ahead must not lock the gift and the daily
  /// until that day comes: such a day counts as today, already claimed.
  /// Returns true when something changed.
  bool forgetFutureDays(int today) {
    final gift = giftDay > today + 1, challenge = dailyDay > today + 1;
    if (gift) giftDay = today;
    if (challenge) dailyDay = today;
    return gift || challenge;
  }

  // ---- daily challenge ----

  int bestOn(int day) => dailyDay == day ? dailyBest : 0;
  int starsOn(int day) => dailyDay == day ? dailyStars : 0;

  /// Pays the stars that are new today. A run that began yesterday still counts
  /// for yesterday, as long as he has not played today's.
  int payDaily(Sim s) {
    final d = Daily(s.daily!);
    if (d.day < dailyDay) return 0;
    if (d.day > dailyDay) {
      dailyDay = d.day;
      dailyBest = dailyStars = 0;
    }
    dailyBest = math.max(dailyBest, s.metres);
    var paid = 0;
    while (dailyStars < d.stars(s.metres)) {
      dailyStars++;
      allStars++;
      paid += dailyReward(dailyStars, erasUnlocked);
    }
    gold += paid;
    return paid;
  }

  // ---- end of a run ----

  void _count(Sim s) {
    allKills += s.kills;
    allHeads += s.headshots;
    allBosses += s.bossKills;
    longestStreak = math.max(longestStreak, s.bestStreak);
  }

  /// Pays a finished run. Returns the bonus on top of the gold it collected.
  int payRun(Sim s) {
    _count(s);
    if (s.daily != null) return payDaily(s);
    if (s.endless) {
      final bonus = roadBonus(s.metres);
      road = math.max(road, s.metres);
      gold += s.gold.round() + bonus;
      return bonus;
    }
    final i = s.era.id;
    best[i] = math.max(best[i], s.distance);
    if (s.phase == Phase.won) wins[i]++;
    final bonus = s.phase == Phase.won ? winBonus(i) : lossBonus(s.progress);
    gold += s.gold.round() + bonus;
    return bonus;
  }

  /// Pays only what was collected (restarting, or replacing a saved run).
  void payCollected(Sim s) {
    _count(s);
    if (s.daily != null) {
      payDaily(s);
      return;
    }
    if (s.endless) {
      road = math.max(road, s.metres);
    } else {
      best[s.era.id] = math.max(best[s.era.id], s.distance);
    }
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
    endless = false;
    arm = hero = road = 0;
    dailyDay = dailyBest = dailyStars = allStars = allKills = allHeads = allBosses = longestStreak = 0;
    outfits.fillRange(0, outfits.length, 0);
    _boughtArms.clear();
    _boughtHeroes.clear();
    _boughtOutfits.clear();
    tutorialDone = false;
    _newMissions();
  }

  // ---- saving ----

  Map<String, dynamic> toJson() => {
        'v': 2, 'rng': _rng.state, 'gold': gold,
        'levels': {for (final u in Upgrade.values) u.name: level(u)},
        'best': best, 'wins': wins, 'era': era, 'road': road, 'endless': endless,
        'arm': arm, 'hero': hero, 'outfits': outfits,
        'arms': [..._boughtArms], 'heroes': [..._boughtHeroes], 'clothes': [..._boughtOutfits],
        'missions': [for (final m in missions) m.toJson()],
        'giftStreak': giftStreak, 'giftDay': giftDay,
        'daily': [dailyDay, dailyBest, dailyStars],
        'all': [allStars, allKills, allHeads, allBosses, longestStreak],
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
    if (j['v'] == 1) {
      // in the first version the musket got a new look with every five levels:
      // those muskets stay his
      if (p.erasUnlocked > 1) p._boughtArms.addAll([for (var i = 1; i <= math.min(3, p.level(Upgrade.weapon) ~/ 5); i++) firstGun + i]);
      return p;
    }
    if (j['daily'] case [int day, int best, int stars]) {
      p
        ..dailyDay = day
        ..dailyBest = best
        ..dailyStars = stars;
    }
    if (j['all'] case [int stars, int kills, int heads, int bosses, int streak]) {
      p
        ..allStars = stars
        ..allKills = kills
        ..allHeads = heads
        ..allBosses = bosses
        ..longestStreak = streak;
    }
    p.road = j['road'] as int;
    p.endless = p.roadOpen && (j['endless'] as bool? ?? false);
    p._boughtArms.addAll((j['arms'] as List).cast<int>());
    p._boughtHeroes.addAll((j['heroes'] as List).cast<int>());
    p._boughtOutfits.addAll((j['clothes'] as List).cast<int>());
    for (final (i, o) in (j['outfits'] as List).cast<int>().indexed) {
      if (i < heroes.length && p.ownsOutfit(i, o)) p.outfits[i] = o;
    }
    p.useArm(j['arm'] as int);
    p.useHero(j['hero'] as int);
    return p;
  }
}
