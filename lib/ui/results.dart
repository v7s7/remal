import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import '../core/levels.dart';
import '../core/profile.dart';
import '../core/sim.dart';
import 'figures.dart' show FoePic;
import 'gear_tab.dart';
import 'home_screen.dart' show RowMarks;
import 'kit.dart';
import 'level_map.dart';
import 'share_sheet.dart';
import 'sheets.dart';

/// What the player earned, shown after the last scene.
class Results extends StatefulWidget {
  const Results({super.key, required this.result});

  final RunResult result;

  @override
  State<Results> createState() => _ResultsState();
}

class _ResultsState extends State<Results> with SingleTickerProviderStateMixin {
  late final AnimationController _count = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  double _clink = 0;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _count.addListener(() {
      if (_count.value - _clink > 0.09 && widget.result.total > 0 && _count.value < 0.98) {
        _clink = _count.value;
        AppScope.of(context).sfx.play('coin', volume: 0.45);
      }
    });
    Future.delayed(const Duration(milliseconds: 350), () => mounted ? _count.forward() : null);
  }

  @override
  void dispose() {
    _count.dispose();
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

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, r = widget.result, sim = r.sim, near = _nearMiss(app);
    final (goal, missing) = app.nextGoal;
    final level = app.profile.level(goal) + 1, daily = r.daily, stage = sim.stage, prize = r.prize, stars = daily?.stars(sim.metres) ?? prize?.stars ?? 0;
    final closest = (sim.closest / unitsPerMetre).floor();
    // marks of the endless road that this run reached, and their gold (it is in the total)
    final marksWon = sim.marks - sim.loadout.marks, markGold = [for (var i = sim.loadout.marks; i < sim.marks; i++) sim.loadout.mark(i).$2].fold(0, (a, b) => a + b);
    // after a won level: the star prize of its world, when it is at most three stars away
    final starGoal = r.won && stage != null ? app.starGoal(stage.world) : null, starHint = starGoal != null && starGoal.$1 <= 3 ? starGoal : null;
    // a hard world ends with its boss
    final next = r.won && stage != null && (sim.hard ? !stage.last : stage.index + 1 < allLevels.length);
    return Stack(alignment: Alignment.center, children: [
      const Shade(alpha: 0.66),
      if (r.won) const IgnorePointer(child: OverflowBox(maxWidth: 1200, maxHeight: 1200, child: Rays(size: 1000))),
      // a win that opens something new needs the most room: it shrinks to fit
      Padding(
        padding: Stage.of(context).safe.copyWith(top: 8, bottom: 8),
        child: PopIn(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (daily != null)
            Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
              for (var i = 0; i < 3; i++) Padding(padding: EdgeInsets.fromLTRB(5, i == 1 ? 0 : 10, 5, 4), child: PopIn(delay: 0.2 + 0.2 * i, from: 0.2, child: StarMark(i < stars, size: 56))),
            ]),
          // a level: under each star what it was for, so a missing one says why
          if (stage != null && r.won)
            Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, (text, got)) in [(sim.hard ? s.goalHard : s.goalWin, true), (s.goalHeads(stage.heads), sim.headKills >= stage.heads), (s.goalNear(stage.near), closest >= stage.near)].indexed)
                SizedBox(
                  width: 190,
                  child: PopIn(
                    delay: 0.2 + 0.2 * i,
                    from: 0.2,
                    child: Column(children: [
                      Padding(padding: EdgeInsets.only(top: i == 1 ? 0 : 7), child: StarMark(got, size: 48)),
                      SizedBox(height: i == 1 ? 7 : 0),
                      Opacity(opacity: got ? 1 : 0.75, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: 16, width: 3.3, color: got ? Look.cream : const Color(0xFFE2C9A0)))),
                    ]),
                  ),
                ),
            ]),
          if (r.won) InkWords(stage == null || stage.last ? s.victory : s.levelWon, size: stage == null ? 56 : 46, gradient: const [Color(0xFFFFF7C2), Color(0xFFF29A1F)]),
          Panel(
            width: 560,
            pad: const EdgeInsets.fromLTRB(28, 18, 28, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnimatedBuilder(
                animation: _count,
                builder: (context, _) => GoldText((r.total * Curves.easeOut.transform(_count.value)).round(), size: 58, color: Look.gold, plus: true),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Words('${daily != null ? s.starGold : (r.won ? (stage == null ? s.winBonus : s.levelBonus) : (sim.endless ? s.roadBonus : s.lossBonus))}: ', size: 15, weight: 600, color: Look.brown),
                Text('+${brief(r.bonus)}', textDirection: TextDirection.ltr, style: rubik(15, weight: 700, color: Look.brown)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                for (final (i, stat) in [
                  if (stage != null && r.won) _Stat(s.closest, s.metres(closest), gold: closest >= stage.near) else _Stat(s.distance, sim.endless ? s.metres(sim.metres) : '${(sim.distance * 100).floor()}%', best: r.newBest),
                  _Stat(s.kills, '${sim.kills}'),
                  stage != null ? _Stat(s.byHead, '${sim.headKills}/${stage.heads}', gold: r.won && sim.headKills >= stage.heads) : _Stat(s.headshots, '${sim.headshots}'),
                  _Stat(s.bestStreak, '${sim.bestStreak}'),
                ].indexed)
                  Expanded(child: PopIn(delay: 0.16 + 0.14 * i, from: 0.4, child: stat)),
              ]),
              if (prize != null && prize.stars > 0) ...[
                const SizedBox(height: 9),
                _Prizes(prize, stage!.world),
              ],
              // (not after level 1: he does not know the big strike yet)
              if (r.row.$2 > r.row.$1 && stage != null && stage.index > 0) ...[
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  RowMarks(r.row.$2, size: 23),
                  const SizedBox(width: 9),
                  Flexible(child: Words(s.rowGives(rowCharge[math.min(r.row.$2, rowCharge.length - 1)]), size: 15.5, weight: 700, lines: 1)),
                ]),
              ] else if (r.row.$1 > 1 && r.row.$2 == 0) ...[
                const SizedBox(height: 8),
                Words(s.rowOver(r.row.$1), size: 15.5, weight: 600, color: Look.brown),
              ],
              if (r.opened.isNotEmpty) ...[
                const SizedBox(height: 8),
                _Opened(r.opened),
              ],
              if (marksWon > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const StarMark(true, size: 20),
                    const SizedBox(width: 8),
                    Flexible(child: Words(s.marksReached(marksWon), size: 15.5, weight: 600, lines: 1)),
                    const SizedBox(width: 10),
                    GoldText(markGold, size: 17, plus: true),
                  ]),
                ),
              for (final m in r.missions.take((r.opened.isEmpty && prize?.gear == null ? 2 : 1) - (marksWon > 0 ? 1 : 0)))
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const SignIcon(Sign.check, size: 19, color: Color(0xFF8CC63F)),
                    const SizedBox(width: 8),
                    Flexible(child: Words(s.mission(m.kind, m.target), size: 15.5, weight: 600, lines: 1)),
                    const SizedBox(width: 10),
                    GoldText(m.reward(app.profile.worth), size: 17, plus: true),
                  ]),
                ),
              if (near != null) ...[
                const SizedBox(height: 9),
                Words(near, size: 19, weight: 700, color: const Color(0xFFB02B17), align: TextAlign.center),
                const SizedBox(height: 5),
                _Near(sim),
              ],
              if (!r.won && stage != null && app.profile.ease(stage.index, hard: sim.hard) < 1) ...[
                const SizedBox(height: 5),
                Words(s.easier(((1 - app.profile.ease(stage.index, hard: sim.hard)) * 100).round()), size: 15.5, weight: 600, color: Look.brown, align: TextAlign.center),
              ],
              // the week's prize: what this run added to it, or how far it is
              if (daily != null) ...[
                const SizedBox(height: 8),
                SizedBox(width: 236, child: WeekBar(day: daily.day, won: r.week)),
              ],
              if (r.opened.isEmpty || stage == null) const SizedBox(height: 9),
              if (r.opened.isEmpty || stage == null) Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(color: const Color(0x33C98A2E), borderRadius: BorderRadius.circular(12)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (daily != null) ...[
                    const StarMark(true, size: 24),
                    const SizedBox(width: 9),
                    Flexible(child: Words(stars < 3 ? s.nextStar(daily.goals[stars] - sim.metres) : s.dailyBest(app.profile.bestOn(daily.day)), size: 16, weight: 600)),
                  ] else if (starHint != null) ...[
                    const StarMark(true, size: 24),
                    const SizedBox(width: 9),
                    Flexible(child: Words(starHint.$1 == 0 ? s.starPrizeWaits(starHint.$2) : s.moreStars(starHint.$1, starHint.$2), size: 16, weight: 600)),
                  ] else ...[
                    Pic(switch (goal) { Upgrade.weapon => 'ic_weapon', Upgrade.rate => 'ic_rate', Upgrade.income => 'ic_gold' }, width: 28, height: 28),
                    const SizedBox(width: 9),
                    Flexible(child: Words(missing == 0 ? s.canAfford(goal, level) : s.moreGold(brief(missing), goal, level), size: 16, weight: 600)),
                  ],
                ]),
              ),
              const SizedBox(height: 12),
              if (daily != null)
                Row(children: [
                  Expanded(child: Chunky(height: 54, pulse: true, onTap: app.newDaily, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.tryAgain, size: 23)))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Chunky(height: 54, colors: Look.amber, onTap: () => setState(() => _sharing = true), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.share, size: 23))),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Chunky(height: 54, colors: Look.teal, onTap: app.closeResults, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.cont, size: 23)))),
                ])
              else
                Row(children: [
                  Expanded(
                    flex: 3,
                    child: next
                        ? Chunky(height: 56, pulse: true, onTap: () => app.playLevel(stage.index + 1, hard: sim.hard), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.next, size: 26)))
                        : Chunky(height: 56, pulse: true, onTap: app.again, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.tryAgain, size: 26))),
                  ),
                  if (next && stars < 3) ...[
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: Chunky(height: 56, colors: Look.amber, onTap: app.again, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.tryAgain, size: 21)))),
                  ],
                  // how far he came on the road is worth showing
                  if (sim.endless) ...[
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: Chunky(height: 56, colors: Look.amber, onTap: () => setState(() => _sharing = true), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.share, size: 21)))),
                  ],
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: Chunky(height: 56, colors: Look.teal, onTap: app.closeResults, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.home, size: 21)))),
                ]),
            ]),
          ),
        ]))),
      ),
      Shown(_sharing ? ShareSheet(result: r, onClose: () => setState(() => _sharing = false)) : null),
    ]);
  }
}

