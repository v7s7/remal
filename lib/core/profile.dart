import 'dart:math' as math;

import 'balance.dart';
import 'book.dart';
import 'daily.dart';
import 'duel.dart';
import 'faces.dart';
import 'gear.dart';
import 'ladder.dart';
import 'lands.dart';
import 'levels.dart';
import 'rng.dart';
import 'sim.dart';

const int maxRest = 2;

/// He can change his country once in so many days.
const int landDays = 30;

enum MissionKind { kills, headshots, streak, levels, bosses, power }

class Mission {
  Mission(this.kind, this.tier, [this.done = 0]);

  final MissionKind kind;
  final int tier;
  int done;

  static const _ladders = {
    MissionKind.kills: [12, 25, 45, 70, 100, 150],
    MissionKind.headshots: [10, 25, 50, 80, 120, 180],
    MissionKind.streak: [5, 8, 12, 16, 20],
    MissionKind.levels: [2, 5, 9, 14, 20],
    MissionKind.bosses: [1, 2, 3, 5, 8],
    MissionKind.power: [3, 4, 5],
  };

  /// These can be done for ever; the others end at their top step.
  static bool endless(MissionKind k) => k != MissionKind.streak && k != MissionKind.power;

  static bool exists(MissionKind k, int tier) => endless(k) || tier < _ladders[k]!.length;

  int get target {
    final l = _ladders[kind]!;
    return tier < l.length ? l[tier] : l.last + (tier - l.length + 1) * (l.last - l[l.length - 2]);
  }

  /// [worth] is what a level costs him ([levelWorth]).
  int reward(int worth) => grownGold((kind == MissionKind.bosses ? 40 : 15) + 12 * tier + (kind == MissionKind.levels ? 10 : 0), 0.2, worth);
  bool get complete => done >= target;

  /// Counted across runs, or the best of a single run.
  bool get addsUp => endless(kind);

  List<Object> toJson() => [kind.name, tier, done];
  static Mission fromJson(List<dynamic> j) => j[0] == 'distance' ? Mission(MissionKind.levels, 0) : Mission(MissionKind.values.byName(j[0] as String), j[1] as int, j[2] as int);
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

  /// Stars of every level, and the level he is on in [era].
  List<int> stars = List.filled(allLevels.length, 0);
  int stage = 0;

  /// 1 for every level he has won on hard, and whether he plays [stage] so.
  List<int> medals = List.filled(allLevels.length, 0);
  bool hard = false;

  /// How many times he lost a level since he last won it. Hard levels are
  /// counted on their own, after all others.
  final Map<int, int> losses = {};

  /// The step of every piece in [gear] (0 = not his yet), what he wears, and
  /// the material of every world.
  final List<int> gearStep = List.filled(gear.length, 0);
  final Map<Slot, int> wears = {};
  final List<int> stuff = List.filled(eras.length, 0);

  /// Pieces he has not looked at yet.
  final Set<int> newGear = {};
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

  /// The steps of his falcon, his net and his dog, by the hero they belong to.
  final List<int> trained = List.filled(heroes.length, 0);

  /// How far he and a friend came together, by the number of the friend. The last [_pairs] of them.
  final Map<String, int> pairs = {};
  static const _pairs = 30;

  void walkedWith(String id, int metres) {
    // whoever he walked with last stands at the end
    final most = math.max(metres, pairs.remove(id) ?? 0);
    pairs[id] = most;
    while (pairs.length > _pairs) {
      pairs.remove(pairs.keys.first);
    }
  }

  /// Longest way on the endless road, in metres.
  int road = 0;

  /// How many marks of the endless road ([roadMark]) have paid him.
  int marksTaken = 0;

  int giftStreak = 0, giftDay = 0;

  /// Days he may miss without losing his row. Every seventh gift brings one
  /// back. They are never sold.
  int rest = maxRest;

  // ---- who he is, for his friends ----

  /// Up to twelve letters, or empty until he has chosen one.
  String name = '';

  /// What goes around his picture: a place in [frameNames], and those he earned.
  int frame = 0;
  final Set<int> frames = {0};

  /// The picture in that frame: a number in [faces], or 0 for the head of his
  /// hero. And those he bought.
  int face = 0;
  final Set<int> _boughtFaces = {};

  /// Trainers he has beaten (he meets them in order), and his duels.
  int trainer = 0, duelsWon = 0, duelsPlayed = 0;

  /// New levels won one after the other ([rowCharge]).
  int winRow = 0;

  /// When he last took the gold of his caravan, in milliseconds. 0: never, and it is full.
  int caravanAt = 0;

  /// What he did on the last day he played, and whether its chest is his.
  int playedDay = 0, playedRuns = 0, playedHeads = 0;
  bool chestTaken = false;

  /// The last day he played with a friend, live, and how many games of it have paid.
  int onlineDay = 0, onlineGames = 0;

