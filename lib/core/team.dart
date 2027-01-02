import 'dart:math' as math;

import 'balance.dart';
import 'duel.dart' show cleanName, frameNames;
import 'faces.dart';
import 'gear.dart';
import 'sim.dart';

/// Two friends walk one endless road together, live. Both phones play the same run by the same rules,
/// in the same steps, and only tell each other the aim of every shot, the powers they chose and when they call their big strike.
///
/// Raise this whenever a number or a rule changes that such a run uses: two phones with different rules
/// must not play together. `test/team_test.dart` fails when it was forgotten.
const int teamRules = 8;

/// Seconds to choose a power before the first card is taken, and how long the run waits for a friend
/// whose phone is silent before the other one goes on alone.
const double teamChoose = 6, teamPatience = 10;

/// So many steps after he pressed the button his big strike begins: a tenth of a second, in which the friend's phone hears of it.
const int teamCall = 36;

/// How far the picture may run ahead of what is known of the friend, in steps: a second and a half.
const int _leash = 540;

/// Who he is: what the other phone needs to draw him, and to count with his strength.
class Mate {
  const Mate({this.id = '', this.name = '', this.hero = 0, this.outfit = 0, this.frame = 0, this.face = 0, this.aimLine = true, this.arm = 0, this.weapon = teamLeast, this.rate = teamLeast, this.wears = const []});

  /// The number of his account in the lists, or ''. Only to remember how far these two came.
  final String id, name;
  final int hero, outfit, frame, face;
  final bool aimLine;

  /// His own weapon with his own upgrades, and the pieces he wears, each with its step ([gearCode]).
  final int arm, weapon, rate;
  final List<int> wears;
  static int gearCode(int piece, int step) => piece * 16 + step;

  /// How strong he is on this road. Nobody is weaker than with [teamLeast].
  Loadout loadout({int best = 0, double lift = 1}) {
    final steps = List.filled(gear.length, 0), on = [for (final g in wears) g ~/ 16]..sort();
    for (final g in wears) {
      steps[g ~/ 16] = g % 16;
    }
    return Loadout(weapon: math.max(teamLeast, weapon), rate: math.max(teamLeast, rate), arm: arm, hero: hero, outfit: outfit, worn: Worn.of(steps, on), aimLine: aimLine, bestRoad: best, band: true, lift: lift);
  }

  Map<String, dynamic> toJson() => {'id': id, 'n': name, 'h': hero, 'o': outfit, 'f': frame, 'p': face, if (!aimLine) 'l': 0, 'a': arm, 'w': weapon, 'r': rate, if (wears.isNotEmpty) 'g': wears};

  /// Whatever another phone sends, this gives somebody the game can draw.
  static Mate fromJson(Object? v) {
    final j = v is Map ? v : const {};
    int at(String k, int most) => j[k] is int && (j[k] as int) >= 0 && (j[k] as int) < most ? j[k] as int : 0;
    final id = j['id'];
    return Mate(
      id: id is String && RegExp(r'^[a-z0-9]{12}$').hasMatch(id) ? id : '',
      name: cleanName(j['n'] is String ? j['n'] as String : ''),
      hero: at('h', heroes.length),
      outfit: at('o', outfitPrices.length),
      frame: at('f', frameNames.length),
      face: at('p', faces.length + 1),
      aimLine: j['l'] != 0,
      arm: at('a', weapons.length),
      weapon: at('w', 1000000000),
      rate: at('r', 1000000000),
      wears: _pieces(j['g']),
    );
  }

  /// One piece for every place at most, and no step that does not exist.
  static List<int> _pieces(Object? v) {
    final worn = <Slot, int>{};
    for (final g in v is List ? v : const []) {
      if (g is int && g >= 0 && g ~/ 16 < gear.length && g % 16 <= gearSteps) worn[gear[g ~/ 16].slot] = g;
    }
    return worn.values.toList();
  }
}

/// What friends play in a room, each on his own phone: one road for two ([TeamPlay]), or a duel of two to four at the same moment
/// (`LiveDuel` in versus.dart). The room only passes their words on.
abstract class Shared {
  /// His place among those who play, the road, and who they are.
  int get seat;
  int get seed;
  List<Mate> get two;
  Mate get mate => two[1 - seat];