/// How little was missing, as a bar: what is left of the boss, or of the way.
class _Near extends StatelessWidget {
  const _Near(this.sim);

  final Sim sim;

  @override
  Widget build(BuildContext context) {
    final boss = sim.boss, ar = AppScope.of(context).s.ar;
    return Row(mainAxisAlignment: MainAxisAlignment.center, textDirection: ar ? TextDirection.ltr : TextDirection.rtl, children: [
      SizedBox(width: 250, child: boss != null ? InkBar(value: boss.hp / boss.maxHp, height: 15, colors: Look.red) : InkBar(value: sim.endless ? sim.metres / math.max(1, sim.loadout.bestRoad) : sim.distance, height: 15, colors: Look.amber, fromRight: ar)),
      const SizedBox(width: 7),
      if (boss != null) FoePic(boss.def.id, height: 32) else const StarMark(true, size: 24),
    ]);
  }
}

/// What winning a level brought: a new piece of gear and material.
class _Prizes extends StatelessWidget {
  const _Prizes(this.prize, this.world);

  final LevelPrize prize;
  final int world;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, g = prize.gear;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (g != null) ...[
          PopIn(delay: 0.5, from: 0.2, child: SizedBox(width: 62, height: 62, child: GearTile(g, step: 1, chosen: true))),
          const SizedBox(width: 11),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Words(s.newGear, size: 15, weight: 700, color: const Color(0xFFB02B17)),
            Words(s.gearName(g), size: 20, big: true),
          ]),
          const SizedBox(width: 24),
        ],
        if (prize.medal) ...[
          const PopIn(delay: 0.5, from: 0.2, child: Pic('ic_medal', width: 54, height: 54)),
          const SizedBox(width: 9),
          Words(s.newMedal, size: 20, big: true),
          const SizedBox(width: 24),
        ],
        Pic(stuffPic(world), width: 40, height: 40),
        const SizedBox(width: 7),
        InkWords('+${prize.stuff}', size: 24),
        const SizedBox(width: 8),
        Words(s.stuffName(world), size: 16, weight: 600, color: Look.brown),
      ]),
    );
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
  const _Stat(this.label, this.value, {this.best = false, this.gold = false});

  final String label, value;

  /// [best]: a new record. [gold]: this goal is reached.
  final bool best, gold;

  @override
  Widget build(BuildContext context) => Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Words(label, size: 14, weight: 600, color: Look.brown)),
          InkWords(value, size: 27, color: best || gold ? Look.gold : Look.cream),
          if (best) FittedBox(fit: BoxFit.scaleDown, child: Words(AppScope.of(context).s.newBest, size: 13, weight: 700, color: const Color(0xFFB02B17))),
      ]);
}
