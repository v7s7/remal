import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import '../core/levels.dart';
import '../core/sim.dart';
import 'crest.dart';
import 'figures.dart' show FoePic;
import 'gear_tab.dart';
import 'home_screen.dart' show RowMarks;
import 'kit.dart';
import 'level_map.dart';
import 'share_sheet.dart';
import 'sheets.dart';

/// What the player earned, shown after the last scene. A won level: its three stars fall into their places on a crest,
/// then his gold is counted, then comes what else he won. A tap beside the buttons shows all of it at once.
class Results extends StatefulWidget {
  const Results({super.key, required this.result});

  final RunResult result;

  @override
  State<Results> createState() => _ResultsState();
}

/// What a star was for, and what he reached. The three of a level stand in the order of the page: the star for the win is
/// the large one in the middle, because every won level has it.
typedef _Goal = ({String text, String? value, bool got});

class _ResultsState extends State<Results> with SingleTickerProviderStateMixin {
  late final List<_Goal> _goals = _findGoals();

  /// The stars as they stand on the crest, from left to right.
  late final StarTimes _stars = _findTimes();

  /// When the gold is counted, for how long, and when the rest comes.
  late final double _gold = _goals.isEmpty ? 0.35 : _stars.last + (_stars.full ? 0.75 : 0.45), _rest = _gold + 0.55;
  static const _goldFor = 0.95;

  /// Seconds since the page opened.
  late final AnimationController _clock = AnimationController(vsync: this, upperBound: math.max(_rest + 1, _stars.last + 2.7), duration: Duration(milliseconds: (1000 * math.max(_rest + 1, _stars.last + 2.7)).round()));
  double _clink = 0;
  int _landed = 0;
  bool _sharing = false, _calm = false;

  App get _app => AppScope.of(context);

  List<_Goal> _findGoals() {
    final s = _app.s, r = widget.result, sim = r.sim, stage = sim.stage;
    if (r.daily case final d?) return [for (final g in d.goals) (text: s.metres(g), value: null, got: sim.metres >= g)];
    if (stage == null || !r.won) return const [];
    final closest = (sim.closest / unitsPerMetre).floor();
    return [
      (text: s.goalHeads(stage.heads), value: sim.headKills >= stage.heads ? '${sim.headKills}' : '${sim.headKills}/${stage.heads}', got: sim.headKills >= stage.heads),
      (text: sim.hard ? s.goalHard : s.goalWin, value: null, got: true),
      (text: s.goalNear(stage.near), value: s.metres(closest), got: closest >= stage.near),
    ];
  }

  StarTimes _findTimes() {
    if (_goals.isEmpty) return StarTimes(const [null, null, null]);
    final land = List<double?>.filled(3, null);
    var n = 0;
    // a level: the large one first. A day: as the road goes
    for (final i in widget.result.daily != null ? const [0, 1, 2] : const [1, 0, 2]) {
      if (_goals[i].got) land[i] = StarTimes.first + StarTimes.step * n++;
    }
    return StarTimes(_app.s.ar ? land.reversed.toList() : land);
  }

