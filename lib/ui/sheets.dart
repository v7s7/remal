import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/online.dart';
import '../core/balance.dart';
import '../core/daily.dart';
import '../core/duel.dart';
import '../core/profile.dart';
import '../game/art.dart';
import 'duel.dart';
import 'figures.dart';
import 'friends.dart';
import 'kit.dart';
import 'level_map.dart';
import 'pages.dart';
import 'trainers.dart';

/// Everything that opens over Home. The first ones are windows in the middle of the screen,
/// the others are pages of their own.
enum SheetKind {
  missions,
  gift,
  daily,
  duel,
  trainers,
  friends,
  settings(page: true),
  profile(page: true),
  leaders(page: true),
  match(page: true),
  land(page: true),
  shop(page: true),
  bag(page: true),
  account(page: true),
  admin(page: true);

  const SheetKind({this.page = false});

  /// It covers the whole screen.
  final bool page;
}

/// A window in the middle of the screen, over Home. Tapping outside closes it.
class SheetWindow extends StatelessWidget {
  const SheetWindow({super.key, required this.kind, required this.onClose, required this.onWho, required this.onAdd, required this.onTrainers, this.add = false, this.goal = 0});

  final SheetKind kind;
  final VoidCallback onClose;

  /// Opens the lists of his friends to add one, and whether they open for that.
  final VoidCallback onAdd;
  final bool add;

  /// Opens the window of the trainers, and the one he came for ([TrainersSheet.goal]).
  final VoidCallback onTrainers;
  final int goal;

  /// Opens the page of a friend.
  final void Function(Ranked) onWho;

  @override
  Widget build(BuildContext context) {
    final stage = Stage.of(context), app = AppScope.of(context), s = app.s;
    final width = switch (kind) { SheetKind.gift => 520.0, SheetKind.daily => 600.0, SheetKind.duel => 640.0, SheetKind.trainers => 690.0, SheetKind.friends => 660.0, SheetKind.missions => 540.0, _ => 420.0 };
    return Stack(children: [
      Shade(onTap: onClose),
      Positioned(
        top: stage.safe.top + (kind == SheetKind.friends ? 16 : 28),
        bottom: stage.safe.bottom + 14,
        left: stage.safe.left + 12,
        right: stage.safe.right + 12,
        child: PopIn(
          from: 0.92,
          child: BesideKeys(
            child: Stack(clipBehavior: Clip.none, children: [
              Panel(
                width: width,
                title: switch (kind) { SheetKind.missions => s.missions, SheetKind.gift => s.giftTitle, SheetKind.daily => s.daily, SheetKind.duel => app.canMeet ? s.friends : s.duelTitle, SheetKind.trainers => s.trainers, _ => null },
                pad: kind == SheetKind.friends ? const EdgeInsets.fromLTRB(20, 13, 20, 14) : const EdgeInsets.fromLTRB(24, 34, 24, 18),
                child: switch (kind) { SheetKind.missions => const _Missions(), SheetKind.gift => const _Gift(), SheetKind.daily => const _Challenge(), SheetKind.duel => DuelMenu(onAdd: app.online == null ? null : onAdd, onTrainers: onTrainers), SheetKind.trainers => TrainersSheet(goal: goal), _ => FriendsSheet(onWho: onWho, onTrainers: onTrainers, add: add) },
              ),
              PositionedDirectional(
                top: -10,
                end: -10,
                child: Chunky(onTap: onClose, width: 42, height: 44, radius: 21, pad: EdgeInsets.zero, label: s.close, child: const SignIcon(Sign.close, size: 18)),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

// ---- missions ----

String missionPic(MissionKind k) => switch (k) {
      MissionKind.kills => 'ic_heavy',
      MissionKind.headshots => 'ic_marksman',
      MissionKind.streak => 'ic_crit',
      MissionKind.levels => 'ic_journey',
      MissionKind.bosses => 'ic_medal',
      MissionKind.power => 'ic_quick',
    };

class _Missions extends StatelessWidget {
  const _Missions();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const _DayChest(),
      const SizedBox(height: 5),
      for (final m in app.profile.missions)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Pic(missionPic(m.kind), width: 44, height: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Words(app.s.mission(m.kind, m.target), size: 16.5, weight: 600, lines: 2),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(child: InkBar(value: m.done / m.target, colors: Look.teal, fromRight: app.s.ar)),
                  const SizedBox(width: 10),
                  SizedBox(width: 66, child: Text('${m.done} / ${m.target}', textDirection: TextDirection.ltr, textAlign: TextAlign.center, style: rubik(14, weight: 600, color: Look.brown))),
                ]),
              ]),
            ),
            const SizedBox(width: 10),
            // the same width for all, so that the bars are equally long
            SizedBox(width: 74, child: FittedBox(fit: BoxFit.scaleDown, child: GoldText(m.reward(AppScope.of(context).profile.worth), size: 20))),
          ]),
        ),
      const SizedBox(height: 6),
      Row(children: [
        const Pic('ic_chest', width: 34, height: 34),
        const SizedBox(width: 10),
        Expanded(child: Words(app.s.chestRule, size: 14, color: Look.brown, lines: 3)),
      ]),
    ]);
  }
}

