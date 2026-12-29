import 'dart:math' as math;
import 'dart:typed_data';

import '../core/balance.dart';
import 'legs.g.dart';
import 'shapes.dart';

/// One leg in a painting, in hundredths of its width and height: hip, knee and
/// ankle, and the lowest point of the foot. [cut] says where along the thigh it
/// leaves the body (0 hip, 1 knee): above it is belly or coat. [r] is the widest
/// half of the leg, in hundredths of the height. [flat] turns a foot that is
/// painted in the air until its sole lies on the ground: above 0 for a heel that
/// is up, below 0 for toes that are up. [front]: the knee bends forward, as on a
/// man and on the front legs of an animal. [near]: drawn in front of the body.
/// [lies]: the long foot of an insect, which keeps the angle of the painting.
class Leg {
  const Leg(this.hx, this.hy, this.kx, this.ky, this.ax, this.ay, this.low, {this.cut = 0.3, this.r = 7, this.flat = 0, this.front = true, this.sole = 98.5, this.near = false, this.lies = false});

  final double hx, hy, kx, ky, ax, ay, low, cut, r, flat, sole;
  final bool front, near, lies;
}

/// Where the legs of every walking enemy are. Order: two legs front, back; four
/// legs far front, near front, far hind, near hind; insects from the front.
/// A new painting needs new numbers: `tool/walk.dart` shows them on the picture.
const Map<String, List<Leg>> legsOf = {
  // ---- men and stone men ----
  'corsair': [Leg(60, 52, 79, 76, 91, 85, 96, cut: 0.35, r: 11, flat: 0.75), Leg(47, 52, 34, 71, 29, 90, 99, cut: 0.35, r: 11, near: true)],
  'marine': [Leg(57, 62, 72, 78, 84, 89, 97, cut: 0.85, r: 7, flat: 0.2), Leg(40, 60, 34, 76, 24, 91, 99, cut: 0.7, r: 7, flat: -0.2)],
  'brute': [Leg(62, 68, 75, 80, 86, 91, 98.5, cut: 0.85, r: 8), Leg(38, 68, 30, 80, 21, 90, 99, cut: 0.85, r: 8, flat: -0.35)],
  'captain': [Leg(62, 64, 73, 78, 77, 91, 99, cut: 0.95, r: 8), Leg(42, 62, 35, 78, 34, 90, 97, cut: 0.75, r: 8)],
  'chief': [Leg(62, 72, 75, 82, 79, 91, 99, cut: 1.05, r: 8), Leg(34, 72, 21, 82, 17, 91, 99, cut: 1.05, r: 8)],
  'raider': [Leg(58, 60, 74, 71, 84, 69, 83, cut: 0.95, r: 7, flat: 1.1), Leg(42, 58, 34, 75, 28, 90, 99, cut: 0.6, r: 9, flat: -0.15)],
  'slinger': [Leg(58, 70, 74, 82, 87, 90, 98.5, cut: 0.85, r: 7), Leg(40, 66, 30, 82, 24, 91, 99, cut: 0.4, r: 8, flat: -0.3)],
  'bearer': [Leg(47, 72, 58, 83, 67, 91, 98, cut: 1.05, r: 5.5), Leg(35, 66, 27, 82, 19, 91, 99, cut: 0.75, r: 6, flat: -0.4)],
  'smith': [Leg(66, 74, 77, 84, 86, 91, 98, cut: 0.85, r: 8), Leg(42, 74, 34, 83, 25, 91, 99, cut: 0.8, r: 8, flat: -0.35)],
  'fixer': [Leg(60, 66, 76, 80, 88, 90, 99, cut: 0.85, r: 6), Leg(44, 62, 30, 80, 23, 90, 99, cut: 0.75, r: 8, flat: -0.3)],
  'sentinel': [Leg(60, 70, 79, 82, 90, 91, 98.5, cut: 1.0, r: 6), Leg(42, 70, 31, 82, 25, 91, 99, cut: 0.95, r: 6, flat: -0.3)],
  'basalt': [Leg(62, 61, 76, 77, 72, 89, 98, cut: 0.1, r: 13), Leg(52, 56, 37, 73, 28, 85, 98, cut: 0.1, r: 14, flat: -0.5, near: true)],
  'volcano': [Leg(65, 68, 74, 79, 79, 90, 99, cut: 0.4, r: 15), Leg(34, 68, 25, 79, 19, 90, 99, cut: 0.4, r: 15)],
  // ---- on four legs ----
  // the hunter's dog, turned round like everybody else
  'hound': [
    Leg(29.5, 58, 24.8, 78, 19.8, 90, 96.5, cut: 0.35, r: 8), Leg(39, 57, 34.8, 78, 30.6, 90, 98, cut: 0.42, r: 9, near: true), //
    Leg(56.5, 60, 63, 79, 55.5, 90.5, 96.5, cut: 0.2, r: 9, front: false), Leg(67, 56, 79.3, 76, 81.8, 90, 98, cut: 0.6, r: 9, front: false, near: true),
  ],
  'hyena': [
    Leg(34, 56, 26, 74, 19, 89, 97, cut: 0.2), Leg(49, 56, 40, 78, 46, 88, 94, cut: 0.2, flat: 0.2, near: true), //
    Leg(64, 60, 66, 78, 59, 90, 97.5, cut: 0.15, front: false), Leg(76, 50, 87, 72, 92, 86, 96, cut: 0.5, r: 9, flat: 0.4, front: false, near: true),
  ],
  'ibex': [
    Leg(38, 62, 34, 76, 29, 91, 98, cut: 0.4, r: 6), Leg(51, 58, 46, 78, 55, 90, 96, cut: 0.45, flat: 0.9, near: true), //
    Leg(72, 62, 76, 74, 69, 90, 96, cut: 0.2, r: 6, front: false), Leg(84, 54, 92, 72, 95, 89, 98, cut: 0.6, r: 8, front: false, near: true),
  ],
  'jackal': [
    Leg(38, 60, 29, 77, 20, 92, 97.5, cut: 0.3, r: 6), Leg(35, 57, 20, 67, 11, 78, 84, cut: 0.35, near: true), //
    Leg(60, 52, 66, 65, 71, 76, 84, cut: 0.1, front: false, flat: 0.5), Leg(73, 45, 82, 61, 87, 78, 87, cut: 0.5, r: 9, front: false, flat: 0.5, near: true),
  ],
  'wolf': [
    Leg(28, 56, 18, 70, 21, 82, 88, cut: 0.3, r: 6), Leg(40, 57, 27, 74, 17, 91, 98, cut: 0.3, near: true), //
    Leg(59, 56, 64, 71, 55, 88, 95, cut: 0.2, front: false), Leg(74, 47, 83, 63, 89, 81, 88.5, cut: 0.55, r: 9, front: false, flat: 0.5, near: true),
  ],
  'bear': [
    Leg(34, 62, 25, 76, 17, 90, 98, cut: 0.2, r: 11), Leg(50, 58, 45, 76, 38, 87, 94, cut: 0.2, r: 14, near: true), //
    Leg(66, 70, 62, 81, 55, 91, 98, cut: 0.1, r: 11, front: false), Leg(86, 58, 94, 78, 91, 90, 97, cut: 0.4, r: 14, front: false, near: true),
  ],
  'baboon': [
    Leg(28, 55, 15, 62, 7, 70, 76, cut: 0.3, r: 8), Leg(38, 60, 20, 75, 9, 86, 93, cut: 0.2, r: 9, near: true), //
    Leg(70, 64, 82, 82, 86, 92, 98, cut: 0.25, r: 8, front: false, flat: 0.5), Leg(78, 54, 89, 66, 95, 82, 88, cut: 0.4, r: 10, front: false, flat: 0.6, near: true),
  ],
  'dhabb': [
    Leg(25, 56, 19, 66, 14, 79, 88, cut: 0.3, r: 10, sole: 91), Leg(35, 48, 37, 71, 31, 87, 97, cut: 0.4, r: 13, near: true), //
    Leg(52, 62, 51, 73, 45, 78, 84, cut: 0.2, r: 8, front: false, sole: 88), Leg(61, 46, 57, 70, 65, 85, 97, cut: 0.45, r: 13, front: false, near: true),
  ],
  'mongoose': [
    Leg(25, 52, 17, 63, 10, 70, 78, cut: 0.2, r: 9), Leg(29, 53, 22, 75, 16, 89, 97, cut: 0.2, r: 10, near: true), //
    Leg(50, 56, 55, 68, 61, 73, 79, cut: 0.2, r: 9, front: false, flat: 0.4), Leg(63, 44, 68, 64, 73, 83, 94, cut: 0.6, r: 12, front: false, flat: 0.5, near: true),
  ],
  'caracal': [
    Leg(26, 62, 14, 73, 6, 80, 87, cut: 0.25, r: 7), Leg(40, 67, 25, 80, 13, 88, 94, cut: 0.1, r: 9, near: true), //
    Leg(66, 66, 80, 80, 87, 89, 95, cut: 0.05, r: 8, front: false, flat: 0.5), Leg(76, 54, 87, 72, 95, 91, 99, cut: 0.45, r: 12, front: false, flat: 0.6, near: true),
  ],
  'bull': [
    Leg(37, 70, 32, 80, 41, 84, 89, cut: 0.45, r: 6, flat: 0.5), Leg(42, 60, 30, 73, 22, 89, 98, cut: 0.4, r: 8, near: true), //
    Leg(68, 64, 68, 77, 60, 89, 95, cut: 0.2, front: false), Leg(79, 50, 89, 73, 90, 89, 98, cut: 0.6, r: 9, front: false, near: true),
  ],
  'king_leopard': [
    Leg(25, 60, 14, 73, 8, 85, 93, cut: 0.35, r: 8, sole: 94), Leg(44, 58, 33, 79, 25, 90, 98.5, cut: 0.2, r: 11, near: true), //
    Leg(65, 62, 69, 76, 62, 86, 92, cut: 0.5, r: 8, front: false, sole: 94), Leg(78, 54, 90, 72, 94, 86, 94, cut: 0.4, r: 11, front: false, sole: 95, near: true),
  ],
  'porcupine': [
    Leg(23, 74, 20, 84, 17, 91, 96, cut: 0.4, r: 7), Leg(39, 74, 37, 86, 34, 93, 98.5, cut: 0.5, r: 9, near: true), //
    Leg(57, 78, 58, 87, 54, 92, 96, cut: 0.3, r: 7, front: false), Leg(74, 72, 77, 85, 74, 93, 98.5, cut: 0.6, r: 11, front: false, near: true),
  ],
  'oryx': [
    Leg(41, 68, 36, 80, 48, 86, 91, cut: 0.25, r: 5, flat: 0.8), Leg(38, 62, 25, 74, 20, 91, 98.5, cut: 0.4, r: 6, near: true), //
    Leg(66, 64, 68, 78, 59, 92, 98, cut: 0.2, r: 6, front: false), Leg(79, 59, 89, 75, 92, 91, 99, cut: 0.6, r: 7, front: false, near: true),
  ],
  'fennec': [
    Leg(31, 66, 26, 76, 14, 80, 87, cut: 0.3, r: 6), Leg(36, 63, 35, 81, 23, 90, 98, cut: 0.2, r: 7, near: true), //
    Leg(63, 72, 66, 80, 71, 88, 92, cut: 0.2, r: 6, front: false, flat: 0.4), Leg(60, 58, 69, 71, 79, 87, 94, cut: 0.3, r: 9, front: false, flat: 0.5, near: true),
  ],
  'gazelle': [
    Leg(28, 60, 12, 62, 3, 78, 87, cut: 0.4, r: 4), Leg(34, 65, 17, 67, 6, 80, 87, cut: 0.2, r: 4.5, near: true), //
    Leg(62, 68, 73, 77, 84, 89, 96, cut: 0.5, r: 5, front: false, flat: 0.5), Leg(68, 59, 82, 74, 93, 92, 99, cut: 0.05, r: 11, front: false, flat: 0.6, near: true),
  ],
  'king_dhabb': [
    Leg(18, 56, 17, 74, 12, 86, 92, cut: 0.4, r: 11, sole: 95), Leg(43, 58, 47, 78, 43, 89, 98.5, cut: 0.3, r: 14, near: true), //
    Leg(38, 74, 34, 80, 31, 82, 86, cut: 0.6, r: 5, front: false, sole: 90), Leg(78, 58, 84, 77, 85, 86, 91.5, cut: 0.4, r: 13, front: false, sole: 95, near: true),
  ],
  'lion': [
    Leg(25, 66, 17, 82, 12, 91, 98, cut: 0.4, r: 7), Leg(53, 60, 49, 75, 40, 89, 98.5, cut: 0.7, r: 8, near: true), //
    Leg(66, 68, 70, 79, 61, 90, 97, cut: 0.4, r: 7, front: false), Leg(82, 58, 92, 74, 94, 90, 98, cut: 0.6, r: 8, front: false, near: true),
  ],
  'camel': [
    Leg(45, 58, 48, 73, 52, 89, 97, cut: 0.2, r: 5), Leg(41, 50, 30, 72, 24, 88, 98, cut: 0.35, r: 6, near: true), //
    Leg(74, 60, 77, 76, 68, 89, 98, cut: 0.2, r: 6, front: false), Leg(85, 54, 92, 70, 95, 89, 98, cut: 0.6, r: 6, front: false, near: true),
  ],
  'rider': [
    Leg(45, 60, 49, 76, 52, 91, 99, cut: 0.35, r: 4.5), Leg(43, 58, 27, 74, 17, 90, 99, cut: 0.25, r: 5.5, near: true), //
    Leg(70, 64, 73, 77, 62, 91, 99, cut: 0.4, r: 5, front: false), Leg(81, 60, 89, 77, 95, 91, 99, cut: 0.35, r: 5.5, front: false, near: true),
  ],
  // ---- insects, a crab and a jumping mouse ----
  'jerboa': [Leg(40, 52, 49, 68, 31, 90, 99, cut: 0.5, r: 8, front: false, flat: 0.35, near: true)],
  'locust': [
    Leg(26, 58, 14, 62, 4, 71, 74, cut: 0.3, r: 5), Leg(31, 62, 20, 72, 10, 81, 84, cut: 0.2, r: 5, near: true), Leg(38, 62, 41, 70, 43, 76, 79, cut: 0.3, r: 4, front: false, near: true), //
    Leg(47, 65, 67, 50, 77, 81, 97, cut: 0.2, r: 6, front: false, flat: 1.07, lies: true, near: true),
  ],
  'crab': [
    Leg(77, 40, 88, 40, 97, 62, 68, cut: 0.2, r: 4, front: false), Leg(74, 45, 84, 52, 95, 78, 84, cut: 0.2, r: 4.5, front: false, near: true), //
    Leg(68, 50, 80, 60, 89, 91, 98, cut: 0.2, r: 5, front: false, near: true), Leg(58, 53, 70, 62, 76, 90, 97, cut: 0.2, r: 5, front: false, near: true),
  ],
  'scorpion': [
    Leg(38, 62, 30, 66, 25, 76, 78, cut: 0.4, r: 3, sole: 82), Leg(56, 68, 63, 71, 58, 93, 98, cut: 0.4, r: 4, front: false, near: true), //
    Leg(66, 66, 75, 66, 80, 90, 94, cut: 0.3, r: 4, front: false, near: true), Leg(74, 58, 84, 61, 96, 82, 84, cut: 0.4, r: 4, front: false, sole: 88, near: true),
  ],
  'beetle': [
    Leg(28, 56, 20, 68, 11, 86, 90, cut: 0.3, r: 4, sole: 93), Leg(41, 51, 34, 70, 26, 94, 98, cut: 0.3, r: 5, near: true), //
    Leg(57, 55, 65, 72, 73, 93, 97, cut: 0.3, r: 5, front: false, near: true), Leg(71, 51, 84, 61, 97, 84, 89, cut: 0.2, r: 5, front: false, sole: 93, near: true),
  ],
};

