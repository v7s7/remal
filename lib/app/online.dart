import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/balance.dart';
import '../core/duel.dart';
import '../core/ladder.dart';
import '../core/profile.dart';
import 'store.dart';

/// Where the server of the friends' lists is (`--dart-define=API=https://…`).
/// While there is none, a player sees nothing of the lists.
const apiAddress = String.fromEnvironment('API');

enum Board { week, month }

/// Why the last question to the server brought nothing.
/// [out]: his login is not known (any more).
enum Trouble { offline, old, full, tooMany, gone, out, server }

/// One friend in a group, as the server knows him.
class Friend {
  Friend(Map<String, dynamic> j)
      : id = j['id'] as String,
        name = cleanName(j['name'] as String),
        hero = _within(j['hero'], heroes.length),
        outfit = _within(j['outfit'], outfitPrices.length),
        frame = _within(j['frame'], frameNames.length),
        week = j['week'] as int,
        played = j['played'] as int,
        today = j['today'] as int,
        metres = j['metres'] as int,
        road = j['road'] as int? ?? 0,
        stars = j['stars'] as int? ?? 0,
        wins = j['wins'] as int? ?? 0,
        medals = (j['medals'] as List).cast<int>(),
        last = (j['last'] as List).cast<int>();

  /// A newer game may have heroes that this one does not know.
  static int _within(Object? v, int n) => v is int && v >= 0 && v < n ? v : 0;

  final String id, name;
  final int hero, outfit, frame, week, played, today, metres;

  /// Furthest metres ever on the Endless Road, stars, and duels won.
  final int road, stars, wins;

  /// First, second and third places of all weeks and months, in all his groups.
  final List<int> medals;

  /// His place in the last week and the last month, 0 for none.
  final List<int> last;

  int score(Board b) => b == Board.week ? week : metres;
}

class Group {
  Group(Map<String, dynamic> j)
      : code = j['code'] as String,
        name = j['name'] as String,
        owner = j['owner'] as String,
        friends = [for (final m in j['members'] as List) Friend(m as Map<String, dynamic>)];

  final String code, name, owner;
  final List<Friend> friends;

  /// The list from the top. Equal scores share a place.
  List<(int place, Friend)> ranked(Board b) {
    final all = [...friends]..sort((x, y) => y.score(b) != x.score(b) ? y.score(b) - x.score(b) : x.id.compareTo(y.id));
    return [for (final f in all) (1 + all.where((o) => o.score(b) > f.score(b)).length, f)];
  }

  /// The one just above [id] and what is missing to pass him. Null at the top.
  (Friend, int)? next(Board b, String id) {
    final me = friends.where((f) => f.id == id).firstOrNull?.score(b) ?? 0;
    final above = [for (final f in friends) if (f.score(b) > me) f]..sort((x, y) => x.score(b) - y.score(b));
    return above.isEmpty ? null : (above.first, above.first.score(b) - me + 1);
  }
}

/// Who asks him to join: shown before he says yes.
class GroupCard {
  const GroupCard(this.code, this.name, this.owner, this.count);
  final String code, name, owner;
  final int count;
}

/// Talks to the server. Without internet the last lists stay on the screen and
/// what he played is sent the next time.
class Online extends ChangeNotifier {
  Online({required this.profile, required this.store, required this.today, this.address = apiAddress, http.Client? client}) : _http = client ?? http.Client() {
    final old = store.loadLists();
    if (old != null) _read(old);
  }

  final Profile profile;
  final Store store;
  final int Function() today;
  final String address;
  final http.Client _http;

  Ladder get _l => profile.ladder;
  String get me => _l.id;

  List<Group> groups = [];

  /// His own medals, as the server counted them.
  List<int> get medals => [for (final g in groups) ...g.friends].where((f) => f.id == me).firstOrNull?.medals ?? const [0, 0, 0];

  /// The day the lists on the screen belong to.
  int listDay = 0;
  Trouble? trouble;
  DateTime? _asked;

