part of 'sim.dart';

/// The big strike while it lasts.
class Blow {
  Blow(this.kind, this.aim, this.x, this.y);

  final Strike kind;

  /// Where he aimed when it left his hand, and where it started from.
  double aim, x, y;
  double t = 0;

  /// Whom it has reached already: the number of the enemy, and which wave, falcon or dog it was.
  final Set<int> struck = {};

  /// How far it has come: the shield's push, a falcon or a dog, and the spear.
  double get push => (t - pushAt) * pushSpeed;
  double bird(int i) => heroX - 190 + (t - swarmApart * i) * swarmSpeed;
  double dog(int i) => heroX - 170 - packApart * i + t * packSpeed;
  double get spear => (t - spearAt) * spearSpeed;

  /// His hand has something else to do than to shoot.
  bool get busy => t < kind.busy;
}

/// A spice jar on its post. It stands on the ground, so it comes and goes with it.
class Jar {
  Jar(this.x);

  double x;

  /// Seconds it still falls, or 0 while it hangs. Below 0 it has burst, and only the post is left.
  double falls = 0;
  bool get hangs => falls == 0;
  bool get burst => falls < 0;
}

/// A magpie with a purse full of gold. Shots go past the bird: he shoots the purse out of its claws.
class Thief {
  Thief(this.x);

  double x, t = 0;
  bool robbed = false;
}

/// What he does himself besides aiming: the big strike, the thief, the jars and the boulder over a boss's head, and a road
/// that is never empty for long.
extension Action on Sim {
  /// Not in a duel and not with a friend: there both phones play the same run, and old links have to stay good.
  bool get lively => !duel && !team;
  bool _from(int level) => lively && (stage == null || stage!.index >= level);

  Strike get strikeKind => Strike.values[loadout.hero];
  bool get strikes => _from(strikeFrom);

  /// It is full, and there is somebody to strike.
  bool get canStrike => strikes && charge >= 1 && blow == null && phase == Phase.running && foes.any((e) => !e.fake && e.front < stageW);

  /// He uses it. Returns whether it began.
  bool strike() {
    if (!canStrike) return false;
    charge = 0;
    strikesDone++;
    if (strikeKind.busy > 0) {
      // a string that is nearly drawn he lets go first. Else the arrow goes back into the quiver
      if (arm.isBow && me.reload > 0.72 && me.stun <= 0) _fire(me);
      me
        .._again = 0
        .._sent = 0;
      // a loaded gun stays loaded in his other hand
      if (arm.isBow || strikeKind == Strike.rain) me.reload = 0;
    }
    final (x, y) = muzzle(aim);
    blow = Blow(strikeKind, aim, x, y);
    events.add(SimEvent(Ev.strike, x: x, y: y, angle: aim, id: strikeKind.name));
    return true;
  }

  void _fill(double by) {
    if (!strikes || blow != null || charge >= 1) return;
    charge = math.min(1, charge + by);
    if (charge >= 1) events.add(SimEvent(Ev.ready, x: heroX, y: groundAt(heroX) + waistY));
  }

  /// A headshot fills it, but shots that come faster do not fill it faster.
  void _headFills() {
    _fill(chargeHead * math.min(1, time - _filledAt));
    _filledAt = time;
  }

  bool get focused => blow?.kind == Strike.focus;