/// Under this height (in hundredths of the painting) there is nothing but legs.
/// Without a number it is 88.
const Map<String, double> bareOf = {'hound': 81, 'dhabb': 100, 'scorpion': 100, 'jerboa': 100, 'chief': 100, 'volcano': 100, 'sentinel': 91, 'mongoose': 78, 'jackal': 80, 'gazelle': 82, 'baboon': 84, 'caracal': 86};

/// Loose threads that would hang under a coat when the leg is gone, in
/// hundredths: left, top, right, bottom.
const Map<String, List<double>> trimsOf = {
  'jackal': [74, 63, 93, 82], 'basalt': [31, 50, 37, 58],
  'smith': [82, 75.5, 92, 84], 'fixer': [62, 80.5, 69, 86], 'chief': [63.5, 86, 72, 91.5], 'bearer': [14, 79.5, 19, 84.5], //
  'captain': [61, 81.5, 67, 88], 'sentinel': [36, 85.8, 43, 89], 'brute': [35, 82.5, 43, 89],
};

/// How somebody moves his legs. One round is [cycle] seconds at his usual pace.
class Gait {
  const Gait(this.cycle, this.duty, this.at, {this.lift = 0.16, this.more = 0, this.off = 0, this.reach = 1});

  /// [duty]: which part of a round a foot stands on the ground. [at]: when each
  /// leg puts its foot down. [lift]: how high it comes up, as a part of the leg.
  /// [more]: how far the leg swings on past its step, as in a gallop.
  final double cycle, duty, lift, more, off, reach;
  final List<double> at;

