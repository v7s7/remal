import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/balance.dart';
import '../core/book.dart';
import '../core/bot.dart';
import '../core/daily.dart';
import '../core/duel.dart';
import '../core/faces.dart';
import '../core/ladder.dart';
import '../core/levels.dart';
import '../core/profile.dart';
import '../core/sim.dart';
import '../core/team.dart';
import '../core/versus.dart';
import 'away.dart';
import 'cloud.dart';
import 'live.dart';
import 'online.dart';
import 'sfx.dart';
import 'share.dart';
import 'sign_in.dart';
import 'store.dart';
import 'strings.dart';
import 'together.dart';

/// What the results screen shows.
class RunResult {
  RunResult(this.sim, {required this.bonus, required this.missions, required this.newBest, required this.bestBefore, this.opened = const [], this.starsBefore = 0, this.prize, this.duel, this.week = (0, 0), this.online, this.row = (0, 0)});

  /// New levels won one after the other, before this run and after it.
  final (int, int) row;

  /// Gold of a live game with a friend, and which one of the day it was ([Profile.payOnline]).
  final (int gold, int game)? online;

  /// Gold and material from the week's prizes of the daily challenge.
  final (int, int) week;

  final Sim sim;

  /// Stars of the daily challenge that he already had before this run.
  final int starsBefore;
  final int bonus;
  final List<Mission> missions;
  final bool newBest;

  /// Share of the way, or metres on the endless road.
  final double bestBefore;

  /// Pictures and names of what this win opened.
  final List<(String, String)> opened;

  /// Stars, gear and material of a level, or null when it was not a level.
  final LevelPrize? prize;

  /// Set when this was a duel.
  final Duel? duel;

  bool get won => sim.phase == Phase.won;
  Daily? get daily => sim.daily == null ? null : Daily(sim.daily!);
  int get total => sim.gold.round() + bonus;
}

/// One duel, on its way or over.
class Duel {
  Duel(this.seed, {DuelRun? run, this.step = 0, this.day, this.attempt = 0, this.self = false})
      : rival = run == null ? null : Rival(run),
        live = null;

  /// Against a friend who plays at this very moment.
  Duel.live(LiveDuel this.live)
      : seed = live.seed,
        step = 0,
        day = null,
        attempt = 0,
        self = false,
        rival = live.rival;

  final LiveDuel? live;

  final int seed;

  /// The trainer he plays against, 1 to [trainers], or 0 against a friend.
  final int step;

  /// Set on the road of the day, with the number of the try. 0 is practice.
  final int? day;
  final int attempt;

  /// The one beside him is himself, in his best try of the day.
  final bool self;

  /// Set when it is over: his best points of the day before this run.
  int before = 0;

  /// Null when he goes first and sends his run to a friend.
  final Rival? rival;

  /// Set when it is over: points of both, and what the win brought.
  int mine = 0, theirs = 0, gold = 0;
  int? frame;

  /// The picture for his profile that the win brought, or 0.
  int face = 0;

  /// Above 0 he won, below 0 he lost, 0 is a draw.
  int get lead => rival == null && live == null ? 1 : (live?.left ?? false ? math.max(1, mine - theirs) : mine - theirs);

  /// The line to the friend broke before he was through: nobody has won.
  bool get cut => live?.cut ?? false;
}

/// The one object that knows the player's progress and which screen is open.
class App extends ChangeNotifier {
  App({required this.store, required this.profile, required this.sfx, DateTime Function()? clock, this.botSkill, this.share = sharePicture, this.dial, this.renew, Online Function(App)? online, Cloud Function(App)? cloud}) : _clock = clock ?? DateTime.now {
    this.online = online != null ? online(this) : (apiAddress.isEmpty ? null : Online(profile: profile, store: store, today: () => today));
    this.online?.addListener(notifyListeners);
    sfx.enabled = profile.sound;
    saved = store.loadRun(profile);
    _newDay();
    this.online?.sync();
    live = this.online == null ? null : (Live(online: this.online!, store: store, today: () => today, played: profile.starTotal > 0 || profile.road > 0)..ask());
    if (this.online case final o?) {
      final c = cloud != null ? cloud(this) : (waysHere.isEmpty ? null : Cloud(online: o, restart: goOnWith, free: () => sim == null));
      this.cloud = c?..addListener(notifyListeners);
    } else {
      this.cloud = null;
    }
    if (canMeet) _backToRoom();
  }

