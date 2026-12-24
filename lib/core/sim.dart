import 'dart:math' as math;

import 'balance.dart';
import 'rng.dart';

/// What just happened, for the drawing and sound layers.
enum Ev {
  quiver,
  nock,
  shot,
  hit,
  kill,
  stomp,
  chestDrop,
  chestOpen,
  boss,
  levelUp,
  streak,
  secondWind,
  newBest,
  stuck,
  win,
  lose,
}

class SimEvent {
  const SimEvent(this.type, {this.x = 0, this.y = 0, this.value = 0, this.id = '', this.head = false, this.crit = false, this.angle = 0, this.foe});

  final Ev type;
  final double x, y, value, angle;
  final String id;
  final bool head, crit;

  /// The enemy this happened to. A dead one has already left [Sim.foes].
  final Enemy? foe;
}

enum Phase { choosing, countdown, running, won, lost }

class Enemy {
  Enemy(this.def, this.x, this.alt, this.hp, this.maxHp, this.uid, this.seed);

  final EnemyDef def;
  final int uid;

  /// 0-1, makes every animal move a little differently.
  final double seed;

  /// Middle of the picture; [alt] is how high it flies.
  double x, alt, hp, maxHp;
  double slow = 0, burn = 0, burnDps = 0, shove = 0, step = 0, flash = 0;
  bool dead = false;

  double get left => x - def.w / 2;

  /// The edge that reaches the hero first.
  double get front => left + def.box.$1 * def.w;

  Map<String, dynamic> toJson() => {
        'd': def.id, 'x': x, 'a': alt, 'h': hp, 'm': maxHp, 'u': uid, 's': seed,
        'b': burn, 'bd': burnDps, 'st': step,
      };

  static Enemy fromJson(Map<String, dynamic> j) => Enemy(enemies[j['d']]!, _d(j['x']), _d(j['a']), _d(j['h']), _d(j['m']), j['u'] as int, _d(j['s']))
    ..burn = _d(j['b'])
    ..burnDps = _d(j['bd'])
    ..step = _d(j['st']);
}

double _d(Object? v) => (v as num).toDouble();

class Shot {
  Shot(this.x, this.y, this.vx, this.vy, this.pierce);

  double x, y, vx, vy;
  int pierce;
  final Set<int> hit = {};
  bool gone = false;
}

class Chest {
  Chest(this.x, this.t);

  double x, t;
}

/// Everything one run needs to know about the player's permanent progress.
class Loadout {
  const Loadout({this.weapon = 0, this.rate = 0, this.income = 0, this.best = 0, this.aimLine = true, this.invincible = false});

  final int weapon, rate, income;

  /// Best distance so far in this era, 0-1.
  final double best;
  final bool aimLine, invincible;
}

/// The rules of one run. It knows nothing about pictures, sound or screens, so
/// a bot can play thousands of runs in a test.
class Sim {
  Sim({required this.era, required this.loadout, required int seed}) : rng = Rng(seed) {
    _offer();
  }

  final EraDef era;
  final Loadout loadout;
  final Rng rng;

  Phase phase = Phase.choosing;
  double time = 0, scroll = 0, aim = 0, countdown = 0;

  /// 0-1: how far the current draw or reload has got.
  double reload = 0;
  double sinceShot = 9;
  double spawnIn = 0.8, freeze = 0;
  double gold = 0, xp = 0, xpNeed = firstLevelXp;
  int fired = 0, landed = 0;
  int level = 1, kills = 0, headshots = 0, streak = 0, bestStreak = 0, bossKills = 0, secondWinds = 0;
  int _uid = 1;
  bool bossOut = false, passedBest = false;
  final Map<Power, int> powers = {};
  List<Power> offer = [];
  final List<Enemy> foes = [];
  final List<Shot> shots = [];
  final List<Chest> chests = [];
  final List<SimEvent> events = [];

  int power(Power p) => powers[p] ?? 0;
  double get progress => math.min(bossOut || time >= era.length ? 0.99 : 1, time / era.length);

  /// 0-1 for screens: a won run counts as the whole way.
  double get distance => phase == Phase.won ? 1 : progress;
  double get damage => era.damage * weaponMul(loadout.weapon);
  double get fireRate => math.min(era.fireCap, era.fireRate * rateMul(loadout.rate) * (1 + 0.18 * power(Power.quick)));
  double get goldMul => incomeMul(loadout.income) * (1 + 0.3 * power(Power.luck));
  double get streakMul => math.min(2, 1 + 0.1 * streak);
  Enemy? get boss {
    for (final e in foes) {
      if (e.def.isBoss) return e;
    }
    return null;
  }