  /// The last day he played the daily challenge, his metres and his stars on it.
  int dailyDay = 0, dailyBest = 0, dailyStars = 0;

  /// The week of the daily challenge: its number, the stars he won in it, and
  /// how many of its prizes ([weekGoals]) are paid.
  int weekId = 0, weekStars = 0, weekTaken = 0;

  /// Gold and material that the last daily run brought from the week's prizes.
  (int, int) weekWon = (0, 0);

  /// The friends' lists. Starting the game again does not bring tries back.
  final Ladder ladder = Ladder();

  /// Everything he ever did, for the list of records.
  int allStars = 0, allKills = 0, allHeads = 0, allBosses = 0, longestStreak = 0;

  String lang = 'ar';
  bool sound = true, vibration = true, aimLine = true, tutorialDone = false, dev = false;

  /// The three upgrades on Home also say what they are now and what one more level makes of them.
  bool upNumbers = false;

  /// Which new things of the fight he has been told about already ([Told]), and with which thumb he aims: the button of the
  /// big strike lies under the other one.
  int told = 0;
  bool leftThumb = false;

  int level(Upgrade u) => levels[u]!;
  int get erasUnlocked {
    var n = 1;
    while (n < eras.length && wins[n - 1] > 0) {
      n++;
    }
    return n;
  }

  bool get roadOpen => wins[0] > 0;

  // ---- levels ----

  /// Every level opens the next one.
  bool levelOpen(int i) => i == 0 || stars[i - 1] > 0;

  /// How strong the enemies of a level are for him: a little weaker after every
  /// loss, until he wins it.
  double ease(int i, {bool hard = false}) => math.max(easeLeast, 1 - easeStep * (losses[_lossAt(i, hard)] ?? 0));
  int _lossAt(int i, bool hard) => hard ? allLevels.length + i : i;

  /// The levels of a world can be played on hard when its boss is beaten.
  bool hardOpen(int world) => wins[world] > 0;
  int medalsIn(int world) => medals.skip(world * levelsPerWorld).take(levelsPerWorld).fold(0, (a, b) => a + b);
  int get starCount => stars.fold(0, (a, b) => a + b);

  /// Everything that counts in the lists of his country and of the world: the
  /// stars of the levels, the medals of hard mode and the stars of the Daily
  /// Challenge. None of it can be bought.
  int get starTotal => starCount + medals.fold<int>(0, (a, b) => a + b) + allStars;

  /// Players whose names he does not want to see, the newest last.
  final List<String> hidden = [];
  void hide(String id) {
    hidden
      ..remove(id)
      ..add(id);
    if (hidden.length > 50) hidden.removeAt(0);
  }

  /// The country he plays for (`lands.dart`), or '' while he has not chosen.
  String land = '';
  int landDay = 0;

  /// Days until he may choose another one. The server counts the same.
  int landWait(int today) => land.isEmpty || landDay > today ? 0 : math.max(0, landDays - (today - landDay));

  void chooseLand(String code, int today) {
    if (code == land || landWait(today) > 0) return;
    land = code;
    landDay = today;
  }
  int starsIn(int world) => stars.skip(world * levelsPerWorld).take(levelsPerWorld).fold(0, (a, b) => a + b);

  /// The first level he has not won, or the last one.
  int get nextLevel {
    final i = stars.indexOf(0);
    return i < 0 ? allLevels.length - 1 : i;
  }

  void chooseLevel(int i, {bool hard = false}) {
    if (!levelOpen(i)) return;
    stage = i;
    this.hard = hard && hardOpen(allLevels[i].world);
    era = allLevels[i].world;
    endless = false;
  }

  // ---- prizes for stars, and the enemy book ----

  /// How many star prizes of every world he has taken.
  List<int> starTaken = List.filled(eras.length, 0);
  bool starReady(int world) => starTaken[world] < starGoals.length && starsIn(world) >= starGoals[starTaken[world]];

  bool get starsWait => [for (var w = 0; w < eras.length; w++) w].any(starReady);

  /// Takes the next prize of a world. Returns its gold and material, or null.
  (int, int)? takeStars(int world) {
    if (!starReady(world)) return null;
    final prize = starPrize(world, starTaken[world]++);
    gold += prize.$1;
    stuff[world] += prize.$2;
    return prize;
  }

  /// How many of each enemy he has beaten, and the prizes he took for it.
  final Map<String, int> felled = {}, bookTaken = {};
  int beaten(String id) => felled[id] ?? 0;
  int bookStep(String id) => bookTaken[id] ?? 0;
  bool met(String id) => beaten(id) > 0 || stars[firstMet(id)] > 0;
  bool bookReady(String id) => bookStep(id) < 3 && beaten(id) >= bookGoals(id)[bookStep(id)];
  bool get bookWaits => felled.keys.any(bookReady);