  /// The time of the rules in rounds, so that feet land when the body is low.
  double phase(double step, double seed) => step / cycle + seed * off;

  static const _two = [0.5, 0.0], _four = [0.75, 0.25, 0.5, 0.0], _trot = [0.0, 0.5, 0.5, 0.0], _six = [0.0, 0.5, 0.0, 0.5, 0.0];

  static Gait of(EnemyDef d) => switch (d.motion) {
        Motion.walk => const Gait(1, 0.58, _two, lift: 0.2, off: 0.5),
        Motion.run => const Gait(0.8, 0.46, _two, lift: 0.36, more: 0.12, off: 0.5),
        Motion.stomp => d.isBoss ? const Gait(1.9, 0.62, _two, lift: 0.24) : const Gait(1.24, 0.6, _two, lift: 0.24),
        Motion.trot => _heavy.contains(d.pic ?? d.id) ? const Gait(0.84, 0.62, _four, lift: 0.2, off: 0.5) : const Gait(0.84, 0.5, _trot, lift: 0.26, more: 0.06, off: 0.5),
        // hind legs push off, front legs reach out and land first
        Motion.bound => const Gait(0.62, 0.26, [0.84, 0.90, 0.95, 0.01], lift: 0.3, more: 0.52, off: 1),
        Motion.hop => const Gait(hopEvery, hopRest, _none, lift: 0.3, more: 0.55, off: 1, reach: 0.9),
        _ => const Gait(0.42, 0.55, _six, lift: 0.3, off: 1),
      };

