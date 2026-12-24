import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/balance.dart';
import '../core/book.dart';
import '../core/bot.dart';
import '../core/daily.dart';
import '../core/levels.dart';
import '../core/profile.dart';
import '../core/sim.dart';
import 'sfx.dart';
import 'share.dart';
import 'store.dart';
import 'strings.dart';

/// What the results screen shows.
class RunResult {
  RunResult(this.sim, {required this.bonus, required this.missions, required this.newBest, required this.bestBefore, this.opened = const [], this.starsBefore = 0, this.prize, this.week = (0, 0)});

  /// Gold and material from the week's prizes of the daily challenge.
  final (int, int) week;

  final Sim sim;

  /// Stars of the daily challenge that he already had before this run.
  final int starsBefore;
  final int bonus;
  final List<Mission> missions;
  final bool newBest;

  /// Share of the way, or metres on the endless road.
  final double bestBefore;

  /// Pictures and names of what this win opened.
  final List<(String, String)> opened;

  /// Stars, gear and material of a level, or null when it was not a level.
  final LevelPrize? prize;

  bool get won => sim.phase == Phase.won;
  Daily? get daily => sim.daily == null ? null : Daily(sim.daily!);
  int get total => sim.gold.round() + bonus;
}

/// The one object that knows the player's progress and which screen is open.
class App extends ChangeNotifier {
  App({required this.store, required this.profile, required this.sfx, DateTime Function()? clock, this.botSkill, this.share = sharePicture}) : _clock = clock ?? DateTime.now {
    sfx.enabled = profile.sound;
    saved = store.loadRun(profile);
    _newDay();
  }

  final Store store;
  final Profile profile;
  final Sfx sfx;
  final DateTime Function() _clock;

  /// Test hook: a bot plays when this is set.
  final double? botSkill;

  /// Hands a result to the phone's share sheet. Tests put their own here.
  final Sharer share;

  /// The run being played, or null on the home screen.
  Sim? sim;

  /// A run that was left halfway.
  Sim? saved;
  List<Mission> _done = [];

  /// The phone missed frames in an earlier run. Kept while the app is open.
  bool slowPhone = false;

  S get s => S(profile.lang == 'ar');
  int get today => dayNumber(_clock());
  Bot? newBot() => botSkill == null ? null : Bot(botSkill!, 5);

  /// Yesterday's challenge is over, and days from a wrong clock are forgotten.
  void _newDay() {
    if (saved?.daily != null && saved!.daily != today) {
      profile.payCollected(saved!);
      saved = null;
      // the profile first: closing the app in between must not lose the gold
      store.saveProfile(profile);
      store.clearRun();
    }
    // after paying: an old run must not bring the wrong day back
    if (profile.forgetFutureDays(today)) store.saveProfile(profile);
  }

  /// The app is back, perhaps on another day. A run that is open goes on and
  /// is counted when it ends.
  void wake() {
    if (sim != null) return;
    _newDay();
    notifyListeners();
  }

  void changed() {
    store.saveProfile(profile);
    notifyListeners();
  }

  void tap() => sfx.play('tap', volume: 0.7);

  void buzz(int strength) {
    if (!profile.vibration) return;
    switch (strength) {
      case 0:
        HapticFeedback.selectionClick();
      case 1:
        HapticFeedback.lightImpact();
      case 2:
        HapticFeedback.mediumImpact();
      default:
        HapticFeedback.heavyImpact();
    }
  }

  // ---- runs ----

  void _dropSaved() {
    final old = saved;
    if (old != null) profile.payCollected(old);
    saved = null;
    store.clearRun();
    _done = [];
  }

  Daily get dailyToday => Daily(today);

  /// The same run for every player of this day.
  void newDaily() {
    _dropSaved();
    sim = dailyToday.start(best: profile.bestOn(today), aimLine: profile.aimLine);
    changed();
  }

  /// Starts in the chosen world, or on the endless road.
  void newRun({int? seed}) {
    _dropSaved();
    final road = profile.endless && profile.roadOpen, n = seed ?? _clock().microsecondsSinceEpoch % 0x7fffffff, level = allLevels[profile.stage];
    sim = road ? Sim(era: eras[0], loadout: profile.loadout(0), seed: n, endless: true) : Sim.level(level, loadout: profile.loadout(level.world), seed: n, ease: profile.ease(level.index, hard: profile.hard), hard: profile.hard);
    changed();
  }

  /// Straight into a level, from the results.
  void playLevel(int i, {bool hard = false}) {
    profile.chooseLevel(i, hard: hard);
    newRun();
  }

  void continueRun() {
    final old = saved;
    if (old == null) return;
    // built again, so upgrades bought since then count
    final day = old.daily;
    sim = Sim.fromJson(old.toJson(), day == null ? profile.loadout(old.era.id) : Daily(day).loadout(best: profile.bestOn(day), aimLine: profile.aimLine));
    // it is being played now; the stored copy stays until the next save
    saved = null;
    _done = [];
    notifyListeners();
  }