  double? _landOf(int goal) => _stars.land[_app.s.ar ? 2 - goal : goal];

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _calm = MediaQuery.disableAnimationsOf(context) || MediaQuery.reduceMotionOf(context);
    if (_started) return;
    _started = true;
    _clock
      ..addListener(_sound)
      ..forward();
  }

  void _sound() {
    final t = _clock.value, won = [for (final l in _stars.land) ?l]..sort();
    while (_landed < won.length && t >= won[_landed]) {
      _landed++;
      _app
        ..sfx.play('star$_landed', volume: 0.9)
        ..buzz(_landed == 3 ? 3 : _landed);
    }
    if (t > _gold && t < _gold + _goldFor * 0.98 && t - _clink > 0.09 && widget.result.total > 0) {
      _clink = t;
      _app.sfx.play('coin', volume: 0.45);
    }
  }

  /// He does not want to wait: everything is there at once.
  void _skip() {
    if (_clock.value >= _clock.upperBound) return;
    final missing = [for (final l in _stars.land) ?l].length - _landed;
    if (missing > 0) {
      _landed += missing;
      _app.sfx.play('star$_landed', volume: 0.9);
    }
    _clock.value = _clock.upperBound;
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  /// How close it was, or null when there is nothing kind to say.
  String? _nearMiss(App app) {
    final r = widget.result, boss = r.sim.boss;
    if (r.won) return null;
    if (boss != null && boss.hp / boss.maxHp <= 0.5) return app.s.bossLeft(boss.def.id, (boss.hp / boss.maxHp * 100).ceil());
    // most of a boss is still there: the way he walked says nothing kind
    if (boss != null && !r.sim.endless) return null;
    if (r.sim.endless) {
      final short = r.bestBefore.round() - r.sim.metres;
      return short > 0 && short <= 60 ? app.s.metresShort(short) : null;
    }
    if (r.sim.stage != null) {
      final left = ((1 - r.sim.progress) * 100).ceil();
      return left <= 25 ? app.s.almost(left) : null;
    }
    final short = ((r.bestBefore - r.sim.distance) * 100).ceil();
    return short > 0 && short <= 10 ? app.s.shortOfBest(short) : null;
  }

  /// How far the page is pressed down by a star that lands.
  double _kick(double t) {
    var y = 0.0;
    for (final l in _stars.land) {
      if (l != null && t > l) y += (3.5 + 1.5 * _stars.turn(l)) * math.exp(-13 * (t - l)) * math.sin(math.min(math.pi * 2, 34 * (t - l)));
    }
    return y;
  }

  /// The word on the ribbon.
  String _title(App app) {
    final s = app.s, r = widget.result, sim = r.sim, stage = sim.stage;
    if (r.daily != null || sim.endless) return s.metres(sim.metres);
    if (!r.won) return s.wayDone((sim.distance * 100).floor());
    if (stage == null || stage.last) return s.victory;
    return _stars.full ? s.levelPerfect : s.levelWon;
  }

  /// What else there is to say, the most important first. The page has room for [most].
  List<Widget> _notes(App app, int most) {
    final s = app.s, r = widget.result, sim = r.sim, stage = sim.stage, daily = r.daily, stars = daily?.stars(sim.metres) ?? 0;
    final (goal, missing) = app.nextGoal;
    // after a won level: the star prize of its world, when it is at most three stars away
    final starGoal = r.won && stage != null ? app.starGoal(stage.world) : null;
    // marks of the endless road that this run reached, and their gold (it is in the total)
    final marksWon = sim.marks - sim.loadout.marks, markGold = [for (var i = sim.loadout.marks; i < sim.marks; i++) sim.loadout.mark(i).$2].fold(0, (a, b) => a + b);
    const star = StarMark(true, size: 26);
    return [
      if (r.opened.isNotEmpty) _Opened(r.opened),
      if (starGoal != null && starGoal.$1 == 0) _Note(star, s.starPrizeWaits(starGoal.$2), strong: true),
      if (!r.won && stage != null && app.profile.ease(stage.index, hard: sim.hard) < 1) _Note(const Pic('ic_shield', width: 26, height: 26), s.easier(((1 - app.profile.ease(stage.index, hard: sim.hard)) * 100).round())),
      if (marksWon > 0) _Note(const Pic('ic_flag', width: 26, height: 26), s.marksReached(marksWon), gold: markGold),
      if (daily != null) _Note(star, stars < 3 ? s.nextStar(daily.goals[stars] - sim.metres) : s.dailyBest(app.profile.bestOn(daily.day))),
      // (not after level 1: he does not know the big strike yet)
      if (r.row.$2 > r.row.$1 && stage != null && stage.index > 0) _Note(RowMarks(r.row.$2, size: 23), s.rowGives(rowCharge[math.min(r.row.$2, rowCharge.length - 1)])),
      if (starGoal != null && starGoal.$1 > 0 && starGoal.$1 <= 3) _Note(star, s.moreStars(starGoal.$1, starGoal.$2)),
      for (final m in r.missions) _Note(const SignIcon(Sign.check, size: 20, color: Color(0xFF6FA52E)), s.mission(m.kind, m.target), gold: m.reward(app.profile.worth)),
      if (r.row.$1 > 1 && r.row.$2 == 0) _Note(const RowMarks(0, size: 23), s.rowOver(r.row.$1)),
      if (daily == null && !(r.won && stage != null && stage.index == 0)) _Note(Pic(switch (goal) { Upgrade.weapon => 'ic_weapon', Upgrade.rate => 'ic_rate', Upgrade.income => 'ic_gold' }, width: 28, height: 28), missing == 0 ? s.canAfford(goal, app.profile.level(goal) + 1) : s.moreGold(brief(missing), goal, app.profile.level(goal) + 1)),
    ].take(most).toList();
  }

  Widget _buttons(App app) {
    final s = app.s, r = widget.result, sim = r.sim, stage = sim.stage;
    // a hard world ends with its boss
    final next = r.won && stage != null && (sim.hard ? !stage.last : stage.index + 1 < allLevels.length), more = next && !_stars.full;
    Widget one(String text, List<Color> colors, VoidCallback onTap, {int flex = 2, double size = 21, bool star = false}) => Expanded(
          flex: flex,
          child: Chunky(
            height: 56,
            colors: colors,
            pulse: colors == Look.red,
            onTap: onTap,
            child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [InkWords(text, size: size), if (star) ...const [SizedBox(width: 6), StarMark(true, size: 25)]])),
          ),
        );
    void share() => setState(() => _sharing = true);
    const gap = SizedBox(width: 10);
    return Row(children: [
      if (r.daily != null) ...[
        one(s.tryAgain, Look.red, app.newDaily, flex: 3, size: 25),
        gap,
        one(s.share, Look.amber, share),
        gap,
        one(s.cont, Look.teal, app.closeResults),
      ] else ...[
        next ? one(s.next, Look.red, () => app.playLevel(stage.index + 1, hard: sim.hard), flex: 3, size: 26) : one(s.tryAgain, Look.red, app.again, flex: 3, size: 26),
        gap,
        // a star is missing: once more
        if (more) ...[one(s.tryAgain, Look.amber, app.again, star: true), gap],
        // how far he came on the road is worth showing
        if (sim.endless) ...[one(s.share, Look.amber, share), gap],
        one(s.home, Look.teal, app.closeResults),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final app = _app, s = app.s, r = widget.result, sim = r.sim, near = _nearMiss(app), daily = r.daily, stage = sim.stage, prize = r.prize;
    final crest = _goals.isNotEmpty, title = _title(app), notes = _notes(app, crest ? (r.opened.isNotEmpty || prize?.gear != null || daily != null ? 1 : 2) : 2);
    final panel = Panel(
      width: 560,
      pad: EdgeInsets.fromLTRB(28, crest ? 43 : 32, 28, 18),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (crest)
          SizedBox(
            width: 492,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // what was missing is said when the others have landed
              for (final (i, g) in _goals.indexed) Expanded(child: _Comes(_clock, _landOf(i) ?? _stars.last + 0.2, child: _GoalLine(g))),
            ]),
          ),
        if (r.newBest) Words(s.newBest, size: 19, weight: 700, color: const Color(0xFFB02B17)),
        if (!crest && !r.won) ...[
          if (near != null) Words(near, size: 19, weight: 700, color: const Color(0xFFB02B17), align: TextAlign.center),
          if (!sim.endless || near != null) ...[const SizedBox(height: 5), _Near(sim)],
        ],
        SizedBox(height: crest ? 5 : 8),
        _Loot(r, _clock, _gold, _goldFor),
        if (daily != null && r.bonus > 0) Words('${s.starGold}: +${brief(r.bonus)}', size: 14, weight: 600, color: Look.brown),
        if (daily != null) ...[
          const SizedBox(height: 6),
          SizedBox(width: 236, child: WeekBar(day: daily.day, won: r.week)),
        ],
        if (!crest) ...[
          const SizedBox(height: 6),
          Row(children: [
            for (final (i, stat) in [
              _Stat(s.kills, '${sim.kills}'),
              stage != null ? _Stat(s.byHead, '${sim.headKills}/${stage.heads}') : _Stat(s.headshots, '${sim.headshots}'),
              _Stat(s.bestStreak, '${sim.bestStreak}'),
            ].indexed)
              Expanded(child: _Comes(_clock, _gold + 0.12 * i, child: stat)),
          ]),
        ],
        for (final (i, n) in notes.indexed) Padding(padding: const EdgeInsets.only(top: 7), child: _Comes(_clock, _rest + 0.16 * i, from: 0.8, child: n)),
        const SizedBox(height: 12),
        _buttons(app),
      ]),
    );
    final ribbon = Ribbon(title, size: crest ? 29 : 27, gold: _stars.full && daily == null), light = app.slowPhone;
    Widget page = crest
        ? Stack(alignment: Alignment.topCenter, children: [
            Crest(times: _stars, clock: _clock, calm: _calm, light: light),
            Padding(padding: const EdgeInsets.only(top: 148), child: panel),
            // the word comes when the stars have said it
            Positioned(top: 133, child: _Comes(_clock, daily != null ? 0 : _stars.last + 0.14, from: 0.3, child: ribbon)),
            CrestStars(times: _stars, clock: _clock, calm: _calm, light: light),
          ])
        : Stack(alignment: Alignment.topCenter, children: [Padding(padding: const EdgeInsets.only(top: 24), child: panel), ribbon]);
    if (crest && !_calm) {
      page = AnimatedBuilder(animation: _clock, builder: (context, child) => Transform.translate(offset: Offset(0, _kick(_clock.value)), child: child), child: page);
    }
    return Stack(alignment: Alignment.center, children: [
      Shade(alpha: 0.66, onTap: _skip),
      if (r.won)
        IgnorePointer(
          child: AnimatedBuilder(
            animation: _clock,
            // softly, together with the shade
            builder: (context, child) => Opacity(opacity: math.min(1, _clock.value / 0.35), child: child),
            child: const OverflowBox(maxWidth: 1200, maxHeight: 1200, child: Rays(size: 1000)),
          ),
        ),
      // a win that opens something new needs the most room: it shrinks to fit
      Padding(
        padding: Stage.of(context).safe.copyWith(top: 8, bottom: 8),
        child: GestureDetector(onTap: _skip, child: PopIn(child: FittedBox(fit: BoxFit.scaleDown, child: page))),
      ),
      Shown(_sharing ? ShareSheet(result: r, onClose: () => setState(() => _sharing = false)) : null),
    ]);
  }
}