  /// The run on his screen.
  Sim get now;

  /// It is over, on both phones.
  bool get ended;

  /// The friend is gone, and he plays on alone.
  bool get alone;

  /// Seconds since the last word of the friend, who may have paused.
  double get quiet;
  bool get hisPause;

  /// Seconds until he does not wait any longer for a friend who is silent or has paused.
  double get patience;
  abstract bool paused;

  /// He has to choose a power, and so many seconds are left of how many. Or he has chosen, and the friend has not.
  bool get choosing;
  double? get chooseLeft;
  double get chooseMost;
  bool get hisTurn;
  void choose(Power p);

  /// He may still ask for three other cards.
  bool get canShuffle;
  void shuffle();

  /// Goes on by [n] steps of [duelStep], as far as he can. Returns how many it went.
  int advance(int n, double dt);

  /// Hands a word to the other phone. Null while there is no connection.
  abstract void Function(Map<String, dynamic>)? send;

  /// Called often, also while the game stands still. [linked]: the server answers this phone.
  void beat(double dt, {bool linked});

  /// A word of a friend, who sits at [from]. Whatever is in it, the game goes on.
  void hear(Map<String, dynamic> j, [int? from]);

  /// How much he has of the hand of the one who sits at [s], and a friend is there again and says how much he [has].
  Map<String, dynamic> haveOf(int s);
  void resume(Object? has, [int? from]);

  /// The friend was silent for too long, or he left this run.
  void goOn();
  void leaves([int? from]);

  // ---- signs ----

  /// The few things friends can say to each other. There is no other chat.
  static const signs = 4;

  /// What was said and is not on the screen yet: whose seat, and which one.
  final List<(int, int)> said = [];
  final _saidAt = [-9.0, -9.0, -9.0, -9.0];
  double _clock = 0;

  /// Seconds until he may say something again.
  double get signIn => math.max(0, 1.5 - (_clock - _saidAt[seat]));

  void sign(int i) {
    if (signIn > 0 || alone || i < 0 || i >= signs) return;
    _saidAt[seat] = _clock;
    said.add((seat, i));
    send?.call({'k': 'sign', 'i': i});
  }

  void hearSign(Object? i, [int? from]) {
    final who = from ?? 1 - seat;
    // somebody else's program may send as many as it likes: one in a second is seen
    if (i is! int || i < 0 || i >= signs || _clock - _saidAt[who] < 1) return;
    _saidAt[who] = _clock;
    said.add((who, i));
  }

  void ages(double dt) => _clock += dt;
}

/// How strong the two are together: each with his own weapon, and whoever is much weaker is lifted ([teamLift]), so that he too
/// beats somebody himself.
List<Loadout> teamLoadouts(List<Mate> two, {int best = 0}) {
  final own = [for (final m in two) m.loadout().strength], most = own.reduce(math.max);
  return [for (final (i, m) in two.indexed) m.loadout(best: best, lift: math.max(1, teamLift * most / own[i]))];
}

/// From this number on both of them walk back on their road: who chooses the road chooses that too, so the two phones
/// never differ. Below it they walk forward.
const int teamBack = 0x20000000;
int teamRoad(math.Random r, bool back) => 1 + r.nextInt(teamBack - 2) + (back ? teamBack : 0);

Sim teamSim(int seed, List<Mate> two, List<Hand> hands, {int seat = 0, int best = 0}) {
  final s = Sim.team(teamLoadouts(two, best: best), hands, seed: seed, seat: seat);
  return s..back = seed >= teamBack;
}

/// One phone's side of a run with a friend.
///
/// It plays the run twice. The [sure] one goes only as far as both hands are known, so it is always
/// right. The one on the screen ([now]) goes on to this moment without waiting for anybody: a shot of the
/// friend that is still on its way does not fly in it yet. When it arrives, [now] becomes the sure one
/// again and plays the last moments once more. His own shots never wait.
class TeamPlay extends Shared {
  TeamPlay({required this.seat, required this.seed, required this.two, this.best = 0}) {
    _his.known = 0;
    sure = teamSim(seed, two, hands, best: best);
    now = teamSim(seed, two, hands, seat: seat, best: best)
      ..asked = _ask
      ..calling = _call;
  }

