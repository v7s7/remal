// ignore_for_file: avoid_print
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:rimal2/core/balance.dart';
import 'package:rimal2/core/bot.dart';
import 'package:rimal2/core/daily.dart';
import 'package:rimal2/core/duel.dart';
import 'package:rimal2/core/levels.dart';
import 'package:rimal2/core/sim.dart';

/// A fingerprint of the rules: many runs of every kind, all their numbers and events, as one line each.
/// A change that must not touch the rules leaves every line as it was.
void main() {
  String end(Sim s, Bot bot, double max) {
    final all = StringBuffer();
    var n = 0;
    for (var t = 0.0; t < max && s.phase != Phase.won && s.phase != Phase.lost; t += 1 / 60) {
      bot.play(s, 1 / 60);
      s.step(1 / 60);
      for (final e in s.events) {
        all.write('${e.type.name},${e.x},${e.y},${e.value},${e.id},${e.head},${e.crit},${e.angle},${e.foe?.uid};');
      }
      s.events.clear();
      if (++n % 600 == 0) all.write(jsonEncode(s.toJson()));
    }
    all.write(jsonEncode(s.toJson()));
    all.write('${s.points} ${s.fired} ${s.landed} ${s.headshots} ${s.bestStreak} ${s.stun} ${s.reload} ${s.picks} ${s.aims}');
    return '${sha1.convert(utf8.encode(all.toString()))}'.substring(0, 12);
  }

  for (var arm = 0; arm < weapons.length; arm++) {
    final hero = arm % heroes.length, l = Loadout(weapon: 8 + arm * 2, rate: 6 + arm * 3, income: 5, arm: arm, hero: hero, outfit: arm % 3, trained: [for (var i = 0; i < heroes.length; i++) arm % 6]);
    print('road $arm ${end(Sim(era: eras[0], loadout: l, seed: 100 + arm, endless: true), Bot(0.7, arm), 400)}');
    print('level $arm ${end(Sim.level(allLevels[(arm * 5 + 4) % 70], loadout: l, seed: 7 + arm, hard: arm.isOdd), Bot(0.8, arm), 300)}');
    print('daily $arm ${end(Daily(20821 + arm).start(), Bot(0.8, arm), 300)}');
    print('duel $arm ${end(duelSim(3000 + arm * 11, hero: hero, outfit: 0), Bot(0.7, arm), 100)}');
  }
}
