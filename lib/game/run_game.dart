import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show EdgeInsets;

import '../app/app.dart';
import '../core/art_data.g.dart';
import '../core/balance.dart';
import '../core/bot.dart';
import '../core/profile.dart';
import '../core/sim.dart';
import 'art.dart';
import 'creature.dart';
import 'effects.dart';
import 'scenery.dart';

enum Shout { boss, streak, best, wind, jackpot, mission, head }

/// Big words over the fight.
class Banner {
  Banner(this.shout, this.text, [this.under = '']);

  final Shout shout;
  final String text, under;
}

class _Body {
  _Body(this.def, this.x, this.up, this.step, this.seed, this.arrows);

  final EnemyDef def;
  final double step, seed;
  final List<(double, double, double)> arrows;
  double x, up, t = 0;
  bool thud = false;
}

class _Stuck {
  _Stuck(this.x, this.y, this.angle);

  double x;
  final double y, angle;
}

const _ink = Color(0xFF3A1D0E);

/// Draws one run and passes what happens in it to sound, vibration and progress.
class RunGame extends Game {
  RunGame({required this.app, required this.art, required this.sim, required this.onEnd})
      : scenery = Scenery(art, sim.era.id),
        fx = Effects(art),
        _bot = app.newBot() {
    look = weaponLook(app.profile.level(Upgrade.weapon));
    for (final id in [sim.era.weak, sim.era.medium, sim.era.tank, sim.era.flyer, sim.era.boss]) {
      _creatures[id] = Creature(enemies[id]!, art['en_$id']);
    }
    _shownAim = sim.aim;
  }

  final App app;
  final Art art;
  final Sim sim;
  final Scenery scenery;
  final Effects fx;
  final void Function(RunResult) onEnd;
  final Bot? _bot;
  late final int look;
  final Map<String, Creature> _creatures = {};

  /// Changes whenever a number in the HUD changes.
  final ValueNotifier<int> tick = ValueNotifier(0);
  final ValueNotifier<Banner?> banner = ValueNotifier(null);

  double w = stageW, h = stageH;
  EdgeInsets safe = EdgeInsets.zero;
  bool held = false;

  /// Set by the keyboard: -1, 0 or 1.
  int keyAim = 0;

  /// True while the first-run lesson holds the game still.
  bool lesson = false;
  double _lessonMoved = 0;

  double _t = 0, _shownAim = 0, _shake = 0, _saveIn = 3, _endT = 0, _lastScroll = 0, _pour = 0, _arrive = 0;
  int _hash = 0, _percent = 0;
  RunResult? _result;
  bool _reported = false;
  double coinPulse = 0;
  final List<_Body> _bodies = [];
  final List<_Stuck> _stuck = [];
  final Map<int, List<(double, double, double)>> _inFoe = {};

  bool get light => fx.light;
  set light(bool v) => fx.light = v;
  bool get _bow => sim.era.weapon == Weapon.bow;
  bool get ended => sim.phase == Phase.won || sim.phase == Phase.lost;

  double get baseY => h - 92 - (h - stageH) * 0.3;

  /// Wide phones get their extra room behind the hero, away from the notch.
  double get _ox => w - stageW;
  double sx(double x) => x + _ox;
  double sy(double y) => baseY - y;
  Offset get counter => Offset(w - safe.right - 116, safe.top + 27);

