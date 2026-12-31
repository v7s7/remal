part of 'run_game.dart';

/// The curve of the rain: how high its top is, how fast everything falls there, and how fast an arrow leaves his string.
/// On every screen the top lies as far above the picture as it needs so that the last arrows are gone before the first ones come back.
class _Sky {
  _Sky(double from, double edge) : top = edge * 1.4 {
    final up = math.sqrt(top - from) + math.sqrt(top);
    falls = 2 * up * up / (rainFly * rainFly);
    leaves = math.sqrt(2 * falls * (top - from));
  }
  final double top;
  late final double falls, leaves;

  /// How long it goes up, and how long it needs from the top down to the height [y].
  double get rise => leaves / falls;
  double down(double y) => math.sqrt(2 * math.max(1, top - y) / falls);
}

/// An arrow of the rain: it leaves his string at [x0], [y0], goes over the top of the curve and comes down at [x], [y] on the same
/// curve. Out of the picture it is decided whom it finds. Then it stands in the sand for a while, or stays in whom it hit.
class _Drop {
  _Drop(this.sky, this.x0, this.y0, double angle, this.go, this.x, this.y, {this.eager = 1, double late = 0})
      : wide = sky.leaves / math.tan(angle),
        lands = go + rainFly + late;

  final _Sky sky;

  /// How fast it goes along the road, the whole time, and when it left the string.
  final double x0, y0, wide, go;

  /// No two arrows leave a string equally fast: that is how much faster than the slowest one it goes up.
  final double eager;

  /// Where it comes down, and when.
  double x, y, lands;

  /// Whom it is meant for, where on him it goes in, and whether it finds a hold there.
  int uid = -1;
  double ox = 0, oy = 0;
  bool holds = false;
  static const stays = 1.5;

  bool rises(double t) => t < go + sky.rise;

  /// It is over the top and comes down. Before that it waits high above the picture.
  bool falls(double t) => !rises(t) && t < lands && lands - t < sky.down(y);

  /// Where its tip is at the moment [t], and how it is turned.
  (double, double, double) at(double t) {
    if (rises(t)) {
      final s = t - go, fast = sky.leaves * eager, far = wide * eager;
      return (x0 + far * s, y0 + fast * s - sky.falls * s * s / 2, math.atan2(fast - sky.falls * s, far));
    }
    final s = math.max(0.0, lands - t), long = sky.down(y), since = math.max(0.0, long - s);
    return (x - wide * s, sky.top - sky.falls * since * since / 2, -math.atan2(sky.falls * since, wide));
  }

  /// How it is turned, and how fast it is, where it lands.
  double get angle => -math.atan2(sky.falls * sky.down(y), wide);
  double get speed => math.sqrt(wide * wide + math.pow(sky.falls * sky.down(y), 2));

  /// Whom it was meant for is gone: it flies on, on the same curve, down to the sand.
  void goOn(double Function(double x) ground) {
    uid = -1;
    final before = sky.down(y);
    y = ground(x) + 4;
    final more = sky.down(y) - before;
    x += wide * more;
    lands += more;
  }
}

/// What is seen of his big strike. It stays a moment longer than the strike itself.
class _Show {
  _Show(this.blow, this.who);

  Blow blow;
  double t = 0;

  /// Whose strike it is.
  final int who;

  /// What his hands do for it, and where the spear or the net was when it left them: its middle, and how it was turned.
  Throw? act;
  double gx = 0, gy = 0, ga = 0;

  /// The arrows he has sent into the sky, and how many bundles that were.
  final List<_Drop> rain = [];
  int sent = 0;

  /// How high the falcons fly, and how they are tilted.
  final List<double> high = [for (var i = 0; i < swarm; i++) 300.0 + 40 * i], tilt = List.filled(swarm, 0.4);
  final List<Saluki> dogs = [];

  /// The dust under the push of the shield has come this far, and the net lies there.
  double dust = 0;
  bool landed = false;

  /// The spear stands in the sand since then (-1: it still flies), its middle there, and how far it flew.
  double stood = -1, px = 0, py = 0, flew = 0;

  /// Half of its length, how much of it goes into the sand, how long it stands there, and how long the sand takes to cover it.
  static final half = spriteSize['fx_spear']!.$1 * Throw.spearSize / 2;
  static const sinks = 47.0, stands = 1.9, covers = 0.7;

  static final lasts = {Strike.rain: 3.9, Strike.falcons: 2.6, Strike.net: 1.05, Strike.push: 1.15, Strike.spear: 1.15, Strike.pack: 2.6, Strike.focus: Strike.focus.time};
}

/// What he does himself besides aiming, as it is seen and heard: the big strike, the thief, the jars, the rush of small ones and
/// the boulder over a boss's head. The rules of it are in lib/core/action.dart.
extension ActionShow on RunGame {
  /// He pressed the button of the big strike.
  void strike() {
    if (held || ended || lesson || (team?.outside ?? false) || (team?.waiting ?? false) || !sim.strike()) return;
    // with a friend it begins a tenth of a second later, on both phones in the same moment
    if (team != null) {
      app.buzz(1);
      app.sfx.play('tap', volume: 0.6);
    }
    app.profile.told |= Told.strike;
    _hintFor = 0;
  }

