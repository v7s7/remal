import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/balance.dart';
import '../core/duel.dart';
import '../core/faces.dart';
import '../core/ladder.dart';
import '../core/lands.dart';
import '../core/profile.dart';
import 'store.dart';

/// Where the server of the friends' lists is (`--dart-define=API=https://…`).
/// While there is none, a player sees nothing of the lists.
const apiAddress = String.fromEnvironment('API');

enum Board { week, month }

/// Why the last question to the server brought nothing.
/// [out]: his login is not known (any more). [busy]: asked too often, or too
/// many new players at once: a minute later it works again.
/// [admin] and [code]: he is not the owner, or his code is wrong (`live.dart`).
enum Trouble { offline, old, full, tooMany, gone, out, busy, admin, code, server }

/// Somebody in a list, as the server knows him.
class Ranked {
  Ranked(Map<String, dynamic> j)
      : id = j['id'] as String,
        name = cleanName(j['name'] as String),
        hero = _within(j['hero'], heroes.length),
        outfit = _within(j['outfit'], outfitPrices.length),
        frame = _within(j['frame'], frameNames.length),
        // an older server sends none: the head of his hero
        face = _within(j['face'], faces.length + 1),
        road = j['road'] as int? ?? 0,
        stars = j['stars'] as int? ?? 0,
        wins = j['wins'] as int? ?? 0,
        land = _land(j['land']),
        medals = (j['medals'] as List? ?? const [0, 0, 0]).cast<int>();

  /// A newer game may have heroes that this one does not know.
  static int _within(Object? v, int n) => v is int && v >= 0 && v < n ? v : 0;
  static String _land(Object? v) => v is String && landOf.containsKey(v) ? v : '';

  final String id, name, land;
  final int hero, outfit, frame, face;

  /// Furthest metres ever on the Endless Road, stars, and duels won.
  final int road, stars, wins;

  /// First, second and third places of all weeks and months, in all his groups.
  final List<int> medals;
}

/// One friend in a group.
class Friend extends Ranked {
  Friend(super.j)
      : week = j['week'] as int,
        played = j['played'] as int,
        today = j['today'] as int,
        metres = j['metres'] as int,
        last = (j['last'] as List).cast<int>();

  final int week, played, today, metres;

  /// His place in the last week and the last month, 0 for none.
  final List<int> last;

  int score(Board b) => b == Board.week ? week : metres;
}

/// The best of a country or of the world, and where he stands in it.
class Top {
  Top(Map<String, dynamic> j)
      : at = j['at'] as int? ?? 0,
        count = j['count'] as int? ?? 0,
        next = switch (j['next']) { {'name': final String name, 'need': final int need} => (cleanName(name), need), _ => null },
        best = [for (final r in j['top'] as List) Ranked(r as Map<String, dynamic>)];

  /// His place, or 0 while he has no star or has not chosen a country.
  final int at, count;

  /// Who is just above him, and how many stars or metres are missing to pass him.
  final (String name, int need)? next;
  final List<Ranked> best;
}

/// Two countries against each other for a week: the new stars of the best 20
/// players of each. His own country is always the first.
class Match {
  Match(Map<String, dynamic> j)
      : a = j['a'] as String,
        b = j['b'] as String,
        x = j['x'] as int,
        y = j['y'] as int,
        days = j['days'] as int,
        best = [for (final side in j['best'] as List) [for (final r in side as List) Ranked(r as Map<String, dynamic>)]];

  final String a, b;
  final int x, y, days;
  final List<List<Ranked>> best;
}

/// The lists of his country, of the world and of the countries.
class World {
  World(Map<String, dynamic> j)
      : land = Ranked._land(j['land']),
        stars = j['stars'] as int?,
        mine = j['mine'] == null ? null : Top(j['mine'] as Map<String, dynamic>),
        all = Top(j['all'] as Map<String, dynamic>),
        // a server from before 2027 has none
        roads = switch (j['far']) { {'mine': final Map<String, dynamic>? mine, 'all': final Map<String, dynamic> all} => (mine: mine == null ? null : Top(mine), all: Top(all)), _ => null },
        lands = [
          for (final l in j['lands'] as List)
            if (l case {'land': final String land, 'stars': final int stars} when landOf.containsKey(land)) (land, stars),
        ],
        need = switch (j['few']) { {'need': final int n} => n, _ => 0 },
        match = switch (j['match']) { final Map<String, dynamic> m when landOf.containsKey(m['a']) && landOf.containsKey(m['b']) => Match(m), _ => null };

  final String land;

  /// His stars as the server counts them: after many at once it needs a few
  /// days. His place and what is missing to the next one go with this number.
  final int? stars;
  final Top? mine;
  final Top all;

  /// The same two lists by the furthest metres on the Endless Road.
  final ({Top? mine, Top all})? roads;

  /// The average stars of the best players of every country, from the top.
  final List<(String land, int stars)> lands;

  /// So many players his country needs before it stands among the countries,
  /// or 0 when it does.
  final int need;
  final Match? match;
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

  /// Null while this server has no lists of the world.
  World? world;

  /// Everybody in his groups once, by stars.
  List<Ranked> get friends => {for (final g in groups) for (final f in g.friends) f.id: f as Ranked}.values.toList()..sort((a, b) => b.stars != a.stars ? b.stars - a.stars : b.road - a.road);

  /// The same by the furthest metres. Who has never walked the road stands at the end.
  List<Ranked> get walkers => friends..sort((a, b) => b.road != a.road ? b.road - a.road : b.stars - a.stars);

  /// He is in a group or plays for a country. Of anybody else the server
  /// knows nothing.
  bool get takesPart => groups.isNotEmpty || profile.land.isNotEmpty;