  double groundAt(double x) => hill(x - scroll);
  double enemyBase(Enemy e) => groundAt(e.x) + e.alt + lift(e);

  /// How high a leap, bob or wing beat carries an enemy right now. The drawing
  /// uses the same number, so the head is always exactly where it looks.
  static double lift(Enemy e) => switch (e.def.motion) {
        Motion.bound => 15 * math.sin(math.pi * ((e.step / 0.62 + e.seed) % 1)),
        Motion.trot => 3.5 * math.sin(math.pi * ((e.step / 0.42 + e.seed) % 1)),
        Motion.run => 6 * math.sin(math.pi * ((e.step / 0.36 + e.seed) % 1)),
        Motion.walk => 3 * math.sin(math.pi * ((e.step / 0.5 + e.seed) % 1)),
        Motion.fly => 9 * math.sin((e.step / 1.15 + e.seed) * 2 * math.pi),
        Motion.stomp => e.def.isBoss ? 0 : 3 * math.sin(math.pi * ((e.step / stompEvery(e)) % 1)),
        Motion.skitter => 0,
      };

  /// Where a shot starts for an aim, in stage units with y up from the ground line.
  (double, double) muzzle(double a) {
    final (mx, my) = era.muzzle;
    final c = math.cos(a), s = math.sin(a);
    return (heroX + mx * c - my * s, groundAt(heroX) + waistY + mx * s + my * c);
  }

  (double, double) headOf(Enemy e) => (e.left + e.def.head.$1 * e.def.w, enemyBase(e) + (1 - e.def.head.$2) * e.def.h);

  // ---- choices ----

  void _offer() {
    final pool = [
      for (final p in Power.values)
        if (power(p) < p.max && (p != Power.eagle || loadout.aimLine)) p,
    ];
    offer = [];
    while (offer.length < 3 && pool.isNotEmpty) {
      offer.add(pool.removeAt(rng.below(pool.length)));
    }
    phase = offer.isEmpty ? Phase.running : Phase.choosing;
  }

  void choose(Power p) {
    if (phase != Phase.choosing || !offer.contains(p)) return;
    powers[p] = power(p) + 1;
    if (p == Power.wind) secondWinds++;
    offer = [];
    phase = Phase.running;
    _checkLevel();
  }

  void _checkLevel() {
    if (phase != Phase.running || xp < xpNeed) return;
    xp -= xpNeed;
    xpNeed = nextLevelXp(xpNeed);
    level++;
    events.add(SimEvent(Ev.levelUp, value: level.toDouble()));
    _offer();
  }

  // ---- time ----

  void step(double dt) {
    switch (phase) {
      case Phase.choosing:
        return;
      case Phase.countdown:
        countdown -= dt;
        if (countdown <= 0) phase = Phase.running;
        return;
      case Phase.won || Phase.lost:
        _afterEnd(dt);
        return;
      case Phase.running:
    }
    if (freeze > 0) {
      freeze -= dt;
      return;
    }
    time += dt;
    scroll += walkSpeed * dt;
    _reload(dt);
    _spawn(dt);
    _moveShots(dt);
    _moveFoes(dt);
    _moveChests(dt);
    if (!passedBest && loadout.best > 0.02 && progress > loadout.best) {
      passedBest = true;
      events.add(const SimEvent(Ev.newBest));
    }
    _checkLevel();
  }

  void _afterEnd(double dt) {
    _moveShots(dt);
    for (final e in foes) {
      if (phase == Phase.won) e.x += e.def.speed * enemySpeedScale * 3.2 * dt;
      e.step += dt;
    }
  }

  void _reload(double dt) {
    final before = reload;
    reload += fireRate * dt;
    sinceShot += dt;
    bool passed(double t) => before < t && reload >= t;
    if (era.weapon == Weapon.bow) {
      if (passed(0.20)) events.add(const SimEvent(Ev.quiver));
      if (passed(0.45)) events.add(const SimEvent(Ev.nock));
    } else {
      final t = 0.5 * fireRate.clamp(0.1, 1.6); // the pump takes about half a second
      if (passed(t * 0.35)) events.add(const SimEvent(Ev.quiver));
      if (passed(t * 0.85)) events.add(const SimEvent(Ev.nock));
    }
    if (reload >= 1) {
      reload -= 1;
      _fire();
    }
  }