/// Comes at its time and keeps its place before.
class _Comes extends StatelessWidget {
  const _Comes(this.clock, this.at, {required this.child, this.from = 0.4});

  final Animation<double> clock;
  final double at, from;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: clock,
        // drawn once, then only moved and faded
        child: RepaintBoundary(child: child),
        builder: (context, child) {
          final t = ((clock.value - at) / 0.36).clamp(0.0, 1.0);
          return Opacity(opacity: math.min(1, t * 3), child: Transform.scale(scale: from + (1 - from) * Curves.easeOutBack.transform(t), child: child));
        },
      );
}

/// Under a star: what it was for and what he reached. In red when it is missing.
class _GoalLine extends StatelessWidget {
  const _GoalLine(this.goal);

  final _Goal goal;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Column(children: [
          SizedBox(height: 20, child: FittedBox(fit: BoxFit.scaleDown, child: Words(goal.text, size: 14.5, weight: 700, color: goal.got ? Look.brown : const Color(0xFFB02B17)))),
          SizedBox(
            height: 27,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (goal.value case final v?) InkWords(v, size: 22, color: goal.got ? Look.gold : Look.cream),
              if (goal.value != null && goal.got) const SizedBox(width: 6),
              if (goal.got) const SignIcon(Sign.check, size: 21, color: Color(0xFF8CC63F)),
            ]),
          ),
        ]),
      );
}