  /// His place: 0 in front, 1 behind.
  @override
  final int seat, seed;
  final int best;
  @override
  final List<Mate> two;
  final List<Hand> hands = [Hand(), Hand()];
  late final Sim sure;
  @override
  late final Sim now;
  int get other => 1 - seat;
  @override
  Mate get mate => two[other];
  Hand get _mine => hands[seat];
  Hand get _his => hands[other];

  @override
  void Function(Map<String, dynamic>)? send;

  // ---- what the screen asks ----

  @override
  bool get ended => sure.phase == Phase.lost;

  /// The two phones played different runs. That should never happen: they stop.
  bool broken = false;

  /// He stands still because nothing was heard of the friend, and for how long nothing was.
  bool waiting = false;
  @override
  double quiet = 0;

  /// The friend has paused, or is gone and the other one goes on alone.
  @override
  bool hisPause = false;
  @override
  bool get alone => now.fighters[other].away;

  /// His own phone was gone for so long that the friend went on without him. He watches until he is
  /// back in the run.
  bool get outside => now.me.away || _behind;
  bool _behind = false;

  /// Seconds left to choose, or null when he has nothing to choose.
  @override
  double? get chooseLeft => choosing ? math.max(0, teamChoose - _thought) : null;
  @override
  double get chooseMost => teamChoose;
  double _thought = 0;

  /// He has cards to choose from, and he has chosen but the friend has not.
  @override
  bool get choosing => now.phase == Phase.choosing && now.me.offer.isNotEmpty && !now.me.away && _mine.picks.length <= now.me.chosen;
  @override
  bool get hisTurn => now.phase == Phase.choosing && !choosing;

  /// Those that were beaten on the screen and are alive after all, since the last look.
  final Set<int> risen = {};

  /// Times that [now] had to go back, the steps it played again, and the longest time that took. For tests.
  int returns = 0, again = 0;

  // ---- time ----

  int _hisTick = 0;

  /// By how many steps this phone is ahead of the last word of the friend, and what he says about his own.
  double? _lead, _hisLead;
  double _drag = 0, _wait = 0;
  double get _ahead => _lead == null || _hisLead == null ? 0 : (_lead! - _hisLead!) / 2;

  /// Seconds a word takes from one phone to the other.
  double get delay => _lead == null || _hisLead == null ? 0 : ((_lead! + _hisLead!) / 2 * duelStep).clamp(0.0, 1.0);

  bool _doomed = false, _stale = false;
  SimEvent? _fall;
  final List<SimEvent> _heard = [];
  final Map<(Ev, int, int, int, String), int> _seen = {};
  double _hisAim = 0;

  int? _ask(Fighter f) => f.who == seat && !f.away ? now.stepOf(now.me.aim) : null;

  /// The last moment the friend has heard of. No strike may ever begin before it: his sure run has gone past that already.
  int _toldTick = 0;
  int? _call() => outside ? null : math.max(now.tick + teamCall, _toldTick + 1);

  /// He has pressed the button, and it begins in a moment.
  bool get strikesSoon => !outside && now.me.called < _mine.calls.length;

  @override
  int advance(int n, double dt) {
    final from = now.tick;
    waiting = false;
    // the screen has seen these
    now.events.clear();
    if (_rebuild) _again();
    if (!ended && !broken) {
      if (choosing) {
        _thought += dt;
        if (_thought >= teamChoose) choose(now.me.offer.first);
      } else if (now.phase != Phase.choosing) {
        _thought = 0;
      }
      // both begin again at the same moment: whoever chose last waits until the other knows it
      if (_wait > 0 && now.phase == Phase.choosing) {
        _wait -= dt;
      } else {
        _go(_pace(n));
      }
      _follow();
      final f = now.fighters[other];
      f.aim += (_hisAim - f.aim) * (1 - math.exp(-14 * dt));
    }
    now.events.addAll(_heard);
    _heard.clear();
    return math.max(0, now.tick - from);
  }