  void _strikeOn(double dt) {
    final b = blow;
    if (b == null) return;
    final before = b.t;
    b.t += dt;
    final hard = loadout.strength;
    bool now(double at) => before < at && b.t >= at;
    // everybody the strike can reach now, each of them once for every wave, bird or dog
    void each(int wave, bool Function(Enemy e) reached, void Function(Enemy e) then) {
      for (final e in [...foes]) {
        if (e.dead || e.hidden || e.front > stageW - 6 || b.struck.contains(e.uid * 8 + wave) || !reached(e)) continue;
        b.struck.add(e.uid * 8 + wave);
        if (e.fake) {
          _pop(e);
          continue;
        }
        then(e);
        if (phase != Phase.running) return;
      }
    }

    void hurt(Enemy e, double much) {
      if (e.dead) return;
      final dmg = much * hard;
      e.flash = hitFlash;
      events.add(SimEvent(Ev.hit, x: e.x, y: enemyBase(e) + e.def.h * 0.7, value: dmg, id: 'strike', foe: e));
      _hurt(e, dmg);
    }

    void bare(Enemy e) {
      if (e.shield <= 0) return;
      e
        ..shield = 0
        ..clock = e.def.trick == Trick.refill ? 0 : e.clock;
      events.add(SimEvent(Ev.shieldBreak, x: e.x, y: enemyBase(e) + e.def.h * 0.5, foe: e));
    }

    if (now(switch (b.kind) { Strike.spear => spearAt, Strike.net => seineGo, _ => 99 })) {
      // he aimed until the very moment it left his hand
      final (x, y) = muzzle(aim);
      b
        ..aim = aim
        ..x = x
        ..y = y;
    }
    // after a throw his hand is at the quiver already, and he only needs the time to bring it back to the string
    if (b.kind != Strike.rain && b.kind.busy > 0 && arm.isBow && now(b.kind.busy)) me.reload = math.max(me.reload, math.min(0.2, 1 - 0.2 * fireRate));
    switch (b.kind) {
      case Strike.rain:
        for (var i = 0; i < rainWaves; i++) {
          // his string or his gun has just let go
          if (now(rainGo + rainEvery * i)) me.sinceShot = 0;
          if (!now(rainFirst + rainEvery * i)) continue;
          each(i, (_) => true, (e) {
            // what comes from so high throws him back a little, as every shot does
            e
              ..slow = math.max(e.slow, 0.3)
              ..shove = math.max(e.shove, e.def.isBoss ? 4 : 24);
            hurt(e, rainHit);
          });
          events.add(SimEvent(Ev.rain, value: i.toDouble()));
        }
      case Strike.falcons:
        for (var i = 0; i < swarm; i++) {
          each(i, (e) => b.bird(i) >= e.front, (e) {
            bare(e);
            _halt(e);
            e.slow = math.max(e.slow, 0.5);
            hurt(e, swarmHit * (e.def.flies ? swarmBird : 1));
          });
        }
      case Strike.net:
        if (now(seineAt)) {
          each(0, (_) => true, (e) {
            _halt(e);
            e
              ..net = math.max(e.net, e.def.isBoss ? seineHoldBoss : seineHold)
              ..hound = false
              ..marked = math.max(e.marked, e.def.isBoss ? seineHoldBoss : seineHold);
            hurt(e, seineHit);
          });
        }
      case Strike.push:
        each(0, (e) => b.push >= e.front - heroX, (e) {
          bare(e);
          _halt(e);
          e
            ..shove = math.max(e.shove, math.min(e.def.isBoss ? pushFarBoss : pushFar, math.max(0, spawnX - e.x)))
            ..slow = math.max(e.slow, 1.6);
          hurt(e, pushHit);
        });
        for (final r in rocks) {
          if (r.hp <= 0 || b.push < r.x - heroX) continue;
          r.hp = 0;
          events.add(SimEvent(Ev.rockBreak, x: r.x, y: r.y, id: r.light ? 'light' : '', n: r.n));
        }
      case Strike.spear:
        final far = b.spear, near = far - spearSpeed * dt - 40;
        if (far > 0) {
          final c = exact.cos(b.aim), s = exact.sin(b.aim);
          each(0, (e) {
            final base = enemyBase(e), box = e.def.box, w = e.def.w, h = e.def.h;
            return _box(b.x + near * c, b.y + near * s, b.x + far * c, b.y + far * s, e.left + box.$1 * w - spearWide, base + (1 - box.$4) * h - spearWide, e.left + box.$3 * w + spearWide, base + (1 - box.$2) * h + spearWide) != null;
          }, (e) {
            bare(e);
            _halt(e);
            e.shove = math.max(e.shove, e.def.isBoss ? 20 : 70);
            hurt(e, spearHit);
          });
        }
      case Strike.pack:
        // each dog has its own ones, so they do not all bite the first
        each(0, (e) => !e.def.flies && b.dog(e.uid % pack) >= e.front, (e) {
          _halt(e);
          e
            ..net = math.max(e.net, e.def.isBoss ? packHold / 2 : packHold)
            ..hound = true
            ..shove = math.max(e.shove, math.min(e.def.isBoss ? packFar / 4 : packFar, math.max(0, spawnX - e.x)));
          hurt(e, packHit);
        });
      case Strike.focus:
    }
    foes.removeWhere((e) => e.dead);
    if (b.t >= b.kind.time) blow = null;
  }