  /// The first time his strike is full and somebody is there, everything goes slowly for a moment and a hand shows him the button.
  bool get strikeHint => _hintFor > 0;

  void _moveHint(double dt) {
    if (_hintFor > 0) {
      _hintFor -= dt;
      if (ended || sim.phase != Phase.running) _hintFor = 0;
    } else if (!_hinted && !lesson && _bot == null && team == null && app.profile.told & Told.strike == 0 && sim.canStrike && sim.foes.any((e) => !e.fake && e.front < 640)) {
      _hinted = true;
      _hintFor = 5;
    }
    // it waits until the words before it have been read
    if (_hintFor <= 0 && _next.isEmpty && _t - _saidAt > 2.4 && app.profile.told & Told.jar == 0 && sim.phase == Phase.running && sim.jars.any(_under)) {
      app.profile.told |= Told.jar;
      _say(Shout.head, app.s.jarTip);
    }
  }

  /// Somebody stands under this jar: now is the moment.
  bool _under(Jar j) => j.hangs && j.x < stageW - 8 && sim.foes.any((e) => !e.fake && !e.hidden && e.alt < jarHigh && (e.x - j.x).abs() < jarWide * 0.8);

  /// Tells him about something new, once.
  bool _new(int what) {
    if (app.profile.told & what != 0) return false;
    app.profile.told |= what;
    return true;
  }

  void _hearAction(SimEvent e) {
    final s = app.s;
    switch (e.type) {
      case Ev.ready:
        // that of the friend is his own matter
        if (e.who != sim.seat) break;
        app.sfx.play('combo', volume: 0.45);
        app.buzz(1);
        readyPulse = 1;
      case Ev.strike:
        _beginStrike(_fighterOf(e.who));
      case Ev.joined:
        // both at once: a wave of light over the two of them, and it is said
        for (final f in sim.fighters) {
          fx.ring(f.x, sim.groundAt(f.x) + 60, 20, 760, 0.5, const Color(0xFF7FF0DC));
        }
        _say(Shout.combo, s.strikesJoined, s.strikesJoinedText);
        app.sfx.play('combo', volume: 0.9);
        app.buzz(3);
        _shake(3);
      case Ev.rain:
        app.sfx.oneOf('bow_release', 3, volume: 0.5);
        _shake(1.6);
      case Ev.rush:
        _say(Shout.fresh, s.rush, _new(Told.rush) ? s.rushTip : '');
        app.sfx.play('boss', volume: 0.55);
        app.sfx.play('knock', volume: 0.7);
        app.buzz(2);
        _shake(3);
      case Ev.thief:
        if (_new(Told.thief)) _sayNext(Shout.treasure, s.thief, s.thiefTip);
        app.sfx.play('coins', volume: 0.35);
      case Ev.purse:
        fx.add(Bit(e.x, e.y, 34, 60, 1.1, 34, pic: 'fx_purse', gravity: 560, spin: 3));
        fx.feathers(e.x - 8, e.y + 34, 7);
        fx.specks(e.x, e.y, 14, const Color(0xFFFFD75E), 220);
        fx.ring(e.x, e.y, 8, 260, 0.26, const Color(0xFFFFC94A));
        fx.word('+${brief(e.value.round())}', e.x, e.y + 26, size: 32);
        fx.coins(e.x, e.y, 12);
        app.sfx.play('coins', volume: 0.9);
        app.sfx.play('pick', volume: 0.6);
        app.buzz(3);
        _punch.push(1);
        _punchAt = Offset(sx(e.x), sy(e.y));
      case Ev.gone:
        fx.word(s.gotAway, heroX - 20, 150, size: 22, color: const Color(0xFFFFF4DC));
        app.sfx.play('whoosh', volume: 0.4);
      case Ev.jar:
        if (_armOf(e.who).isBow) fx.glance(e.x, e.y, 0.1);
        fx.specks(e.x, e.y, 7, const Color(0xFFE2925A), 130);
        app.sfx.play('crack', volume: 0.6);
        app.buzz(1);
      case Ev.burst:
        fx.powder(e.x, e.y);
        app.sfx.play('crack', volume: 0.9);
        app.sfx.play('explosion', volume: 0.4);
        app.buzz(2);
        _shake(3.4);
      case Ev.bonk:
        fx.stones(e.x, e.y, 18);
        fx.ring(e.x, e.y, 14, 420, 0.32, const Color(0xFFFFE9A8));
        _feel[e.foe!.uid]?.lean.push(3);
        app.sfx.play('rock', volume: 1);
        app.sfx.play('head3', volume: 0.7);
        app.buzz(3);
        _shake(7);
        _punch.push(1.6);
        _punchAt = Offset(sx(e.x), sy(e.y));
      default:
    }
  }