  static const _none = [0.0, 0.0, 0.0, 0.0, 0.0], _heavy = {'bear', 'bull', 'camel', 'rider', 'lion', 'king_leopard', 'king_dhabb', 'porcupine', 'dhabb'};
}

/// Where a foot is: beside its resting place, over the ground, and how it is
/// turned (below 0 the heel is up).
typedef Foot = (double x, double up, double turn);

/// The skeleton of one painting. It says for every point of the picture which
/// bone it hangs on, and bends the legs so that a foot is where it has to be.
class Rig {
  Rig(this.def, this.legs, [this._own])
      : _bone = Float64List(legs.length * 7) {
    final w = def.w, h = def.h, reach = Gait.of(def).reach;
    for (final l in legs) {
      final hip = _at(l.hx, l.hy), knee = _at(l.kx, l.ky), foot = _at(l.ax, l.ay);
      hips.add(hip);
      knees.add(knee);
      ankles.add(foot);
      thigh.add(_far(hip, knee));
      shin.add(_far(knee, foot));
      drop.add((l.low - l.ay) / 100 * h);
      // from the ankle to the sole, as it is painted
      final long = l.lies ? drop.last / math.cos(l.flat) : drop.last;
      toes.add((foot.$1 + math.sin(l.flat) * long, foot.$2 + math.cos(l.flat) * long));
      floor.add((l.sole / 100 - 1) * h);
    }
    // a man's legs swing under his middle, an animal's under each hip
    final middle = [for (final p in hips) p.$1].reduce((a, b) => a + b) / hips.length;
    for (var i = 0; i < legs.length; i++) {
      rest.add(legs.length == 2 ? middle + (i == 0 ? 0.03 : -0.03) * w : (_insect ? ankles[i].$1 : hips[i].$1 + (legs[i].front ? -0.02 : 0.03) * w));
      final high = floor[i] - drop[i] - hips[i].$2, long = (thigh[i] + shin[i]) * 0.985;
      span.add(_insect ? 0.12 * w : 2 * math.sqrt(math.max(16.0, long * long - high * high)) * reach);
    }
  }