  // ---- a road that is never empty for long ----

  /// Nobody can be seen, and nothing lies or flies there.
  bool get _empty => blow == null && !foes.any((e) => !e.fake && e.front < stageW) && rocks.isEmpty && chests.isEmpty && thief == null && !foes.any((e) => e.def.isBoss);

  /// How long it takes until somebody can be seen, when he only walks.
  double get _wait {
    var at = spawnIn + comesIn;
    for (final e in foes) {
      if (!e.fake) at = math.min(at, math.max(0, e.front - stageW) / (e.def.speed * enemySpeedScale * lapSpeed(lap)));
    }
    return at;
  }

  /// The run begins: the first one already stands just outside the picture. So he walks calmly from his first step, and still
  /// nobody waits (the CEO, 27 December 2026: "a few quick steps at the start, that should not be").
  void _begin() {
    if (foes.isNotEmpty || spawnIn > 1) return;
    while (foes.isEmpty) {
      time += clockStep;
      _spawn(clockStep);
    }
    final near = foes.map((e) => e.front - e.def.speed * enemySpeedScale * firstIn * (calmRoad ? 3 : 1)).reduce(math.min) - stageW;
    for (final e in foes) {
      e.x -= near;
    }
  }

  /// The time that goes by on the road in this step: more while nobody is to be seen, so that the next one comes sooner. In a
  /// level he walks on calmly meanwhile ([calmRoad]). On the roads that count metres he hurries, because flags stand there, and
  /// he begins and ends it softly: a short dash looks like a mistake. When the next one comes into the picture it is over.
  double _hurry(double dt) {
    if (!lively) return dt;
    final (from, over, k) = calmRoad ? (0.0, 0.3, 8) : (hurryFrom, hurryEase, 5);
    final to = _empty ? ((_wait - from) / over).clamp(0.0, 1.0) : 0.0;
    haste += (to - haste) * math.min(1, (to > haste ? k : 9) * dt);
    if (haste < 0.001) haste = 0;
    return dt * (1 + (hurryPace - 1) * haste);
  }

  /// Who comes, and when, goes by a clock with steps of the same length. Else the road of the Daily Challenge would be a little
  /// different for everybody, because one hurries more often than the other.
  void _clock(double fast) {
    _due += fast;
    while (_due >= clockStep && phase == Phase.running) {
      _due -= clockStep;
      time += clockStep;
      _rush();
      _spawn(clockStep);
    }
  }

  /// Many small ones at once, twice in a level and once in every world of the road.
  void _rush() {
    if (!_from(rushFrom) || _rushes >= (stage == null || stage!.last ? 1 : rushAt.length) || bossOut) return;
    final p = stage == null ? time / era.length : time / stage!.length;
    if (p < rushAt[_rushes] || p >= 1) return;
    _rushes++;
    final many = stage == null ? rushMany(10 * math.min(6, lap)) : rushMany(stage!.index);
    for (var i = 0; i < many; i++) {
      _add(enemies[era.weak]!, spawnX + rushGap * i);
      foes.last
        ..hp *= rushHp
        ..maxHp *= rushHp;
    }
    spawnIn = math.max(spawnIn, 2.2);
    events.add(SimEvent(Ev.rush, id: era.weak, value: many.toDouble()));
  }

  // ---- the thief ----

  /// The middle of the purse.
  (double, double) purseOf(Thief t) => (t.x + 3, thiefHigh + 11 * exact.sin(t.t * 2.4) - thiefPurse);