  void _fire() {
    sinceShot = 0;
    final n = 1 + power(Power.twin);
    fired += n;
    final (x, y) = muzzle(aim);
    for (var i = 0; i < n; i++) {
      // the first shot always goes exactly where he aims, extras fan out
      final a = aim + (i.isOdd ? 1 : -1) * ((i + 1) ~/ 2) * 0.085;
      shots.add(Shot(x, y, math.cos(a) * era.projectileSpeed, math.sin(a) * era.projectileSpeed, power(Power.pierce)));
    }
    events.add(SimEvent(Ev.shot, x: x, y: y, angle: aim));
  }

  // ---- enemies ----

  void _add(EnemyDef def, double x) {
    final hp = def.hp * era.hpMul;
    foes.add(Enemy(def, x, def.flies ? rng.range(120, 175) : 0, hp, hp, _uid++, rng.next()));
  }

  void _spawn(double dt) {
    final p = time / era.length;
    if (!bossOut && p >= 0.8 && bossKills == 0) {
      bossOut = true;
      _add(enemies[era.boss]!, spawnX + 30);
      events.add(SimEvent(Ev.boss, id: era.boss));
      spawnIn = 3.6;
    }
    spawnIn -= dt;
    if (spawnIn > 0) return;
    final gap = bossOut ? 3.6 : math.max(1.3, 4.6 - 3.6 * p);
    spawnIn = gap * rng.range(0.75, 1.25);
    String id;
    if (p > 0.35 && rng.chance(flyerChance)) {
      id = era.flyer;
    } else if (p > 0.5 && rng.chance(tankChance)) {
      id = era.tank;
    } else if (p > 0.15 && rng.chance(mediumChance(p))) {
      id = era.medium;
    } else {
      id = era.weak;
    }
    _add(enemies[id]!, spawnX);
    if (p > 0.3 && rng.chance(0.10)) _add(enemies[era.weak]!, spawnX + 70);
  }

  void _moveFoes(double dt) {
    final storm = 1 - 0.12 * power(Power.sandstorm);
    for (final e in foes) {
      var v = e.def.speed * enemySpeedScale * storm;
      if (e.slow > 0) {
        e.slow -= dt;
        v *= 0.3;
      }
      if (e.flash > 0) e.flash -= dt;
      final stepBefore = e.step;
      e.step += dt * (e.slow > 0 ? 0.3 : 1);
      if (e.def.motion == Motion.stomp && (stepBefore / stompEvery(e)).floor() != (e.step / stompEvery(e)).floor()) {
        events.add(SimEvent(Ev.stomp, x: e.x, y: groundAt(e.x), value: e.def.isBoss ? 1 : 0.45));
      }
      e.x -= v * dt;
      if (e.shove > 0) {
        final d = math.min(e.shove, 420 * dt);
        e.x += d;
        e.shove -= d;
      }
      if (e.def.flies) {
        final near = ((e.x - 170) / 620).clamp(0.0, 1.0);
        final target = 34 + (e.def.h < 42 ? 4 : 0) + (120 + 55 * e.seed) * near * near;
        e.alt += (target - e.alt) * math.min(1, dt * 1.6);
      }
      if (e.burn > 0) {
        e.burn -= dt;
        _hurt(e, e.burnDps * dt);
      }
    }
    foes.removeWhere((e) => e.dead);
    if (phase != Phase.running) return;
    for (final e in foes) {
      if (e.front > heroX + reach) continue;
      if (loadout.invincible) {
        e.x += 260;
        continue;
      }
      if (secondWinds > 0) {
        secondWinds--;
        for (final f in foes) {
          f.x = math.min(spawnX, math.max(f.x + 160, heroX + 330 + f.def.w / 2 + 60 * f.seed));
          f.slow = 1;
        }
        events.add(const SimEvent(Ev.secondWind, x: heroX));
        return;
      }
      phase = Phase.lost;
      events.add(SimEvent(Ev.lose, id: e.def.id));
      return;
    }
  }

  static double stompEvery(Enemy e) => e.def.isBoss ? 0.95 : 0.62;

  /// Nearest danger, 0 (far) to 1 (touching the hero).
  double get danger {
    var d = 0.0;
    for (final e in foes) {
      d = math.max(d, 1 - (e.front - heroX - reach) / 120);
    }
    return d.clamp(0, 1);
  }

  // ---- shots ----

