import 'dart:math' as math;

import 'balance.dart';
import 'duel.dart';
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
    if (s.rocks.isNotEmpty && skill > 0.15) {
      // a boulder in the air comes first: aim where it will be
      final r = s.rocks.first;
      final (mx, my) = s.muzzle(s.aim);
      final t = (r.x - mx) / (s.arm.speed - r.vx);
      if (t > 0) return _turn(s, math.atan2(r.y + r.vy * t - 130 * t * t - my, r.x + r.vx * t - mx), dt);
    }
    // who plays well sees which gazelle has no shadow
    final seen = [for (final e in s.foes) if (!e.hidden && !(e.fake && skill > 0.5)) e];
    if (seen.isEmpty) return;
    _retarget -= dt;
    Enemy? t;
    for (final e in seen) {
      if (e.uid == _target) t = e;
    }
    if (t == null || _retarget <= 0) {
      _retarget = 0.7 - 0.4 * skill;
      double eta(Enemy e) => (e.front - heroX) / e.def.speed;
      t = seen.reduce((a, b) => eta(a) <= eta(b) ? a : b);
      if (t.uid != _target) _goHead = _rng.chance(0.25 + 0.70 * skill);
      _target = t.uid;
    }
    var (x, y) = s.headOf(t);
    if (!_goHead || t.rolled) y = s.enemyBase(t) + t.def.h * 0.5;
    final (mx, my) = s.muzzle(s.aim);
    _turn(s, math.atan2(y - my, x - mx), dt);
  }

  void _turn(Sim s, double want, double dt) {
    // unsteady thumb: about 7 degrees off for a beginner, 0.5 for an expert
    final spread = (7 * math.pow(0.0714, skill)) * math.pi / 180;
    _wobble += -_wobble * 2.5 * dt + (_rng.next() - 0.5) * 3.46 * spread * math.sqrt(5 * dt);
    final step = (0.35 + 2.1 * skill) * dt;
    s.aim = (s.aim + ((want + _wobble - s.aim) * math.min(1, dt * (1.6 + 7 * skill))).clamp(-step, step)).clamp(aimMin, aimMax);
  }
}

/// Plays one whole run without drawing anything.
Sim playRun({required int era, required int seed, Loadout loadout = const Loadout(), double skill = 0.5, double dt = 1 / 60, double maxTime = 400, bool endless = false}) =>
    runToEnd(Sim(era: eras[era], loadout: loadout, seed: seed, endless: endless), Bot(skill, seed * 7 + 13), maxTime, dt);

Sim runToEnd(Sim s, Bot bot, double maxTime, [double dt = 1 / 60]) {
  for (var t = 0.0; t < maxTime && s.phase != Phase.won && s.phase != Phase.lost; t += dt) {
    bot.play(s, dt);
    s.step(dt);
    s.events.clear();
  }
  return s;
}

/// Lets a computer player play a duel and writes it down.
DuelRun playDuel(double skill, int seed, {int hero = 0, int outfit = 0}) {
  final s = duelSim(seed, hero: hero, outfit: outfit), bot = Bot(skill, seed % 100003);
  for (var i = 0; s.phase != Phase.won && s.phase != Phase.lost; i++) {
    // a thumb needs no 360 looks a second
    if (i % 6 == 0 || s.phase == Phase.choosing) bot.play(s, duelStep * 6);
    s.step(duelStep);
    s.events.clear();
  }
  return DuelRun.of(s, name: '', frame: 0);
}