  /// The same legs, but he only takes small steps: a galloper or a jumper whom somebody holds.
  Rig get calm => Rig(EnemyDef(def.id, def.rank, _insect ? Motion.skitter : Motion.trot, hp: 1, speed: def.speed, gold: 0, head: def.head, headR: def.headR, box: def.box, pic: def.pic, scale: def.scale), legs, _insect ? null : _braced)..ground = ground;
  static const _braced = Gait(0.9, 0.66, [0.0, 0.5, 0.5, 0.0], lift: 0.14);

  static Rig? of(EnemyDef d) {
    final legs = legsOf[d.pic ?? d.id];
    return legs == null ? null : Rig(d, legs);
  }

  final EnemyDef def;
  final List<Leg> legs;

  /// Another way to go than the usual one of his kind.
  final Gait? _own;

  /// A galloper with short legs touches the ground for a shorter moment, or his
  /// feet would slide.
  Gait get gait => _own ?? (_gait ??= _fit());
  Gait? _gait;

  /// How fast the ground comes toward the hero, and so goes along with everybody else ([Sim.fullSpeed]).
  double get ground => _ground;
  double _ground = walkSpeed * groundPace;
  set ground(double v) {
    if (v == _ground) return;
    _ground = v;
    _gait = null;
  }

  Gait _fit() {
    final g = Gait.of(def), v = def.speed * enemySpeedScale - ground;
    return def.motion == Motion.bound && v * g.duty * g.cycle > most ? Gait(g.cycle, most / (v * g.cycle) * 0.98, g.at, lift: g.lift, more: g.more, off: g.off, reach: g.reach) : g;
  }