  /// The list he looks at.
  Group? get group => groups.where((g) => g.code == _l.group).firstOrNull ?? groups.firstOrNull;
  void look(Group g) {
    _l.group = g.code;
    store.saveProfile(profile);
    notifyListeners();
  }

  void _read(Map<String, dynamic> j) {
    try {
      final got = [for (final g in j['groups'] as List) Group(g as Map<String, dynamic>)];
      listDay = j['day'] as int;
      groups = got;
    } catch (e) {
      debugPrint('Could not read the lists: $e');
    }
  }

  /// Nobody signs up: the game makes a number and a secret for itself, the
  /// first time it needs one.
  void _name() {
    if (_l.id.isNotEmpty && _l.key.isNotEmpty) return;
    final r = math.Random.secure();
    const letters = 'abcdefghijklmnopqrstuvwxyz0123456789';
    _l
      ..id = [for (var i = 0; i < 12; i++) letters[r.nextInt(36)]].join()
      ..key = base64Url.encode([for (var i = 0; i < 18; i++) r.nextInt(256)]);
    store.saveProfile(profile);
  }

  Map<String, dynamic> get _me => {'name': profile.name, 'hero': profile.hero, 'outfit': profile.outfits[profile.hero], 'frame': profile.frame, 'road': profile.road, 'stars': profile.starCount, 'wins': profile.duelsWon};

  Map<String, dynamic> _news() => {
        'rules': duelRules,
        'day': today(),
        'me': _me,
        'days': [for (final MapEntry(key: day, value: d) in _l.days.entries) if (!d.sent) {'day': day, 'points': d.points, 'run': d.run}],
        if (!_l.monthSent) 'month': {'month': _l.month, 'metres': _l.metres},
      };

  /// Letters go one after the other, so that no answer overtakes another.
  Future<void> _line = Future.value();
  int _waiting = 0;
  bool get busy => _waiting > 0;

  /// A letter with everything new that has not left yet: one is enough.
  Future<void>? _next;

  /// Sends what is new and brings the lists. [now] does not wait: normally
  /// nothing is asked twice within 20 seconds.
  Future<void> sync({bool now = false}) {
    // who is in no group has nothing to send and nobody to look at
    if (groups.isEmpty && !now) return Future.value();
    final last = _asked;
    if (!now && !_l.unsent && last != null && DateTime.now().difference(last).inSeconds < 20) return Future.value();
    return _next ??= _send('/v1/sync', {});
  }

  /// Everything that changes something answers with all his lists.
  Future<bool> _send(String path, Map<String, dynamic> more) {
    final before = _line, done = () async {
      await before;
      _next = null;
      return _deliver(path, more);
    }();
    _line = done;
    _waiting++;
    notifyListeners();
    return done;
  }

  Future<bool> _deliver(String path, Map<String, dynamic> more) async {
    _name();
    final news = _news();
    final (j, why) = await _ask(path, {...news, ...more});
    trouble = why;
    _waiting--;
    if (j != null) {
      _asked = DateTime.now();
      if (path == '/v1/delete') {
        groups = [];
      } else {
        // only what was really in this letter: he may have played on meanwhile
        for (final d in news['days'] as List) {
          final mine = _l.days[(d as Map)['day']];
          if (mine != null && mine.points == d['points']) mine.sent = true;
        }
        if (news['month'] case {'month': final int m, 'metres': final int to} when m == _l.month && to == _l.metres) _l.monthSent = true;
        _read(j);
      }
      store
        ..saveLists(groups.isEmpty ? null : j)
        ..saveProfile(profile);
    }
    notifyListeners();
    return j != null;
  }

  /// A question about his login or his saved progress (`cloud.dart`).
  Future<(Map<String, dynamic>?, Trouble?)> ask(String path, [Map<String, dynamic>? more]) {
    _name();
    return _ask(path, more == null ? null : {'rules': duelRules, 'day': today(), 'me': _me, ...more});
  }

  /// He signed in: from now on this phone speaks for that player.
  void become(String player) {
    if (_l.id == player) return;
    _l.id = player;
    store.saveProfile(profile);
    sync(now: true);
  }