  /// Takes the next prize of a page. Returns its gold, or 0.
  int takeBook(String id) {
    if (!bookReady(id)) return 0;
    final n = bookStep(id), pay = bookGold(id, n);
    bookTaken[id] = n + 1;
    gold += pay;
    return pay;
  }

  // ---- gear ----

  Worn get worn => Worn.of(gearStep, wears.values);
  bool ownsGear(int i) => gearStep[i] > 0;
  bool wearing(int i) => wears[gear[i].slot] == i;

  void wear(int i) {
    if (ownsGear(i)) wears[gear[i].slot] = i;
  }

  void takeOff(Slot s) => wears.remove(s);

  bool gearMaxed(int i) => gearStep[i] >= gearSteps;
  bool canImprove(int i) {
    if (!ownsGear(i) || gearMaxed(i)) return false;
    final (g, m) = gearCost(gear[i], gearStep[i]);
    return gold >= g && stuff[gear[i].world] >= m;
  }

  bool improve(int i) {
    if (!canImprove(i)) return false;
    final (g, m) = gearCost(gear[i], gearStep[i]);
    gold -= g;
    stuff[gear[i].world] -= m;
    gearStep[i]++;
    return true;
  }

  /// Takes the upgrades of a piece apart (the CEO, 29 December 2026): all gold that went into it comes back, the material is
  /// used up. The piece stays his, at its first step. Returns the gold.
  bool canTakeApart(int i) => gearStep[i] > 1;
  int takeApart(int i) {
    if (!canTakeApart(i)) return 0;
    final (g, _) = gearSpent(gear[i], gearStep[i]);
    gold += g;
    gearStep[i] = 1;
    return g;
  }

  /// The strongest piece he owns for a place, or null.
  int? bestFor(Slot s) {
    int? best;
    for (final g in gear) {
      if (g.slot != s || !ownsGear(g.id)) continue;
      if (best == null || g.power(gearStep[g.id]) > gear[best].power(gearStep[best])) best = g.id;
    }
    return best;
  }

  bool get wearsBest => Slot.values.every((s) => bestFor(s) == wears[s]);
  void wearBest() {
    for (final s in Slot.values) {
      final b = bestFor(s);
      if (b != null) wears[s] = b;
    }
  }

  void _give(int i) {
    if (ownsGear(i)) return;
    gearStep[i] = 1;
    newGear.add(i);
    wears.putIfAbsent(gear[i].slot, () => i);
  }

  /// Every level before [n] is won, for tests and pictures: with its gear at
  /// [step], and [each] stars or a mix of them.
  void reach(int n, {int step = 1, int? each}) {
    for (var i = 0; i < n; i++) {
      final l = allLevels[i], g = gearFrom(i);
      stars[i] = math.max(stars[i], each ?? 1 + (i * 7 + 3) % 3);
      stuff[l.world] += 3;
      if (g != null) gearStep[g.id] = math.max(gearStep[g.id], step);
      if (l.last) wins[l.world] = math.max(1, wins[l.world]);
    }
    wearBest();
    chooseLevel(math.min(n, allLevels.length - 1));
  }

  /// Pays what winning a level brings. Returns the new piece and the material.
  /// He has not won it yet: only such a level counts for his row, and is made easier by it.
  bool isNew(int i, {bool hard = false}) => hard ? medals[i] == 0 : stars[i] == 0;

  /// How full his big strike is when he begins a level.
  double chargeAt(int i, {bool hard = false}) => isNew(i, hard: hard) ? rowCharge[math.min(winRow, rowCharge.length - 1)] : chargeStart;

  LevelPrize _payLevel(Sim s) {
    final l = s.stage!, before = stars[l.index], now = s.stars, w = l.world;
    if (now == 0) {
      if (isNew(l.index, hard: s.hard)) winRow = 0;
      losses.update(_lossAt(l.index, s.hard), (n) => n + 1, ifAbsent: () => 1);
      return const LevelPrize();
    }
    losses.remove(_lossAt(l.index, s.hard));
    final first = before == 0, better = math.max(0, now - before);
    stars[l.index] = math.max(before, now);
    final medal = s.hard && medals[l.index] == 0;
    if (s.hard ? medal : first) winRow++;
    if (medal) medals[l.index] = 1;
    final add = (medal ? stuffMedal : (s.hard ? stuffHard : (first ? stuffFirst : stuffAgain))) + better * stuffStar;
    stuff[w] += add;
    final piece = first ? gearFrom(l.index) : null;
    if (piece != null) _give(piece.id);
    if (medal) {
      // on to the next one, as long as it is in this world
      chooseLevel(l.last ? l.index : l.index + 1, hard: !l.last);
    } else if (first && l.index + 1 < allLevels.length) {
      stage = l.index + 1;
      hard = false;
    }
    return LevelPrize(gear: piece?.id, stuff: add, stars: now, newStars: better, first: first, medal: medal);
  }

  // ---- weapons, heroes and outfits ----