/// Four small things a day, and a chest for all of them. What is in it stands there before.
class _DayChest extends StatelessWidget {
  const _DayChest();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, today = app.today, had = p.hasChest(today), ready = p.chestReady(today);
    Widget goal(DayGoal g) {
      final (done, of) = p.dayGoal(g, today);
      final ok = done >= of;
      return Expanded(
        child: Column(children: [
          SizedBox(
            height: 44,
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              Opacity(opacity: ok ? 0.45 : 1, child: Pic(switch (g) { DayGoal.gift => 'ic_gift', DayGoal.daily => 'ic_flag', DayGoal.runs => 'ic_journey', DayGoal.heads => 'ic_crit' }, width: 40, height: 40)),
              if (ok) const SignIcon(Sign.check, size: 30, color: Color(0xFF6FA82F)),
            ]),
          ),
          FittedBox(fit: BoxFit.scaleDown, child: Words(s.dayGoal(g), size: 13, weight: 600)),
          SizedBox(height: 17, child: of > 1 && !ok ? Text('$done / $of', textDirection: TextDirection.ltr, style: rubik(12.5, weight: 600, color: Look.brown)) : null),
        ]),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 7, 12, 5),
      decoration: BoxDecoration(color: const Color(0x33C98A2E), borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Expanded(
          child: Column(children: [
            Words(s.chestToday, size: 19, big: true),
            const SizedBox(height: 2),
            Row(children: [for (final g in DayGoal.values) goal(g)]),
          ]),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 118,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Pic(had ? 'ic_chest_open' : 'ic_chest', width: 58, height: 52),
            if (had)
              Padding(padding: const EdgeInsets.only(top: 5, bottom: 9), child: FittedBox(fit: BoxFit.scaleDown, child: Words(s.chestGone, size: 14, weight: 700, color: Look.brown)))
            else if (ready)
              // the gold on the button itself, as with the caravan on Home
              Chunky(
                height: 38,
                width: double.infinity,
                radius: 13,
                pulse: true,
                quiet: true,
                colors: Look.green,
                pad: const EdgeInsets.symmetric(horizontal: 6),
                label: s.claim,
                onTap: () {
                  p.takeChest(today);
                  app.sfx.play('coins');
                  app.buzz(2);
                  app.changed();
                },
                child: FittedBox(fit: BoxFit.scaleDown, child: GoldText(p.chestLoad, size: 20, plus: true)),
              )
            else
              SizedBox(height: 38, child: FittedBox(fit: BoxFit.scaleDown, child: GoldText(p.chestLoad, size: 20, plus: true))),
          ]),
        ),
      ]),
    );
  }
}

// ---- daily challenge ----