  void _beginStrike(Fighter f) {
    final b = f.blow, his = _hisOf(f);
    if (b == null || _begun[f.who] == b.n) return;
    final v = _shows[f.who] = _Show(b, f.who);
    _begun[f.who] = b.n;
    strikesShown[f.who]++;
    if (his != null && _pal != null) fx.word(app.s.helpsYou, f.x + 14, sim.groundAt(f.x) + 168, size: 24, color: const Color(0xFFFFC94A));
    if (his == null) {
      app.buzz(3);
      _punch.push(1);
      _punchAt = Offset(sx(f.x), sy(sim.groundAt(f.x) + 60));
    }
    fx.ring(f.x, sim.groundAt(f.x) + 60, 16, 520, 0.4, const Color(0xFFFFE9A8));
    // with a gun he shoots into the sky for the rain, and that needs no other hand
    if (b.kind.busy > 0 && (f.arm.isBow || b.kind != Strike.rain)) {
      final now = his == null ? _arms : Arms.of(_pal == null ? sim : rival!.sim, his.hands()), before = his == null ? _before : his.before, fired = _firedOf(f);
      v.act = Throw(_painterOf(f), b.kind, fired != (his?.shots ?? _shotsSeen) ? now : before ?? now);
      if (b.kind != Strike.rain) his == null ? _backAt = fired : his.backAt = fired;
    }
    switch (b.kind) {
      case Strike.rain:
        if (f.arm.isBow) app.sfx.play('bow_draw', volume: 0.6);
      case Strike.falcons:
        _voiceAt = _t;
        app.sfx.oneOf('falcon', 2, volume: 0.8);
        app.sfx.play('whoosh', volume: 0.8);
      case Strike.net || Strike.push || Strike.spear:
        app.sfx.play('grit', volume: 0.5);
      case Strike.pack:
        for (var i = 0; i < pack; i++) {
          v.dogs.add(Saluki(_creature('hound'), Hound(0)
            ..x = b.dog(i)
            ..does = Dog.out));
        }
        _voiceAt = _t;
        app.sfx.oneOf('dog', 2, volume: 0.9);
      case Strike.focus:
        fx.ring(f.x, sim.groundAt(f.x) + 60, 30, 1300, 0.7, const Color(0xCCFFC94A));
        app.sfx.play('combo', volume: 0.8);
        // the friend did it, and everything around this one is slow too: without a word it looks like a bad connection
        if (his != null) _sayNext(Shout.wind, app.s.eyeOf(shared!.mate.name.isEmpty ? app.s.friend : shared!.mate.name), app.s.eyeSlow);
    }
  }

  /// The arrows, the spear or the net leave his hand, or his shield pushes.
  void _letGoOf(_Show v) {
    final b = v.blow, f = _fighterOf(v.who), bow = f.arm.isBow, mine = v.who == sim.seat, much = mine ? 1.0 : 0.5, recoil = _recoilOf(f);
    switch (b.kind) {
      case Strike.rain:
        // every arrow of the bundle leaves from where it lies on the string, and the balls from the barrel
        final (mx, my) = _barrelOf(f);
        final ((hx, hy), line) = _painterOf(f).letsGo(_raiseOf(f));
        final (hand, up) = _inWorld(f, hx, hy, line);
        final from = bow ? hand.dy + HeroPainter.arrowLong * math.sin(up) : my, sky = _Sky(from, baseY), go = rainGo + rainEvery * v.sent;
        final way = [...Throw.bundle]..sort((a, b) => b.compareTo(a));
        for (final (i, by) in way.indexed) {
          final angle = up + by;
          final (x, y) = bow ? (hand.dx + HeroPainter.arrowLong * math.cos(angle), hand.dy + HeroPainter.arrowLong * math.sin(angle)) : (mx, my);
          // the steepest one comes down next to him, the flattest one far away
          final to = f.x + 90 + (stageW - f.x - 100) * (i + 0.2 + 0.6 * _some(v.sent * 31 + i)) / way.length;
          v.rain.add(_Drop(sky, x, y, angle, go, to, sim.groundAt(to) + 4, eager: 1 + 0.12 * _some(v.sent * 17 + i * 5), late: 0.12 * _some(v.sent * 13 + i * 3)));
        }
        v.sent++;
        if (bow) {
          app.sfx.oneOf('bow_release', 3, volume: 0.9 * much);
          fx.release(mx, my, rainUp);
          recoil.push(34);
          if (mine) _camera.push(16);
        } else {
          app.sfx.oneOf('musket_shot', 2, volume: 0.8 * much);
          fx.muzzle(mx, my, rainUp);
          if (_hisOf(f) case final p?) {
            p.flash = (p.flash + 0.618) % 1;
          } else {
            _flashSeed = (_flashSeed + 0.618) % 1;
          }
          recoil.push(130);
          _riseOf(f).push(2.4);
          if (mine) _shake(1.2);
        }
        if (v.sent == 1) app.sfx.play('whoosh', volume: 0.8);
      case Strike.net || Strike.spear:
        final act = v.act;
        if (act == null) return;
        final (x, y) = act.leaves;
        final (at, angle) = _inWorld(f, x, y, act.lies(act.go).$1);
        v
          ..gx = at.dx
          ..gy = at.dy
          ..ga = angle;
        app.sfx.play('whoosh', volume: 0.4 + 0.6 * much);
        recoil.push(-60);
        _shake((b.kind == Strike.spear ? 3 : 1) * much);
      case Strike.push:
        app.sfx.play('clang', volume: 0.8);
        app.sfx.play('explosion', volume: 0.6);
        recoil.push(-90);
        _shake(7 * much);
      default:
    }
  }