  Future<(Map<String, dynamic>?, Trouble?)> _ask(String path, [Map<String, dynamic>? body]) async {
    try {
      final uri = Uri.parse('$address$path'), headers = {if (_l.id.isNotEmpty) 'Authorization': 'Bearer ${_l.id}.${_l.key}'};
      final r = await (body == null ? _http.get(uri, headers: headers) : _http.post(uri, headers: {...headers, 'Content-Type': 'application/json'}, body: jsonEncode(body))).timeout(const Duration(seconds: 12));
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      if (r.statusCode == 200) return (j, null);
      return (null, switch (j['error']) { 'old' => Trouble.old, 'full' => Trouble.full, 'groups' => Trouble.tooMany, 'group' => Trouble.gone, 'login' => Trouble.out, _ => Trouble.server });
    } on FormatException {
      return (null, Trouble.server);
    } catch (_) {
      return (null, Trouble.offline);
    }
  }

  // ---- groups ----

  Future<bool> make(String name) => _join('/v1/groups', {'name': name});
  Future<bool> join(String code) => _join('/v1/groups/$code/join', {}, code);

  /// The group he made or joined is the one he sees next.
  Future<bool> _join(String path, Map<String, dynamic> more, [String? code]) async {
    final had = {for (final g in groups) g.code};
    if (!await _send(path, more)) return false;
    final g = groups.where((g) => code == null ? !had.contains(g.code) : g.code == code).firstOrNull;
    if (g != null) look(g);
    return true;
  }

  Future<bool> leave(Group g) => _send('/v1/groups/${g.code}/leave', {});
  Future<bool> remove(Group g, Friend f) => _send('/v1/groups/${g.code}/remove', {'player': f.id});

  /// Takes everything about him off the server. The next time he joins a group
  /// he is somebody new.
  Future<bool> forget({String? apple}) async {
    if (_l.id.isEmpty) return true;
    if (!await _send('/v1/delete', {'apple': ?apple})) return false;
    part();
    return true;
  }

  /// This phone is nobody again.
  void part() {
    groups = [];
    store.saveLists(null);
    _l.id = _l.key = _l.group = '';
    // a new start sends what he has again
    for (final d in _l.days.values) {
      d.sent = d.points == 0;
    }
    _l.monthSent = _l.metres == 0;
    store.saveProfile(profile);
    notifyListeners();
  }

  Future<(GroupCard?, Trouble?)> peek(String code) async {
    final (j, why) = await _ask('/v1/groups/$code');
    return (j == null ? null : GroupCard(code, j['name'] as String, cleanName(j['owner'] as String? ?? ''), j['count'] as int), why);
  }

  /// He has read it. That there is no connection stays true.
  void calm() {
    if (trouble != Trouble.offline) trouble = null;
  }

  // ---- who walks beside him ----

  final Map<String, DuelRun> _runs = {};

  /// The friend whose points on the road of the day are the next to beat, or
  /// null when nobody in this group is ahead of him.
  Friend? get ahead {
    if (listDay != today()) return null;
    final mine = _l.pointsOn(listDay), all = [...?group?.friends.where((f) => f.id != me && f.today > mine)]..sort((a, b) => a.today - b.today);
    return all.firstOrNull;
  }

  String _runOf(Friend f) => '${f.id} $listDay ${f.today}';

  /// His run, when it is already here.
  DuelRun? runOf(Friend f) => _runs[_runOf(f)];

  /// Brings the run of [ahead], so that starting does not have to wait for it.
  Future<void> fetchAhead() async {
    final f = ahead, day = listDay;
    if (f == null || runOf(f) != null) return;
    final key = _runOf(f);
    final (j, _) = await _ask('/v1/run?player=${f.id}&day=$day');
    try {
      final r = j == null ? null : DuelRun.read(j['run'] as String);
      if (r == null || r.seed != daySeed(day)) return;
      _runs[key] = DuelRun(seed: r.seed, name: f.name, hero: r.hero, outfit: r.outfit, frame: r.frame, picks: r.picks, aims: r.aims);
      notifyListeners();
    } on OldDuel {
      // he plays another version of the game: then nobody walks along
    }
  }
}