  @override
  Color backgroundColor() => const Color(0xFFE9B48C);

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    w = size.x;
    h = size.y;
  }

  // ---- input ----

  /// A thumb moved this many units up. Works anywhere on the screen.
  void dragAim(double up) => _turn(up * 0.17 * math.pi / 180);

  void _turn(double by) {
    if (held || ended || sim.phase == Phase.choosing) return;
    sim.aim = (sim.aim + by).clamp(aimMin, aimMax);
    if (lesson) {
      _lessonMoved += by.abs();
      if (_lessonMoved > 0.12) {
        lesson = false;
        app.profile.tutorialDone = true;
        app.changed();
        _say(Shout.head, app.s.tutorialHead);
      }
    }
  }

  // ---- time ----

  @override
  void update(double dt) {
    dt = math.min(dt, 0.05);
    _t += dt;
    if (!held) {
      if (keyAim != 0) _turn(keyAim * 0.95 * dt);
      if (_bot != null && _reported == false) {
        _bot.play(sim, dt);
        if (lesson) _turn(0.02);
      }
      _checkLesson();
      if (!lesson) {
        var left = dt * (ended && _endT < 1.3 ? 0.4 : 1);
        while (left > 1e-6) {
          final step = math.min(left, 1 / 60);
          sim.step(step);
          _hear();
          _moveBodies(step);
          left -= step;
        }
      }
      if (ended) _afterEnd(dt);
      if (sim.phase == Phase.running) {
        _saveIn -= dt;
        if (_saveIn <= 0) {
          _saveIn = 3;
          app.saveRun();
        }
      }
      final scrolled = sim.scroll - _lastScroll;
      _lastScroll = sim.scroll;
      for (final s in _stuck) {
        s.x += scrolled;
      }
      _stuck.removeWhere((s) => s.x > stageW + 40);
      if (fx.update(dt, scrolled) > 0) coinPulse = 1;
    }
    _shake = math.max(0, _shake - dt * 22);
    coinPulse = math.max(0, coinPulse - dt * 6);

    // while he reaches for an arrow his arms ease back toward level
    final want = _bow ? sim.aim * (ended ? 1 : (sim.reload < 0.2 ? 0.35 : (sim.reload < 0.45 ? 0.6 : 1))) : sim.aim;
    _shownAim += (want - _shownAim) * (1 - math.exp(-34 * dt));
    _refreshHud();
  }

  void _refreshHud() {
    final b = sim.boss;
    final now = Object.hash(sim.phase, sim.gold.round(), sim.kills, sim.level, (sim.xp / sim.xpNeed * 60).floor(), (sim.progress * 200).floor(), sim.secondWinds, sim.countdown.ceil(), b == null ? -1 : (b.hp / b.maxHp * 100).ceil(), lesson, held, (coinPulse * 5).ceil());
    if (now != _hash) {
      _hash = now;
      tick.value++;
    }
  }

  void _checkLesson() {
    if (app.profile.tutorialDone || lesson || sim.phase != Phase.running) return;
    if (sim.foes.any((e) => !e.def.flies && e.x < 600)) lesson = true;
  }

  void _say(Shout k, String text, [String under = '']) => banner.value = Banner(k, text, under);

  void _mission(MissionKind k, int value) {
    for (final m in app.countMission(k, value)) {
      _say(Shout.mission, app.s.missionDone, app.s.mission(m.kind, m.target));
      app.sfx.play('mission', volume: 0.8);
    }
  }

  void _hear() {
    for (final e in sim.events) {
      switch (e.type) {
        case Ev.quiver:
          app.sfx.play(_bow ? 'bow_quiver' : 'pump_back', volume: _bow ? 0.55 : 0.6);
        case Ev.nock:
          if (_bow) {
            app.sfx.play('bow_nock', volume: 0.5);
            app.sfx.play('bow_draw', volume: 0.5);
          } else {
            app.sfx.play('pump_fwd', volume: 0.6);
          }
        case Ev.shot:
          if (_bow) {
            app.sfx.oneOf('bow_release', 3, volume: 0.75);
          } else {
            app.sfx.oneOf('musket_shot', 2, volume: 0.8);
            fx.muzzle(e.x, e.y, e.angle);
            _shake = math.max(_shake, 1.8);
          }
        case Ev.hit:
          fx.hit(e.x, e.y, head: e.head, crit: e.crit);
          if (e.crit) fx.word('${e.value.toStringAsFixed(e.value < 10 ? 1 : 0)}!', e.x, e.y + 16, size: 21, color: const Color(0xFFFF8A3D));
          if (e.head) app.buzz(0);
          _stickIn(e);
          if (e.head) _mission(MissionKind.headshots, 1);
          if (sim.streak > 0) _mission(MissionKind.streak, sim.streak);
        case Ev.kill:
          _fall(e);
          fx.word('+${e.value.round()}', e.x, e.y + enemies[e.id]!.h * 0.8);
          fx.coins(e.x, e.y + enemies[e.id]!.h * 0.4, 1 + e.value ~/ 3);
          app.sfx.play('coin', volume: 0.5);
          app.buzz(e.head ? 2 : 1);
          _mission(MissionKind.kills, 1);
        case Ev.stomp:
          fx.dust(e.x, e.y, e.value * 0.8);
          _shake = math.max(_shake, e.value > 0.9 ? 2.6 : 0.6);
          if (e.value > 0.9) app.buzz(1);
        case Ev.chestDrop:
          fx.dust(e.x, e.y, 0.4);
        case Ev.chestOpen:
          final jackpot = e.id == '2';
          fx.word('+${e.value.round()}', e.x, e.y + 62, size: jackpot ? 34 : 24);
          fx.coins(e.x, e.y + 24, jackpot ? 12 : 6);
          app.sfx.play('coins', volume: 0.8);
          if (jackpot) {
            _say(Shout.jackpot, app.s.jackpot, '+${e.value.round()}');
            _shake = 3;
            app.buzz(3);
          }
        case Ev.boss:
          _say(Shout.boss, app.s.enemyName(e.id), app.s.bossGoal);
          app.sfx.play('gong');
          app.buzz(3);
          _arrive = 1;
        case Ev.levelUp:
          app.sfx.play('levelup', volume: 0.8);
          _mission(MissionKind.power, e.value.round());
        case Ev.streak:
          _say(Shout.streak, app.s.streak(e.value.round()));
        case Ev.secondWind:
          _say(Shout.wind, app.s.secondWind);
          fx.wind(sim.groundAt(heroX));
          app.sfx.play('upgrade_rate');
          app.buzz(3);
          _shake = 5;
        case Ev.newBest:
          _say(Shout.best, app.s.newBest);
          app.sfx.play('pick', volume: 0.7);
        case Ev.stuck:
          if (_bow && _stuck.length < 24) {
            _stuck.add(_Stuck(e.x, e.y, e.angle));
          }
          fx.specks(e.x, e.y, 3, const Color(0xFFE2B47E), 70);
        case Ev.win:
          _result = app.finishRunAfter(() => _mission(MissionKind.bosses, 1));
          app.sfx.play('explosion', volume: 0.9);
          app.sfx.play('win', volume: 0.9);
          app.buzz(3);
          _shake = 9;
        case Ev.lose:
          _result = app.finishRunAfter(() {});
          app.sfx.play('gameover', volume: 0.8);
          app.buzz(3);
          _shake = 6;
      }
    }
    sim.events.clear();
    final p = (sim.progress * 100).floor();
    if (p > _percent && !ended) {
      _percent = p;
      _mission(MissionKind.distance, p);
    }
  }

  void _stickIn(SimEvent e) {
    final f = e.foe;
    if (!_bow || f == null) return;
    final list = _inFoe.putIfAbsent(f.uid, () => []);
    if (list.length < 4) list.add((e.x - f.x + 4, e.y - sim.enemyBase(f), sim.aim));
  }

  void _fall(SimEvent e) {
    final f = e.foe!;
    _bodies.add(_Body(f.def, f.x, e.y - sim.groundAt(e.x), f.step, f.seed, _inFoe.remove(f.uid) ?? const []));
    if (_bodies.length > 30) _bodies.removeAt(0);
  }

  void _moveBodies(double dt) {
    final walking = sim.phase == Phase.running && sim.freeze <= 0;
    for (final b in _bodies) {
      b.t += dt;
      if (walking) b.x += walkSpeed * dt;
      final fallTime = b.def.isBoss ? 0.9 : 0.42;
      if (b.def.flies && b.up > 0) {
        b.up -= (60 + b.t * 520) * dt;
        if (b.up <= 0) {
          b.up = 0;
          fx.dust(b.x, sim.groundAt(b.x), 0.4);
        }
      } else if (!b.thud && b.t >= fallTime * 0.85) {
        b.thud = true;
        final x = b.x + (_human(b.def) ? b.def.h * 0.4 : 0);
        fx.dust(x, sim.groundAt(x), b.def.isBoss ? 2.2 : 0.7);
        if (b.def.isBoss) {
          fx.crumble(x, sim.groundAt(x));
          fx.dust(x + 50, sim.groundAt(x), 1.8);
          _shake = 10;
        }
      }
    }
    _bodies.removeWhere((b) => b.x > stageW + b.def.h + 40);
  }

  void _afterEnd(double dt) {
    _endT += dt;
    if (sim.phase == Phase.won) {
      _pour -= dt;
      if (_pour <= 0 && _endT > 0.5 && _endT < 2.2) {
        _pour = 0.16;
        for (final b in _bodies.where((b) => b.def.isBoss)) {
          fx.coins(b.x + 40, sim.groundAt(b.x) + 40, 5);
          app.sfx.play('coin', volume: 0.35);
        }
      }
    }
    if (!_reported && _endT > (sim.phase == Phase.won ? 3.0 : 2.3)) {
      _reported = true;
      onEnd(_result!);
    }
  }

  // ---- drawing ----

  @override
  void render(Canvas canvas) {
    final c = canvas;
    c.save();
    if (_shake > 0) c.translate(_shake * math.sin(_t * 71), _shake * 0.7 * math.sin(_t * 93 + 1));
    c.save();
    // a little larger than the view, so shaking never shows an edge
    c.translate(w / 2, h / 2);
    c.scale(_shake > 0 ? 1.0 + 0.0035 * _shake : 1);
    c.translate(-w / 2, -h / 2);
    scenery.behind(c, w, h, baseY, sim.scroll);
    scenery.ground(c, w, h, baseY, sim.scroll, _ox);
    c.restore();

    for (final b in _bodies) {
      _drawBody(c, b);
    }
    for (final s in _stuck) {
      _arrow(c, sx(s.x), sy(s.y), s.angle, sink: 0.72);
    }
    for (final k in sim.chests) {
      _drawChest(c, k);
    }
    final foes = [...sim.foes]..sort((a, b) => b.x.compareTo(a.x));
    for (final e in foes) {
      _drawFoe(c, e);
    }
    _drawHero(c);
    if (!ended && app.profile.aimLine) _drawAimLine(c);
    for (final s in sim.shots) {
      _drawShot(c, s);
    }
    fx.render(c, sx, sy, counter);
    if (!light) scenery.inFront(c, w, h, sim.scroll);
    c.restore();
    _drawDanger(c);
    if (lesson) _drawLesson(c);
  }

  void _image(Canvas c, String name, Rect to, {ColorFilter? tint, double alpha = 1}) {
    final img = art[name];
    c.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      to,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = tint
        ..color = Color.fromRGBO(255, 255, 255, alpha),
    );
  }

  void _shadow(Canvas c, double x, double width, [double alpha = 0.26]) => c.drawOval(
        Rect.fromCenter(center: Offset(sx(x), sy(sim.groundAt(x)) + 2), width: width, height: width * 0.16),
        Paint()..color = _ink.withValues(alpha: alpha),
      );

  void _arrow(Canvas c, double x, double y, double angle, {double sink = 1}) {
    final (aw, ah) = spriteSize['fx_arrow']!;
    final img = art['fx_arrow'];
    c.save();
    c.translate(x, y);
    c.rotate(-angle);
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width * sink, img.height.toDouble()), Rect.fromLTWH(-aw * 0.8 * sink, -ah * 0.4, aw * 0.8 * sink, ah * 0.8), Paint()..filterQuality = FilterQuality.medium);
    c.restore();
  }

  void _drawShot(Canvas c, Shot s) {
    final a = math.atan2(s.vy, s.vx), x = sx(s.x), y = sy(s.y);
    final len = _bow ? 46.0 : 90.0, from = Offset(x - math.cos(a) * len, y + math.sin(a) * len), to = Offset(x, y);
    final hot = sim.power(Power.burn) > 0;
    c.drawLine(
      from,
      to,
      Paint()
        ..strokeWidth = _bow ? 2.2 : 4
        ..strokeCap = StrokeCap.round
        ..shader = Gradient.linear(from, to, [const Color(0x00FFFFFF), hot ? const Color(0xCCFF8A2B) : (_bow ? const Color(0x99FFF6DC) : const Color(0xCCFFD069))]),
    );
    if (_bow) {
      _arrow(c, x, y, a);
    } else {
      final (bw, bh) = spriteSize['fx_ball']!;
      c.save();
      c.translate(x, y);
      c.rotate(-a);
      _image(c, 'fx_ball', Rect.fromLTWH(-bw * 0.8, -bh * 0.4, bw * 0.8, bh * 0.8));
      c.restore();
    }
    if (hot) {
      final (fw, fh) = spriteSize['fx_flame1']!;
      _image(c, 'fx_flame${(_t * 14).floor() % 4}', Rect.fromLTWH(x - fw * 0.2, y - fh * 0.32, fw * 0.4, fh * 0.4));
    }
  }

  void _drawFoe(Canvas c, Enemy e) {
    final d = e.def, base = sim.enemyBase(e), up = base - sim.groundAt(e.x);
    _shadow(c, e.x, d.w * (d.flies ? 0.5 : 0.8) * (1 - (up / 400).clamp(0, 0.6)), d.flies ? 0.18 : 0.28);
    c.save();
    c.translate(sx(e.x), sy(base) + (d.flies ? 0 : 2));
    c.rotate(Creature.rock(e));
    if (d.isBoss && _arrive > 0) _arrive = math.max(0, _arrive - 0.02);
    _creatures[d.id]!.draw(c, e.step, e.seed, tint: e.flash > 0 ? const ColorFilter.mode(Color(0x99FFFFFF), BlendMode.srcATop) : null);
    for (final (ax, ay, a) in _inFoe[e.uid] ?? const <(double, double, double)>[]) {
      _arrow(c, ax, -ay, a, sink: 0.7);
    }
    if (e.burn > 0) _flames(c, e);
    c.restore();
    if (!d.isBoss && e.hp < e.maxHp) _bar(c, sx(e.x), sy(base) - d.h - (d.id == 'ibex' ? 6 : 9), math.max(30, d.w * 0.5), e.hp / e.maxHp);
  }

  /// A few painted flames of different sizes, scattered over the body.
  void _flames(Canvas c, Enemy e) {
    final b = e.def.box, w = e.def.w, h = e.def.h, n = e.def.isBoss ? 7 : (h > 70 ? 5 : 4), fade = math.min(1.0, e.burn * 2);
    for (var i = 0; i < n; i++) {
      final r1 = (math.sin(e.uid * 12.9 + i * 78.2) * 43758.5).abs() % 1, r2 = (math.sin(e.uid * 39.3 + i * 11.1) * 24634.6).abs() % 1;
      final size = (10 + 11 * r2) * (h > 100 ? 1.4 : 1) * (0.85 + 0.15 * math.sin(_t * 13 + i * 2)) * fade;
      final x = (b.$1 + (b.$3 - b.$1) * ((i + 0.2 + 0.6 * r1) / n) - 0.5) * w, y = -h + (b.$2 + (b.$4 - b.$2) * (0.25 + 0.6 * r2)) * h;
      final name = 'fx_flame${((_t * 9).floor() + i) % 4}';
      final (fw, fh) = spriteSize[name]!;
      final wide = size * fw / fh;
      _image(c, name, Rect.fromLTWH(x - wide / 2, y - size, wide, size));
    }
  }

  void _bar(Canvas c, double x, double y, double width, double part) {
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: width, height: 6.5), const Radius.circular(3.3));
    c.drawRRect(r, Paint()..color = _ink);
    final fill = Rect.fromLTWH(r.left + 1.4, r.top + 1.4, (width - 2.8) * part.clamp(0, 1), 3.7);
    c.drawRRect(RRect.fromRectAndRadius(fill, const Radius.circular(1.8)), Paint()..color = Color.lerp(const Color(0xFFE5432B), const Color(0xFFF7B733), part)!);
  }

  static bool _human(EnemyDef d) => d.isBoss || d.motion == Motion.run || d.motion == Motion.walk || d.motion == Motion.stomp;

  void _drawBody(Canvas c, _Body b) {
    final d = b.def, t = (b.t / (d.isBoss ? 0.9 : 0.42)).clamp(0.0, 1.0), e = t * t * (1.9 - 0.9 * t);
    final g = sim.groundAt(b.x);
    const dim = ColorFilter.mode(Color(0x4D5A3520), BlendMode.srcATop);
    c.save();
    if (_human(d)) {
      _shadow(c, b.x + d.h * 0.4 * e, d.w * 0.7 + d.h * 0.4 * e);
      // falls on his back, away from the hero
      c.translate(sx(b.x) + d.w * 0.2 * e, sy(g) - ((d.box.$3 - 0.5) * d.w - 2) * e);
      c.rotate(e * 1.5);
    } else {
      _shadow(c, b.x, d.w * 0.8);
      // rolls over, legs in the air
      c.translate(sx(b.x), sy(g + math.max(0, b.up)) - d.h / 2 - 15 * math.sin(math.pi * t) + 5 * e);
      c.rotate(d.flies ? -0.25 * e : 0.05 * e);
      c.scale(1, math.cos(math.pi * e));
      c.translate(0, d.h / 2);
    }
    _creatures[d.id]!.draw(c, b.step, b.seed, tint: b.t > 0.1 ? dim : null, still: b.t > 0.3);
    for (final (ax, ay, a) in b.arrows) {
      _arrow(c, ax, -ay, a, sink: 0.7);
    }
    c.restore();
  }

  void _drawChest(Canvas c, Chest k) {
    final open = k.t < 0.12, age = 1 - k.t, drop = age < 0.25 ? (1 - age / 0.25) : 0.0, wiggle = k.t < 0.6 ? 0.09 * math.sin(_t * 38) : 0.0;
    _shadow(c, k.x, 40);
    c.save();
    c.translate(sx(k.x), sy(sim.groundAt(k.x)) + 3 - 60 * drop * drop);
    c.rotate(wiggle);
    _image(c, open ? 'ic_chest_open' : 'ic_chest', const Rect.fromLTWH(-23, -44, 46, 46));
    c.restore();
  }

  void _drawHero(Canvas c) {
    final x = sx(heroX), y = sy(sim.groundAt(heroX)) + 2;
    if (sim.phase == Phase.lost) return _drawLoss(c, x, y);
    if (sim.phase == Phase.won && _endT > 0.55) {
      final (hw, hh) = spriteSize['hero_win']!;
      final jump = 16 * math.sin(math.pi * ((_endT * 1.5) % 1)).abs() * (_endT < 2.6 ? 1 : 0);
      _shadow(c, heroX, 52);
      _image(c, 'hero_win', Rect.fromLTWH(x - hw / 2, y - hh - jump, hw, hh));
      return;
    }
    _shadow(c, heroX, 56);
    final walking = sim.phase == Phase.running && !held && !lesson;
    final beat = sim.time / 0.21, frame = walking || sim.time > 0 ? 1 + beat.floor() % 4 : 1;
    final bob = walking ? 1.1 * math.sin(beat * math.pi).abs() : 0.8 * math.sin(_t * 2.2);
    final kick = !_bow && sim.sinceShot < 0.12 ? 3.4 * (1 - sim.sinceShot / 0.12) : 0.0;
    final low = heroPart['low_$frame']!;
    _image(c, 'hero_low_$frame', Rect.fromLTWH(x + low.$1, y - waistY + low.$2, low.$3, low.$4));
    final String pose;
    var level = 0.0;
    if (_bow) {
      final r = sim.reload;
      pose = r < 0.2 ? 'draw1' : (r < 0.45 ? 'draw2' : (r < 0.7 ? 'draw3' : 'draw4'));
    } else {
      final s = sim.sinceShot;
      pose = s < 0.12 ? 'musket2' : (s < 0.5 ? 'musket3' : 'musket1');
      level = 4 * math.pi / 180; // the painted barrel points up a little
    }
    final up = heroPart[pose]!;
    c.save();
    c.translate(x - kick, y - waistY - bob);
    c.rotate(-_shownAim + level);
    _image(c, 'hero_${pose}_$look', Rect.fromLTWH(up.$1, up.$2, up.$3, up.$4));
    c.restore();
    if (!_bow && sim.sinceShot < 0.09 && sim.time > 0) {
      final (mx, my) = sim.muzzle(sim.aim);
      final k = 0.75 + sim.sinceShot * 6;
      final (fw, fh) = spriteSize['fx_muzzle']!;
      c.save();
      c.translate(sx(mx), sy(my));
      c.rotate(-sim.aim);
      _image(c, 'fx_muzzle', Rect.fromLTWH(-6, -fh * k / 2, fw * k, fh * k));
      c.restore();
    }
  }

  void _drawLoss(Canvas c, double x, double y) {
    final t = _endT * 0.8;
    final String pic;
    var dx = 0.0, up = 0.0;
    if (t < 0.32) {
      pic = 'hero_hit';
      dx = -26 * t / 0.32;
    } else if (t < 0.85) {
      pic = 'hero_fall';
      final k = (t - 0.32) / 0.53;
      dx = -26 - 34 * k;
      up = 20 * math.sin(math.pi * k) + 8 * (1 - k);
    } else {
      pic = 'hero_down';
      dx = -62;
      if (_arrive >= 0) {
        _arrive = -1;
        fx.dust(heroX + dx, sim.groundAt(heroX), 1);
      }
    }
    final (hw, hh) = spriteSize[pic]!;
    _shadow(c, heroX + dx, hw * 0.8);
    _image(c, pic, Rect.fromLTWH(x + dx - hw / 2, y - hh - up + (pic == 'hero_down' ? 4 : 0), hw, hh));
  }

  void _drawAimLine(Canvas c) {
    final (mx, my) = sim.muzzle(sim.aim);
    final a = sim.aim, len = 215 * (1 + 0.75 * sim.power(Power.eagle));
    for (var d = 24.0; d < len; d += 14) {
      final x = mx + math.cos(a) * d, y = my + math.sin(a) * d;
      if (y < sim.groundAt(x) + 2 || sx(x) > w) return;
      final k = 1 - d / len, at = Offset(sx(x), sy(y)), r = 1.3 + 1.5 * k;
      c.drawCircle(at, r + 1, Paint()..color = _ink.withValues(alpha: 0.15 + 0.35 * k));
      c.drawCircle(at, r, Paint()..color = const Color(0xFFFFF4DC).withValues(alpha: 0.25 + 0.75 * k));
    }
  }

  void _drawDanger(Canvas c) {
    final d = sim.phase == Phase.running ? sim.danger : 0.0;
    if (d <= 0) return;
    final a = (0.25 + 0.4 * d) * (0.72 + 0.28 * math.sin(_t * 9));
    c.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..shader = Gradient.radial(Offset(w / 2, h / 2), w * 0.62, [const Color(0x00C0180C), const Color(0x00C0180C), Color.fromRGBO(192, 24, 12, a)], [0, 0.55, 1]),
    );
  }

  /// First run: everything dark except the hero and the enemy's head, with a
  /// hand showing how to slide.
  void _drawLesson(Canvas c) {
    Enemy? near;
    for (final e in sim.foes) {
      if (!e.def.flies && (near == null || e.x < near.x)) near = e;
    }
    final hero = Rect.fromCenter(center: Offset(sx(heroX) + 6, sy(sim.groundAt(heroX) + 54)), width: 150, height: 150);
    final holes = [hero];
    if (near != null) {
      final (hx, hy) = sim.headOf(near);
      final r = near.def.headR * 2.1 + 2 * math.sin(_t * 5);
      holes.add(Rect.fromCircle(center: Offset(sx(hx), sy(hy)), radius: r));
    }
    final dark = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Rect.fromLTWH(0, 0, w, h));
    for (final o in holes) {
      dark.addOval(o);
    }
    c.drawPath(dark, Paint()..color = const Color(0xB3200C10));
    for (final o in holes) {
      c.drawOval(
        o,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFFFFD75E),
      );
    }
    final (fw, fh) = spriteSize['fx_hand']!;
    final slide = 46 * math.sin(_t * 2.6), x = w * 0.45, y = h * 0.56;
    final rail = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: 14, height: 150), const Radius.circular(7));
    c.drawRRect(rail, Paint()..color = const Color(0x55FFF4DC));
    _image(c, 'fx_hand', Rect.fromLTWH(x - fw * 0.42, y + slide - 8, fw, fh));
  }

  void close() {
    fx.dispose();
    tick.dispose();
    banner.dispose();
  }
}