  /// Both phones should be at the same moment. The one that is behind goes faster, and only then the one ahead a little slower, by so
  /// little that nobody sees it: before, it went 12% slower as long as the other one was slow, and both saw slow motion.
  int _pace(int n) {
    if (alone || n < 2) return n;
    final a = _ahead;
    if (a < -90) return n + n ~/ 2;
    if (a.abs() < 6) return n;
    _drag += n * (a < 0 ? 0.08 : (a > 180 ? 0.12 : 0.03));
    if (_drag < 1) return n;
    _drag -= 1;
    final by = a < 0 ? 1 : -1;
    _lead = _lead! + by;
    _hisLead = _hisLead! - by;
    return n + by;
  }

  void _go(int n) {
    for (var i = 0; i < n && !_doomed && now.phase != Phase.lost; i++) {
      if (now.phase == Phase.choosing) {
        now.step(duelStep);
        _sift(now);
        if (now.phase == Phase.choosing) return;
      }
      if (!alone && now.tick - _hisTick > _leash) {
        waiting = true;
        return;
      }
      now.step(duelStep);
      _sift(now);
      _end();
    }
  }

  /// A defeat is only shown when it is sure: a shot of the friend that is on its way may still save them.
  void _end() {
    if (now.phase != Phase.lost) return;
    _doomed = true;
    now.phase = Phase.running;
    _heard.removeWhere((e) => e.type == Ev.lose);
  }

  bool _over(Sim s) => s.phase == Phase.lost;

  /// The sure run goes on as far as both hands are known.
  void _follow() {
    while (!_over(sure) && sure.tick < now.tick && !sure.waits) {
      _sureStep();
    }
    if (_over(sure)) {
      final aims = [for (final f in now.fighters) f.aim];
      now.take(sure);
      _aim(aims);
      _doomed = false;
      if (_fall case final f?) _heard.add(f);
      _fall = null;
      return;
    }
    if (!_stale) return;
    _stale = false;
    returns++;
    final to = now.tick, aims = [for (final f in now.fighters) f.aim];
    now.take(sure);
    _aim(aims);
    _doomed = false;
    while (now.tick < to && !_doomed) {
      if (now.phase == Phase.choosing) {
        now.step(duelStep);
        _sift(now, again: true);
        if (now.phase == Phase.choosing) break;
        continue;
      }
      now.step(duelStep);
      again++;
      _sift(now, again: true);
      _end();
    }
    for (final e in now.foes) {
      if (_seen.remove((Ev.kill, e.uid, 0, 0, e.def.id)) != null) risen.add(e.uid);
    }
  }

  void _aim(List<double> aims) {
    for (final (i, f) in now.fighters.indexed) {
      f.aim = aims[i];
    }
  }

  void _sureStep() {
    final before = sure.tick;
    sure.step(duelStep);
    for (final e in sure.events) {
      if (e.type == Ev.lose) _fall = e;
    }
    // a shot of the friend that came late, and what it did
    if (!_behind) _sift(sure);
    sure.events.clear();
    if (sure.tick == before || sure.tick % _check != 0) return;
    _prints[sure.tick] = sure.print;
    _compare(sure.tick);
    if (_prints.length > 8) _prints.remove(_prints.keys.first);
  }

  // ---- both the same? ----

  static const _check = 720;
  final Map<int, int> _prints = {}, _hisPrints = {};
  int _told = 0;

  void _compare(int tick) {
    final a = _prints[tick], b = _hisPrints[tick];
    if (a != null && b != null && a != b) broken = true;
  }

  // ---- what happens is shown once ----

  /// These happen once and never again, however often the last moments are played.
  static const _once = {Ev.shot, Ev.hit, Ev.kill, Ev.leave, Ev.boss, Ev.lap, Ev.levelUp, Ev.rock, Ev.rockBreak, Ev.rockLand, Ev.stuck, Ev.bounce, Ev.clang, Ev.shieldBreak, Ev.splash, Ev.combo, Ev.streak, Ev.angry, Ev.mirage, Ev.pop, Ev.newBest, Ev.pair, Ev.ready, Ev.strike, Ev.rain, Ev.rush, Ev.jar, Ev.burst, Ev.bonk, Ev.joined};