  final Store store;
  final Profile profile;
  final Sfx sfx;
  final DateTime Function() _clock;

  /// Test hook: a bot plays when this is set.
  final double? botSkill;

  /// Hands a result to the phone's share sheet. Tests put their own here.
  final Sharer share;

  /// The friends' lists, or null while there is no server for them.
  late final Online? online;

  /// His login and his saved progress, or null where nobody can sign in.
  late final Cloud? cloud;

  /// He was at Apple or Google and has come back to the web page: Home opens his account and signs him in.
  Answer? answer;

  /// The same game with other progress.
  final App Function(Profile)? renew;

  /// Takes the place of this one, see [goOnWith].
  App? next;

  /// His progress came from another phone. The run on this one belongs to the
  /// old progress.
  void goOnWith(Profile p) {
    cloud?.dispose();
    meeting
      ?..removeListener(_roomMoved)
      ..hang();
    meeting = null;
    store
      ..owner = p
      ..saveProfile(p)
      ..clearRun();
    next = renew?.call(p);
    notifyListeners();
  }

  /// The way to the rooms where friends meet. Tests put their own here.
  final Dial? dial;

  /// Whether he can walk with a friend: there is a server for the rooms.
  bool get canMeet => roomsAddress.isNotEmpty || dial != null;

  /// The page where two friends meet is open, and the room he is in.
  bool together = false;
  Meeting? meeting;

  /// He looks at the room at this moment. While he does not, a small sign at the top shows that it waits.
  bool get inRoom => together && sim == null;

  /// Counts up when something happens in the room while he does not look at it: his friend has come, or is ready.
  final ValueNotifier<int> roomNews = ValueNotifier(0);

  /// The friend for whom the room is, when he has chosen one of his list.
  String sought = '';

  /// It is the name of a group and not of a friend.
  bool soughtGroup = false;

  /// The run on the screen is played with the friend of the room.
  bool get sharing => sim != null && identical(sim, meeting?.play?.now);

  /// A group that he is asked to join, from a link.
  String? groupInvite;

  /// The run being played, or null on the home screen.
  Sim? sim;

  /// A run that was left halfway.
  Sim? saved;
  List<Mission> _done = [];

  /// The duel being played, with [sim] as his side of it.
  Duel? duel;

  /// A friend's duel that waits for his answer, from a link.
  DuelRun? invite;

  /// The link came from another version of the game.
  bool oldInvite = false;

  /// The phone missed frames in an earlier run. Kept while the app is open.
  bool slowPhone = false;

  /// What the owner chose for all players, or null while there is no server.
  late final Live? live;

  /// He walks backwards, away from the enemies. The owner chooses it for everybody, also while they play. Duels stay as
  /// they are, because old links need their old road, and two friends agree on it when they start.
  bool get back => tryBack ?? live?.back ?? false;

  /// The owner tries it on his own phone first.
  bool? tryBack;

  S get s => S(profile.lang == 'ar');
  int get today => dayNumber(_clock());
  int get now => _clock().millisecondsSinceEpoch;
  Bot? newBot() => botSkill == null ? null : Bot(botSkill!, 5);

  /// Yesterday's challenge is over, and days from a wrong clock are forgotten.
  void _newDay() {
    if (saved?.daily != null && saved!.daily != today) {
      profile.payCollected(saved!);
      saved = null;
      // the profile first: closing the app in between must not lose the gold
      store.saveProfile(profile);
      store.clearRun();
    }
    // after paying: an old run must not bring the wrong day back
    if (profile.forgetFutureDays(today, now)) store.saveProfile(profile);
    profile.ladder.tidy(today);
  }

  /// The app is back, perhaps on another day. A run that is open goes on and
  /// is counted when it ends.
  void wake() {
    meeting?.wake();
    live?.ask();
    if (sim != null) return;
    _newDay();
    online?.sync();
    cloud?.look();
    notifyListeners();
  }