  /// Moves what is seen of the strike, [dt] seconds of the run.
  void _moveShow(double dt) {
    readyPulse = math.max(0, readyPulse - dt * 1.6);
    for (final f in [...sim.fighters, ?sim.mate]) {
      // a run he left in the middle of a strike goes on with it
      if (_shows[f.who] == null && sim.phase == Phase.running && f.blow != null) _beginStrike(f);
      _moveShowOf(f, dt);
    }
  }

  void _moveShowOf(Fighter f, double dt) {
    final v = _shows[f.who], bow = f.arm.isBow;
    if (v == null || sim.phase == Phase.choosing || sim.phase == Phase.countdown || sim.freeze > 0) return;
    // after the last moments were played again it is another object, but the same strike
    final now = f.blow, on = now != null && now.n == v.blow.n;
    if (on) v.blow = now;
    final b = v.blow, was = v.t;
    // the same moment as in the rules, so that everybody falls when the picture reaches him. That of a friend may be heard of a little
    // late: then his hands go faster until they have caught up, and do not jump
    v.t = on ? (b.t - v.t > 0.05 && v.who != sim.seat ? math.min(b.t, v.t + 1.8 * dt) : b.t) : v.t + dt;
    if (!on) b.t = v.t;
    // a dog that still holds somebody, or runs home over the edge, is seen to its end
    if (v.t > math.max(_Show.lasts[b.kind]!, v.stood < 0 ? 0 : v.stood + _Show.stands) && !v.dogs.any((d) => d.at.x < stageW + 60) || (b.kind == Strike.focus && !on)) {
      _shows[f.who] = null;
      return;
    }
    final go = switch (b.kind) { Strike.net => seineGo, Strike.push => pushAt, Strike.spear => spearAt, _ => 99.0 };
    if (b.kind == Strike.rain) {
      while (v.sent < rainWaves && v.t >= rainGo + rainEvery * v.sent) {
        _letGoOf(v);
      }
    } else if (was < go && v.t >= go) {
      _letGoOf(v);
    }
    switch (b.kind) {
      case Strike.rain:
        _findThem(v);
        for (final d in v.rain) {
          if (d.uid >= 0 && v.t < d.lands) {
            // he walks on while it falls, and it finds him
            final foe = sim.foes.where((e) => e.uid == d.uid).firstOrNull;
            if (foe == null || foe.dead || foe.hidden) {
              d.goOn(sim.groundAt);
            } else {
              d
                ..x = foe.x + d.ox
                ..y = sim.enemyBase(foe) + d.oy;
            }
          }
          if (was < d.lands && v.t >= d.lands && d.uid < 0) fx.specks(d.x, d.y, bow ? 2 : 5, const Color(0xFFE2B47E), bow ? 60 : 110);
          if (v.t > d.lands) d.x += _moved;
        }
        v.rain.removeWhere((d) => v.t > d.lands + (d.uid < 0 && bow ? _Drop.stays : 0));
      case Strike.falcons:
        for (var i = 0; i < swarm; i++) {
          final x = b.bird(i);
          Enemy? next;
          for (final e in sim.foes) {
            if (e.x > x - 10 && e.x < stageW && !e.hidden && (next == null || e.x < next.x)) next = e;
          }
          final to = x > stageW - 60 ? 330.0 : (next == null ? 96.0 + 30 * i : _middle(next).$2 + 10), last = v.high[i];
          if (x < b.from - 200) continue;
          v.high[i] += (to - last) * (1 - math.exp(-8 * dt));
          v.tilt[i] += ((last - v.high[i]) / (swarmSpeed * dt + 0.01) - v.tilt[i]) * (1 - math.exp(-14 * dt));
        }
      case Strike.net:
        if (v.landed || v.t < seineAt) break;
        v.landed = true;
        for (var i = 0; i < (light ? 3 : 7); i++) {
          final x = 300.0 + 90 * i;
          fx.dust(x, sim.groundAt(x), 0.9);
        }
        app.sfx.play('land', volume: 0.9);
        _shake(4);
      case Strike.push:
        while (v.dust < b.push && v.dust < stageW - b.from) {
          final x = b.from + 20 + v.dust;
          fx.dust(x, sim.groundAt(x), 1.1);
          v.dust += light ? 150 : 75;
        }
      case Strike.spear:
        if (v.stood >= 0) {
          v.px += _moved;
          break;
        }
        final (x, y) = _spearAt(v);
        final deep = _underSand(v);
        if (deep >= spearWide) {
          // as far as the rules let it hit somebody. Then it stands in the sand, and the last step was a little too long
          final over = (deep - spearWide) / math.tan(-b.aim), tip = x + _Show.half * math.cos(b.aim) - over;
          v
            ..stood = v.t
            ..flew = b.spear
            ..px = x - over
            ..py = y + sim.groundAt(tip) - sim.groundAt(tip + over);
          fx.dust(tip, sim.groundAt(tip), 0.9);
          app.sfx.play('knock', volume: 0.7);
          _shake(2);
          break;
        }
        if (deep > 0) fx.specks(x + _Show.half * math.cos(b.aim), sim.groundAt(x + _Show.half * math.cos(b.aim)), 4, const Color(0xFFE2B47E), 130);
        if (b.spear > 0 && deep == 0 && !light) fx.sparks(x + 70 * math.cos(b.aim), y + 70 * math.sin(b.aim), math.pi + b.aim, 2, const Color(0xFFFFE9A8), 260, wide: 0.7);
      case Strike.pack:
        for (final (i, d) in v.dogs.indexed) {
          _moveHunter(b, i, d.at, dt);
          d.move(dt, _moved);
        }
      case Strike.focus:
    }
  }