  /// In units of the game, from the middle of his feet: y points down.
  final List<(double, double)> hips = [], knees = [], ankles = [], toes = [];

  /// Lengths of the bones, from ankle to sole, where the ground is for this leg,
  /// where the foot stands at rest, and the longest step it can take.
  final List<double> thigh = [], shin = [], drop = [], floor = [], rest = [], span = [];
  final Float64List _bone;

  bool get _insect => def.motion == Motion.skitter && legs.any((l) => l.r < 6) || def.pic == 'crab' || def.id == 'crab' || def.id == 'locust';

  (double, double) _at(double x, double y) => ((x / 100 - 0.5) * def.w, (y / 100 - 1) * def.h);
  static double _far((double, double) a, (double, double) b) => math.sqrt(math.pow(a.$1 - b.$1, 2) + math.pow(a.$2 - b.$2, 2));

  /// The longest step all of his legs can take.
  late final double most = span.reduce(math.min);

  /// How fast he must move his legs (rounds a second) to keep up with the ground
  /// at [speed], when his usual pace is not enough.
  double pace(double speed) => speed * gait.duty / most;

  /// One foot at [phase]. [step] is how far the ground moves while it stands.
  Foot foot(int i, double phase, double step) {
    final duty = gait.duty, long = thigh[i] + shin[i];
    var q = phase - gait.at[i % gait.at.length];
    q -= q.floorToDouble();
    if (q < duty) return (step * (q / duty - 0.5), 0, 0);
    final s = (q - duty) / (1 - duty), swing = math.sin(math.pi * s);
    final over = gait.more * long * math.sin(2 * math.pi * s);
    return (step * (0.5 - smooth(s)) + over, gait.lift * long * math.pow(swing, 0.8), -0.75 * swing * (1 - s) + 0.3 * swing * s);
  }

  // ---- a leg is a ribbon along its bones ----

  /// The places along a leg where the ribbon has a row of points: 0 hip, 1 knee,
  /// 2 ankle, 3 sole.
  static const rows = [0.0, 0.2, 0.4, 0.6, 0.78, 0.9, 1.0, 1.1, 1.22, 1.45, 1.7, 1.86, 2.0, 2.2, 2.45, 2.7, 3.06];

  /// Half widths of leg [i] at row [j], to the front and to the back.
  (double, double) wide(int i, int j) {
    final all = legEdges[def.pic ?? def.id]?[i];
    if (all == null) return (legs[i].r / 100 * def.h, legs[i].r / 100 * def.h);
    return (all[j * 2] / 10 / 100 * def.w, all[j * 2 + 1] / 10 / 100 * def.w);
  }

  /// The direction of the bones at [s], in the painting.
  double _along(int i, double s) {
    final h = hips[i], k = knees[i], a = ankles[i];
    final a1 = math.atan2(k.$2 - h.$2, k.$1 - h.$1), a2 = _near(math.atan2(a.$2 - k.$2, a.$1 - k.$1), a1), a3 = _near(math.pi / 2 - legs[i].flat, a2);
    return _mix(s, a1, a2, a3);
  }

  static double _near(double a, double to) => a - 2 * math.pi * ((a - to) / (2 * math.pi)).roundToDouble();
  static double _mix(double s, double a, double b, double c) => a + (b - a) * smooth((s - 0.7) / 0.6) + (c - b) * smooth((s - 1.8) / 0.3);

  (double, double) _point((double, double) h, (double, double) k, (double, double) a, (double, double) toe, double s) {
    final (p, q, t) = s < 1 ? (h, k, s) : (s < 2 ? (k, a, s - 1) : (a, toe, s - 2));
    return (p.$1 + (q.$1 - p.$1) * t, p.$2 + (q.$2 - p.$2) * t);
  }

  /// The three points of row [j] in the painting: front edge, middle, back edge.
  List<(double, double)> still(int i, int j) {
    final s = rows[j], a = _along(i, s);
    final (x, y) = _point(hips[i], knees[i], ankles[i], toes[i], s);
    final (f, b) = wide(i, j);
    final nx = -math.sin(a), ny = math.cos(a);
    return [(x + f * nx, y + f * ny), (x, y), (x - b * nx, y - b * ny)];
  }

  /// How far row [j] follows the bones. The legs of an animal turn as a whole
  /// round shoulder and hip; the trousers of a man stay under his coat.
  double follow(int i, int j) => legs.length == 4 && !_insect ? smooth((rows[j] + 0.1) / 0.35) : smooth((rows[j] - legs[i].cut + 0.35) / 0.45);