  void changed() {
    store.saveProfile(profile);
    meeting?.dress(_myself);
    notifyListeners();
  }

  void tap() => sfx.play('tap', volume: 0.7);

  void buzz(int strength) {
    if (!profile.vibration) return;
    switch (strength) {
      case 0:
        HapticFeedback.selectionClick();
      case 1:
        HapticFeedback.lightImpact();
      case 2:
        HapticFeedback.mediumImpact();
      default:
        HapticFeedback.heavyImpact();
    }
  }

  // ---- runs ----

  /// The list of the month: how far he came on the Endless Road.
  void _walked(Sim s) {
    if (s.endless && s.daily == null && profile.ladder.walked(today, s.metres)) online?.sync();
  }

  void _dropSaved() {
    final old = saved;
    if (old != null) {
      profile.payCollected(old);
      _walked(old);
    }
    saved = null;
    store.clearRun();
    _done = [];
  }

  Daily get dailyToday => Daily(today);

  /// The same run for every player of this day.
  void newDaily() {
    live?.ask();
    _dropSaved();
    sim = dailyToday.start(best: profile.bestOn(today), aimLine: profile.aimLine);
    changed();
  }

  /// Starts in the chosen world, or on the endless road.
  void newRun({int? seed}) {
    live?.ask();
    _dropSaved();
    final road = profile.endless && profile.roadOpen, n = seed ?? _clock().microsecondsSinceEpoch % 0x7fffffff, level = allLevels[profile.stage];
    sim = road ? Sim(era: eras[0], loadout: profile.loadout(0), seed: n, endless: true) : Sim.level(level, loadout: profile.loadout(level.world), seed: n, ease: profile.ease(level.index, hard: profile.hard), hard: profile.hard);
    // new levels won one after the other give him a head start
    if (!road) sim!.charge = profile.chargeAt(level.index, hard: profile.hard);
    changed();
  }

  // ---- duels ----

  /// Takes a link, a code or a whole message. False when there is no duel and
  /// no group in it.
  bool openInvite(String text) {
    final room = canMeet ? roomIn(text) : null;
    if (room != null) {
      // never out of a run that he plays with somebody
      if (sharing) return true;
      // his own road is kept for later
      if (sim case final s? when !s.duel) s.phase == Phase.won || s.phase == Phase.lost ? closeResults() : leaveRun();
      meet(room);
      return true;
    }
    final code = online == null ? null : groupIn(text);
    if (code != null) {
      groupInvite = code;
      notifyListeners();
      return true;
    }
    try {
      final run = DuelRun.read(text);
      if (run == null) return false;
      invite = run;
    } on OldDuel {
      oldInvite = true;
    }
    notifyListeners();
    return true;
  }

  void closeInvite() {
    invite = null;
    groupInvite = null;
    online?.calm();
    oldInvite = false;
    notifyListeners();
  }

  /// Against a friend's run, against a trainer, or alone on a new road that a
  /// friend plays afterwards. A run that he left halfway stays where it is.
  void playDuel({DuelRun? friend, int step = 0, int? seed}) {
    final run = step > 0 ? trainerRun(step, name: s.trainerName(step)) : friend, d = Duel(run?.seed ?? seed ?? _clock().microsecondsSinceEpoch % 0x7fffffff, run: run, step: step);
    invite = null;
    oldInvite = false;
    _done = [];
    duel = d;
    sim = duelSim(d.seed, hero: profile.hero, outfit: profile.outfits[profile.hero], aimLine: profile.aimLine);
    changed();
  }

  /// The road of the day. A try counts from the moment it begins; when all are
  /// used, or when he likes, he practises on it as often as he wants.
  void playDay({bool counted = false}) {
    final l = profile.ladder, day = today, attempt = counted && l.begin(day) ? l.days[day]!.tries : 0;
    final (run, self) = _beside(day);
    final d = Duel(daySeed(day), run: run, day: day, attempt: attempt, self: self);
    _done = [];
    duel = d;
    sim = duelSim(d.seed, hero: profile.hero, outfit: profile.outfits[profile.hero], aimLine: profile.aimLine);
    changed();
  }