  /// Dog [i] of the four runs over the road. Everybody on its way is bitten (the rules say when), and with the last of them it
  /// stays: it pulls at him until he breaks loose, and then it runs on.
  void _moveHunter(Blow b, int i, Hound h, double dt) {
    if (h.does == Dog.holds) {
      final e = sim.foes.where((e) => e.uid == h.uid && !e.dead && e.hound && e.net > 0).firstOrNull;
      if (e != null) {
        h.x = e.front - houndNose;
        return;
      }
      h
        ..does = Dog.out
        ..bit = true;
    }
    if (h.bit) {
      h.x += packSpeed * dt;
      return;
    }
    Enemy? last;
    for (final e in sim.foes) {
      if (e.dead || e.def.flies || e.hidden || e.uid % pack != i || e.front < h.x || e.front > stageW + 20 || sim.hounds.any((o) => o.does == Dog.holds && o.uid == e.uid)) continue;
      if (last == null || e.front > last.front) last = e;
    }
    final there = b.dog(i);
    h.x = last == null ? there : math.min(there, last.front - houndNose);
    if (last == null || there < last.front || !last.hound || last.net <= 0) return;
    h
      ..does = Dog.holds
      ..uid = last.uid;
  }

  /// A dog has him between its teeth, so everybody sees why he stands. Whom the four have bitten on their way sees stars instead.
  bool bitten(Enemy e) => e.hound && e.net > 0 && (sim.hounds.any((h) => h.does == Dog.holds && h.uid == e.uid) || _shows.any((v) => v != null && v.dogs.any((d) => d.at.does == Dog.holds && d.at.uid == e.uid)));

  static double _some(int i) => (math.sin(i * 12.9898 + 4.1) * 43758.5453).abs() % 1;

  /// The arrows that are high above the picture find those who are on the road now: for everybody the one that comes down closest to
  /// him. When there are more of them than arrows, some more fly with them.
  void _findThem(_Show v) {
    for (var n = 0; n < v.sent; n++) {
      final go = rainGo + rainEvery * n, all = [for (final d in v.rain) if (d.go == go) d];
      // only while nobody can see them
      if (all.isEmpty || all.first.rises(v.t) || all.any((d) => d.falls(v.t) && baseY - d.at(v.t).$2 > -30)) continue;
      for (final e in sim.foes) {
        if (e.dead || e.hidden || e.front > stageW + 60 || all.any((d) => d.uid == e.uid)) continue;
        final free = [for (final d in all) if (d.uid < 0) d]..sort((a, b) => (a.x - e.x).abs().compareTo((b.x - e.x).abs()));
        var d = free.firstOrNull;
        if (d == null) {
          final like = all[_some(e.uid + n) * all.length ~/ 1];
          v.rain.add(d = _Drop(like.sky, like.x0, like.y0, math.atan2(like.sky.leaves, like.wide), go, e.x, 0));
          all.add(d);
        }
        final f = e.def, side = (_some(e.uid * 7 + n) - 0.5) * 0.45 * f.w, away = 0.5 * math.min(f.w, f.h), steep = d.angle;
        final p = Outline.of(f).meets(side - away * math.cos(steep), f.h * 0.6 - away * math.sin(steep), steep);
        final (ox, oy) = p ?? (0.0, f.h * 0.6);
        d
          ..uid = e.uid
          ..ox = ox
          ..oy = oy
          ..holds = p != null
          ..lands = go + rainFly
          ..x = e.x + ox
          ..y = sim.enemyBase(e) + oy;
      }
    }
  }

