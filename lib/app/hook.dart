import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/balance.dart';
import '../core/levels.dart';
import '../core/sim.dart' show helperOf;
import '../core/versus.dart';
import 'app.dart';
import 'together.dart' show Play;

/// Test hook, only in builds made with `--dart-define=HOOK=true`. It reads the
/// address of the web page, so a bot or a screenshot can start anywhere:
/// `?bot=0.6&era=1&seed=3&lang=en&gold=900&weapon=5&rate=3&screen=run&tutorial=1`
/// `?era=2&hero=3&outfit=1&arm=6&road=1&screen=collection`; `dev=1` cannot lose.
/// `level=14` has won every level before it; `gear=6` owns all their gear at
/// that step; `train=3` has trained his falcon, net and dog; `page=heroes` opens his bag there and `screen=map` the levels.
/// `screen` can also be a page or a sheet (`SheetKind`: `daily`, `missions`, `gift`,
/// `settings`, `duel`, `profile`, `shop`, `leaders`, `land`, `account`), `today`, which starts the daily challenge, or `fight`, a duel
/// against `trainer=3`. `name`, `frame`, `face` and
/// `trainers` set his profile. `rooms=ws://localhost:8790` is another server for the rooms, `room=new` makes a room there and
/// `room=K7PQ2M` goes into one (`against=1`: everybody for himself, `against=2`: two against two); then he is always ready, and the console tells the code and how every run ended. A page with any of these keeps
/// its own save, so a test never touches real progress.
const hookOn = bool.fromEnvironment('HOOK');

/// Players never get the developer switch.
const devTools = kDebugMode || hookOn;

Map<String, String> get hook => hookOn ? Uri.base.queryParameters : const {};

void applyHook(App app) {
  final h = hook, p = app.profile;
  if (h.isEmpty) return;
  int? number(String k) => int.tryParse(h[k] ?? '');
  if (h['fresh'] == '1') app.resetProgress();
  p.lang = h['lang'] ?? p.lang;
  p.gold = number('gold') ?? p.gold;
  for (final u in Upgrade.values) {
    p.levels[u] = number(u.name) ?? p.level(u);
  }
  final era = number('era') ?? p.era;
  for (var i = 0; i < era; i++) {
    p.wins[i] = math.max(1, p.wins[i]);
  }
  p.era = era;
  final at = number('level') ?? (h.containsKey('era') ? era * levelsPerWorld : null);
  if (at != null) p.reach(at, step: number('gear') ?? 1);
  if (h['road'] == '1') {
    p.wins[0] = math.max(1, p.wins[0]);
    p.endless = true;
  }
  final arm = number('arm'), hero = number('hero'), train = number('train');
  if (train != null) p.trained.setAll(0, [for (var i = 0; i < heroes.length; i++) helperOf(i) == null ? 0 : train.clamp(0, trainSteps)]);
  if (arm != null) p.grant(arm: arm);
  if (hero != null) p.grant(hero: hero, outfit: number('outfit') ?? 0);
  if (h.containsKey('dev')) p.dev = h['dev'] == '1';
  final best = number('best');
  if (best != null) p.best[era] = best / 100;
  if (h.containsKey('tutorial')) p.tutorialDone = h['tutorial'] != '1';
  p.name = h['name'] ?? p.name;
  p.trainer = number('trainers') ?? p.trainer;
  final frame = number('frame');
  if (frame != null) {
    p.earnFrame(frame);
    p.frame = frame;
  }
  final face = number('face');
  if (face != null) p.grant(face: face);
  if (h['screen'] == 'today') app.newDaily();
  if (h['screen'] == 'fight') app.playDuel(step: number('trainer') ?? 1);
  if (h['room'] case final room?) _meet(app, room);
  if (h['screen'] == 'run') app.newRun(seed: number('seed') ?? 1);
}

/// Two pages meet and walk without a hand on them.
void _meet(App app, String room) {
  if (hook['against'] case final a?) app.setMode(a == '2' ? Play.sides : Play.solo);
  app.meet(room == 'new' ? null : room);
  String? told;
  void tell(String what) => what == told ? null : debugPrint('rooms: ${told = what}');
  Timer.periodic(const Duration(milliseconds: 500), (t) {
    final m = app.meeting, p = m?.team;
    if (m == null) return t.cancel();
    if (m.trouble != null) return tell('${m.trouble}');
    if (m.mate != null && m.there && !m.ready && app.sim == null) m.setReady(true);
    if (m.play case final LiveDuel l) return tell(l.ended ? 'duel ${l.seed} mine ${l.now.points} his ${l.hisNow} all ${[for (var i = 0; i < l.two.length; i++) l.pointsOf(i)]} left ${l.left} cut ${l.cut}' : 'duel ${l.seed} goes on');
    if (p == null) return tell('code ${m.code}');
    if (p.ended && app.sim != null) tell('end ${p.seed} print ${p.sure.print} ${p.sure.metres} m kills ${[for (final f in p.sure.fighters) f.kills]} broken ${p.broken} returns ${p.returns} again ${p.again} gaps ${[for (final h in p.hands) h.gaps.length]}');
  });
  Timer.periodic(const Duration(seconds: 5), (t) {
    final p = app.meeting?.team;
    if (app.meeting == null) return t.cancel();
    if (p != null && !p.ended) debugPrint('rooms: at ${p.now.tick} sure ${p.sure.tick} ${p.now.metres} m linked ${app.meeting!.linked} quiet ${p.quiet.toStringAsFixed(1)} delay ${p.delay.toStringAsFixed(2)} alone ${p.alone} outside ${p.outside}');
  });
}