  /// Too late these are worth nothing any more.
  static const _small = {Ev.quiver, Ev.nock, Ev.stomp, Ev.land};

  void _sift(Sim s, {bool again = false}) {
    for (final e in s.events) {
      final once = _once.contains(e.type), mine = e.type == Ev.kill;
      if (s != now && (_small.contains(e.type) || e.type == Ev.lose)) continue;
      final number = switch (e.type) { Ev.levelUp || Ev.lap || Ev.streak => e.value.round(), Ev.boss => s.lap, _ => e.n };
      final key = (e.type, e.foe?.uid ?? 0, mine ? 0 : e.who, mine ? 0 : number, e.id), at = _seen[key];
      if (at != null && (s.tick - at).abs() < (once ? 3600 : 180) && (once || again || s != now)) continue;
      _seen[key] = s.tick;
      _heard.add(e);
    }
    s.events.clear();
    if (_seen.length > 900) _seen.removeWhere((_, t) => now.tick - t > 3600);
  }

  // ---- his choice ----

  @override
  void choose(Power p) {
    if (!choosing || !now.me.offer.contains(p)) return;
    _mine.picks.add(p.index);
    _thought = 0;
    final f = now.fighters[other];
    if (!f.away && (f.offer.isEmpty || _his.picks.length > f.chosen)) _wait = delay;
    speak();
  }

  @override
  bool get canShuffle => choosing && now.canShuffle();
  @override
  void shuffle() {
    if (!canShuffle) return;
    _mine.picks.add(shuffled);
    _thought = math.min(_thought, teamChoose - 3);
    speak();
  }

  // ---- words ----

  int _aimsSent = 0, _picksSent = 0, _callsSent = 0;
  double _sinceWord = 0, _sinceMore = 9, _still = 0;
  @override
  bool paused = false;
  bool _linked = true;

  @override
  void beat(double dt, {bool linked = true}) {
    ages(dt);
    _sinceWord += dt;
    _sinceMore += dt;
    quiet += dt;
    if (_sinceWord >= 0.2 || _aimsSent < _mine.aims.length || _picksSent < _mine.picks.length || _callsSent < _mine.calls.length) speak();
    // his own line was dead: the friend gets a moment to say that he is still there
    if (linked && !_linked) quiet = math.min(quiet, teamPatience / 2);
    _linked = linked;
    if (_asked && _mine.gaps.last.back < 0 && _sinceMore > 2) {
      _sinceMore = 0;
      send?.call({'k': 'back'});
    }
    // he still says something, but he does not move: a long pause, or a game that nobody looks at
    _still = waiting || hisTurn ? _still + dt : 0;
    if (patience <= 0 && !alone && !outside && !ended) goOn();
  }

  @override
  double get patience => math.min(teamPatience * (hisPause ? 6 : (_linked ? 1 : 3)) - quiet, teamPatience * 6 - _still);

  /// Tells the friend everything he has not heard yet.
  void speak() {
    final tell = send;
    if (tell == null) return;
    final aims = _mine.aims, picks = _mine.picks, calls = _mine.calls, check = _prints.isEmpty ? 0 : _prints.keys.last;
    _sinceWord = 0;
    _toldTick = math.max(_toldTick, now.tick);
    tell({
      'k': 's',
      't': now.tick,
      if (_lead != null) 'l': _lead!.round(),
      'h': now.stepOf(now.me.aim),
      // how much he should have by now is always there, so that he notices when a word got lost
      'n': _aimsSent,
      if (_aimsSent < aims.length) 'a': aims.sublist(_aimsSent, math.min(aims.length, _aimsSent + _most)),
      'm': _picksSent,
      if (_picksSent < picks.length) 'p': picks.sublist(_picksSent),
      'q': _callsSent,
      if (_callsSent < calls.length) 'b': [for (final (at, aim) in calls.skip(_callsSent)) ...[at, aim]],
      if (paused) 'z': 1,
      if (check > _told) 'c': [check, _prints[check]],
    });
    _told = check;
    _aimsSent = math.min(aims.length, _aimsSent + _most);
    _picksSent = picks.length;
    _callsSent = calls.length;
    if (_aimsSent < aims.length) speak();
  }