  /// The arrow of the rain that has just come down on this one. It stays in him.
  (double, double)? _rainOn(Enemy foe, int who) {
    final v = _shows[who], bow = _armOf(who).isBow;
    if (v == null || v.blow.kind != Strike.rain) return null;
    final d = v.rain.where((d) => d.uid == foe.uid).firstOrNull;
    if (d == null) return null;
    v.rain.remove(d);
    if (bow && d.holds) {
      final list = _inFoe.putIfAbsent(foe.uid, () => []);
      if (list.length > 3) list.removeAt(0);
      list.add(_Stuck(d.ox, d.oy, d.angle, _t, speed: d.speed));
    }
    return (foe.x + d.ox, sim.enemyBase(foe) + d.oy);
  }

  /// The arrows of the rain that are in the air now: where the tip of each is, how it is turned, and how far it has come.
  List<(double, double, double, double)> get rising => [if (_show case final v?) ..._rising(v)];
  List<(double, double, double, double)> get falling => [if (_show case final v?) ..._falling(v)];
  List<(double, double, double, double)> _rising(_Show v) => [
          for (final d in v.rain)
            if (d.rises(v.t))
              if (d.at(v.t) case (final x, final y, final a)) (x, y, a, d.sky.leaves * (v.t - d.go))
      ];
  List<(double, double, double, double)> _falling(_Show v) => [
          for (final d in v.rain)
            if (d.falls(v.t))
              if (d.at(v.t) case (final x, final y, final a)) (x, y, a, 90)
      ];

  /// The middle of the spear. From his hand it comes onto the line on which he aimed. Where that goes into the ground, its point
  /// goes in too, but only so far: thrown flat, it slides over the sand.
  (double, double) _spearAt(_Show v) {
    if (v.stood >= 0) return (v.px, v.py);
    final (x, y) = _spearLine(v);
    final down = -math.sin(v.blow.aim);
    return (x, y + math.max(0, _underSand(v) - _Show.sinks * down));
  }

  /// How far its point would be under the sand on that line. Nothing can stop it before it has left his hand.
  double _underSand(_Show v) {
    final (x, y) = _spearLine(v);
    final a = v.blow.aim;
    return a >= 0 || v.blow.spear <= 0 ? 0 : math.max(0, sim.groundAt(x + _Show.half * math.cos(a)) - y - _Show.half * math.sin(a));
  }

  (double, double) _spearLine(_Show v) {
    final b = v.blow, far = math.max(0.0, b.spear), ca = math.cos(b.aim), sa = math.sin(b.aim), dx = v.gx - b.x, dy = v.gy - b.y;
    final along = dx * ca + dy * sa, beside = (dy * ca - dx * sa) * (1 - smooth(far / 260));
    return (b.x + (along + far) * ca - beside * sa, b.y + (along + far) * sa + beside * ca);
  }

  /// The spear, without the part of it that is in the sand. It trembles when it was stopped, and later the sand covers it.
  void _drawSpear(Canvas c, _Show v) {
    final (x, y) = _spearAt(v);
    final a = v.blow.aim, half = _Show.half, since = v.stood < 0 ? 0.0 : v.t - v.stood;
    final inside = a >= 0 ? 0.0 : math.min(_Show.sinks, _underSand(v) / -math.sin(a)), seen = v.stood < 0 ? inside : _Show.sinks;
    final cover = smooth((since - _Show.stands + _Show.covers) / _Show.covers), high = 2 * half * math.sin(-a) + 34;
    c.save();
    // it turns about the place where it went in
    c.translate(sx(x + (half - seen) * math.cos(a)), sy(y + (half - seen) * math.sin(a)));
    if (cover > 0) {
      c.clipRect(Rect.fromLTRB(-4 * half, -4 * half, 4 * half, 6));
      c.translate(0, high * cover);
    }
    c.rotate(-a - (v.stood < 0 ? 0 : 0.07 * math.sin(since * 62) * math.exp(-7 * since)));
    if (seen > 0) c.clipRect(Rect.fromLTRB(-4 * half, -half, 0, half));
    // the shaft lies in the upper part of the picture
    c.translate(seen - half, spriteSize['fx_spear']!.$2 * Throw.spearSize * 0.29);
    _middleOf(c, 'fx_spear', Throw.spearSize);
    c.restore();
  }

  /// Where the spear is seen: its middle, its angle, how far its point is under the sand, and whether it stands there.
  (double, double, double, double, bool)? get spearSeen {
    final v = _shows[sim.seat];
    if (v == null || v.blow.kind != Strike.spear || v.t < spearAt) return null;
    final (x, y) = _spearAt(v);
    final a = v.blow.aim, tip = x + _Show.half * math.cos(a);
    return (x, y, a, sim.groundAt(tip) - y - _Show.half * math.sin(a), v.stood >= 0);
  }