  void _moveShots(double dt) {
    for (final s in shots) {
      final nx = s.x + s.vx * dt, ny = s.y + s.vy * dt;
      if (phase == Phase.running) _sweep(s, nx, ny); // never past the edge of the screen: no unseen kills
      if (s.gone) continue;
      s.x = nx;
      s.y = ny;
      final g = groundAt(s.x);
      if (s.y < g) {
        s.gone = true;
        events.add(SimEvent(Ev.stuck, x: s.x, y: g, angle: math.atan2(s.vy, s.vx)));
      } else if (s.x >= stageW || s.y > 700) {
        s.gone = true;
      }
    }
    shots.removeWhere((s) => s.gone);
  }

  void _sweep(Shot s, double nx, double ny) {
    final found = <(double, Enemy, bool)>[];
    for (final e in foes) {
      if (e.dead || s.hit.contains(e.uid) || e.left > nx + 5) continue;
      final (hx, hy) = headOf(e);
      if (hx > stageW - 12) continue; // not on the screen yet
      final head = _circle(s.x, s.y, nx, ny, hx, hy, e.def.headR);
      final base = enemyBase(e), b = e.def.box, w = e.def.w, h = e.def.h;
      final body = _box(s.x, s.y, nx, ny, e.left + b.$1 * w, base + (1 - b.$4) * h, e.left + b.$3 * w, base + (1 - b.$2) * h);
      if (head == null && body == null) continue;
      // The shot may touch a paw just before the head: look along its line so
      // a well aimed shot still counts as a headshot.
      final far = headGrace, len = math.sqrt((nx - s.x) * (nx - s.x) + (ny - s.y) * (ny - s.y));
      final ux = (nx - s.x) / len, uy = (ny - s.y) / len;
      final t0 = body ?? head!;
      final px = s.x + (nx - s.x) * t0, py = s.y + (ny - s.y) * t0;
      final onHead = head != null || _circle(px, py, px + ux * far, py + uy * far, hx, hy, e.def.headR) != null;
      found.add((math.min(head ?? 9, body ?? 9), e, onHead));
    }
    found.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (t, e, head) in found) {
      _strike(s, e, head, s.x + (nx - s.x) * t, s.y + (ny - s.y) * t);
      if (s.pierce <= 0) {
        s.gone = true;
        return;
      }
      s.pierce--;
    }
  }

  void _strike(Shot s, Enemy e, bool head, double x, double y) {
    s.hit.add(e.uid);
    landed++;
    var dmg = damage;
    if (head) {
      dmg *= 2 + 0.5 * power(Power.marksman);
      headshots++;
      streak++;
      bestStreak = math.max(bestStreak, streak);
      if (streak % 5 == 0) events.add(SimEvent(Ev.streak, value: streak.toDouble(), x: x, y: y));
    } else {
      streak = 0;
    }
    final crit = rng.chance(0.15 * power(Power.crit));
    if (crit) dmg *= 2.2;
    if (power(Power.burn) > 0) {
      e.burn = 3;
      e.burnDps = damage * burnShare * power(Power.burn);
    }
    e.slow = 0.12;
    e.flash = 0.09;
    final heavy = 1 + 1.3 * power(Power.heavy);
    e.shove += shoveMul * (e.def.isBoss ? 1.2 : e.def.rank == Rank.tank ? 3 : 6) * heavy;
    events.add(SimEvent(Ev.hit, x: x, y: y, value: dmg, head: head, crit: crit, id: e.def.id, foe: e));
    _hurt(e, dmg, head: head);
  }

  void _hurt(Enemy e, double dmg, {bool head = false}) {
    if (e.dead) return;
    e.hp -= dmg;
    if (e.hp > 0) return;
    e.dead = true;
    kills++;
    final earned = math.max(1, (e.def.gold * goldMul * streakMul).round()).toDouble();
    gold += earned;
    xp += e.def.isBoss ? bossXp : e.def.gold;
    events.add(SimEvent(Ev.kill, x: e.x, y: enemyBase(e), value: earned, id: e.def.id, head: head, foe: e));
    if (e.def.isBoss) {
      bossKills++;
      bossOut = false;
      phase = Phase.won;
      events.add(SimEvent(Ev.win, id: e.def.id, x: e.x));
      return;
    }
    freeze = head ? 0.05 : 0.025;
    final drop = e.def.flies ? 0.05 : (e.def.rank == Rank.tank ? 0.08 : 0.03);
    if (rng.chance(drop)) {
      chests.add(Chest(e.x, 1));
      events.add(SimEvent(Ev.chestDrop, x: e.x, y: groundAt(e.x)));
    }
  }

  void _moveChests(double dt) {
    for (final c in chests) {
      c.x += walkSpeed * dt;
      c.t -= dt;
      if (c.t <= 0) {
        final r = rng.next();
        final (lo, hi, tier) = r < 0.68 ? (8.0, 16.0, 0) : (r < 0.94 ? (25.0, 40.0, 1) : (80.0, 130.0, 2));
        final amount = (rng.range(lo, hi) * goldMul).roundToDouble();
        gold += amount;
        events.add(SimEvent(Ev.chestOpen, x: c.x, y: groundAt(c.x), value: amount, id: '$tier'));
      }
    }
    chests.removeWhere((c) => c.t <= 0);
  }

  // ---- saving ----

  Map<String, dynamic> toJson() => {
        'v': 1, 'era': era.id, 'rng': rng.state, 'time': time, 'scroll': scroll, 'aim': aim, 'reload': reload,
        'spawn': spawnIn, 'gold': gold, 'xp': xp, 'need': xpNeed, 'level': level, 'kills': kills, 'heads': headshots,
        'streak': streak, 'bestStreak': bestStreak, 'bossOut': bossOut, 'passedBest': passedBest, 'winds': secondWinds, 'uid': _uid,
        'choosing': phase == Phase.choosing,
        'offer': [for (final p in offer) p.name],
        'powers': {for (final e in powers.entries) e.key.name: e.value},
        'foes': [for (final e in foes) e.toJson()],
        'chests': [for (final c in chests) [c.x, c.t]],
      };

  /// Puts a saved run back, ready for the 3-second countdown.
  static Sim fromJson(Map<String, dynamic> j, Loadout loadout) {
    final s = Sim(era: eras[j['era'] as int], loadout: loadout, seed: 1);
    s.rng.state = j['rng'] as int;
    s
      ..time = _d(j['time'])
      ..scroll = _d(j['scroll'])
      ..aim = _d(j['aim'])
      ..reload = _d(j['reload'])
      ..spawnIn = _d(j['spawn'])
      ..gold = _d(j['gold'])
      ..xp = _d(j['xp'])
      ..xpNeed = _d(j['need'])
      ..level = j['level'] as int
      ..kills = j['kills'] as int
      ..headshots = j['heads'] as int
      ..streak = j['streak'] as int
      ..bestStreak = j['bestStreak'] as int
      ..bossOut = j['bossOut'] as bool
      ..passedBest = j['passedBest'] as bool
      ..secondWinds = j['winds'] as int
      .._uid = j['uid'] as int
      ..offer = [for (final n in j['offer'] as List) Power.values.byName(n as String)];
    for (final e in (j['powers'] as Map).entries) {
      s.powers[Power.values.byName(e.key as String)] = e.value as int;
    }
    s.foes.addAll([for (final e in j['foes'] as List) Enemy.fromJson((e as Map).cast<String, dynamic>())]);
    s.chests.addAll([for (final c in j['chests'] as List) Chest(_d((c as List)[0]), _d(c[1]))]);
    if (j['choosing'] as bool && s.offer.isNotEmpty) {
      s.phase = Phase.choosing;
    } else {
      s.phase = Phase.countdown;
      s.countdown = 3;
    }
    return s;
  }
}

