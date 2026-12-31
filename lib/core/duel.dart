import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'balance.dart';
import 'sim.dart';
import 'trainers.g.dart';

/// Raise this whenever a number or a rule changes that a duel uses. Runs from
/// another version would come out differently, so the game does not play them.
/// `test/duel_test.dart` fails when it was forgotten.
const int duelRules = 1;

/// One player's side of a duel: who he is and everything he did. The other
/// phone plays it again by the same rules, so points cannot be written in by hand.
class DuelRun {
  DuelRun({required this.seed, required this.name, this.hero = 0, this.outfit = 0, this.frame = 0, this.picks = const [], this.aims = const []});

  factory DuelRun.of(Sim s, {required String name, required int frame}) =>
      DuelRun(seed: s.seed, name: name, hero: s.loadout.hero, outfit: s.loadout.outfit, frame: frame, picks: [...s.picks], aims: [...s.aims]);

  final int seed, hero, outfit, frame;

  /// What it is worth. Played once, the first time somebody asks.
  late final Sim played = (Rival(this)..finish()).sim;
  int get points => played.points;
  final String name;
  final List<int> picks, aims;

  // ---- as a link ----

  static const _nameBytes = 40;

  /// Letters and numbers only, about 300 to 500 of them.
  String get code {
    final out = BytesBuilder(), text = utf8.encode(cleanName(name));
    out
      ..addByte(duelRules)
      ..add([seed >> 24 & 255, seed >> 16 & 255, seed >> 8 & 255, seed & 255])
      ..addByte(hero * 16 + outfit)
      ..addByte(frame)
      ..addByte(math.min(text.length, _nameBytes))
      ..add(text.take(_nameBytes).toList())
      ..addByte(picks.length)
      ..add(picks)
      ..add([aims.length >> 8, aims.length & 255]);
    // ten bits for each aim
    var held = 0, bits = 0;
    for (final a in aims) {
      held = held << 10 | a;
      bits += 10;
      while (bits >= 8) {
        bits -= 8;
        out.addByte(held >> bits & 255);
      }
      held &= (1 << bits) - 1;
    }
    if (bits > 0) out.addByte(held << (8 - bits) & 255);
    final b = out.toBytes(), sum = _sum(b);
    return base64Url.encode([...b, sum >> 8, sum & 255]).replaceAll('=', '');
  }

  /// Reads a code, or a link or a message with one in it. Null when there is
  /// none or it is broken, [OldDuel] when it comes from another version.
  static DuelRun? read(String text) {
    final m = RegExp(r'd=([A-Za-z0-9_-]{20,4000})').firstMatch(text), code = m?.group(1) ?? text.trim();
    final Uint8List b;
    try {
      b = base64Url.decode(code.padRight((code.length + 3) ~/ 4 * 4, '='));
    } on FormatException {
      return null;
    }
    if (b.length < 14) return null;
    final end = b.length - 2;
    if (_sum(Uint8List.sublistView(b, 0, end)) != (b[end] << 8 | b[end + 1])) return null;
    if (b[0] != duelRules) throw const OldDuel();
    try {
      var at = 8 + b[7];
      final name = utf8.decode(b.sublist(8, at), allowMalformed: true), picks = b.sublist(at + 1, at + 1 + b[at]);
      at += 1 + b[at];
      final n = b[at] << 8 | b[at + 1], aims = <int>[];
      at += 2;
      var held = 0, bits = 0;
      while (aims.length < n) {
        while (bits < 10) {
          held = held << 8 | b[at++];
          bits += 8;
        }
        bits -= 10;
        aims.add(held >> bits & 1023);
        held &= (1 << bits) - 1;
      }
      final hero = b[5] ~/ 16, outfit = b[5] % 16;
      if (at > end || hero >= heroes.length || outfit >= outfitPrices.length || picks.any((p) => p >= Power.values.length)) return null;
      return DuelRun(seed: b[1] << 24 | b[2] << 16 | b[3] << 8 | b[4], name: cleanName(name), hero: hero, outfit: outfit, frame: b[6] < frameNames.length ? b[6] : 0, picks: picks, aims: aims);
    } on RangeError {
      return null;
    }
  }

  static int _sum(Uint8List b) {
    var a = 1, c = 0;
    for (final x in b) {
      a = (a + x) % 251;
      c = (c + a) % 251;
    }
    return c << 8 | a;
  }
}

/// The code comes from an older or a newer game.
class OldDuel implements Exception {
  const OldDuel();
}