  /// What lies behind everybody: the posts.
  void _drawPosts(Canvas c) {
    final (pw, ph) = spriteSize['fx_post']!;
    for (final j in sim.jars) {
      final x = j.x + 41;
      _shadow(c, x, 34);
      _image(c, 'fx_post', Rect.fromLTWH(sx(j.x) - 8.8, sy(sim.groundAt(x)) + 6 - ph, pw, ph));
    }
  }

  /// The jars themselves, before everybody, because he shoots at them.
  void _drawJars(Canvas c) {
    final (jw, jh) = spriteSize['fx_jar']!;
    for (final j in sim.jars) {
      if (j.burst) continue;
      final k = j.hangs ? 0.0 : 1 - j.falls / jarFall, high = sim.groundAt(j.x) + jarHigh * (1 - k * k) + 38;
      c.save();
      // it swings on its hook, and turns a little as it falls
      c.translate(sx(j.x), sy(high));
      c.rotate(j.hangs ? 0.07 * math.sin(_t * 2.1 + j.x * 0.002) : 0.5 * k);
      if (!ended && _under(j)) {
        c.drawCircle(const Offset(0, 38), 30 + 3 * math.sin(_t * 9), Paint()..color = const Color(0x5CFFE28A));
      }
      _image(c, 'fx_jar', Rect.fromLTWH(-jw / 2, -4.5, jw, jh));
      c.restore();
    }
  }

  void _drawThief(Canvas c) {
    final t = sim.thief;
    if (t == null) return;
    final (x, y) = sim.purseOf(t);
    final up = (t.t * (t.robbed ? 11 : 7)) % 1 < 0.5;
    if (!t.robbed) {
      c.save();
      c.translate(sx(x), sy(y));
      if (!ended && x < stageW - 6) {
        const at = Offset.zero;
        c.drawCircle(at, 40, Paint()..shader = Gradient.radial(at, 40, const [Color(0xB3FFE28A), Color(0x00FFE28A)]));
      }
      c.rotate(0.12 * math.sin(t.t * 5));
      _middleOf(c, 'fx_purse', 1);
      c.restore();
    }
    final name = up ? 'fx_thief0' : 'fx_thief1';
    final (w, h) = spriteSize[name]!;
    // both paintings lie on each other at the hood
    c.save();
    c.translate(sx(x) - 12.4, sy(y) - 40 + (up ? -2 : 2));
    c.rotate(t.robbed ? 0.14 : 0.03 * math.sin(t.t * 3));
    _image(c, name, Rect.fromLTWH(-11.9, up ? -31 : -7.1, w, h));
    c.restore();
  }

  static const _air = Color(0xFFFFF4DC);

  /// The strike itself. [behind]: what has to lie behind the enemies.
  void _drawShow(Canvas c, {bool behind = false}) {
    for (final v in _shows) {
      if (v != null) _drawShowOf(c, v, behind: behind);
    }
  }