  bool ownsArm(int i) {
    final w = weapons[i];
    if (w.price > 0) return _boughtArms.contains(i);
    if (w.afterEra >= 0) return wins[w.afterEra] > 0;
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

  /// The pictures for his profile. What he earns follows from what he has done,
  /// so nobody has to come back for it.
  bool ownsFace(int n) => switch (faceOf(n)) {
        null => n == 0,
        FaceDef(deed: null) => _boughtFaces.contains(n),
        FaceDef(:final deed?, :final need) => switch (deed) {
            Deed.boss => wins[need] > 0,
            Deed.trainer => trainer >= need,
            Deed.stars => starTotal >= need,
            Deed.road => road >= need,
          },
      };
  bool buyFace(int n) => !ownsFace(n) && _pay(faceOf(n)?.price ?? 0) && _boughtFaces.add(n);
  void useFace(int n) {
    if (ownsFace(n)) face = n;
  }

  /// The strongest weapon he owns, by [weaponPower].
  int get bestArm => [for (final w in weapons) if (ownsArm(w.id)) w.id].reduce((a, b) => weaponPower(b) > weaponPower(a) ? b : a);

  void useArm(int i) {
    if (ownsArm(i)) arm = i;
  }

  void useHero(int i, [int? outfit]) {
    if (!ownsHero(i)) return;
    hero = i;
    if (outfit != null && ownsOutfit(i, outfit)) outfits[i] = outfit;
  }

  // ---- training his falcon, his net and his dog ----

  /// What the next step costs, or null when there is none (or nobody to train).
  int? trainPrice(int hero) => trainPrices[hero]?.elementAtOrNull(trained[hero]);
  bool canTrain(int hero) => ownsHero(hero) && (trainPrice(hero) ?? gold + 1) <= gold;
  bool train(int hero) {
    if (!canTrain(hero)) return false;
    gold -= trainPrice(hero)!;
    trained[hero]++;
    return true;
  }

  /// For the developer switch and the tests: gives and wears it at once.
  void grant({int? arm, int? hero, int outfit = 0, int? face}) {
    if (face != null) {
      if (faceOf(face)?.price case final int price when price > 0) _boughtFaces.add(face);
      useFace(face);
    }
    if (arm != null) {
      if (weapons[arm].price > 0) _boughtArms.add(arm);
      if (weapons[arm].atLevel > level(Upgrade.weapon)) levels[Upgrade.weapon] = weapons[arm].atLevel;
      if (arm == firstGun) wins[0] = math.max(1, wins[0]);
      for (var i = 0; i <= weapons[arm].afterEra; i++) {
        wins[i] = math.max(1, wins[i]);
      }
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

  /// His gold could buy a stronger weapon than all of his, for the mark on the
  /// button of the weapons.
  bool get armWaits {
    final best = weaponPower(bestArm);
    return weapons.any((w) => w.price > 0 && w.power > best && gold >= w.price && !ownsArm(w.id));
  }

  /// Something for him in the bag, for the mark on its button: new gear, a prize,
  /// or what his gold could buy there. Weapons have their own mark, [armWaits].
  bool get canCollect =>
      newGear.isNotEmpty ||
      bookWaits ||
      wears.values.any(canImprove) ||
      canTrain(hero) ||
      [for (var i = 0; i < heroes.length; i++) if (!ownsHero(i) && heroes[i].price > 0) heroes[i].price].any((p) => gold >= p);

  Loadout loadout(int era) => Loadout(
        weapon: level(Upgrade.weapon),
        rate: level(Upgrade.rate),
        income: level(Upgrade.income),
        best: best[era],
        bestRoad: road,
        marks: marksTaken,
        aimLine: aimLine,
        invincible: dev,
        arm: arm,
        hero: hero,
        outfit: outfits[hero],
        worn: worn,
        trained: trained,
      );

  // ---- upgrades ----

  int cost(Upgrade u) => upgradeCost(level(u));
  bool canBuy(Upgrade u) => gold >= cost(u);

  /// What the prizes that come once a day are measured by: a level of his upgrades, from
  /// the first on. A day has only a few of them, so they cannot make the levels easy.
  int get dayWorth => upgradeCost((level(Upgrade.weapon) + level(Upgrade.rate) + level(Upgrade.income)) ~/ 3);

  /// What all other prizes are measured by.
  int get worth => levelWorth(level(Upgrade.weapon), level(Upgrade.rate), level(Upgrade.income));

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
      gold += m.reward(worth);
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
  int _missed(int today) => giftStreak > 0 ? math.max(0, today - giftDay - 1) : 0;
  bool giftMissed(int today) => _missed(today) > rest;

  /// Rest days that today's gift would use to keep the row.
  int restNeeded(int today) => giftMissed(today) || !giftReady(today) ? 0 : _missed(today);

  /// The day of the streak that today's gift belongs to (1, 2, 3 ...).
  int giftNext(int today) => giftStreak == 0 || giftMissed(today) ? 1 : (giftReady(today) ? giftStreak + 1 : giftStreak);

  int claimGift(int today) {
    if (!giftReady(today)) return 0;
    final next = giftNext(today);
    // a new row begins with all its rest days
    rest = giftMissed(today) ? maxRest : rest - restNeeded(today);
    giftStreak = next;
    giftDay = today;
    if (giftStreak % 7 == 0) {
      rest = math.min(maxRest, rest + 1);
      earnFrame(silkFrame);
    }
    final amount = giftAmount(giftStreak, erasUnlocked, dayWorth);
    gold += amount;
    return amount;
  }

  int giftTomorrow(int today) => giftAmount(giftNext(today) + 1, erasUnlocked, dayWorth);

  /// A phone clock that was once ahead must not lock the gift and the daily
  /// until that day comes: such a day counts as today, already claimed.
  /// Returns true when something changed.
  bool forgetFutureDays(int today, [int now = 0]) {
    final caravan = now > 0 && caravanAt > now + _caravanTime, played = playedDay > today + 1, gift = giftDay > today + 1, challenge = dailyDay > today + 1, week = weekId > weekOf(today + 1), online = onlineDay > today + 1;
    if (gift) giftDay = today;
    if (challenge) dailyDay = today;
    if (week) weekId = weekOf(today);
    if (online) onlineDay = today;
    if (played) playedDay = today;
    // not back to now: whoever moves the clock forward and back again wins nothing by it
    if (caravan) caravanAt = now + _caravanTime;
    return gift || challenge || week || online || played || caravan;
  }

  // ---- duels ----

  /// Returns true when the frame is new.
  bool earnFrame(int f) => frames.add(f);

  /// Counts a duel. The first win over a trainer pays its gold and may bring a
  /// frame: both were shown before the duel. A win over a friend brings neither, so
  /// nobody has a reason to lose to himself ([payOnline] pays both the same).
  (int gold, int? newFrame) payDuel({required bool won, int step = 0}) {
    duelsPlayed++;
    if (won) duelsWon++;
    if (!won || step != trainer + 1) return (0, null);
    trainer = step;
    final prize = trainerGold(step), f = trainerFrame(step);
    gold += prize;
    return (prize, f != null && earnFrame(f) ? f : null);
  }

  // ---- the caravan ----

  static const _caravanTime = caravanHours * 3600000;
  double caravanFill(int now) => caravanAt == 0 ? 1 : ((now - caravanAt) / _caravanTime).clamp(0.0, 1.0);

  /// Minutes until it is full.
  int caravanLeft(int now) => caravanAt == 0 ? 0 : math.max(0, ((caravanAt + _caravanTime - now) / 60000).ceil());
  int caravanGold(int now) => (caravanLoad(erasUnlocked, dayWorth) * caravanFill(now)).floor();
  int takeCaravan(int now) {
    final load = caravanGold(now);
    if (load < 1) return 0;
    caravanAt = now;
    gold += load;
    return load;
  }

  // ---- the chest of the day ----

  /// Counts a run that is over, of any kind.
  void countPlayed(int today, int heads) {
    if (today < playedDay) return;
    if (today > playedDay) {
      playedDay = today;
      playedRuns = playedHeads = 0;
      chestTaken = false;
    }
    playedRuns++;
    playedHeads += heads;
  }

  (int done, int of) dayGoal(DayGoal g, int today) {
    final on = playedDay == today;
    return switch (g) {
      DayGoal.gift => (giftReady(today) ? 0 : 1, 1),
      DayGoal.daily => (dailyDay == today ? 1 : 0, 1),
      DayGoal.runs => (on ? math.min(playedRuns, dayRuns) : 0, dayRuns),
      DayGoal.heads => (on ? math.min(playedHeads, dayHeads) : 0, dayHeads),
    };
  }

  bool hasChest(int today) => playedDay >= today && chestTaken;
  bool chestReady(int today) => playedDay == today && !chestTaken && DayGoal.values.every((g) => dayGoal(g, today).$1 >= dayGoal(g, today).$2);
  int get chestLoad => chestOfDay(erasUnlocked, dayWorth);
  int takeChest(int today) {
    if (!chestReady(today)) return 0;
    chestTaken = true;
    final load = chestLoad;
    gold += load;
    return load;
  }

  // ---- with a friend, live ----

  /// How many games of this day have paid him. A day that is not over yet by a clock
  /// that was set back has nothing left.
  int onlineOn(int today) => onlineDay == today ? onlineGames : (onlineDay > today ? onlinePrizes.length : 0);

  /// What each game of this day pays him.
  List<int> get onlineRow => [for (var i = 1; i <= onlinePrizes.length; i++) onlineGold(i, erasUnlocked, dayWorth)];

  /// Pays a game with a friend, a team or against each other. Returns the gold and
  /// which game of the day it was: 0 when it was too short to count, and above the
  /// last prize when he has them all.
  (int gold, int game) payOnline(int today, double seconds) {
    if (seconds < onlineLeast) return (0, 0);
    final game = onlineOn(today) + 1;
    if (game > onlinePrizes.length) return (0, game);
    final won = onlineRow[game - 1];
    onlineDay = today;
    onlineGames = game;
    gold += won;
    return (won, game);
  }

  // ---- daily challenge ----

  int bestOn(int day) => dailyDay == day ? dailyBest : 0;
  int starsOn(int day) => dailyDay == day ? dailyStars : 0;

  int weekStarsOn(int day) => weekOf(day) == weekId ? weekStars : 0;
  int weekTakenOn(int day) => weekOf(day) == weekId ? weekTaken : 0;

  /// Counts new stars for their week and pays the prizes they reach, at once.
  void _payWeek(int day, int stars) {
    final week = weekOf(day);
    if (week < weekId) return;
    if (week > weekId) {
      weekId = week;
      weekStars = weekTaken = 0;
    }
    weekStars += stars;
    var g = 0, m = 0;
    while (weekTaken < weekGoals.length && weekStars >= weekGoals[weekTaken]) {
      final (more, material) = weekPrize(weekTaken++, erasUnlocked, dayWorth);
      g += more;
      m += material;
    }
    gold += g;
    stuff[erasUnlocked - 1] += m;
    weekWon = (g, m);
  }

  /// Pays the stars that are new today. A run that began yesterday still counts
  /// for yesterday, as long as he has not played today's.
  int payDaily(Sim s) {
    final d = Daily(s.daily!);
    weekWon = (0, 0);
    if (d.day < dailyDay) return 0;
    if (d.day > dailyDay) {
      dailyDay = d.day;
      dailyBest = dailyStars = 0;
    }
    dailyBest = math.max(dailyBest, s.metres);
    var paid = 0, won = 0;
    while (dailyStars < d.stars(s.metres)) {
      dailyStars++;
      allStars++;
      won++;
      paid += dailyReward(dailyStars, erasUnlocked, dayWorth);
    }
    if (won > 0) _payWeek(d.day, won);
    gold += paid;
    return paid;
  }

  // ---- end of a run ----

  /// What the last level he won brought.
  LevelPrize prize = const LevelPrize();

  void _count(Sim s) {
    allKills += s.kills;
    allHeads += s.headshots;
    allBosses += s.bossKills;
    longestStreak = math.max(longestStreak, s.bestStreak);
    s.felled.forEach((id, n) => felled[id] = beaten(id) + n);
  }

  /// Pays a finished run. Returns the bonus on top of the gold it collected.
  int payRun(Sim s) {
    _count(s);
    if (s.daily != null) return payDaily(s);
    if (s.endless) {
      final bonus = roadBonus(s.metres);
      road = math.max(road, s.metres);
      marksTaken = math.max(marksTaken, s.marks);
      gold += s.gold.round() + bonus;
      return bonus;
    }
    final i = s.era.id, l = s.stage;
    prize = const LevelPrize();
    if (l != null) {
      prize = _payLevel(s);
      if (s.phase == Phase.won && l.last) wins[i]++;
      era = allLevels[stage].world;
    } else {
      best[i] = math.max(best[i], s.distance);
      if (s.phase == Phase.won) {
        wins[i]++;
        _wholeWorld(i);
        chooseLevel(nextLevel);
      }
    }
    final bonus = s.phase == Phase.won ? (l == null ? winBonus(i) : (prize.medal ? medalGold(l.index, worth) : levelGold(l.index, first: prize.first) * (s.hard ? 2 : 1))) : lossBonus(s.progress);
    gold += s.gold.round() + bonus;
    return bonus;
  }

  /// Pays only what was collected (restarting, or replacing a saved run).
  void payCollected(Sim s) {
    _count(s);
    // whoever begins a new level again has not won it
    if (s.stage case final l? when s.kills > 0 && isNew(l.index, hard: s.hard)) winRow = 0;
    if (s.daily != null) {
      payDaily(s);
      return;
    }
    if (s.endless) {
      road = math.max(road, s.metres);
      marksTaken = math.max(marksTaken, s.marks);
    } else if (s.stage == null) {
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
    stars = List.filled(allLevels.length, 0);
    gearStep.fillRange(0, gearStep.length, 0);
    stuff.fillRange(0, stuff.length, 0);
    wears.clear();
    newGear.clear();
    starTaken = List.filled(eras.length, 0);
    felled.clear();
    bookTaken.clear();
    era = stage = 0;
    hard = false;
    medals = List.filled(allLevels.length, 0);
    losses.clear();
    endless = false;
    arm = hero = road = marksTaken = 0;
    dailyDay = dailyBest = dailyStars = allStars = allKills = allHeads = allBosses = longestStreak = 0;
    weekId = weekStars = weekTaken = winRow = 0;
    frames
      ..clear()
      ..add(0);
    _boughtFaces.clear();
    face = frame = trainer = duelsWon = duelsPlayed = 0;
    rest = maxRest;
    weekWon = (0, 0);
    outfits.fillRange(0, outfits.length, 0);
    trained.fillRange(0, trained.length, 0);
    _boughtArms.clear();
    _boughtHeroes.clear();
    _boughtOutfits.clear();
    tutorialDone = false;
    pairs.clear();
    _newMissions();
  }

  // ---- saving ----

  Map<String, dynamic> toJson() => {
        'v': 3, 'rng': _rng.state, 'gold': gold,
        'levels': {for (final u in Upgrade.values) u.name: level(u)},
        'stars': stars, 'stage': stage, 'medals': medals, 'hard': hard, 'losses': {for (final e in losses.entries) '${e.key}': e.value}, 'gear': gearStep, 'wears': [...wears.values], 'stuff': stuff, 'newGear': [...newGear],
        'starTaken': starTaken, 'felled': felled, 'bookTaken': bookTaken,
        'best': best, 'wins': wins, 'era': era, 'road': road, 'marks': marksTaken, 'endless': endless,
        'arm': arm, 'hero': hero, 'outfits': outfits, 'trained': trained,
        'arms': [..._boughtArms], 'heroes': [..._boughtHeroes], 'clothes': [..._boughtOutfits],
        'missions': [for (final m in missions) m.toJson()],
        'giftStreak': giftStreak, 'giftDay': giftDay, 'rest': rest,
        'name': name, 'frame': frame, 'frames': [...frames], 'face': face, 'faces': [..._boughtFaces], 'duels': [trainer, duelsWon, duelsPlayed],
        'daily': [dailyDay, dailyBest, dailyStars],
        if (onlineDay > 0) 'online': [onlineDay, onlineGames],
        'row': winRow, 'caravan': caravanAt, 'played': [playedDay, playedRuns, playedHeads, chestTaken ? 1 : 0],
        if (pairs.isNotEmpty) 'pairs': pairs,
        'ladder': ladder.toJson(), 'land': [land, landDay], 'hidden': hidden,
        'week': [weekId, weekStars, weekTaken],
        'all': [allStars, allKills, allHeads, allBosses, longestStreak],
        'lang': lang, 'sound': sound, 'vibration': vibration, 'aimLine': aimLine, 'upNumbers': upNumbers, 'tutorial': tutorialDone, 'dev': dev, 'told': told, 'thumb': leftThumb,
      };

  /// A world he won in one run, before there were levels: a star for each of
  /// its levels, and the pieces that come with them.
  void _wholeWorld(int w) {
    for (final l in allLevels.where((l) => l.world == w && stars[l.index] == 0)) {
      stars[l.index] = 1;
      stuff[w] += stuffFirst;
      final g = gearFrom(l.index);
      if (g != null) _give(g.id);
    }
    wearBest();
    newGear.removeWhere((i) => !wearing(i));
  }

  void _loadLevels(Map<String, dynamic> j) {
    if (j['stars'] is! List) {
      // before there were levels: the worlds he won stay won, with one star for
      // each level and the pieces that come with them
      for (var w = 0; w < eras.length && wins[w] > 0; w++) {
        _wholeWorld(w);
      }
      stage = nextLevel;
      era = allLevels[stage].world;
      return;
    }
    void into(List<int> to, Object? from) {
      for (final (i, v) in (from as List).cast<int>().indexed) {
        if (i < to.length) to[i] = v;
      }
    }

    into(stars, j['stars']);
    into(gearStep, j['gear']);
    into(stuff, j['stuff']);
    stage = (j['stage'] as int).clamp(0, allLevels.length - 1);
    // the game had fewer levels when this was saved: on to the new ones, and
    // the losses on hard are counted after all levels
    final had = (j['stars'] as List).length;
    if (!levelOpen(stage) || had < allLevels.length && stage == had - 1 && stars[stage] > 0) {
      stage = nextLevel;
      era = allLevels[stage].world;
    }
    if (j['medals'] is List) into(medals, j['medals']);
    hard = j['hard'] == true && hardOpen(allLevels[stage].world);
    if (j['starTaken'] is List) into(starTaken, j['starTaken']);
    for (final (to, from) in [(felled, j['felled']), (bookTaken, j['bookTaken'])]) {
      if (from is Map) to.addAll({for (final e in from.entries) if (enemies.containsKey(e.key)) e.key as String: e.value as int});
    }
    if (j['losses'] case final Map lost) {
      for (final e in lost.entries) {
        final k = int.parse(e.key as String);
        losses[k < had ? k : k - had + allLevels.length] = e.value as int;
      }
    }
    for (final i in (j['wears'] as List).cast<int>()) {
      if (i < gear.length) wear(i);
    }
    newGear.addAll((j['newGear'] as List).cast<int>().where((i) => i < gear.length));
  }

  static Profile fromJson(Map<String, dynamic> j) {
    final p = Profile();
    p._rng.state = j['rng'] as int;
    p.gold = j['gold'] as int;
    for (final u in Upgrade.values) {
      p.levels[u] = ((j['levels'] as Map)[u.name] as int? ?? 0).clamp(0, brokenLevel);
    }
    List<T> fill<T>(List<dynamic> l, T zero) => [for (var i = 0; i < eras.length; i++) i < l.length ? l[i] as T : zero];
    p.best = [for (final v in fill<num>(j['best'] as List, 0)) v.toDouble()];
    p.wins = fill<int>(j['wins'] as List, 0);
    p.missions = [for (final m in j['missions'] as List) Mission.fromJson(m as List)];
    p.giftStreak = j['giftStreak'] as int;
    p.giftDay = j['giftDay'] as int;
    p.rest = (j['rest'] as int? ?? maxRest).clamp(0, maxRest);
    p.name = cleanName(j['name'] as String? ?? '');
    p.frames.addAll([for (final f in j['frames'] as List? ?? const []) if ((f as int) >= 0 && f < frameNames.length) f]);
    final worn = j['frame'] as int? ?? 0;
    p.frame = p.frames.contains(worn) ? worn : 0;
    if (j['duels'] case [final int t, final int w, final int n]) {
      p
        ..trainer = t.clamp(0, trainers)
        ..duelsWon = w
        ..duelsPlayed = n;
    }
    p.winRow = math.max(0, j['row'] as int? ?? 0);
    p.caravanAt = math.max(0, j['caravan'] as int? ?? 0);
    if (j['played'] case [final int day, final int runs, final int heads, final int taken]) {
      p
        ..playedDay = day
        ..playedRuns = runs
        ..playedHeads = heads
        ..chestTaken = taken > 0;
    }
    if (j['online'] case [final int day, final int games]) {
      p
        ..onlineDay = day
        ..onlineGames = games.clamp(0, onlinePrizes.length);
    }
    p.ladder.load(j['ladder']);
    if (j['hidden'] case final List ids) p.hidden.addAll(ids.whereType<String>().take(50));
    if (j['land'] case [final String land, final int day] when landOf.containsKey(land)) {
      p
        ..land = land
        ..landDay = day;
    }
    p.lang = j['lang'] as String;
    p.sound = j['sound'] as bool;
    p.vibration = j['vibration'] as bool;
    p.aimLine = j['aimLine'] as bool;
    p.upNumbers = j['upNumbers'] as bool? ?? false;
    p.tutorialDone = j['tutorial'] as bool;
    p.told = j['told'] as int? ?? 0;
    p.leftThumb = j['thumb'] as bool? ?? false;
    p.dev = j['dev'] as bool;
    p.era = math.min(j['era'] as int, p.erasUnlocked - 1);
    p._loadLevels(j);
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
    if (j['week'] case [int id, int stars, int taken]) {
      p
        ..weekId = id
        ..weekStars = stars
        ..weekTaken = taken.clamp(0, weekGoals.length);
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
    if (j['pairs'] case final Map all) {
      for (final e in all.entries) {
        if (e.value case final int m when m > 0) p.walkedWith('${e.key}', m);
      }
    }
    p.marksTaken = math.max(0, j['marks'] as int? ?? 0);
    p.endless = p.roadOpen && (j['endless'] as bool? ?? false);
    p._boughtArms.addAll((j['arms'] as List).cast<int>());
    p._boughtHeroes.addAll((j['heroes'] as List).cast<int>());
    p._boughtOutfits.addAll((j['clothes'] as List).cast<int>());
    for (final (i, o) in (j['outfits'] as List).cast<int>().indexed) {
      if (i < heroes.length && p.ownsOutfit(i, o)) p.outfits[i] = o;
    }
    if (j['trained'] case final List all) {
      for (final (i, n) in all.cast<int>().indexed) {
        if (i < heroes.length && trainPrices.containsKey(i)) p.trained[i] = n.clamp(0, trainSteps);
      }
    }
    p.useArm(j['arm'] as int);
    p.useHero(j['hero'] as int);
    // a picture of a newer game stays his, even when this one cannot show it
    if (j['faces'] case final List all) p._boughtFaces.addAll(all.whereType<int>().where((n) => n > 0));
    if (j['face'] case final int n) p.useFace(n);
    return p;
  }
}

/// What winning a level brought, for the results.
class LevelPrize {
  const LevelPrize({this.gear, this.stuff = 0, this.stars = 0, this.newStars = 0, this.first = false, this.medal = false});

  final int? gear;
  final int stuff, stars, newStars;
  final bool first;

  /// The first win on hard.
  final bool medal;
}