  void _moveThief(double dt) {
    if (!paid || !_from(thiefFrom)) return;
    final t = thief;
    if (t == null) {
      if (_thieves > 0 || bossOut || (stage == null ? time / era.length : time / stage!.length) < thiefAt) return;
      _thieves++;
      thief = Thief(stageW + 50);
      events.add(SimEvent(Ev.thief, x: stageW, y: thiefHigh));
      return;
    }
    t
      ..t += dt
      // it flees much faster when its purse is gone
      ..x -= thiefSpeed * (t.robbed ? 2.6 : 1) * dt;
    if (t.x > heroX - 260) return;
    thief = null;
    if (!t.robbed) events.add(SimEvent(Ev.gone, x: t.x, y: thiefHigh));
  }

  // ---- the spice jars ----

  void _moveJars(double dt) {
    if (!_from(jarFrom)) return;
    if (jars.isEmpty) {
      // the first one stands there already. The next one comes along the road, or from behind when he walks back
      jars.add(Jar(!_jarred ? (_back ? 330 : jarAt) : (_back ? -150 : stageW + 90)));
      _jarred = true;
    }
    for (final j in jars) {
      j.x -= _comes * dt;
      if (j.falls <= 0) continue;
      j.falls -= dt;
      if (j.falls > 0) continue;
      j.falls = -1;
      events.add(SimEvent(Ev.burst, x: j.x, y: groundAt(j.x)));
      for (final e in foes) {
        if (e.dead || e.hidden || e.fake || (e.x - j.x).abs() > jarWide + e.def.w * 0.3 || e.alt > jarHigh) continue;
        final dmg = jarHit * loadout.strength;
        _halt(e);
        e
          ..dizzy = math.max(e.dizzy, e.def.isBoss ? jarDizzyBoss : jarDizzy)
          ..flash = hitFlash;
        events.add(SimEvent(Ev.hit, x: e.x, y: enemyBase(e) + e.def.h * 0.7, value: dmg, id: 'strike', foe: e));
        _hurt(e, dmg);
        if (phase != Phase.running) return;
      }
      foes.removeWhere((e) => e.dead);
    }
    jars.removeWhere((j) => j.x < heroX - 330 || j.x > stageW + 140);
  }

  /// A shot meets the purse, a jar, or the boulder a boss holds up. It ends there.
  bool _things(Shot s, double nx, double ny) {
    if (!lively) return false;
    final t = thief;
    if (t != null && !t.robbed) {
      final (px, py) = purseOf(t);
      if (_circle(s.x, s.y, nx, ny, px, py, purseR) != null) {
        t.robbed = true;
        s.gone = true;
        final earned = (purseGold * goldMul).roundToDouble();
        gold += earned;
        events.add(SimEvent(Ev.purse, x: px, y: py, value: earned));
        return true;
      }
    }
    for (final j in jars) {
      if (!j.hangs || j.x > stageW - 8 || _circle(s.x, s.y, nx, ny, j.x, groundAt(j.x) + jarHigh, jarR) == null) continue;
      j.falls = jarFall;
      s.gone = true;
      events.add(SimEvent(Ev.jar, x: j.x, y: groundAt(j.x) + jarHigh));
      return true;
    }
    final b = boss;
    if (b == null || !b.def.throws || b.lifting < 0.2 || b.held || b.dead) return false;
    final (x, y) = rockAt(b);
    if (_circle(s.x, s.y, nx, ny, x, y + 6, bonkR) == null) return false;
    s.gone = true;
    b
      ..act = throwEvery * lapGap(lap) * (b.angry ? angryPace : 1)
      ..dizzy = bonkDizzy;
    final dmg = math.min(b.maxHp * 0.12, bonkHit * loadout.strength);
    events
      ..add(SimEvent(Ev.bonk, x: x, y: y, id: b.def.id, foe: b))
      ..add(SimEvent(Ev.hit, x: b.x, y: enemyBase(b) + b.def.h * 0.8, value: dmg, id: 'strike', foe: b));
    _fill(0.25);
    _hurt(b, dmg);
    return true;
  }
}