/// What the run brought, all in one line: his gold, which is counted, then material, a piece of gear or a medal.
class _Loot extends StatelessWidget {
  const _Loot(this.result, this.clock, this.at, this.takes);

  final RunResult result;
  final Animation<double> clock;
  final double at, takes;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, r = result, prize = r.prize, g = prize?.gear, world = r.sim.stage?.world ?? 0, more = prize != null && prize.stars > 0;
    final size = more ? 48.0 : 54.0;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        // as wide from the start as it will be, so that nothing beside it moves
        _Comes(
          clock,
          at - 0.2,
          child: Stack(alignment: AlignmentDirectional.centerStart, children: [
            Opacity(opacity: 0, child: GoldText(r.total, size: size, plus: true)),
            AnimatedBuilder(
              animation: clock,
              builder: (context, _) => GoldText((r.total * Curves.easeOut.transform(((clock.value - at) / takes).clamp(0, 1))).round(), size: size, color: Look.gold, plus: true),
            ),
          ]),
        ),
        if (more) ...[
          const SizedBox(width: 26),
          _Comes(
            clock,
            at + 0.25,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Pic(stuffPic(world), width: 42, height: 42),
              const SizedBox(width: 7),
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                InkWords('+${prize.stuff}', size: 23),
                Words(s.stuffName(world), size: 14, weight: 600, color: Look.brown),
              ]),
            ]),
          ),
        ],
        if (g != null) ...[
          const SizedBox(width: 26),
          _Comes(
            clock,
            at + 0.5,
            from: 0.2,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 60, height: 60, child: GearTile(g, step: 1, chosen: true)),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Words(s.newGear, size: 15, weight: 700, color: const Color(0xFFB02B17)),
                Words(s.gearName(g), size: 19, big: true),
              ]),
            ]),
          ),
        ],
        if (prize?.medal ?? false) ...[
          const SizedBox(width: 26),
          _Comes(clock, at + 0.5, from: 0.2, child: Row(mainAxisSize: MainAxisSize.min, children: [const Pic('ic_medal', width: 54, height: 54), const SizedBox(width: 9), Words(s.newMedal, size: 20, big: true)])),
        ],
      ]),
    );
  }
}