  void _drawShowOf(Canvas c, _Show v, {required bool behind}) {
    final b = v.blow, t = v.t, bow = _armOf(v.who).isBow;
    if (behind) {
      for (final d in v.rain) {
        if (t < d.lands || d.uid >= 0) continue;
        // it sinks slowly into the sand
        final old = (t - d.lands) / _Drop.stays;
        _arrow(c, sx(d.x), sy(d.y) + 26 * math.max(0, old - 0.5), d.angle, sink: 0.72);
      }
      if (v.stood >= 0) _drawSpear(c, v);
      if (b.kind == Strike.pack) {
        for (final d in v.dogs) {
          _drawDog(c, d);
        }
      }
      return;
    }
    Paint line(double wide, double alpha) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = wide
      ..color = _air.withValues(alpha: alpha.clamp(0, 1));
    switch (b.kind) {
      case Strike.rain:
        for (final (x, y, angle, come) in _rising(v).followedBy(_falling(v))) {
          _streak(c, x, y, angle, math.min(90, 26 + come), bow);
        }
      case Strike.falcons:
        for (var i = 0; i < swarm; i++) {
          final x = b.bird(i), y = v.high[i];
          if (x < -_ox - 80 || x > stageW + 120) continue;
          for (var k = 0; k < 3; k++) {
            final at = Offset(sx(x) - 34, sy(y) - 8 + 9.0 * k);
            c.drawLine(at, at - Offset(90 + 24.0 * k, 0), line(2.6, 0.42 - 0.1 * k));
          }
          c.save();
          c.translate(sx(x), sy(y));
          c.rotate(v.tilt[i]);
          _middleOf(c, (t * 10 + i * 0.4) % 1 < 0.6 ? 'fx_falcon0' : 'fx_falcon1', 1.3);
          c.restore();
        }
      case Strike.net:
        if (t < seineGo) break;
        // it opens as it flies, and turns until it lies over the road
        final k = math.min(1.0, (t - seineGo) / (seineAt - seineGo)), gone = smooth((t - seineAt) / 0.28), on = k * k * (1.6 - 0.6 * k), turn = math.atan2(math.sin(v.ga), math.cos(v.ga));
        c.save();
        c.translate(sx(v.gx + (560 - v.gx) * k), sy(v.gy + (110 - v.gy) * k + 90 * math.sin(math.pi * k)) + 36 * gone);
        c.rotate(-turn * (1 - smooth(k * 1.3)));
        c.scale(Throw.netSize + (5.6 - Throw.netSize) * on, Throw.netSize + (3.4 - Throw.netSize) * on * (1 - 0.3 * gone));
        _middleOf(c, 'fx_net', 1, alpha: 1 - gone);
        c.restore();
      case Strike.push:
        final far = b.push, left = 1 - far / (stageW + 60);
        if (far > 0 && left > 0) {
          // a wall of air and sand runs over the road. It begins at the shield, as small as that, and grows
          for (var i = 0; i < 4; i++) {
            final x = b.from + far - 34.0 * i;
            if (x < b.from + 52) continue;
            final low = sy(sim.groundAt(x)) + 4, high = 215.0 - 24 * i, on = smooth((x - b.from - 52) / 190), mid = low - 78, tail = 8 + 38 * on;
            final foot = mid + 24 + (low - mid - 24) * on, head = mid - 24 + (low - high - mid + 24) * on;
            c.drawPath(
                Path()
                  ..moveTo(sx(x) - tail, foot)
                  ..quadraticBezierTo(sx(x) + tail, (foot + head) / 2, sx(x) - tail, head),
                line((13 - 2.6 * i) * (0.5 + 0.5 * on), (0.75 - 0.15 * i) * math.min(1, left * 3)));
          }
        }
      case Strike.spear:
        if (t < spearAt) break;
        final far = v.stood < 0 ? b.spear : v.flew;
        final (x, y) = _spearAt(v);
        final left = v.stood < 0 ? 1.0 : 1 - (t - v.stood) / 0.12;
        if (sx(x) - 330 > w || left <= 0) break;
        c.save();
        c.translate(sx(x), sy(y));
        c.rotate(-b.aim);
        for (var i = 0; i < 3; i++) {
          // they begin in front of his hand
          final long = math.min(far - 118, 260.0 - 50 * (i - 1).abs()) * left;
          if (long > 0) c.drawLine(Offset(-88, -13.0 + 13 * i), Offset(-88 - long, -13.0 + 13 * i), line(i == 1 ? 7 : 3.4, i == 1 ? 0.6 : 0.4));
        }
        c.restore();
        if (v.stood < 0) _drawSpear(c, v);
      case Strike.pack:
        break;
      case Strike.focus:
        final on = math.min(smooth(t / 0.25), smooth((Strike.focus.time - t) / 0.4));
        c.drawRect(
            Rect.fromLTWH(-40, -40, w + 80, h + 80),
            Paint()..shader = Gradient.radial(Offset(w / 2, h / 2), w * 0.62, [const Color(0x003A1D0E), const Color(0x143A1D0E), Color.fromRGBO(58, 29, 14, 0.62 * on)], [0, 0.45, 1]));
        for (final e in sim.foes) {
          if (e.dead || e.hidden || e.fake || e.x > stageW) continue;
          final (hx, hy) = sim.headOf(e);
          final at = Offset(sx(hx), sy(hy)), r = (e.def.headR + 7) * (2 - on) + math.sin(_t * 8);
          for (final (wide, color) in [(5.6, _ink), (3.0, const Color(0xFFFFC94A))]) {
            final p = Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = wide
              ..strokeCap = StrokeCap.round
              ..color = color.withValues(alpha: on);
            for (var i = 0; i < 4; i++) {
              c.drawArc(Rect.fromCircle(center: at, radius: r), _t * 1.6 + i * math.pi / 2, 0.95, false, p);
            }
          }
        }
    }
  }

  /// A quick arrow with its tail.
  /// An arrow of the rain, or with a gun a ball: [x], [y] is its tip.
  void _streak(Canvas c, double x, double y, double angle, double long, bool bow) {
    if (sy(y) < -120) return;
    final at = Offset(sx(x), sy(y)), back = Offset(-math.cos(angle), math.sin(angle));
    if (bow) {
      c.drawLine(at + back * 26, at + back * long, Paint()..strokeWidth = 3..strokeCap = StrokeCap.round..color = const Color(0x8CFFF6DC));
      return _arrow(c, at.dx, at.dy, angle);
    }
    final (bw, bh) = spriteSize['fx_ball']!;
    c.drawLine(at + back * 14, at + back * long, Paint()..strokeWidth = 4..strokeCap = StrokeCap.round..color = const Color(0x99FFC05A));
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(-angle);
    _image(c, 'fx_ball', Rect.fromLTWH(-bw * 0.8, -bh * 0.4, bw * 0.8, bh * 0.8));
    c.restore();
  }
}
