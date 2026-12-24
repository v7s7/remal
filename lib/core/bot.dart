import 'dart:math' as math;

import 'balance.dart';
import 'rng.dart';
import 'sim.dart';

/// Plays like a person: looks at the most urgent enemy, moves the aim at a
/// human speed, and is never perfectly steady. [skill] 0 is clumsy, 1 is sharp.
class Bot {
  Bot(this.skill, int seed) : _rng = Rng(seed);

  final double skill;
  final Rng _rng;
  double _wobble = 0, _retarget = 0;
  int? _target;
  bool _goHead = true;

  void play(Sim s, double dt) {
    if (s.phase == Phase.choosing) {
      s.choose(s.offer[_rng.below(s.offer.length)]);
      return;
    }
    if (s.foes.isEmpty) return;
    _retarget -= dt;
    Enemy? t;
    for (final e in s.foes) {
      if (e.uid == _target) t = e;
    }
    if (t == null || _retarget <= 0) {
      _retarget = 0.7 - 0.4 * skill;
      double eta(Enemy e) => (e.front - heroX) / e.def.speed;
      t = s.foes.reduce((a, b) => eta(a) <= eta(b) ? a : b);
      if (t.uid != _target) _goHead = _rng.chance(0.25 + 0.70 * skill);
      _target = t.uid;
    }
    var (x, y) = s.headOf(t);
    if (!_goHead) y = s.enemyBase(t) + t.def.h * 0.5;
    final (mx, my) = s.muzzle(s.aim);
    final want = math.atan2(y - my, x - mx);
    // unsteady thumb: about 7 degrees off for a beginner, 0.5 for an expert
    final spread = (7 * math.pow(0.0714, skill)) * math.pi / 180;
    _wobble += -_wobble * 2.5 * dt + (_rng.next() - 0.5) * 3.46 * spread * math.sqrt(5 * dt);
    final step = (0.35 + 2.1 * skill) * dt;
    s.aim = (s.aim + ((want + _wobble - s.aim) * math.min(1, dt * (1.6 + 7 * skill))).clamp(-step, step)).clamp(aimMin, aimMax);
  }
}

/// Plays one whole run without drawing anything.
Sim playRun({required int era, required int seed, Loadout loadout = const Loadout(), double skill = 0.5, double dt = 1 / 60, double maxTime = 400}) {
  final s = Sim(era: eras[era], loadout: loadout, seed: seed), bot = Bot(skill, seed * 7 + 13);
  for (var t = 0.0; t < maxTime && s.phase != Phase.won && s.phase != Phase.lost; t += dt) {
    bot.play(s, dt);
    s.step(dt);
    s.events.clear();
  }
  return s;
}
