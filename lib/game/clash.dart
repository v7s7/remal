part of 'run_game.dart';

/// An enemy he has beaten goes to one of the others: his shade rises from where he fell and flies to that one's picture at the top.
class _ToHim {
  _ToHim(this.def, this.from, this.to);
  final EnemyDef def;
  final Offset from;

  /// The seat of the one he goes to.
  final int to;
  double t = 0;
  static const time = 0.85;
}

/// Two against two: the power that his partner has taken comes over to him.
class _Given {
  _Given(this.power);
  final Power power;
  double t = 0;
  static const time = 1.15;

  /// When he has it, as a part of that time.
  static const there = 0.86;
}

/// The measures of the bar at the top of a duel (`DuelBar`): half the clock, the gap beside it, the words of a player, his picture, and
/// the space around that. With two or three opponents each has a narrow place of his own.
abstract final class BarSize {
  static const clock = 36.0, gap = 9.0, words = 64.0, picture = 36.0, edge = 13.0, narrow = 62.0, second = 27.0;

  /// How far the picture of one alone is from the middle, and of each of several.
  static const alone = clock + gap + words + edge + picture / 2;
  static double among(int i) => clock + gap + narrow * (i + 0.5);
}

/// What a live duel shows besides the run itself: who goes to the friend, who comes from him, and who was reached.
extension ClashShow on RunGame {
  String nameOf(int seat) => live!.nameOf(seat).isEmpty ? app.s.friend : live!.nameOf(seat);

  /// The middle of the picture of this player in [DuelBar], where the enemies he sends fly to. They come to it from below, past the clock.
  Offset _picture(int seat) {
    final l = live!, his = l.sides[seat] != l.sides[l.seat], side = his == app.s.ar ? -1 : 1, against = l.now.lineup!.rivals;
    final (double away, double low) = !his
        ? (BarSize.alone + (seat == l.seat ? 0 : BarSize.second), 23)
        : l.pairs
            ? (BarSize.alone + (seat == against.reduce(math.min) ? 0 : BarSize.second), 23)
            : (against.length == 1 ? (BarSize.alone, 23) : (BarSize.among(against.indexOf(seat)), 20));
    return Offset(w / 2 + (safe.left - safe.right) / 2 + side * away, safe.top + low);
  }

  void _moveClash(double dt) {
    final l = live!;
    for (final s in _toHim) {
      final before = s.t;
      s.t += dt / _ToHim.time;
      if (before < 1 && s.t >= 1) {
        theirsPulse = pulses[s.to] = 1;
        app.sfx.play('knock', volume: 0.55);
      }
    }
    _toHim.removeWhere((s) => s.t >= 1);
    for (final g in _given) {
      final before = g.t;
      g.t += dt / _Given.time;
      if (before < _Given.there && g.t >= _Given.there) {
        fx.ring(heroX, sim.groundAt(heroX) + waistY, 10, 260, 0.35, const Color(0xFFFFC94A));
        app.sfx.play('pick', volume: 0.6);
      }
    }
    _given.removeWhere((g) => g.t >= 1);
    final help = _shows[1], helps = l.pairs && help != null && help.t < math.max(1.0, help.act?.over ?? 0);
    _helps = (_helps + (helps ? dt : -dt) * 7).clamp(0.0, 1.0);
    if (l.rival?.sim case final r? when !l.pairs && r.strikesDone != _hisStrikes) {
      _hisStrikes = r.strikesDone;
      if (_ghostThere > 0) fx.ring(RunGame._ghostX, sim.groundAt(RunGame._ghostX) + 50, 8, 150, 0.3, const Color(0x99FFC94A));
    }
    final due = l.nears.length;
    if (due > _nearSeen) app.sfx.play('whoosh', volume: 0.6);
    _nearSeen = due;
    for (var i = 0; i < l.two.length; i++) {
      final now = l.pointsOf(i);
      if (now > _pointsSeen[i]) pulses[i] = 1;
      _pointsSeen[i] = now;
      pulses[i] = math.max(0, pulses[i] - dt * 5);
      if (l.leftOf(i) && _leftSeen.add(i) && !ended && !l.left) {
        _sayNext(Shout.head, app.s.mateLeft(nameOf(i)));
        app.sfx.play('knock', volume: 0.7);
      }
    }
    // somebody he plays against was reached: that brings points to his side
    for (final i in l.now.lineup!.rivals) {
      final r = l.simOf(i), given = r.gave[l.seat] + (l.partner == null ? 0 : r.gave[l.partner!]);
      if (r.falls == _fallsSeen[i] || ended) continue;
      _fallsSeen[i] = r.falls;
      final got = given - _givenSeen[i];
      _givenSeen[i] = given;
      if (got <= 0) continue;
      minePulse = 1;
      app.sfx.play('pick', volume: 0.7);
      // a part of an ordinary one among three is not worth so many words
      if (got >= clashFall || l.two.length == 2) _say(Shout.head, app.s.reachedHim(nameOf(i)), app.s.pointsFor(l.pairs ? app.s.yourTeam : app.s.you, got));
    }
    if (!_clashTold && sim.phase == Phase.running && sim.time > 0.5) {
      _clashTold = true;
      final all = l.now.lineup!.rivals;
      _say(Shout.head, app.s.clashHow, all.length == 1 ? app.s.clashHowMore(nameOf(all.first)) : app.s.clashHowMany);
    }
  }

