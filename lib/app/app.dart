import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/balance.dart';
import '../core/bot.dart';
import '../core/profile.dart';
import '../core/sim.dart';
import 'sfx.dart';
import 'store.dart';
import 'strings.dart';

/// What the results screen shows.
class RunResult {
  RunResult(this.sim, {required this.bonus, required this.missions, required this.newBest, required this.bestBefore});

  final Sim sim;
  final int bonus;
  final List<Mission> missions;
  final bool newBest;
  final double bestBefore;

  bool get won => sim.phase == Phase.won;
  int get total => sim.gold.round() + bonus;
}

/// The one object that knows the player's progress and which screen is open.
class App extends ChangeNotifier {
  App({required this.store, required this.profile, required this.sfx, DateTime Function()? clock, this.botSkill}) : _clock = clock ?? DateTime.now {
    sfx.enabled = profile.sound;
    saved = store.loadRun(profile);
  }

  final Store store;
  final Profile profile;
  final Sfx sfx;
  final DateTime Function() _clock;

  /// Test hook: a bot plays when this is set.
  final double? botSkill;

  /// The run being played, or null on the home screen.
  Sim? sim;

  /// A run that was left halfway.
  Sim? saved;
  List<Mission> _done = [];

  S get s => S(profile.lang == 'ar');
  int get today => dayNumber(_clock());
  Bot? newBot() => botSkill == null ? null : Bot(botSkill!, 5);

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

  void newRun({int? seed}) {
    final old = saved;
    if (old != null) profile.payCollected(old);
    saved = null;
    store.clearRun();
    _done = [];
    sim = Sim(era: eras[profile.era], loadout: profile.loadout(profile.era), seed: seed ?? _clock().microsecondsSinceEpoch % 0x7fffffff);
    changed();
  }

  void continueRun() {
    final old = saved;
    if (old == null) return;
    // built again, so upgrades bought since then count
    sim = Sim.fromJson(old.toJson(), profile.loadout(old.era.id));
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
    profile.era = s.era.id;
    sim = null;
    newRun();
  }

  /// Pays the run at once, so closing the app on the results loses nothing.
  /// [first] counts the last missions of the run.
  RunResult finishRunAfter(VoidCallback first) {
    first();
    final s = sim!, before = profile.best[s.era.id];
    countMission(MissionKind.distance, (s.distance * 100).floor());
    final bonus = profile.payRun(s);
    store.clearRun();
    store.saveProfile(profile);
    return RunResult(s, bonus: bonus, missions: [..._done], newBest: s.distance > before && before > 0.02, bestBefore: before);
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
