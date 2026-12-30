part of 'run_game.dart';

/// An enemy he has beaten goes to the other one: his shade rises from where he fell and flies to the friend's picture at the top.
class _ToHim {
  _ToHim(this.def, this.from);
  final EnemyDef def;
  final Offset from;
  double t = 0;
  static const time = 0.85;
}

/// What a live duel shows besides the run itself: who goes to the friend, who comes from him, and who was reached.
extension ClashShow on RunGame {
  String get _hisName => live!.mate.name.isEmpty ? app.s.friend : live!.mate.name;

  /// The middle of a picture in [DuelBar], where the enemies he sends fly to. They come to it from below, past the clock.
  Offset _picture({required bool his}) {
    final side = his == app.s.ar ? -1 : 1;
    return Offset(w / 2 + (safe.left - safe.right) / 2 + side * 139, safe.top + 23);
  }

  void _moveClash(double dt) {
    final l = live!, r = l.rival.sim;
    for (final s in _toHim) {
      final before = s.t;
      s.t += dt / _ToHim.time;
      if (before < 1 && s.t >= 1) {
        theirsPulse = 1;
        app.sfx.play('knock', volume: 0.55);
      }
    }
    _toHim.removeWhere((s) => s.t >= 1);
    _hisStrike = math.max(0, _hisStrike - dt);
    if (r.strikesDone != _hisStrikes) {
      _hisStrikes = r.strikesDone;
      _hisStrike = 1.2;
      if (_ghostThere > 0) fx.ring(heroX - 66, sim.groundAt(heroX - 66) + 50, 8, 150, 0.3, const Color(0x99FFC94A));
    }
    final due = l.nears.length;
    if (due > _nearSeen) app.sfx.play('whoosh', volume: 0.6);
    _nearSeen = due;
    // his friend was reached: that brings points
    if (r.falls != _hisFalls && !ended) {
      _hisFalls = r.falls;
      final got = r.given - _hisGiven;
      _hisGiven = r.given;
      minePulse = 1;
      _say(Shout.head, app.s.reachedHim(_hisName), app.s.pointsFor(app.s.you, got));
      app.sfx.play('pick', volume: 0.7);
    }
    if (!_clashTold && sim.phase == Phase.running && sim.time > 0.5) {
      _clashTold = true;
      _say(Shout.head, app.s.clashHow, app.s.clashHowMore(_hisName));
    }
  }

  void _hearClash(SimEvent e) {
    switch (e.type) {
      case Ev.sends:
        _toHim.add(_ToHim(enemies[e.id]!, Offset(sx(math.min(e.x, stageW - 30)), sy(e.y))));
        app.sfx.play('whoosh', volume: 0.7);
      case Ev.sent:
        if (!_sentTold) _say(Shout.head, app.s.fromHim(_hisName), app.s.sendBackHow);
        _sentTold = true;
      case Ev.caught:
        _say(Shout.wind, app.s.reachedYou, app.s.pointsFor(_hisName, e.value.round()));
        theirsPulse = 1;
        _pushedBack();
        app.sfx.play('knock', volume: 0.9);
      case Ev.last:
        _say(Shout.best, app.s.lastSeconds(clashLast.round()), app.s.allDouble);
        app.sfx.play('knock', volume: 0.9);
        app.buzz(2);
      default:
    }
  }

  /// Who comes from the friend is announced at the edge of the road: his picture on a red plate, and whose he is. The rim runs round
  /// until he is there.
  void _drawNears(Canvas c) {
    if (ended) return;
    var i = 0;
    for (final (kind, left) in live!.nears) {
      final t = clashWarn - left, d = enemies[Sim.sentKind(sim.era, kind)]!;
      if (t < 0 || i > 2) break;
      final come = smooth(t / 0.22), go = smooth(left / 0.16), beat = 1 + 0.05 * math.sin(t * 13);
      final at = Offset(w - safe.right - 48 + 120 * (1 - come * go), sy(sim.groundAt(stageW - 40)) - 128 - 86 * i++);
      const r = 30.0;
      c.save();
      c.translate(at.dx, at.dy);
      c.scale(beat);
      c.drawCircle(const Offset(0, 2.5), r + 4, Paint()..color = const Color(0x55160A04));
      c.drawCircle(Offset.zero, r + 3.5, Paint()..color = _ink);
      c.drawCircle(Offset.zero, r, Paint()..color = const Color(0xFFD8432B));
      _small(c, d, Offset.zero, math.min(46 / d.w, 44 / d.h));
      c.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r + 0.5),
        -math.pi / 2,
        2 * math.pi * (t / clashWarn).clamp(0, 1),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6
          ..color = const Color(0xFFFFC94A),
      );
      c.restore();
      fx.label(c, app.s.fromHim(_hisName), at + const Offset(-4, r + 14), 14, const Color(0xFFFFF4DC), 1);
    }
  }

  /// An enemy as a small picture, with the shield he holds.
  void _small(Canvas c, EnemyDef d, Offset at, double k, {double alpha = 1}) {
    _image(c, d.art, Rect.fromCenter(center: at, width: d.w * k, height: d.h * k), alpha: alpha);
    if (!d.buckler) return;
    final (x, y, size) = d.bucklerAt;
    _image(c, 'ic_buckler', Rect.fromCenter(center: at + Offset(x, d.h / 2 + y) * k, width: size * 0.86 * k, height: size * k), alpha: alpha);
  }

  void _drawToHim(Canvas c) {
    final to = _picture(his: true);
    for (final s in _toHim) {
      // first he rises out of the one who fell, then he goes, faster and faster
      final up = smooth(s.t / 0.3), go = math.pow(((s.t - 0.22) / 0.78).clamp(0.0, 1.0), 1.7).toDouble();
      final start = s.from + Offset(0, -34 * up), mid = Offset(to.dx + 50, to.dy + 135);
      final a = Offset.lerp(start, mid, go)!, b = Offset.lerp(mid, to, go)!, at = Offset.lerp(a, b, go)!;
      final big = 40 / math.max(s.def.w, s.def.h), k = 0.8 + (big - 0.8) * smooth(go * 1.15), alpha = 0.85 * smooth(s.t / 0.12);
      c.drawCircle(at, 30 * (1 - 0.35 * go) * up, Paint()..color = const Color(0xFFFFC94A).withValues(alpha: 0.55 * alpha));
      _small(c, s.def, at, k, alpha: alpha);
    }
  }

  /// Whose the enemy is: the name of the friend over his head.
  void _drawSender(Canvas c, Enemy e) {
    if (e.sent < 0 || e.dead || ended || live == null) return;
    fx.label(c, _hisName, Offset(sx(math.min(e.x, stageW - 34)), sy(sim.enemyBase(e) + e.def.h) - 13), 14, const Color(0xFFFFB39C), smooth((stageW + 40 - e.front) / 60));
  }
}
