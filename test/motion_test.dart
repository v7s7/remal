import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/art_data.g.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/game/art.dart';
import 'package:rimal/game/creature.dart';
import 'package:rimal/game/fall.dart';
import 'package:rimal/game/golem.dart';
import 'package:rimal/game/hero.dart';
import 'package:rimal/game/outline.dart';
import 'package:rimal/game/rig.dart';
import 'package:rimal/game/steps.dart';
import 'package:rimal/game/slinger.dart';
import 'package:rimal/game/spring.dart';

double _far((double, double) a, (double, double) b) => math.sqrt(math.pow(a.$1 - b.$1, 2) + math.pow(a.$2 - b.$2, 2));

/// Nothing the hero does may jump from one picture to the next.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Art art;
  setUpAll(() async => art = await Art.load(everything: true));

  test('his hands, his aim and the string move without a jump, for every hero and weapon', () {
    for (var h = 0; h < heroes.length; h++) {
      for (final w in weapons) {
        final m = HeroPainter(art, hero: h, outfit: 0, arm: w.id, small: true);
        // the fastest he can ever shoot, one frame at a time
        final rate = w.cap * (h == guard ? guardRate : 1), step = 1 / 60;
        Arms at(double t) {
          final reload = (t * rate) % 1;
          return w.isBow ? Arms.bow(reload, rate: rate) : Arms.gun(reload / rate, 1 / rate);
        }

        for (var t = 0.0; t < 3 / rate; t += step) {
          final a = at(t), b = at(t + step);
          final ArmPose(front: f0, back: b0) = m.poseOf(a);
          final ArmPose(front: f1, back: b1) = m.poseOf(b);
          final why = '${heroes[h].id} weapon ${w.id} at ${(t * rate).toStringAsFixed(3)}';
          expect(_far(f0, f1), lessThan(9), reason: 'front hand, $why');
          expect(_far(b0, b1), lessThan(9), reason: 'other hand, $why');
          // only letting go of the string is sudden
          if (b.string > 0) expect((a.string - b.string).abs(), lessThan(0.31), reason: 'string, $why');
        }
      }
    }
  });

  test('no arrow appears in the air: he takes each one, draws the string with it, and lets it go', () {
    (double, double) turned(double x, double y, double a) => (x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a));
    for (var h = 0; h < heroes.length; h++) {
      for (final w in weapons.where((w) => w.isBow)) {
        final m = HeroPainter(art, hero: h, outfit: 0, arm: w.id, small: true);
        // the last level at which he still reaches back, and the first at which he does not
        var slow = 0;
        while (slow < 400 && Loadout(rate: slow + 1, arm: w.id, hero: h).fireRate() <= Arms.quickRate) {
          slow++;
        }
        for (final (rate, twin) in [(0, 0), (9, 1), (slow, 0), (slow, 3), (slow + 1, 0), (slow + 1, 1), (22, 0), (40, 2), (400, 0), (400, 3), (5000, 1)]) {
          final s = Sim(era: eras[0], loadout: Loadout(rate: rate, arm: w.id, hero: h, invincible: true), seed: 3, endless: true);
          s.choose(s.offer.first);
          s.me.powers
            ..clear()
            ..[Power.twin] = twin;
          for (var i = 0; i < 600 && s.phase != Phase.running; i++) {
            s.step(1 / 60);
          }
          // where every arrow in his hand is: end and head
          (ArmPose, Arms, List<((double, double), (double, double))>) look() {
            final a = Arms.of(s, s.me), k = m.poseOf(a);
            return (
              k,
              a,
              [
                for (final r in m.arrowsOf(k, a))
                  () {
                    final (x0, y0) = turned(-r.slid, r.below, r.angle);
                    final (x1, y1) = turned(HeroPainter.arrowLong * r.long - r.slid, r.below, r.angle);
                    return ((k.back.$1 + x0, k.back.$2 + y0), (k.back.$1 + x1, k.back.$2 + y1));
                  }()
              ],
            );
          }

          var (was, arms, held) = look();
          var shots = 0;
          for (var i = 0; i < 400 && s.phase == Phase.running; i++) {
            s
              ..spawnIn = 999
              ..xp = -999
              ..shots.clear()
              ..events.clear()
              ..step(1 / 60);
            final (now, a, has) = look();
            final why = '${heroes[h].id} bow ${w.id}, rate $rate, twin $twin, from ${arms.at.toStringAsFixed(3)} to ${a.at.toStringAsFixed(3)}';
            expect(_far(was.back, now.back), lessThan(9), reason: 'his hand, $why');
            expect(_far(was.elbow, now.elbow), lessThan(12), reason: 'his elbow, $why');
            expect(_far(was.front, now.front), lessThan(4), reason: 'his bow, $why');
            final let = s.shots.length;
            if (let > 0) {
              shots++;
              expect(let, a.fan.length, reason: why);
              expect(arms.string, greaterThan(0.93), reason: 'he had drawn it, $why');
              // each of them flies on from where it lay on the string
              for (var n = 0; n < let; n++) {
                final (x, y) = s.muzzle(s.aim);
                final (tx, ty) = turned(held[held.length - 1 - n].$2.$1, held[held.length - 1 - n].$2.$2, m.turn(s.aim));
                expect(_far((s.me.x + tx, s.groundAt(s.me.x) + waistY - ty), (x, y)), lessThan(8), reason: 'where shot $n begins, $why');
              }
            }
            // nothing hangs in his hand that he does not shoot next: on the drawn string there are only the arrows of this shot
            expect(has.length, lessThanOrEqualTo(a.fan.length * a.stack), reason: 'an arrow too many, $why');
            if (a.at >= a.nocked) {
              final wide = a.fan.fold(0.0, (m, by) => math.max(m, by.abs()));
              for (final r in m.arrowsOf(now, a)) {
                expect((r.angle - now.angle).abs(), lessThan(wide + 0.01), reason: 'an arrow hangs beside the shot, $why');
              }
            }
            // whoever is new comes out of the quiver, or with a quick bow from behind his fist
            for (final (end, head) in has) {
              if (now.behind && !was.behind || arms.at < Arms.toQuiver && now.behind) continue;
              if (a.quick && (let > 0 || held.length < has.length) && a.at < a.nocked) {
                expect(_far(head, now.back), lessThan(30), reason: 'an arrow out of nothing, $why');
                continue;
              }
              final near = [for (final o in held) math.max(_far(end, o.$1), _far(head, o.$2))].fold(999.0, math.min);
              expect(near, lessThan(26), reason: 'an arrow at $end, $why');
            }
            if (let == 0 && held.length > has.length) fail('an arrow is gone, $why');
            (was, arms, held) = (now, a, has);
          }
          expect(shots, greaterThan(2));
        }
      }
    }
  });

  test('a big strike comes out of his hands: they never jump, and nothing is thrown that he does not hold', () {
    for (var h = 0; h < heroes.length; h++) {
      final kind = Strike.values[h];
      if (kind.busy == 0) continue;
      for (final w in weapons) {
        // with a gun the rain needs no other hand
        if (kind == Strike.rain && !w.isBow) continue;
        final m = HeroPainter(art, hero: h, outfit: 0, arm: w.id, small: true);
        for (final (rate, wait) in [(0, 0.05), (0, 0.3), (0, 0.55), (0, 0.7), (0, 0.95), (22, 0.4), (400, 0.6)]) {
          final s = Sim(era: eras[0], loadout: Loadout(rate: rate, arm: w.id, hero: h, invincible: true), seed: 3, endless: true);
          s.choose(s.offer.first);
          s.me.powers.clear();
          for (var i = 0; i < 600 && s.phase != Phase.running; i++) {
            s.step(1 / 60);
          }
          for (var i = 0; i < 400 && (s.me.fired < 2 || s.reload < wait); i++) {
            s
              ..spawnIn = 999
              ..xp = -999
              ..step(1 / 60);
          }
          s
            ..foes.add(Enemy(enemies['hyena']!, 700, 0, 9e9, 9e9, 900, 0.3))
            ..charge = 1;
          var before = Arms.of(s, s.me);
          final shots = s.me.fired;
          expect(s.strike(), isTrue);
          if (s.me.fired != shots) before = Arms.of(s, s.me);
          final act = Throw(m, kind, before), back = kind == Strike.rain ? -1 : s.me.fired;
          var was = m.poseOf(before), held = false, tall = act.tall(0);
          final had = w.isBow ? m.arrowsOf(was, before).length : 0;
          for (var t = 0.0; t < act.over + 0.2; t += 1 / 60) {
            final now = Arms.of(s, s.me, fresh: s.me.fired == back), k = t < act.over ? act.pose(t, now) : m.poseOf(now);
            final why = '${heroes[h].id}, weapon ${w.id}, rate $rate, begun at $wait, ${t.toStringAsFixed(3)} s';
            // in the throw itself his hand is as fast as what he throws
            final throws = kind != Strike.rain && (t - act.go).abs() < 0.05;
            expect(_far(was.back, k.back), lessThan(throws ? spearSpeed / 60 + 2 : 17), reason: 'his hand, $why');
            // his elbow is seen only on the arm that is cut out: a gun has another picture
            if (w.isBow) expect(_far(was.elbow, k.elbow), lessThan(throws ? 21 : 17), reason: 'his elbow, $why');
            expect(_far(was.front, k.front), lessThan(4), reason: 'his other hand, $why');
            if (t < act.over) {
              expect((act.tall(t) - tall).abs(), lessThan(0.05), reason: 'his head, $why');
              tall = act.tall(t);
            }
            // the arrows he had do not vanish: they go back into the quiver first
            if (had > 0 && t < Throw.takes) {
              expect(act.arrows(t), isTrue, reason: why);
              expect(m.arrowsOf(k, act.arms(t)).length, had, reason: 'an arrow is gone, $why');
            }
            // he holds it in the last picture before it flies
            if (kind != Strike.rain && t < act.go) held = act.holds(t);
            if (kind != Strike.rain && t >= act.go && t - act.go < 1 / 60) expect(held, isTrue, reason: why);
            // and he does not shoot with a hand that throws
            if (t < kind.busy - 1 / 60) expect(s.me.fired, shots + (before.at < 0.1 && s.me.fired != shots ? 1 : 0), reason: why);
            was = k;
            s
              ..spawnIn = 999
              ..xp = -999
              ..step(1 / 60);
          }
          if (kind != Strike.rain) {
            // it leaves from his hand and not from somewhere else
            final hand = act.pose(act.go - 1e-6, before).back;
            expect(_far(act.leaves, hand), lessThan(45), reason: '${heroes[h].id}, weapon ${w.id}');
          }
        }
      }
    }
  });

  test('the rain: he lifts the weapon high, pulls three times and goes on, and neither his hands nor his arrows ever jump', () {
    (double, double) turned(double x, double y, double a) => (x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a));
    for (final w in weapons) {
      final m = HeroPainter(art, hero: 0, outfit: 0, arm: w.id, small: true);
      for (final (rate, wait) in [(0, 0.05), (0, 0.4), (0, 0.7), (22, 0.4), (400, 0.6)]) {
        final s = Sim(era: eras[0], loadout: Loadout(rate: rate, arm: w.id, invincible: true), seed: 3, endless: true);
        s.choose(s.offer.first);
        s.me.powers.clear();
        void step() => s
          ..spawnIn = 999
          ..xp = -999
          ..step(1 / 60);
        for (var i = 0; i < 1000 && (s.phase != Phase.running || s.me.fired < 2 || s.reload < wait); i++) {
          step();
        }
        s
          ..foes.add(Enemy(enemies['hyena']!, 700, 0, 9e9, 9e9, 900, 0.3))
          ..charge = 1;
        var before = Arms.of(s, s.me);
        final shots = s.me.fired;
        s.strike();
        if (s.me.fired != shots) before = Arms.of(s, s.me);
        final act = w.isBow ? Throw(m, Strike.rain, before) : null;
        (ArmPose, List<((double, double), (double, double))>) look(double t) {
          final now = Arms.of(s, s.me), busy = act != null && t < Strike.rain.busy, arms = busy ? act.arms(t) : now;
          final k = m.raised(busy ? act.pose(t, now) : m.poseOf(now), (rainUp - HeroPainter.leansBack) * Throw.up(t), busy ? act.along(t) : now.along);
          return (
            k,
            [
              if (w.isBow && (!busy || act.arrows(t)))
                for (final r in m.arrowsOf(k, arms))
                  () {
                    final (x0, y0) = turned(-r.slid, r.below, r.angle - k.turned);
                    final (x1, y1) = turned(HeroPainter.arrowLong * r.long - r.slid, r.below, r.angle - k.turned);
                    return ((k.back.$1 + x0, k.back.$2 + y0), (k.back.$1 + x1, k.back.$2 + y1));
                  }()
            ],
          );
        }

        var (was, held) = look(0);
        var pulls = 0;
        for (var t = 1 / 60; t < Strike.rain.busy + 0.3; t += 1 / 60) {
          final fired = s.me.fired;
          step();
          final (now, has) = look(t);
          final why = 'weapon ${w.id}, rate $rate, begun at $wait, ${t.toStringAsFixed(3)} s';
          expect(_far(was.back, now.back), lessThan(17), reason: 'his hand, $why');
          expect(_far(was.front, now.front), lessThan(7), reason: 'his other hand, $why');
          expect((was.angle - now.angle).abs(), lessThan(0.14), reason: 'his weapon, $why');
          if (w.isBow) {
            final let = [for (var i = 0; i < rainWaves; i++) rainGo + rainEvery * i].any((at) => t - 1 / 60 < at && t >= at);
            if (let) pulls++;
            // whoever is new comes out of the quiver, or with a quick bow from behind his fist when the rain is over
            for (final (end, head) in has) {
              if (now.behind || t < Throw.takes + 0.02) continue;
              if (t > Strike.rain.busy && held.isEmpty && _far(head, now.back) < 30) continue;
              final near = [for (final o in held) math.max(_far(end, o.$1), _far(head, o.$2))].fold(999.0, math.min);
              expect(near, lessThan(26), reason: 'an arrow at $end, $why');
            }
            // and nobody loses one: the bundle flies, all others stay
            if (t > Throw.takes + 0.02 && !let && s.me.fired == fired) expect(has.length, greaterThanOrEqualTo(held.length), reason: 'an arrow is gone, $why');
          }
          (was, held) = (now, has);
        }
        if (w.isBow) expect(pulls, rainWaves);
      }
    }
  });

  test('an arrow that stays in an enemy lies on his painting, never in the air beside him', () {
    for (final d in enemies.values) {
      final o = Outline.of(d);
      var held = 0, all = 0;
      for (var y = 0.1; y < 0.95; y += 0.05) {
        for (final a in const [-0.5, -0.2, 0.0, 0.25]) {
          all++;
          final at = o.meets(-d.w / 2, y * d.h, a);
          if (at == null) continue;
          held++;
          expect(o.at(at.$1, at.$2), isTrue, reason: '${d.id} at $y, $a');
        }
      }
      expect(held / all, greaterThan(0.5), reason: d.id);
    }
  });

  test('at the moment of the shot he aims exactly where the shot goes', () {
    for (var h = 0; h < heroes.length; h++) {
      for (final w in weapons) {
        final m = HeroPainter(art, hero: h, outfit: 0, arm: w.id, small: true);
        for (final aim in [-0.4, 0.0, 0.8]) {
          expect(m.turn(aim) + axisOf(h, w.isBow ? 'draw4' : 'musket1'), closeTo(-aim, 1e-9));
        }
      }
    }
  });

  test('the weapon lies on the line of the white dots at every moment, only the kick of a gun lifts it a little', () {
    for (var h = 0; h < heroes.length; h++) {
      for (final w in weapons) {
        final m = HeroPainter(art, hero: h, outfit: 0, arm: w.id, small: true);
        for (var t = 0.0; t < 1; t += 0.01) {
          final (beside, turned) = m.aside(w.isBow ? Arms.bow(t, rate: w.rate) : Arms.gun(t / w.rate, 1 / w.rate));
          final kick = !w.isBow && t / w.rate < 0.33, why = '${heroes[h].id} weapon ${w.id} at ${t.toStringAsFixed(2)}';
          expect(beside.abs(), lessThan(kick ? 6 : 0.01), reason: why);
          expect(turned.abs(), lessThan(kick ? 0.2 : 0.001), reason: why);
        }
      }
    }
  });

  test('aiming far down, every shot still leaves from the weapon in his hands, and nothing jumps on the way there', () {
    for (var h = 0; h < heroes.length; h++) {
      for (final w in weapons) {
        final m = HeroPainter(art, hero: h, outfit: 0, arm: w.id, small: true), s = Sim.level(allLevels[20], loadout: Loadout(hero: h, arm: w.id), seed: 3), why = '${heroes[h].id} weapon ${w.id}';
        (double, double)? before;
        for (var a = aimMax; a >= aimDeep; a -= 0.01) {
          final bend = math.max(a, -bendOf(w)), lean = m.turn(bend);
          final (x, y) = m.mouth(a - bend);
          final (mx, my) = s.muzzle(a);
          // the picture stands with its sash on (heroX, waistY)
          expect(mx - heroX, closeTo(x * math.cos(lean) - y * math.sin(lean), 0.01), reason: why);
          expect(my - s.groundAt(heroX) - waistY, closeTo(-x * math.sin(lean) - y * math.cos(lean), 0.01), reason: why);
          if (before case final (double, double) b?) expect(math.sqrt(math.pow(mx - b.$1, 2) + math.pow(my - b.$2, 2)), lessThan(1.1), reason: '$why jumps at $a');
          before = (mx, my);
          // his hands hold it on the line of the shot
          final k = m.raised(m.poseOf(w.isBow ? Arms.bow(0.999, rate: w.rate) : Arms.gun(9, 1)), a - bend, 1);
          expect(((k.grip.$2 - y) * math.cos(k.angle) - (k.grip.$1 - x) * math.sin(k.angle)).abs(), lessThan(w.isBow ? 0.01 : 6), reason: why);
        }
        expect(before!.$2, lessThan(s.muzzle(aimMin).$2));
      }
    }
  });

  test('every hand found in the paintings lies in its own box', () {
    // once a build of the art wrote a hand 7 units away from where it is
    for (final MapEntry(key: pose, value: h) in heroHands.entries) {
      for (final (at, box) in [(0, 2), if (h.length > 6) (6, 8)]) {
        expect(h[at], inInclusiveRange(h[box], h[box + 2]), reason: pose);
        expect(h[at + 1], inInclusiveRange(h[box + 1], h[box + 3]), reason: pose);
      }
    }
  });

  test('a foot on the ground never slides, and never jumps', () {
    for (var p = 0.0; p < 2; p += 0.01) {
      final (x0, up0) = HeroPainter.footAt(p);
      final (x1, up1) = HeroPainter.footAt(p + 0.01);
      if ((p % 1) < 0.489) {
        // the ground moves one double step while he makes one
        expect(x1 - x0, closeTo(0.01 * 2 * HeroPainter.stride, 1e-9));
        expect(up0, 0);
      }
      expect((x1 - x0).abs(), lessThan(0.5));
      expect((up1 - up0).abs(), lessThan(0.08));
    }
  });

  test('forward or back, and while he changes his mind, the foot on the ground goes exactly with the ground', () {
    for (final (from, to) in [(false, false), (true, true), (false, true), (true, false)]) {
      final s = Steps(groundRun(from)), dt = 1 / 120;
      var down = 0;
      for (var i = 0; i < 600; i++) {
        final turned = i > 200, speed = groundRun(turned ? to : from), before = [for (final p in [0.0, 0.5]) HeroPainter.footAt(s.phase + p, s.stride)];
        s.toward(speed, dt);
        final stride = s.stride;
        s.go(-speed * dt);
        for (final (k, p) in const [0.0, 0.5].indexed) {
          final now = HeroPainter.footAt(s.phase + p, stride), was = before[k];
          if (now.$2 != 0 || was.$2 != 0) continue;
          // in the half second of the change his steps grow or shrink a little under him
          expect(now.$1 - was.$1, closeTo(-speed * dt, turned && i < 440 && from != to ? 0.12 : 1e-3), reason: '$from $to $i');
        }
        down += s.changed().where((c) => c.$1 < 2 && c.$2).length;
      }
      // about two steps in a second, not a slide and not a dance
      expect(down / 5, inInclusiveRange(1.2, 2.4), reason: '$from $to');
      expect(s.way, closeTo(to ? -1 : 1, 0.01));
    }
  });

  test('while he stands in the menus his robe moves, but never his legs', () async {
    // 4 pixels for each unit; the ground is at 55, the hem at 40
    const k = 4.0, w = 100, h = 115;
    Future<Uint8List> look(HeroPainter m, double t) async {
      final rec = PictureRecorder(), c = Canvas(rec);
      c.scale(k);
      c.translate(40, h - 2);
      m.stand(c, t: t);
      final img = await rec.endRecording().toImage((w * k).round(), (h * k).round());
      final data = (await img.toByteData())!.buffer.asUint8List();
      img.dispose();
      return data;
    }

    /// How many pixels differ between two heights, measured from the ground.
    int changed(Uint8List a, Uint8List b, double from, double to) {
      final row = (w * k).round() * 4;
      var n = 0;
      for (var i = ((h - 2 - to) * k).round() * row; i < ((h - 2 - from) * k).round() * row; i += 4) {
        if ((a[i + 3] - b[i + 3]).abs() > 12 || (a[i] - b[i]).abs() > 12) n++;
      }
      return n;
    }

    for (var hero = 0; hero < heroes.length; hero++) {
      for (final arm in [0, 4]) {
        final m = HeroPainter(art, hero: hero, outfit: 0, arm: arm), first = await look(m, 0);
        var robe = 0;
        for (final t in [0.31, 0.7, 1.4, 2.2, 3.1]) {
          final now = await look(m, t), why = '${heroes[hero].id} weapon $arm at $t s';
          expect(changed(first, now, -1, 14.5), 0, reason: 'legs, $why');
          robe = math.max(robe, changed(first, now, 20, 48));
        }
        expect(robe, greaterThan(100), reason: 'robe of ${heroes[hero].id}');
      }
    }
  });

  test('no enemy snaps while it runs, leaps or flies', () {
    for (final d in enemies.values) {
      final e = Enemy(d, 500, d.flies ? 60 : 0, 9, 9, 1, 0.37);
      // a jump is fast, but it is one smooth curve
      final hop = d.motion == Motion.hop;
      var rock = Creature.rock(e), lift = Sim.lift(e), press = Creature.press(e);
      for (var i = 0; i < 400; i++) {
        e.step += 1 / 60;
        final r = Creature.rock(e), l = Sim.lift(e);
        expect((r - rock).abs(), lessThan(hop ? 0.035 : 0.02), reason: '${d.id} turns at ${e.step}');
        expect((l - lift).abs(), lessThan(hop ? d.leap * 0.08 : 2), reason: '${d.id} rises at ${e.step}');
        expect((Creature.press(e) - press).abs(), lessThan(0.03), reason: '${d.id} is pressed at ${e.step}');
        press = Creature.press(e);
        rock = r;
        lift = l;
      }
    }
  });

  test('a foot of an enemy stands still on the sand while his body goes on', () {
    for (final d in enemies.values) {
      final rig = Rig.of(d);
      if (rig == null || d.motion == Motion.hop) continue;
      for (final back in [false, true]) {
        final v = d.speed * enemySpeedScale - groundRun(back), walk = Walk(rig..ground = groundRun(back), 0, 0.37);
        expect(v, greaterThan(0), reason: '${d.id} would walk backwards');
        for (var t = 0.0; t < 2; t += 1 / 60) {
          walk.go(v / 60, 1 / 60, t, 0.37);
        }
        for (var i = 0; i < 240; i++) {
          final before = [for (var k = 0; k < rig.legs.length; k++) walk.foot(k)];
          walk.go(v / 60, 1 / 60, 2 + (i + 1) / 60, 0.37);
          var stands = 0;
          for (var k = 0; k < rig.legs.length; k++) {
            final now = walk.foot(k), was = before[k];
            if (now.$2 != 0 || was.$2 != 0) continue;
            stands++;
            expect(now.$1 - was.$1, closeTo(v / 60, 0.03), reason: '${d.id} slides on leg $k');
          }
          if (d.motion == Motion.walk || d.motion == Motion.stomp) expect(stands, greaterThan(0), reason: '${d.id} floats');
        }
      }
    }
  });

  test('whoever is held in a net stands on all his feet', () {
    final d = enemies['marine']!, walk = Walk(Rig.of(d)!, 0, 0.2);
    for (var i = 0; i < 60; i++) {
      walk.go(28 / 60, 1 / 60, i / 60, 0.2);
    }
    for (var i = 0; i < 90; i++) {
      walk.go(0, 1 / 60, 1 + i / 400, 0.2);
    }
    for (final i in [0, 1]) {
      final (x, up, _) = walk.foot(i);
      expect(x.abs() + up, lessThan(0.4));
    }
  });

  // a galloper has moments with no foot on the ground. While the dog holds him he stands and braces himself
  test('a galloper whom the dog holds stands on his feet, and none of them slides or jumps', () {
    for (final d in enemies.values) {
      final rig = Rig.of(d);
      if (rig == null || d.motion != Motion.bound && d.motion != Motion.hop) continue;
      for (final back in [false, true]) {
        // he stays where he is, and the ground goes by under him
        final v = d.speed * enemySpeedScale - groundRun(back), under = groundRun(back).abs() / 60, walk = Walk(rig..ground = groundRun(back), 0, 0.37);
        for (var t = 0.0; t < 1.3; t += 1 / 60) {
          walk.go(v / 60, 1 / 60, t, 0.37);
        }
        for (var i = 0; i < 180; i++) {
          final before = [for (var k = 0; k < rig.legs.length; k++) walk.foot(k)];
          walk.go(under, 1 / 60, 1.3, 0.37, held: true);
          var stands = 0;
          for (var k = 0; k < rig.legs.length; k++) {
            final now = walk.foot(k), was = before[k];
            expect((now.$1 - was.$1).abs() + (now.$2 - was.$2).abs(), lessThan(0.12 * d.h + 2), reason: '${d.id}: leg $k jumps');
            if (i < 60) continue;
            if (now.$2 < 0.01) stands++;
            if (now.$2 == 0 && was.$2 == 0) expect(now.$1 - was.$1, closeTo(under, 0.06), reason: '${d.id} slides on leg $k');
          }
          if (i >= 60) expect(stands, greaterThanOrEqualTo(rig.legs.length ~/ 2), reason: '${d.id} floats');
        }
      }
    }
  });

  test('everybody has a fall, and all of it is over before the sand covers him', () async {
    for (final d in enemies.values) {
      for (final head in [false, true]) {
        final fall = Fall(d, head: head, seed: 0.4, high: d.flies ? 90 : 0), body = d.id == 'golem' ? Golem(d, art[d.art], art['fx_boulder'], (40, 40)) : Creature(d, art[d.art]);
        for (final (at, _) in fall.knocks) {
          expect(at, inInclusiveRange(0, fall.time), reason: d.id);
        }
        final rec = PictureRecorder(), c = Canvas(rec);
        for (var t = 0.0; t < 2.4; t += 0.2) {
          fall.paint(c, body, t, up: math.max(0, fall.high - 200 * t), slope: 0.1);
        }
        rec.endRecording().dispose();
      }
    }
  });

  test('a warning before a charge comes and goes smoothly', () {
    final e = Enemy(enemies['ibex']!, 500, 0, 9, 9, 1, 0.37)..rush = chargeWarn + chargeRun;
    var press = 0.0, most = 0.0;
    while (e.rush > 0) {
      final now = Creature.press(e);
      expect((now - press).abs(), lessThan(0.03), reason: 'at ${e.rush}');
      most = math.max(most, press = now);
      e.rush -= 1 / 60;
    }
    expect(most, greaterThan(0.06));
    expect(press, 0);
  });

  test('a sling turns without a jump and lets the stone go where its flight begins', () {
    final d = enemies['slinger']!;
    for (final seed in [0.0, 0.3, 0.71]) {
      for (final dt in [1 / 120, 1 / 60, 1 / 30]) {
        final e = Enemy(d, 600, 0, 9, 9, 1, seed)..act = slingWind + 0.9, s = Sling(seed);
        var at = s.at(d), thrown = 0;
        for (var t = 0.0; t < 9; t += dt) {
          e.act -= dt;
          final throws = e.act <= 0;
          if (throws) e.act = slingEvery;
          s.move(e, dt);
          final now = s.at(d);
          // on its fastest round it goes a quarter of the way in 1/20 s
          expect((now - at).distance, lessThan(4 + 900 * dt), reason: '$seed $dt $t');
          at = now;
          if (!throws) continue;
          thrown++;
          expect(at.dx, closeTo(-0.1 * d.w, 0.01));
          expect(at.dy, closeTo(-0.95 * d.h, 0.01));
          expect(s.near, isTrue);
          expect(Sling.loaded(e), 0, reason: 'the stone is in the air now');
        }
        expect(thrown, 2);
      }
    }
    // it hangs in his sling, and never in front of his face
    expect(stoneW / 2, lessThan(stoneR), reason: 'what looks like a hit is one');
    for (var a = 0.0; a < 2 * math.pi; a += 0.1) {
      final p = (Sling(0)..spin = a).at(d);
      expect((p - Offset((d.head.$1 - 0.5) * d.w, (d.head.$2 - 1) * d.h)).distance, greaterThan(d.headR + stoneW / 2 - 2));
    }
  });

  test('armour that breaks has a second picture that lies exactly over the first', () {
    for (final id in ['beetle', 'eagle', 'smith']) {
      expect(enemies[id]!.shield, greaterThan(0));
      expect(spriteSize['en_${id}_broken'], spriteSize['en_$id'], reason: id);
    }
  });

  test('springs come back to rest, also on slow phones', () {
    for (final dt in [1 / 120, 1 / 60, 1 / 20]) {
      final s = Spring(760, 17)..push(3.4);
      var most = 0.0;
      for (var t = 0.0; t < 1.2; t += dt) {
        s.move(dt);
        most = math.max(most, s.at.abs());
      }
      expect(most, inExclusiveRange(0.02, 0.13));
      expect(s.at.abs(), lessThan(0.002));
    }
  });
}