  void _hearClash(SimEvent e) {
    switch (e.type) {
      case Ev.sends:
        _toHim.add(_ToHim(enemies[e.id]!, Offset(sx(math.min(e.x, stageW - 30)), sy(e.y)), e.who));
        app.sfx.play('whoosh', volume: 0.7);
      case Ev.sent:
        if (!_sentTold) _say(Shout.head, app.s.fromHim(nameOf(e.who)), app.s.sendBackHow);
        _sentTold = true;
      case Ev.caught:
        // one of the road brings points to all he plays against
        final by = e.who >= 0 ? e.who : (live!.now.lineup!.rivals.length == 1 ? live!.now.lineup!.rivals.first : -1);
        _say(Shout.wind, app.s.reachedYou, app.s.pointsFor(by >= 0 ? nameOf(by) : app.s.everyOther, e.value.round()));
        theirsPulse = 1;
        _pushedBack();
        app.sfx.play('knock', volume: 0.9);
      case Ev.last:
        _say(Shout.best, app.s.lastSeconds(clashLast.round()), app.s.allDouble);
        app.sfx.play('knock', volume: 0.9);
        app.buzz(2);
      case Ev.gift:
        _given.add(_Given(Power.values.byName(e.id)));
        if (!_giftTold) _sayNext(Shout.combo, app.s.forBoth(nameOf(live!.partner!)));
        _giftTold = true;
        app.sfx.play('whoosh', volume: 0.4);
      default:
    }
  }

  /// Who comes from the friend is announced at the edge of the road: his picture on a red plate, and whose he is. The rim runs round
  /// until he is there.
  void _drawNears(Canvas c) {
    if (ended) return;
    var i = 0;
    for (final (kind, left, from) in live!.nears) {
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
      fx.label(c, app.s.fromHim(nameOf(from)), at + const Offset(-4, r + 14), 14, const Color(0xFFFFF4DC), 1);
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
    for (final s in _toHim) {
      final to = _picture(s.to);
      // first he rises out of the one who fell, then he goes, faster and faster
      final up = smooth(s.t / 0.3), go = math.pow(((s.t - 0.22) / 0.78).clamp(0.0, 1.0), 1.7).toDouble();
      final start = s.from + Offset(0, -34 * up), mid = Offset(to.dx + 50, to.dy + 135);
      final a = Offset.lerp(start, mid, go)!, b = Offset.lerp(mid, to, go)!, at = Offset.lerp(a, b, go)!;
      final big = 40 / math.max(s.def.w, s.def.h), k = 0.8 + (big - 0.8) * smooth(go * 1.15), alpha = 0.85 * smooth(s.t / 0.12);
      c.drawCircle(at, 30 * (1 - 0.35 * go) * up, Paint()..color = const Color(0xFFFFC94A).withValues(alpha: 0.55 * alpha));
      _small(c, s.def, at, k, alpha: alpha);
    }
  }

  /// The power rises over his partner, stands there for a moment so that it can be read, and goes over to him.
  void _drawGiven(Canvas c) {
    for (final g in _given) {
      final up = smooth(g.t / 0.22), go = smooth((g.t - 0.5) / (_Given.there - 0.5)), out = 1 - smooth((g.t - _Given.there) / (1 - _Given.there));
      final from = Offset(sx(RunGame._ghostX), sy(sim.groundAt(RunGame._ghostX)) - 118 - 34 * up), to = Offset(sx(heroX) + 4, sy(sim.groundAt(heroX)) - waistY - 8);
      final at = Offset(from.dx + (to.dx - from.dx) * go, from.dy + (to.dy - from.dy) * go - 46 * math.sin(math.pi * go)), k = (1 - 0.45 * go) * up;
      c.drawCircle(at, 27 * k, Paint()..color = _ink.withValues(alpha: out));
      c.drawCircle(at, 23.5 * k, Paint()..color = const Color(0xFFFFE39A).withValues(alpha: out));
      _image(c, 'ic_${g.power.name}', Rect.fromCenter(center: at, width: 38 * k, height: 38 * k), alpha: out);
      fx.label(c, app.s.powerName(g.power), from + const Offset(14, -34), 16, const Color(0xFFFFC94A), up * (1 - go));
    }
  }

  /// Whose the enemy is: the name of the friend over his head.
  void _drawSender(Canvas c, Enemy e) {
    if (e.sent < 0 || e.dead || ended || live == null) return;
    fx.label(c, nameOf(e.from), Offset(sx(math.min(e.x, stageW - 34)), sy(sim.enemyBase(e) + e.def.h) - 13), 14, const Color(0xFFFFB39C), smooth((stageW + 40 - e.front) / 60));
  }
}
