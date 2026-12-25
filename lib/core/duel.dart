import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'balance.dart';
import 'bot.dart';
import 'sim.dart';

/// Raise this whenever a number or a rule changes that a duel uses. Runs from
/// another version would come out differently, so the game does not play them.
/// `test/duel_test.dart` fails when it was forgotten.
const int duelRules = 1;

/// One player's side of a duel: who he is and everything he did. The other
/// phone plays it again by the same rules, so points cannot be written in by hand.
class DuelRun {
  const DuelRun({required this.seed, required this.name, this.hero = 0, this.outfit = 0, this.frame = 0, this.trainer = 0, this.picks = const [], this.aims = const []});

  factory DuelRun.of(Sim s, {required String name, required int frame}) =>
      DuelRun(seed: s.seed, name: name, hero: s.loadout.hero, outfit: s.loadout.outfit, frame: frame, picks: [...s.picks], aims: [...s.aims]);

  /// The trainer of a step, 1 to [trainers]. He is a computer player and the
  /// game says so.
  factory DuelRun.trainer(int step, {required int seed, required String name}) {
    final hero = step % heroes.length, outfit = step % outfitPrices.length, bot = Bot(trainerSkill(step), seed + step * 97);
    final s = duelSim(seed, hero: hero, outfit: outfit);
    while (s.phase != Phase.won && s.phase != Phase.lost) {
      bot.play(s, duelStep);
      s.step(duelStep);
      s.events.clear();
    }
    return DuelRun(seed: seed, name: name, hero: hero, outfit: outfit, trainer: step, picks: s.picks, aims: s.aims);
  }

  final int seed, hero, outfit, frame;

  /// 0 for a person.
  final int trainer;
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
      return DuelRun(seed: b[1] << 24 | b[2] << 16 | b[3] << 8 | b[4], name: cleanName(name), hero: hero, outfit: outfit, frame: b[6], picks: picks, aims: aims);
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

/// The other player in a duel. He walks the same road at the same moment.
class Rival {
  Rival(this.run) : sim = duelSim(run.seed, hero: run.hero, outfit: run.outfit, tape: run.aims);

  final DuelRun run;
  final Sim sim;
  int _pick = 0;

  /// He falls and stays where he is, or he stood until the end.
  bool get over => sim.phase == Phase.won || sim.phase == Phase.lost;

  /// One step of [duelStep]. His choices take no time.
  void step() {
    while (sim.phase == Phase.choosing) {
      final p = _pick < run.picks.length ? Power.values[run.picks[_pick++]] : sim.offer.first;
      sim.choose(sim.offer.contains(p) ? p : sim.offer.first);
    }
    if (over) return;
    sim.step(duelStep);
    sim.events.clear();
  }

  /// Plays the rest at once: for the result when the player fell first.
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
int duelArm(int seed) => _kits[seed % _kits.length].$1;
int duelEra(int seed) => seed ~/ _kits.length % eras.length;

Sim duelSim(int seed, {required int hero, required int outfit, bool aimLine = true, List<int>? tape}) {
  final (arm, weapon, rate) = _kits[seed % _kits.length];
  return Sim(era: eras[duelEra(seed)], seed: seed, duel: true, tape: tape, loadout: Loadout(weapon: weapon, rate: rate, arm: arm, hero: hero, outfit: outfit, aimLine: aimLine, fair: true));
}

/// Ten trainers, from clumsy to sharp.
const int trainers = 10;
double trainerSkill(int step) => 0.1 + 0.9 * (step - 1) / (trainers - 1);