  /// Who walks along: the friend just ahead of him today, or else himself, as
  /// he was in his best try.
  (DuelRun?, bool self) _beside(int day) {
    final f = online?.ahead, run = f == null ? null : online!.runOf(f);
    if (run != null) return (run, false);
    final mine = profile.ladder.days[day]?.run ?? '';
    try {
      final r = mine.isEmpty ? null : DuelRun.read(mine);
      return (r == null ? null : DuelRun(seed: r.seed, name: s.myBest, hero: r.hero, outfit: r.outfit, frame: r.frame, picks: r.picks, aims: r.aims), true);
    } on OldDuel {
      return (null, true);
    }
  }

  RunResult _endDay(Sim s) {
    final d = duel!, l = profile.ladder;
    d
      ..mine = s.points
      ..theirs = d.rival?.run.points ?? 0
      ..before = l.pointsOn(d.day!);
    final better = d.attempt > 0 && l.record(d.day!, d.mine, DuelRun.of(s, name: profile.name, frame: profile.frame).code), o = online;
    // the next friend above him should be there when he tries again
    if (o != null) unawaited(o.sync(now: better && o.groups.isNotEmpty).then((_) => o.fetchAhead()));
    store.saveProfile(profile);
    return RunResult(s, bonus: 0, missions: [..._done], newBest: false, bestBefore: 0, duel: d);
  }

  void _duelAgain() {
    final d = duel!;
    if (d.day != null) return playDay(counted: d.attempt > 0);
    playDuel(friend: d.rival?.run, step: d.step, seed: d.seed);
  }

  RunResult _endDuel(Sim s) {
    final d = duel!, rival = d.rival;
    (int, int)? online;
    if (d.day != null) return _endDay(s);
    d.mine = s.points;
    if (d.live case final l?) {
      d
        ..mine = l.mineNow
        ..theirs = l.hisNow;
      if (!d.cut) {
        profile.payDuel(won: d.lead > 0);
        final best = l.left ? l.mineNow : math.max(l.mineNow, l.hisNow);
        meeting?.won([for (var i = 0; i < l.two.length; i++) if (l.left ? l.sides[i] == l.sides[l.seat] : !l.leftOf(i) && l.sideOf(l.sides[i]) == best) i]);
      }
      online = profile.payOnline(today, s.time);
    } else if (rival != null) {
      d.theirs = rival.run.points;
      final (gold, frame) = profile.payDuel(won: d.lead > 0, step: d.step);
      d
        ..gold = gold
        ..frame = frame
        ..face = gold > 0 ? trainerFace(d.step) : 0;
    }
    // a new frame goes on at once when he has none
    if (d.frame != null && profile.frame == 0) profile.frame = d.frame!;
    store.saveProfile(profile);
    return RunResult(s, bonus: 0, missions: [..._done], newBest: false, bestBefore: 0, duel: d, online: online);
  }

  /// His own side of the duel that is over, for the link.
  DuelRun get myRun => DuelRun.of(sim!, name: profile.name, frame: profile.frame);

  /// The words that go with the link.
  String duelText(Duel d) {
    final link = duelLink(myRun.code), rival = d.rival;
    return '${rival != null && d.step == 0 && d.lead > 0 ? s.duelReply(d.mine, d.theirs) : s.duelMessage(d.mine)}\n$link';
  }

  // ---- with a friend ----

  /// Opens the room he is in, or the page where he makes one.
  /// [mode]: he has chosen what they play, too.
  void openTogether({Play? mode}) {
    if (meeting?.trouble != null) _leaveRoom();
    if (mode != null) setMode(mode);
    together = true;
    notifyListeners();
  }

  /// What he wants to play in the next room, or in the one he is in.
  Play get mode => meeting?.mode ?? _mode;
  int get places => mode == Play.team ? 2 : Meeting.seats;
  Play _mode = Play.team;
  void setMode(Play m) {
    _mode = m;
    meeting?.setMode(m);
    notifyListeners();
  }