/// At most 12 letters, without line breaks or signs that turn the writing round.
String cleanName(String s) {
  final one = s.replaceAll(RegExp(r'[\u0000-\u001f\u007f\u200b-\u200f\u2028-\u202e\u2066-\u2069<>]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return String.fromCharCodes(one.runes.take(12)).trim();
}

/// The name of a list of friends that came from another phone.
String cleanGroup(String s) => String.fromCharCodes(s.replaceAll(RegExp(r'[\u0000-\u001f\u007f\u200b-\u200f\u2028-\u202e\u2066-\u2069<>]'), ' ').trim().runes.take(20)).trim();

/// The other player in a duel. He walks the same road at the same moment.
class Rival {
  Rival(this.run, {Lineup? lineup}) : live = lineup != null, sim = duelSim(run.seed, hero: run.hero, outfit: run.outfit, tape: run.aims, lineup: lineup);

  final DuelRun run;
  final Sim sim;
  int _pick = 0;

  /// He fell, or he stood until the end.
  bool get over => sim.phase == Phase.won || sim.phase == Phase.lost;

  /// He plays at this very moment: then he waits where it is not known yet what he chose.
  final bool live;
  bool get waits => live && sim.phase == Phase.choosing && _pick >= run.picks.length;

  /// One step of [duelStep]. His choices take no time.
  void step() {
    while (sim.phase == Phase.choosing) {
      if (waits) return;
      final n = _pick < run.picks.length ? run.picks[_pick++] : sim.offer.first.index;
      if (n == shuffled) {
        // whoever has no shuffle left and asks for one gets the first card, or this would never end
        sim.canShuffle() ? sim.shuffle() : sim.choose(sim.offer.first);
        continue;
      }
      final p = Power.values[n];
      sim.choose(sim.offer.contains(p) ? p : sim.offer.first);
    }
    if (over) return;
    if (live) sim.strikesAgain();
    sim.step(duelStep);
    sim.events.clear();
  }

  /// Plays the rest at once: for the result, when the player fell first.
  int finish() {
    while (!over) {
      step();
    }
    return sim.points;
  }
}

/// The strength of both players. The seed picks one of these, so a duel is not
/// always the same bow.
const _kits = [(0, 4, 4), (4, 4, 4), (1, 4, 3), (2, 4, 4), (5, 4, 4), (3, 4, 5), (6, 4, 4), (7, 3, 4)];
const int duelArms = 8;
int duelArm(int seed) => _kits[seed % _kits.length].$1;

/// A road on which everybody has this [arm] in a live duel. Null: whichever the road brings.
int seedWith(int road, int? arm) {
  final k = arm == null ? -1 : _kits.indexWhere((kit) => kit.$1 == arm);
  return k < 0 ? road : road - road % _kits.length + k;
}
int duelEra(int seed) => seed ~/ _kits.length % duelWorlds;

Sim duelSim(int seed, {required int hero, required int outfit, bool aimLine = true, List<int>? tape, Lineup? lineup}) {
  final (arm, weapon, rate) = _kits[seed % _kits.length];
  return Sim(era: eras[duelEra(seed)], seed: seed, duel: true, lineup: lineup, tape: tape, loadout: Loadout(weapon: weapon, rate: rate, arm: arm, hero: hero, outfit: outfit, aimLine: aimLine, fair: true));
}

/// The strength everybody has in this duel, with the hero of one of them.
Loadout duelKit(int seed, {required int hero, required int outfit}) {
  final (arm, weapon, rate) = _kits[seed % _kits.length];
  return Loadout(weapon: weapon, rate: rate, arm: arm, hero: hero, outfit: outfit, fair: true);
}

/// Ten trainers, from clumsy to sharp: computer players, and the game says so.
/// Each has his own road and always plays it the same way, so the player knows
/// the points to beat and can get better at it. `tool/trainers.dart` makes them.
const int trainers = 10;
final Map<(int, String), DuelRun> _trainers = {};
DuelRun trainerRun(int step, {String name = ''}) => _trainers.putIfAbsent((step, name), () {
  final r = DuelRun.read(trainerCodes[step - 1])!;
  return DuelRun(seed: r.seed, name: name, hero: r.hero, outfit: r.outfit, picks: r.picks, aims: r.aims);
});

/// The points he always gets: whoever gets more has beaten him.
int trainerScore(int step) => trainerPoints[step - 1];

/// What the first win over a trainer brings. Shown before the duel. One of them may bring a picture too ([trainerFace]).
int trainerGold(int step) => 40 + 20 * step;
int? trainerFrame(int step) => switch (step) { 5 => shemaghFrame, 10 => shalFrame, _ => null };

/// The trainer who brings this frame, or 0.
int trainerOfFrame(int f) => [for (var k = 1; k <= trainers; k++) if (trainerFrame(k) == f) k].firstOrNull ?? 0;

/// The frames around a profile. All are earned: two from trainers, the silk one
/// with the seventh gift in a row.
const frameNames = ['none', 'shemagh', 'silk', 'shal'];
const int shemaghFrame = 1, silkFrame = 2, shalFrame = 3;