/// First time a moving point touches a circle, 0-1 along the move.
double? _circle(double x0, double y0, double x1, double y1, double cx, double cy, double r) {
  final dx = x1 - x0, dy = y1 - y0, fx = x0 - cx, fy = y0 - cy;
  final a = dx * dx + dy * dy, b = 2 * (fx * dx + fy * dy), c = fx * fx + fy * fy - r * r;
  if (c <= 0) return 0;
  final d = b * b - 4 * a * c;
  if (a == 0 || d < 0) return null;
  final t = (-b - math.sqrt(d)) / (2 * a);
  return t >= 0 && t <= 1 ? t : null;
}

/// First time a moving point touches a box, 0-1 along the move.
double? _box(double x0, double y0, double x1, double y1, double l, double b, double r, double t) {
  var lo = 0.0, hi = 1.0;
  for (final (p, d, mn, mx) in [(x0, x1 - x0, l, r), (y0, y1 - y0, b, t)]) {
    if (d.abs() < 1e-9) {
      if (p < mn || p > mx) return null;
    } else {
      final t0 = (mn - p) / d, t1 = (mx - p) / d;
      lo = math.max(lo, math.min(t0, t1));
      hi = math.min(hi, math.max(t0, t1));
      if (lo > hi) return null;
    }
  }
  return lo;
}