  /// Against each other: the weapon for all of them (null: the game chooses one), and the seconds it takes.
  int? get duelWeapon => meeting == null ? _duelWeapon : meeting!.arm;
  double get duelSeconds => meeting?.time ?? _duelSeconds;
  int? _duelWeapon;
  double _duelSeconds = clashUsual;
  void setDuel(int? arm, double seconds) {
    _duelWeapon = arm;
    _duelSeconds = seconds;
    meeting?.setRules(arm, seconds);
    notifyListeners();
  }

  // ---- a friend out of the room ----

  /// This one in the room is in none of his lists yet, and can be.
  bool canBefriend(Mate who) => online != null && (who.id.isEmpty || _groupWith(who.id) == null);

  /// His list is just being made.
  bool befriending = false;

  /// It could not be made, so nobody was asked.
  bool befriendFailed = false;

  /// One tap: the one on this seat is asked whether he wants to come into his list. He makes his first one by it. Only friends who
  /// are in the same room can do that, so nobody gets letters from strangers.
  Future<void> befriend(int seat) async {
    final o = online, m = meeting;
    if (o == null || m == null || befriending || m.guests[seat] == null || m.guests[seat]!.asked) return;
    befriending = true;
    befriendFailed = false;
    notifyListeners();
    Group? open() => [?o.group, ...o.groups].where((g) => g.friends.length < 30).firstOrNull;
    if (open() == null) await o.make(s.groupOf(profile.name));
    befriending = false;
    if (open() case final g? when meeting == m) {
      m
        ..dress(_myself)
        ..askFriend(seat, g.code, g.name);
    } else {
      befriendFailed = meeting == m;
    }
    notifyListeners();
  }

  /// He was asked. Yes: he goes into that list, and both have each other in «ربعي».
  Future<bool> answerFriend(int seat, bool yes) async {
    final m = meeting, to = m?.guests[seat]?.invites;
    if (m == null || to == null || befriending) return true;
    befriending = true;
    notifyListeners();
    final ok = yes && (await online?.join(to.$1) ?? false);
    befriending = false;
    if (meeting == m && (ok || !yes)) {
      // his number first, so that the other phone finds him in the list
      m
        ..dress(_myself)
        ..answerFriend(seat, ok);
    }
    notifyListeners();
    return ok || !yes;
  }

  void _befriended() {
    sfx.play('pick', volume: 0.9);
    buzz(2);
    online?.sync(now: true);
  }

  /// Back to the room from wherever he is. A road of his own is kept for later.
  void toRoom() {
    if (sharing) return;
    if (sim case final s?) s.phase == Phase.won || s.phase == Phase.lost ? closeResults() : leaveRun();
    openTogether();
  }

  /// Who he is for his friend, with his own weapon and what he wears now.
  Mate get _myself {
    final p = profile;
    return Mate(
      id: online?.me ?? '',
      name: p.name,
      hero: p.hero,
      outfit: p.outfits[p.hero],
      frame: p.frame,
      face: p.face,
      aimLine: p.aimLine,
      arm: p.arm,
      weapon: p.level(Upgrade.weapon),
      rate: p.level(Upgrade.rate),
      wears: [for (final i in p.wears.values) Mate.gearCode(i, p.gearStep[i])],
    );
  }

  /// Makes a room, or goes into the one with this [code]. The one he is in stays when it is the same.
  void meet([String? code]) {
    if (code != null && code == meeting?.wanted && meeting!.trouble == null) return openTogether();
    _enterRoom(code: code, mode: code == null ? _mode : Play.team);
    together = true;
    notifyListeners();
  }

  /// The group in which both of them are, or null.
  String? _groupWith(String id) {
    final all = [for (final g in online?.groups ?? const <Group>[]) if (g.friends.any((f) => f.id == id) && g.friends.any((f) => f.id == online!.me)) g.code]..sort();
    return all.firstOrNull;
  }

  /// The friends he can look for without sending them a code.
  List<Ranked> get seekable => canMeet ? [for (final f in online?.friends ?? const <Ranked>[]) if (f.id != online!.me && _groupWith(f.id) != null) f] : const [];