  /// Called every few seconds, on pause and when the app is hidden.
  void saveRun() {
    final s = sim;
    if (s == null || s.phase == Phase.won || s.phase == Phase.lost) return;
    store.saveRun(s);
    store.saveProfile(profile);
  }

  void leaveRun() {
    final s = sim!;
    saveRun();
    saved = Sim.fromJson(s.toJson(), s.loadout);
    sim = null;
    notifyListeners();
  }

  void restartRun() {
    final s = sim!;
    profile.payCollected(s);
    sim = null;
    if (s.daily != null) return newDaily();
    profile.endless = s.endless;
    if (s.stage != null) profile.chooseLevel(s.stage!.index, hard: s.hard);
    newRun();
  }

  /// Pays the run at once, so closing the app on the results loses nothing.
  /// [first] counts the last missions of the run.
  RunResult finishRunAfter(VoidCallback first) {
    first();
    final s = sim!, day = s.daily, stars = day == null ? 0 : profile.starsOn(day);
    final before = day != null ? profile.bestOn(day).toDouble() : (s.endless ? profile.road.toDouble() : (s.stage == null ? profile.best[s.era.id] : 0.0)), now = s.endless ? s.metres.toDouble() : s.distance;
    if (s.stage != null && s.phase == Phase.won) countMission(MissionKind.levels, 1);
    final firstWin = !s.endless && s.phase == Phase.won && (s.stage?.last ?? true) && profile.wins[s.era.id] == 0;
    final bonus = profile.payRun(s);
    store.saveProfile(profile);
    store.clearRun();
    return RunResult(s, bonus: bonus, missions: [..._done], newBest: now > before && before > 0.02, bestBefore: before, opened: firstWin ? _openedBy(s.era.id) : const [], starsBefore: stars, prize: s.stage == null ? null : profile.prize, week: day == null ? (0, 0) : profile.weekWon);
  }

  /// What the first win of a world brings.
  List<(String, String)> _openedBy(int era) => [
        if (era + 1 < eras.length) ('ic_journey', s.eraName(era + 1)),
        if (era == 0) ('ic_road', s.road),
        if (era == 0) ('wp_$firstGun', s.weaponName(firstGun)),
        ('ic_medal', s.hardLevels),
        for (final (i, h) in heroes.indexed)
          if (h.afterEra == era) ('ic_medal', s.heroName(i)),
      ];

  /// The words that go with a result he shows his friends: how far he came,
  /// and where they can try it.
  String shareText(RunResult r) {
    final d = r.daily, metres = r.sim.metres;
    if (d == null) return '${s.roadMessage(metres)}\n$gameLink';
    final got = d.stars(metres);
    return '${s.dailyMessage(dayText(d.day), metres, '★' * got + '☆' * (3 - got))}\n$gameLink';
  }

  /// A day of the daily challenge as "24/12".
  static String dayText(int day) {
    final date = DateTime.fromMillisecondsSinceEpoch(day * 86400000, isUtc: true);
    return '${date.day}/${date.month}';
  }

  /// The same kind of run once more, from the results.
  void again() {
    final s = sim!;
    if (s.stage != null) return playLevel(s.stage!.index, hard: s.hard);
    // he may have looked at another world before he went on with this road
    profile.endless = s.endless;
    newRun();
  }

  void closeResults() {
    sim = null;
    notifyListeners();
  }

  /// Returns the missions this finished.
  List<Mission> countMission(MissionKind kind, int value) {
    final done = profile.advance(kind, value);
    _done.addAll(done);
    return done;
  }

  // ---- home ----

  /// The upgrade to talk about on the results screen: what can be bought now,
  /// or else what is closest.
  (Upgrade, int missing) get nextGoal {
    final open = [for (final u in Upgrade.values) if (!profile.maxed(u)) u];
    for (final u in open) {
      if (profile.canBuy(u)) return (u, 0);
    }
    final u = open.reduce((a, b) => profile.cost(a) <= profile.cost(b) ? a : b);
    return (u, math.max(0, profile.cost(u) - profile.gold));
  }

  /// The next star prize of a world: the stars still missing for it and its
  /// gold. Null when all three are taken.
  (int missing, int gold)? starGoal(int world) {
    final step = profile.starTaken[world];
    if (step >= starGoals.length) return null;
    return (math.max(0, starGoals[step] - profile.starsIn(world)), starPrize(world, step).$1);
  }

  void resetProgress() {
    profile.reset();
    saved = null;
    store.clearRun();
    changed();
  }
}

/// Gives every widget the app object.
class AppScope extends InheritedNotifier<App> {
  const AppScope({super.key, required App app, required super.child}) : super(notifier: app);

  static App of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