  /// His own medals, as the server counted them.
  List<int> get medals => [for (final g in groups) ...g.friends].where((f) => f.id == me).firstOrNull?.medals ?? const [0, 0, 0];

  /// The day the lists on the screen belong to.
  int listDay = 0;
  Trouble? trouble;
  DateTime? _asked;

  /// The list he looks at.
  Group? get group => groups.where((g) => g.code == _l.group).firstOrNull ?? groups.firstOrNull;
  void choose(Group g) {
    _l.group = g.code;
    store.saveProfile(profile);
    notifyListeners();
  }

  void _read(Map<String, dynamic> j) {
    try {
      final got = [for (final g in j['groups'] as List) Group(g as Map<String, dynamic>)];
      final lists = j['world'] == null ? null : World(j['world'] as Map<String, dynamic>);
      listDay = j['day'] as int;
      groups = got;
      world = lists;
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

  Map<String, dynamic> get _me => {'name': profile.name, 'hero': profile.hero, 'outfit': profile.outfits[profile.hero], 'frame': profile.frame, 'face': profile.face, 'road': profile.road, 'stars': profile.starTotal, 'wins': profile.duelsWon, 'land': profile.land};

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
    if (!takesPart && !now) return Future.value();
    final last = _asked;
    if (!now && !_l.unsent && _said == profile.starTotal && last != null && DateTime.now().difference(last).inSeconds < 20) return Future.value();
    return _next ??= _send('/v1/sync', {});
  }

  /// The stars that the server knows.
  int _said = -1;

  /// Opens the lists. Who takes no part looks at them without a word about
  /// himself.
  Future<void> look() async {
    if (takesPart) return sync();
    _waiting++;
    notifyListeners();
    final (j, why) = await _ask('/v1/world');
    _waiting--;
    // he may have chosen his country in the meantime
    if (!takesPart) {
      // a server without these lists does not know the question: no trouble,
      // the page then shows his friends
      trouble = why == Trouble.offline ? why : null;
      try {
        if (j != null) world = j['world'] == null ? null : World(j['world'] as Map<String, dynamic>);
      } catch (e) {
        debugPrint('Could not read the lists of the world: $e');
      }
    }
    notifyListeners();
  }

  /// He chose his country, and is in its list from now on.
  Future<void> playFor(String land) {
    profile.chooseLand(land, today());
    store.saveProfile(profile);
    return sync(now: true);
  }

  /// A name that hurts somebody: this phone shows it no more, and the server
  /// hears about it. True when that has arrived: who takes no part himself only
  /// hides it here.
  Future<bool> report(Ranked who) async {
    profile.hide(who.id);
    store.saveProfile(profile);
    notifyListeners();
    if (_l.id.isEmpty) return false;
    return (await ask('/v1/report', {'who': who.id, 'why': 'name'})).$1 != null;
  }

  /// How somebody in a list is called, or '' when he has no name here.
  String nameOf(Ranked who) => profile.hidden.contains(who.id) ? '' : who.name;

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
        world = null;
        profile.land = '';
      } else {
        _said = (news['me'] as Map)['stars'] as int;
        // only what was really in this letter: he may have played on meanwhile
        for (final d in news['days'] as List) {
          final mine = _l.days[(d as Map)['day']];
          if (mine != null && mine.points == d['points']) mine.sent = true;
        }
        if (news['month'] case {'month': final int m, 'metres': final int to} when m == _l.month && to == _l.metres) _l.monthSent = true;
        _read(j);
        // the server counts the days between two countries too
        if (world?.land case final land? when land.isNotEmpty) profile.land = land;
      }
      store
        ..saveLists(takesPart ? j : null)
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

  /// How the owner has set the game (`live.dart`). Says nothing about who asks.
  Future<Map<String, dynamic>?> how(String query) async {
    try {
      final r = await _http.get(Uri.parse('$address/v1/now$query')).timeout(const Duration(seconds: 12));
      return r.statusCode == 200 ? jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic> : null;
    } catch (_) {
      return null;
    }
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
      return (null, switch (j['error']) { 'old' => Trouble.old, 'full' => Trouble.full, 'groups' => Trouble.tooMany, 'group' => Trouble.gone, 'login' => Trouble.out, 'admin' => Trouble.admin, 'code' => Trouble.code, 'busy' => Trouble.busy, _ => Trouble.server });
    } on FormatException {
      return (null, Trouble.server);
    } catch (_) {
      return (null, Trouble.offline);
    }
  }

  // ---- groups ----

  /// His groups before one that he made without hearing an answer.
  Set<String>? _unsure;

  /// When only the answer was lost, the group is there already: he looks before
  /// he makes it a second time.
  Future<bool> make(String name) async {
    if (_unsure case final had?) {
      if (!await _send('/v1/sync', {})) return false;
      _unsure = null;
      if (groups.where((g) => g.owner == me && !had.contains(g.code)).firstOrNull case final g?) {
        choose(g);
        return true;
      }
    }
    final had = {for (final g in groups) g.code}, made = await _join('/v1/groups', {'name': name});
    if (!made && trouble == Trouble.offline) _unsure = had;
    return made;
  }

  Future<bool> join(String code) => _join('/v1/groups/$code/join', {}, code);

  /// The group he made or joined is the one he sees next.
  Future<bool> _join(String path, Map<String, dynamic> more, [String? code]) async {
    final had = {for (final g in groups) g.code};
    if (!await _send(path, more)) return false;
    final g = groups.where((g) => code == null ? !had.contains(g.code) : g.code == code).firstOrNull;
    if (g != null) choose(g);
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
    world = null;
    // signed out, he would stand in his country's list a second time
    profile.land = '';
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