  /// Goes into the room that he and this friend have for themselves. When the friend does the same, they meet there.
  void seek(Ranked f) {
    final group = _groupWith(f.id);
    if (group == null) return;
    final code = pairRoom(group, online!.me, f.id);
    if (code != meeting?.wanted || meeting!.trouble != null) _enterRoom(code: code, pair: true, name: f.name, mode: _mode);
    together = true;
    notifyListeners();
  }

  /// His groups with somebody in them: all of a group can meet in a room of its own.
  List<Group> get seekableGroups => canMeet ? [for (final g in online?.groups ?? const <Group>[]) if (g.friends.any((f) => f.id != online!.me)) g] : const [];
  void seekGroup(Group g) {
    final code = groupRoom(g.code);
    if (code != meeting?.wanted || meeting!.trouble != null) _enterRoom(code: code, pair: true, name: g.name, group: true, mode: _mode == Play.team ? Play.solo : _mode);
    together = true;
    notifyListeners();
  }

  void _enterRoom({String? code, bool? host, bool pair = false, Play mode = Play.team, String name = '', bool group = false, int? arm, double? seconds}) {
    _leaveRoom();
    sought = name;
    soughtGroup = group;
    _seenCount = 1;
    _seenReady = false;
    meeting = Meeting(
      me: _myself,
      secret: _roomSecret,
      code: code,
      host: host,
      pair: pair,
      mode: mode,
      dial: dial,
      begin: _startShared,
      halt: _callOff,
      bestWith: (m) => profile.pairs[m.id] ?? 0,
      back: () => back,
      agreed: _befriended,
      arm: arm ?? _duelWeapon,
      time: seconds ?? _duelSeconds,
    )..addListener(_roomMoved);
    _keepRoom();
  }

  // ---- the room stays ----

  String get _roomSecret {
    final kept = store.loadRoom()?['secret'];
    if (kept is String && kept.length > 20) return kept;
    final fresh = newSecret();
    store.saveRoom({'secret': fresh});
    return fresh;
  }

  /// So long the server remembers a room in which nobody is.
  static const roomHours = 3;
  String _kept = '';

  /// The phone may close the game while he sends the code to his friend: then he comes back into the same room.
  void _keepRoom() {
    final m = meeting, now = m == null ? '' : '${m.wanted} ${m.host} ${m.mode.index} $together';
    if (now == _kept) return;
    _kept = now;
    store.saveRoom({
      'secret': _roomSecret,
      if (m != null) 'room': {'code': m.wanted, 'host': m.host, 'pair': m.pair, 'mode': m.mode.index, 'arm': m.arm ?? -1, 'len': m.time, 'name': sought, 'group': soughtGroup, 'open': together, 'at': _clock().millisecondsSinceEpoch},
    });
  }

  void _backToRoom() {
    final r = store.loadRoom()?['room'];
    if (r is! Map) return;
    final code = r['code'], at = r['at'], age = at is int ? _clock().millisecondsSinceEpoch - at : -1;
    if (code is! String || roomIn(code) != code || age < 0 || age > roomHours * 3600000) return;
    _enterRoom(code: code, host: r['host'] == true, pair: r['pair'] == true, mode: switch (r['mode']) { final int i when i > 0 && i < Play.values.length => Play.values[i], _ => Play.team }, arm: switch (r['arm']) { final int a when a >= 0 && a < duelArms => a, _ => null }, seconds: r['len'] is num ? (r['len'] as num).toDouble() : null, group: r['group'] == true, name: r['name'] is String ? cleanName(r['name'] as String) : '');
    together = r['open'] == true;
    _keepRoom();
  }

  int _seenCount = 1;
  bool _seenReady = false;

  void _roomMoved() {
    final m = meeting;
    if (m == null) return;
    // a room that is gone, or full, while he does not look at it: nothing to tell
    if (m.trouble != null && m.trouble != NoRoom.old && !together) {
      _leaveRoom();
      return notifyListeners();
    }
    if (!inRoom && !sharing && (m.count > _seenCount || m.mateReady && !_seenReady)) {
      sfx.play('pick', volume: 0.9);
      buzz(2);
      roomNews.value++;
    }
    _seenCount = m.count;
    _seenReady = m.mateReady;
    _keepRoom();
    notifyListeners();
  }