class _Challenge extends StatelessWidget {
  const _Challenge();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, d = app.dailyToday, got = p.starsOn(d.day), best = p.bestOn(d.day);
    // ready before he taps Play
    ArtScope.of(context).need({...Art.show(d.hero, d.outfit), ...Art.fight(d.hero, d.outfit)});
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 172,
          child: Column(children: [
            Container(
              height: 112,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE7B0), Color(0xFFE9A95B)]), borderRadius: BorderRadius.circular(14)),
              foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: Look.ink, width: 2.6)),
              child: HeroFace(hero: d.hero, outfit: d.outfit),
            ),
            const SizedBox(height: 5),
            FittedBox(fit: BoxFit.scaleDown, child: Words(s.heroName(d.hero), size: 21, big: true)),
            FittedBox(fit: BoxFit.scaleDown, child: Words(s.weaponName(d.arm), size: 15, weight: 600, color: Look.brown)),
            const SizedBox(height: 8),
            WeekBar(day: d.day),
          ]),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Words(s.dailyRule, size: 15.5, weight: 500, lines: 3),
            const SizedBox(height: 6),
            for (final (i, goal) in d.goals.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  for (var k = 0; k < 3; k++) ...[Opacity(opacity: k <= i ? 1 : 0, child: StarMark(i < got, size: 25)), const SizedBox(width: 2)],
                  const SizedBox(width: 8),
                  Expanded(child: Words(s.metres(goal), size: 19, big: true)),
                  if (i < got) const SignIcon(Sign.check, size: 23, color: Color(0xFF6FA82F)) else GoldText(dailyReward(i + 1, p.erasUnlocked, p.dayWorth), size: 20, plus: true),
                ]),
              ),
            const SizedBox(height: 9),
            Row(children: [
              Chunky(width: 168, height: 54, pulse: true, onTap: app.newDaily, child: Row(mainAxisSize: MainAxisSize.min, children: [const SignIcon(Sign.play, size: 22), const SizedBox(width: 9), InkWords(s.play, size: 27)])),
              const SizedBox(width: 12),
              if (best > 0) Expanded(child: Words(s.dailyBest(best), size: 15, weight: 600, color: Look.brown, lines: 2)),
            ]),
          ]),
        ),
      ]),
      const SizedBox(height: 11),
      Container(
        padding: const EdgeInsets.fromLTRB(12, 5, 12, 6),
        decoration: BoxDecoration(color: const Color(0x33C98A2E), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          for (final (name, value) in [
            (s.starsLabel, thousands(p.allStars)),
            (s.roadShort, s.metres(p.road)),
            (s.kills, thousands(p.allKills)),
            (s.headshots, thousands(p.allHeads)),
            (s.bossesLabel, thousands(p.allBosses)),
            (s.bestStreak, '${p.longestStreak}'),
          ])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 12.5, weight: 600, color: Look.brown)),
                  FittedBox(fit: BoxFit.scaleDown, child: InkWords(value, size: 19)),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}

/// The stars of this week's daily challenges, on the way to the next of the
/// three prizes. [won] is what a run has just brought.
class WeekBar extends StatelessWidget {
  const WeekBar({super.key, required this.day, this.won = (0, 0)});

  final int day;
  final (int, int) won;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, stars = p.weekStarsOn(day), taken = p.weekTakenOn(day);
    final done = taken >= weekGoals.length, goal = weekGoals[done ? weekGoals.length - 1 : taken], from = taken == 0 ? 0 : weekGoals[taken - 1];
    final next = done ? (0, 0) : weekPrize(taken, p.erasUnlocked, p.dayWorth), shown = won.$1 > 0 ? won : next;
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 4, 8, 5),
      decoration: BoxDecoration(color: const Color(0x33C98A2E), borderRadius: BorderRadius.circular(11)),
      child: Row(children: [
        const Pic('ic_chest', width: 30, height: 30),
        const SizedBox(width: 6),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(won.$1 > 0 ? s.weekPrize : (done ? s.weekDone : s.thisWeek), size: 13, weight: 700, color: won.$1 > 0 ? const Color(0xFFB02B17) : Look.brown))),
              const SizedBox(width: 4),
              const StarMark(true, size: 15),
              const SizedBox(width: 2),
              Words(done ? '$stars' : '$stars/$goal', size: 15, big: true),
            ]),
            const SizedBox(height: 2),
            InkBar(value: done ? 1 : (stars - from) / (goal - from), height: 9, colors: Look.amber, fromRight: s.ar),
            if (shown.$1 > 0)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  GoldText(shown.$1, size: 14, plus: true),
                  const SizedBox(width: 8),
                  Words('+${shown.$2}', size: 14, big: true),
                  const SizedBox(width: 2),
                  Pic(stuffPic(p.erasUnlocked - 1), width: 17, height: 17),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

