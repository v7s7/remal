import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/balance.dart';
import 'kit.dart';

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
    final short = ((r.bestBefore - r.sim.distance) * 100).ceil();
    return short > 0 && short <= 10 ? app.s.shortOfBest(short) : null;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, r = widget.result, sim = r.sim, near = _nearMiss(app);
    final (goal, missing) = app.nextGoal;
    final level = app.profile.level(goal) + 1;
    return Stack(alignment: Alignment.center, children: [
      const Shade(alpha: 0.66),
      if (r.won) const IgnorePointer(child: OverflowBox(maxWidth: 1200, maxHeight: 1200, child: Rays(size: 1000))),
      PopIn(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (r.won) InkWords(s.victory, size: 56, gradient: const [Color(0xFFFFF7C2), Color(0xFFF29A1F)]),
          Panel(
            width: 560,
            pad: const EdgeInsets.fromLTRB(28, 18, 28, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnimatedBuilder(
                animation: _count,
                builder: (context, _) => GoldText((r.total * Curves.easeOut.transform(_count.value)).round(), size: 58, color: Look.gold, plus: true),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Words('${r.won ? s.winBonus : s.lossBonus}: ', size: 15, weight: 600, color: Look.brown),
                Text('+${r.bonus}', textDirection: TextDirection.ltr, style: rubik(15, weight: 700, color: Look.brown)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _Stat(s.distance, '${(sim.distance * 100).floor()}%', best: r.newBest),
                _Stat(s.kills, '${sim.kills}'),
                _Stat(s.headshots, '${sim.headshots}'),
                _Stat(s.bestStreak, '${sim.bestStreak}'),
              ]),
              for (final m in r.missions.take(2))
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const SignIcon(Sign.check, size: 19, color: Color(0xFF8CC63F)),
                    const SizedBox(width: 8),
                    Flexible(child: Words(s.mission(m.kind, m.target), size: 15.5, weight: 600, lines: 1)),
                    const SizedBox(width: 10),
                    GoldText(m.reward, size: 17, plus: true),
                  ]),
                ),
              if (near != null) ...[
                const SizedBox(height: 9),
                Words(near, size: 17, weight: 700, color: const Color(0xFFB02B17), align: TextAlign.center),
              ],
              const SizedBox(height: 9),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(color: const Color(0x33C98A2E), borderRadius: BorderRadius.circular(12)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Pic(switch (goal) { Upgrade.weapon => 'ic_weapon', Upgrade.rate => 'ic_rate', Upgrade.income => 'ic_luck' }, width: 28, height: 28),
                  const SizedBox(width: 9),
                  Flexible(child: Words(missing == 0 ? s.canAfford(goal, level) : s.moreGold(missing, goal, level), size: 16, weight: 600)),
                ]),
              ),
              const SizedBox(height: 12),
              Chunky(height: 56, width: 230, pulse: true, onTap: app.closeResults, child: InkWords(s.cont, size: 27)),
            ]),
          ),
        ]),
      ),
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.best = false});

  final String label, value;
  final bool best;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Words(label, size: 14, weight: 600, color: Look.brown)),
          InkWords(value, size: 27, color: best ? Look.gold : Look.cream),
          if (best) FittedBox(fit: BoxFit.scaleDown, child: Words(AppScope.of(context).s.newBest, size: 13, weight: 700, color: const Color(0xFFB02B17))),
        ]),
      );
}