  void _leaveRoom() {
    meeting
      ?..removeListener(_roomMoved)
      ..leave();
    meeting = null;
    sought = '';
    _keepRoom();
  }

  /// Closes the page. The room stays, and his friend can come in, until he gives it up.
  void hideTogether() {
    together = false;
    if (meeting?.trouble != null) _leaveRoom();
    meeting?.setReady(false);
    _keepRoom();
    notifyListeners();
  }

  /// He gives the room up: his friend is told.
  void cancelRoom() {
    _leaveRoom();
    notifyListeners();
  }

  void _startShared(Shared p) {
    _done = [];
    duel = p is LiveDuel ? Duel.live(p) : null;
    together = true;
    sim = p.now;
    notifyListeners();
  }

  /// The friend had turned away in the moment it began.
  void _callOff() {
    sim = null;
    duel = null;
    notifyListeners();
  }

  /// Nothing on the way pays and there are no medals: how far the two of them came, and the prize of the day for playing with a friend.
  RunResult _endTogether(Sim s) {
    final id = meeting?.mate?.id ?? '', before = s.loadout.bestRoad;
    if (id.isNotEmpty) profile.walkedWith(id, s.metres);
    final online = profile.payOnline(today, s.time);
    store.saveProfile(profile);
    return RunResult(s, bonus: 0, missions: [..._done], newBest: before > 0 && s.metres > before, bestBefore: before.toDouble(), online: online);
  }

  /// The words that go with the link to his room.
  String get roomText => '${s.roomMessage(meeting!.code!, meeting!.mode, meeting!.time)}\n${roomLink(meeting!.code!)}';

  /// Straight into a level, from the results.
  void playLevel(int i, {bool hard = false}) {
    profile.chooseLevel(i, hard: hard);
    newRun();
  }

  void continueRun() {
    final old = saved;
    if (old == null) return;
    // built again, so upgrades bought since then count
    final day = old.daily;
    sim = Sim.fromJson(old.toJson(), day == null ? profile.loadout(old.era.id) : Daily(day).loadout(best: profile.bestOn(day), aimLine: profile.aimLine));
    // it is being played now; the stored copy stays until the next save
    saved = null;
    _done = [];
    notifyListeners();
  }

  /// Called every few seconds, on pause and when the app is hidden.
  void saveRun() {
    final s = sim;
    if (s == null || s.phase == Phase.won || s.phase == Phase.lost) return;
    // a duel has no second half: both played it in one go. And a run with a friend is live
    if (!s.duel && !s.team) store.saveRun(s);
    store.saveProfile(profile);
  }

  void leaveRun() {
    final s = sim!;
    if (sharing) {
      // out of this run, and back in the room
      sim = null;
      duel = null;
      together = true;
      return meeting!.quit();
    }
    saveRun();
    if (!s.duel) saved = Sim.fromJson(s.toJson(), s.loadout);
    sim = null;
    duel = null;
    notifyListeners();
  }

  void restartRun() {
    final s = sim!;
    if (s.duel) return _duelAgain();
    profile.payCollected(s);
    _walked(s);
    sim = null;
    if (s.daily != null) return newDaily();
    profile.endless = s.endless;
    if (s.stage != null) profile.chooseLevel(s.stage!.index, hard: s.hard);
    newRun();
  }

  /// Pays the run at once, so closing the app on the results loses nothing.
  /// [first] counts the last missions of the run.
  RunResult finishRunAfter(VoidCallback first) {
    first();
    profile.countPlayed(today, sim!.team ? sim!.me.headKills : sim!.headshots);
    if (sim!.duel) return _endDuel(sim!);
    if (sim!.team) return _endTogether(sim!);
    final s = sim!, day = s.daily, stars = day == null ? 0 : profile.starsOn(day);
    final before = day != null ? profile.bestOn(day).toDouble() : (s.endless ? profile.road.toDouble() : (s.stage == null ? profile.best[s.era.id] : 0.0)), now = s.endless ? s.metres.toDouble() : s.distance;
    if (s.stage != null && s.phase == Phase.won) countMission(MissionKind.levels, 1);
    final firstWin = !s.endless && s.phase == Phase.won && (s.stage?.last ?? true) && profile.wins[s.era.id] == 0;
    final row = profile.winRow, bonus = profile.payRun(s);
    _walked(s);
    // new stars for his country
    if (profile.land.isNotEmpty) online?.sync();
    store.saveProfile(profile);
    store.clearRun();
    return RunResult(s, bonus: bonus, missions: [..._done], newBest: now > before && before > 0.02, bestBefore: before, opened: firstWin ? _openedBy(s.era.id) : const [], starsBefore: stars, prize: s.stage == null ? null : profile.prize, week: day == null ? (0, 0) : profile.weekWon, row: (row, profile.winRow));
  }