  /// The same three points where the bones are now, written to [out].
  void ribbon(int i, Float32List out, int at) {
    final k = i * 7, turn = _bone[k], turn2 = _bone[k + 1], turn3 = _bone[k + 2];
    final knee = (_bone[k + 3], _bone[k + 4]), ankle = (_bone[k + 5], _bone[k + 6]), c = math.cos(turn3), n = math.sin(turn3);
    final tx = toes[i].$1 - ankles[i].$1, ty = toes[i].$2 - ankles[i].$2, toe = (ankle.$1 + tx * c - ty * n, ankle.$2 + tx * n + ty * c);
    var o = at;
    for (var j = 0; j < rows.length; j++) {
      final s = rows[j], rest = _still[i][j], f = follow(i, j);
      final (x, y) = _point(hips[i], knee, ankle, toe, s);
      final (w1, w2) = _wide[i][j];
      final a = _dirs[i][j] + _mix(s, turn, turn2, turn3), nx = -math.sin(a), ny = math.cos(a);
      out[o++] = rest[0].$1 + f * (x + w1 * nx - rest[0].$1);
      out[o++] = rest[0].$2 + f * (y + w1 * ny - rest[0].$2);
      out[o++] = rest[1].$1 + f * (x - rest[1].$1);
      out[o++] = rest[1].$2 + f * (y - rest[1].$2);
      out[o++] = rest[2].$1 + f * (x - w2 * nx - rest[2].$1);
      out[o++] = rest[2].$2 + f * (y - w2 * ny - rest[2].$2);
    }
  }

  late final List<List<List<(double, double)>>> _still = [for (var i = 0; i < legs.length; i++) [for (var j = 0; j < rows.length; j++) still(i, j)]];
  late final List<List<double>> _dirs = [for (var i = 0; i < legs.length; i++) [for (final s in rows) _along(i, s)]];
  late final List<List<(double, double)>> _wide = [for (var i = 0; i < legs.length; i++) [for (var j = 0; j < rows.length; j++) wide(i, j)]];

  /// The legs as they are painted.
  void stand() {
    for (var i = 0; i < legs.length; i++) {
      final k = i * 7;
      _bone.fillRange(k, k + 3, 0);
      _bone[k + 3] = knees[i].$1;
      _bone[k + 4] = knees[i].$2;
      _bone[k + 5] = ankles[i].$1;
      _bone[k + 6] = ankles[i].$2;
    }
  }

  /// Sets the bones. [feet] are measured from the ground under his middle, and
  /// ([turn],[wide],[tall]) is how his whole body is turned and pressed.
  void pose(List<Foot> feet, {double under = 0, double Function(double x)? rise, double turn = 0, double wide = 1, double tall = 1, double dropBy = 0}) {
    final ca = math.cos(-turn), sa = math.sin(-turn);
    for (var i = 0; i < legs.length; i++) {
      final (dx, up, tilt) = feet[i];
      final gx = rest[i] + dx, gy = floor[i] - drop[i] + under - up - (rise?.call(gx) ?? 0);
      // the same place, seen by a body that is turned and pressed
      final tx = (gx * ca - gy * sa) / wide, ty = (gx * sa + gy * ca) / tall;
      final hip = hips[i], a = thigh[i], b = shin[i];
      final vx = tx - hip.$1, vy = ty - hip.$2, raw = math.max(0.01, math.sqrt(vx * vx + vy * vy)), d = raw.clamp((a - b).abs() + 0.02 * (a + b), (a + b) * 0.995);
      final ux = vx / raw, uy = vy / raw, ex = hip.$1 + ux * d, ey = hip.$2 + uy * d;
      final along = (a * a - b * b + d * d) / (2 * d), out = math.sqrt(math.max(0, a * a - along * along)) * (legs[i].front ? 1 : -1);
      final kx = hip.$1 + ux * along - uy * out * 1.0, ky = hip.$2 + uy * along + ux * out;
      final t1 = math.atan2(ky - hip.$2, kx - hip.$1) - math.atan2(knees[i].$2 - hip.$2, knees[i].$1 - hip.$1);
      final t2 = math.atan2(ey - ky, ex - kx) - math.atan2(ankles[i].$2 - knees[i].$2, ankles[i].$1 - knees[i].$1);
      // the foot keeps its own angle on the ground, and hangs from the shin in the air
      final free = smooth(up / (0.12 * (a + b))), t3 = legs[i].lies ? 0.4 * tilt - turn : legs[i].flat * (1 - 0.6 * free) - tilt - turn, k = i * 7;
      _bone[k] = _near(t1, 0);
      _bone[k + 1] = _near(t2, _bone[k]);
      _bone[k + 2] = _near(t3, _bone[k + 1]);
      _bone[k + 3] = kx;
      _bone[k + 4] = ky;
      _bone[k + 5] = ex;
      _bone[k + 6] = ey;
    }
  }
}