  static const _most = 400;

  /// The first word after the connection is back.
  @override
  Map<String, dynamic> haveOf(int s) => {'a': _his.aims.length, 'p': _his.picks.length, 'q': _his.calls.length, 'g': _his.gaps.length};

  /// The next word begins where the friend has nothing more.
  void _sayAgain(Map has) {
    int n(String k, int most) => has[k] is int ? (has[k] as int).clamp(0, most) : 0;
    _aimsSent = n('a', _mine.aims.length);
    _picksSent = n('p', _mine.picks.length);
    _callsSent = n('q', _mine.calls.length);
  }

  @override
  void resume(Object? has, [int? from]) {
    _sayAgain(has is Map ? has : const {});
    quiet = 0;
    _lead = _hisLead = null;
    for (final (i, _) in _his.gaps.indexed) {
      _tellGap(i);
    }
    speak();
    if (_asked && _mine.gaps.last.back < 0) send?.call({'k': 'back'});
  }

  @override
  void hear(Map<String, dynamic> j, [int? from]) {
    quiet = 0;
    switch (j['k']) {
      case 's':
        _hearState(j);
      case 'g':
        _hearGap(j);
      case 'sign':
        hearSign(j['i']);
      case 'back':
        _letIn();
      case 'more':
        _sayAgain(j);
        speak();
    }
  }

  void _hearState(Map<String, dynamic> j) {
    final t = j['t'], l = j['l'], h = j['h'], moves = t is int && t > _hisTick;
    if (t is int) _hisTick = math.max(0, t);
    hisPause = j['z'] == 1;
    if (h is int && h >= 0 && h < 1024) _hisAim = now.aimOf(h);
    if (l is int) _hisLead = _hisLead == null ? l.toDouble() : _hisLead! + (l - _hisLead!) * 0.35;
    // only while both walk does it say how far one is ahead
    if (moves && now.phase == Phase.running && !waiting && !paused) {
      final lead = (now.tick - t).toDouble();
      _lead = _lead == null ? lead : _lead! + (lead - _lead!) * 0.35;
    }
    // what he did after the other one went on without him never happened, also when it comes late
    if (_his.gaps.isNotEmpty && _his.gaps.last.back < 0) {
      // perhaps he does not know that he was left behind
      if (_sinceMore > 2) {
        _sinceMore = 0;
        _tellGap(_his.gaps.length - 1);
      }
      return;
    }
    // a word got lost on the way: he says it again
    bool hole(String k, List of) => j[k] is int && (j[k] as int) > of.length;
    if (_sinceMore > 1 && (hole('n', _his.aims) || hole('m', _his.picks) || hole('q', _his.calls))) {
      _sinceMore = 0;
      send?.call({'k': 'more', ...haveOf(other)});
    }
    _more(_his.picks, j['m'], j['p'], shuffled + 1);
    final had = _his.aims.length;
    _more(_his.aims, j['n'], j['a'], 1024);
    // some of the new ones should have flown already
    if (_his.aims.length > had && now.fighters[other].pulls > had) _stale = true;
    _moreCalls(j['q'], j['b'], t);
    if (j['c'] case [final int tick, final int print]) {
      _hisPrints[tick] = print;
      _compare(tick);
      if (_hisPrints.length > 8) _hisPrints.remove(_hisPrints.keys.first);
    }
  }

  /// Puts what is new at the end. A part he already has does no harm, and one with a hole before it is
  /// not taken: it comes again.
  void _more(List<int> to, Object? from, Object? list, int most) {
    if (from is! int || list is! List || from > to.length || from < 0) return;
    for (final v in list.skip(to.length - from)) {
      if (v is! int || v < 0 || v >= most || to.length > 40000) return;
      to.add(v);
    }
  }