/// One line with a picture: something he did, or what waits for him next.
class _Note extends StatelessWidget {
  const _Note(this.sign, this.text, {this.gold, this.strong = false});

  final Widget sign;
  final String text;
  final int? gold;
  final bool strong;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: BoxDecoration(color: strong ? const Color(0x80FFC94A) : const Color(0x33C98A2E), borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          sign,
          const SizedBox(width: 9),
          Flexible(child: Words(text, size: 16, weight: 600, lines: 1)),
          if (gold case final g?) ...[const SizedBox(width: 10), GoldText(g, size: 17, plus: true)],
        ]),
      );
}

/// How little was missing, as a bar: what is left of the boss, or of the way.
class _Near extends StatelessWidget {
  const _Near(this.sim);

  final Sim sim;

  @override
  Widget build(BuildContext context) {
    final boss = sim.boss, ar = AppScope.of(context).s.ar;
    // the boss stands before what is left of him, the flag at the end of the way
    return Row(mainAxisAlignment: MainAxisAlignment.center, textDirection: ar == (boss != null) ? TextDirection.ltr : TextDirection.rtl, children: [
      SizedBox(width: 250, child: boss != null ? InkBar(value: boss.hp / boss.maxHp, height: 15, colors: Look.red) : InkBar(value: sim.endless ? sim.metres / math.max(1, sim.loadout.bestRoad) : sim.distance, height: 15, colors: Look.amber, fromRight: ar)),
      const SizedBox(width: 7),
      if (boss != null) FoePic(boss.def.id, height: 34) else const Pic('ic_flag', width: 32, height: 32),
    ]);
  }
}

/// What this win opened: worlds, heroes and weapons.
class _Opened extends StatelessWidget {
  const _Opened(this.list);

  final List<(String, String)> list;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 5, 12, 6),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFE68F), Color(0xFFF6B540)]), borderRadius: BorderRadius.circular(13), border: Border.all(color: Look.ink, width: 2.2)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(children: [
            Words(AppScope.of(context).s.opened, size: 17, big: true, color: const Color(0xFFB02B17)),
            // two rows when there is much to say, so that it stays readable
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final part in list.length > 3 ? [list.take(2), list.skip(2)] : [list])
                Row(children: [
                  // a weapon lies across: it gets more room than an icon
                  for (final (pic, name) in part) ...[const SizedBox(width: 14), Pic(pic, width: pic.startsWith('wp_') ? 58 : 28, height: 28), const SizedBox(width: 6), Words(name, size: 16, weight: 700)],
                ]),
            ]),
          ]),
        ),
      );
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label, value;

  @override
  Widget build(BuildContext context) => Column(children: [
        FittedBox(fit: BoxFit.scaleDown, child: Words(label, size: 14, weight: 600, color: Look.brown)),
        InkWords(value, size: 25),
      ]);
}