/// Somebody on his way: his feet go over the ground exactly as far as he does.
/// Whoever stands still for a moment (a net, a warning) stands on all his feet.
class Walk {
  Walk(this.rig, double step, double seed) : phase = rig.gait.phase(step, seed);

  final Rig rig;

  /// The rounds he has made with his legs, how fast the ground goes by under him,
  /// and 0-1 how much he is walking.
  /// [rate]: his rounds in a second, as a part of the usual pace.
  double phase, speed = 0, amount = 1, rate = 1;
  double _step = 0;
  bool _new = true;

  /// 0-1: somebody holds him, and he braces himself with small steps instead of hanging in the middle of a leap ([Rig.calm]).
  double hold = 0;
  Walk? _calm;

  /// The legs that have just come down.
  final List<int> landed = [];

  EnemyDef get _def => rig.def;

  /// Jumpers and gallopers keep the beat of the rules. Everybody else takes the
  /// steps his own speed asks for.
  late final bool free = const {Motion.walk, Motion.run, Motion.trot, Motion.stomp, Motion.skitter}.contains(_def.motion);

  /// He came [far] units further over the ground in [dt] seconds. [step] and
  /// [seed] are the clock of the rules. [held]: he cannot go on.
  void go(double far, double dt, double step, double seed, {bool held = false}) {
    if (dt <= 0) return;
    if (!free) {
      hold = (hold + (held ? dt : -dt) / 0.18).clamp(0.0, 1.0);
      if (hold > 0) (_calm ??= Walk(rig.calm, 0, seed)).go(far, dt, step, seed);
    }
    final gait = rig.gait, now = math.max(0.0, far / dt), before = phase, rests = _def.motion != Motion.hop || (phase - phase.floorToDouble()) < gait.duty * 0.9;
    if (rests) speed = _new ? now : speed + (now - speed) * (1 - math.exp(-14 * dt));
    _new = false;
    amount += ((speed > 1.2 || _def.motion == Motion.hop ? 1 : 0) - amount) * (1 - math.exp(-9 * dt));
    if (free) {
      // who is slow takes shorter steps, and fewer of them
      final usual = rig.most / (gait.duty * gait.cycle), r = speed / usual;
      rate = r >= 1 ? r : math.max(0.34, math.pow(r, _def.motion == Motion.run ? 0.3 : 0.45).toDouble());
      phase += rate / gait.cycle * dt * (amount < 0.05 ? 0 : 1);
      _step = speed * gait.duty * gait.cycle / rate;
    } else {
      phase = gait.phase(step, seed);
      _step = math.min(rig.most, speed * gait.duty * gait.cycle);
    }
    landed.clear();
    if (amount < 0.5) return;
    for (var i = 0; i < rig.legs.length; i++) {
      final at = gait.at[i % gait.at.length];
      if ((phase - at).floor() > (before - at).floor()) landed.add(i);
    }
  }

  Foot foot(int i) {
    final (x, up, turn) = rig.foot(i, phase, _step);
    final h = smooth(hold), k = amount * (1 - h);
    if (hold <= 0) return (x * k, up * k, turn * k);
    final (cx, cy, ct) = _calm!.foot(i);
    return (x * k + cx * h, up * k + cy * h, turn * k + ct * h);
  }

  /// How high the steps carry his body: up over the standing foot, down when the
  /// next one lands. A runner is highest between two steps.
  double get bob {
    final (much, high) = switch (_def.motion) {
      Motion.run => (3.4, 0.5 + rig.gait.duty / 2),
      Motion.stomp => (_def.isBoss ? 4.0 : 3.0, rig.gait.duty / 2),
      Motion.trot => (rig.gait.duty > 0.6 ? 1.6 : 3.0, rig.gait.duty / 2 + 0.1),
      _ => (2.2, rig.gait.duty / 2),
    };
    return amount * much * (0.5 + 0.5 * math.cos(4 * math.pi * (phase - high)));
  }

  /// How his whole body rocks from one side to the other.
  double get rock => switch (_def.motion) {
        Motion.stomp => 0.03 * amount * math.sin(2 * math.pi * phase),
        Motion.run => -0.05 * amount + 0.02 * amount * math.sin(4 * math.pi * phase),
        Motion.walk => 0.016 * amount * math.sin(2 * math.pi * phase),
        Motion.trot => 0.012 * amount * math.sin(4 * math.pi * phase),
        _ => 0,
      };
}