  /// What the first win of a world brings.
  List<(String, String)> _openedBy(int era) => [
        if (era + 1 < eras.length) ('ic_journey', s.eraName(era + 1)),
        if (era == 0) ('ic_road', s.road),
        if (era == 0) ('wp_$firstGun', s.weaponName(firstGun)),
        for (final w in weapons)
          if (w.afterEra == era) ('wp_${w.id}', s.weaponName(w.id)),
        ('ic_medal', s.hardLevels),
        for (final (i, h) in heroes.indexed)
          if (h.afterEra == era) ('ic_medal', s.heroName(i)),
      ];

  /// The words that go with a result he shows his friends: how far he came,
  /// and where they can try it.
  String shareText(RunResult r) {
    final d = r.daily, metres = r.sim.metres;
    if (d == null) return '${s.roadMessage(metres)}\n$gameLink';
    final got = d.stars(metres);
    return '${s.dailyMessage(dayText(d.day), metres, '★' * got + '☆' * (3 - got))}\n$gameLink';
  }

  /// A day of the daily challenge as "24/12".
  static String dayText(int day) {
    final date = DateTime.fromMillisecondsSinceEpoch(day * 86400000, isUtc: true);
    return '${date.day}/${date.month}';
  }

  /// The same kind of run once more, from the results.
  void again() {
    final s = sim!;
    if (sharing) {
      // back to the room, and he is ready there
      sim = null;
      duel = null;
      together = true;
      meeting?.setReady(true);
      return notifyListeners();
    }
    if (s.duel) return _duelAgain();
    if (s.stage != null) return playLevel(s.stage!.index, hard: s.hard);
    // he may have looked at another world before he went on with this road
    profile.endless = s.endless;
    newRun();
  }

  void closeResults() {
    // Home, and the room waits
    together = false;
    _keepRoom();
    sim = null;
    duel = null;
    notifyListeners();
  }

  /// Returns the missions this finished.
  List<Mission> countMission(MissionKind kind, int value) {
    final done = profile.advance(kind, value);
    _done.addAll(done);
    // the last hit of a run can come after the run was paid and saved
    if (done.isNotEmpty) store.saveProfile(profile);
    return done;
  }

  // ---- home ----

  /// The upgrade to talk about on the results screen: what can be bought now,
  /// or else what is closest.
  (Upgrade, int missing) get nextGoal {
    for (final u in Upgrade.values) {
      if (profile.canBuy(u)) return (u, 0);
    }
    final u = Upgrade.values.reduce((a, b) => profile.cost(a) <= profile.cost(b) ? a : b);
    return (u, math.max(0, profile.cost(u) - profile.gold));
  }

  /// The next star prize of a world: the stars still missing for it and its
  /// gold. Null when all three are taken.
  (int missing, int gold)? starGoal(int world) {
    final step = profile.starTaken[world];
    if (step >= starGoals.length) return null;
    return (math.max(0, starGoals[step] - profile.starsIn(world)), starPrize(world, step).$1);
  }

  void resetProgress() {
    profile.reset();
    saved = null;
    store.clearRun();
    changed();
  }
}

/// Gives every widget the app object.
class AppScope extends InheritedNotifier<App> {
  const AppScope({super.key, required App app, required super.child}) : super(notifier: app);

  static App of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Without following its changes: for taps and for the start of a widget.
  static App read(BuildContext c) => c.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