  /// The big strikes he has called. When none is missing, his hand is known up to the moment [t] of this word.
  void _moreCalls(Object? from, Object? list, Object? t) {
    final calls = _his.calls;
    if (from is! int || from < 0 || from > calls.length || t is! int) return;
    if (list is List) {
      for (var i = 2 * (calls.length - from); i + 1 < list.length; i += 2) {
        final at = list[i], aim = list[i + 1];
        if (at is! int || aim is! int || aim < 0 || aim >= 1024 || at < _his.known || calls.isNotEmpty && at <= calls.last.$1 || calls.length > 4000) return;
        calls.add((at, aim));
        if (at <= now.tick && !alone) _stale = true;
      }
    }
    _his.known = math.max(_his.known, t);
  }

  // ---- one of them is gone ----

  @override
  void leaves([int? from]) => goOn();

  /// Nothing was heard of the friend for too long, or he left: the other one goes on alone.
  @override
  void goOn() {
    if (alone || ended || _his.gaps.length > now.fighters[other].gone) return;
    _his.gaps.add(Gap(_his.aims.length, _his.picks.length, _his.calls.length));
    // what he counted was a run in which he was still there
    _hisPrints.clear();
    _tellGap(_his.gaps.length - 1);
    _stale = true;
  }

  void _tellGap(int i) {
    final g = _his.gaps[i];
    send?.call({'k': 'g', 'i': i, 'g': [g.shot, g.pick, g.back, g.call], 't': now.tick});
  }

  /// The friend went on without this phone from there, or lets it back in.
  void _hearGap(Map<String, dynamic> j) {
    final i = j['i'], gaps = _mine.gaps;
    // he has to know how far the friend is, or he believes that he has caught up already
    if (j['t'] case final int t) _hisTick = math.max(_hisTick, t);
    if (j['g'] case [final int shot, final int pick, final int back, final int call] when i is int && i >= 0 && i <= gaps.length && shot >= 0 && pick >= 0 && call >= 0) {
      if (i < gaps.length) {
        gaps[i].back = back;
        return;
      }
      // each of them went on without the other: two runs that never meet again
      if (_his.gaps.length > now.fighters[other].gone || alone) return;
      gaps.add(Gap(shot, pick, call, back));
      // what he did after that never happened
      if (_mine.aims.length > shot) _mine.aims.length = shot;
      if (_mine.picks.length > pick) _mine.picks.length = pick;
      if (_mine.calls.length > call) _mine.calls.length = call;
      _aimsSent = math.min(_aimsSent, shot);
      _picksSent = math.min(_picksSent, pick);
      _callsSent = math.min(_callsSent, call);
      _rebuild = true;
      _asked = false;
    }
  }

  bool _rebuild = false, _asked = false;

  /// Plays the whole run once more from the two hands, a little in every picture, until he is where the
  /// friend is. Then he asks to be let in.
  void _again() {
    if (!_behind) {
      _behind = true;
      _prints.clear();
      _seen.clear();
      sure.take(teamSim(seed, two, hands, best: best));
    }
    final w = Stopwatch()..start();
    while (!_over(sure) && !sure.waits && w.elapsedMilliseconds < 8) {
      for (var i = 0; i < 60 && !_over(sure) && !sure.waits; i++) {
        _sureStep();
      }
    }
    // the rest of the friend's shots is still on its way
    if (!_over(sure) && (!sure.waits || _hisTick - sure.tick > _leash)) return;
    // this far the friend's shots are known
    final aims = [for (final f in now.fighters) f.aim];
    now.take(sure);
    _aim(aims);
    _doomed = _behind = _rebuild = false;
    _hisTick = math.max(_hisTick, now.tick);
    if (_asked) return;
    _asked = true;
    send?.call({'k': 'back'});
  }

  /// The friend has caught up: he is back two shots from now.
  void _letIn() {
    final gaps = _his.gaps;
    if (gaps.isEmpty) return;
    // when he asks again, the answer got lost
    if (gaps.last.back < 0) gaps.last.back = now.me.pulls + 2;
    _tellGap(gaps.length - 1);
    speak();
  }
}