// ---- daily gift ----

class _Gift extends StatelessWidget {
  const _Gift();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, today = app.today, s = app.s;
    final ready = p.giftReady(today), next = p.giftNext(today), week = (next - 1) ~/ 7 * 7;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        for (var d = 1; d <= 7; d++) ...[
          if (d > 1) const SizedBox(width: 6),
          Expanded(child: _GiftDay(day: week + d, amount: giftAmount(d, p.erasUnlocked, p.dayWorth), state: week + d < next || (week + d == next && !ready) ? 0 : (week + d == next ? 1 : 2))),
        ],
      ]),
      const SizedBox(height: 14),
      if (p.giftMissed(today) || p.restNeeded(today) > 0) ...[
        Words(p.giftMissed(today) ? s.giftMissed : s.restUsed(p.restNeeded(today)), size: 15, weight: 600, align: TextAlign.center, color: Look.brown),
        const SizedBox(height: 10),
      ],
      if (ready)
        Chunky(
          height: 58,
          width: 230,
          pulse: true,
          quiet: true,
          colors: Look.green,
          onTap: () {
            p.claimGift(today);
            app.sfx.play('coins');
            app.buzz(2);
            app.changed();
          },
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            InkWords(s.claim, size: 25),
            const SizedBox(width: 12),
            GoldText(giftAmount(next, p.erasUnlocked, p.dayWorth), size: 24, plus: true),
          ]),
        )
      else
        Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Words(s.claimed, size: 24, big: true, color: Look.brown)),
      const SizedBox(height: 10),
      Words(s.tomorrow(p.giftTomorrow(today)), size: 16, weight: 600, color: Look.brown),
      const SizedBox(height: 11),
      // his row, the days that protect it, and what the seventh gift brings
      Container(
        padding: const EdgeInsets.fromLTRB(12, 7, 12, 8),
        decoration: BoxDecoration(color: const Color(0x33C98A2E), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          if (!p.frames.contains(silkFrame)) ...[Pic('fr_${frameNames[silkFrame]}', width: 44, height: 44), const SizedBox(width: 10)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Words(s.inRow(p.giftMissed(today) ? 0 : p.giftStreak), size: 16, weight: 700),
                const SizedBox(width: 18),
                Words(s.restDays, size: 14, weight: 600, color: Look.brown),
                const SizedBox(width: 6),
                for (var i = 0; i < maxRest; i++) Opacity(opacity: i < p.rest - p.restNeeded(today) ? 1 : 0.28, child: const Pic('ic_tent', width: 26, height: 26)),
              ]),
              const SizedBox(height: 2),
              Words(p.frames.contains(silkFrame) ? s.restHow : '${s.frameName(silkFrame)}: ${s.frameHow(silkFrame)}', size: 13, weight: 500, color: Look.brown, lines: 2),
            ]),
          ),
        ]),
      ),
    ]);
  }
}

class _GiftDay extends StatelessWidget {
  const _GiftDay({required this.day, required this.amount, required this.state});

  final int day, amount;

  /// 0 taken, 1 today, 2 later.
  final int state;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Container(
      height: 124,
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: switch (state) { 0 => const [Color(0xFFD9C49B), Color(0xFFC6AC7C)], 1 => const [Color(0xFFFFE68F), Color(0xFFF6B540)], _ => const [Color(0xFFFFF9E8), Color(0xFFF3DDB0)] },
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Look.ink, width: state == 1 ? 3 : 2),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        FittedBox(fit: BoxFit.scaleDown, child: Words(s.day(day), size: 13.5, weight: 700)),
        if (state == 0)
          const SignIcon(Sign.check, size: 34, color: Color(0xFF8CC63F))
        else
          Pic(day % 7 == 0 ? 'ic_chest' : 'ic_gift', width: 46, height: 46),
        FittedBox(fit: BoxFit.scaleDown, child: InkWords(brief(amount), size: 19, color: state == 0 ? const Color(0xFFE9D9B5) : Look.gold)),
      ]),
    );
  }
}
