import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rimal/app/app.dart';
import 'package:rimal/app/cloud.dart';
import 'package:rimal/app/online.dart';
import 'package:rimal/app/sign_in.dart';
import 'package:rimal/core/ladder.dart';

/// Stands in for the server in the tests of the app: the same questions and the
/// same answers, but no rules of its own. Those are tested in `server/`.
class FakeLists {
  /// Friends by group: id, name, hero, frame, points of today, of the week, metres, medals.
  final Map<String, Map<String, dynamic>> groups = {};
  final Map<String, String> runs = {};
  final List<(String path, Map<String, dynamic> body)> asked = [];
  bool down = false;

  /// The letters arrive, but no answer comes back.
  bool mute = false;

  /// Everybody who plays for a country. Null: this server has no lists of the
  /// world, like the real one before they were switched on.
  List<Map<String, dynamic>>? people;

  /// Like the real one since January 2027: the lists of the road too.
  bool roads = true;

  /// This many make a country a part of the countries.
  int enough = 3;
  Map<String, dynamic>? match;

  static Map<String, dynamic> citizen(String id, String name, String land, int stars, {int hero = 0, int outfit = 0, int frame = 0, int? face, int road = 0, int wins = 0, List<int> medals = const [0, 0, 0]}) =>
      {'face': ?face, 'id': id, 'name': name, 'land': land, 'stars': stars, 'hero': hero, 'outfit': outfit, 'frame': frame, 'road': road, 'wins': wins, 'medals': medals};

  Map<String, dynamic>? _world(String me, [String? land]) {
    final all = people;
    if (all == null) return null;
    Map<String, dynamic> top(Iterable<Map<String, dynamic>> of, [String by = 'stars']) {
      final list = [...of]..sort((a, b) => (b[by] as int) - (a[by] as int)), at = list.indexWhere((p) => p['id'] == me);
      return {'at': at + 1, 'count': list.length, 'next': at < 1 ? null : {'name': list[at - 1]['name'], 'need': (list[at - 1][by] as int) - (list[at][by] as int) + 1}, 'top': list.take(50).toList()};
    }

    final mine = land ?? all.where((p) => p['id'] == me).firstOrNull?['land'] as String? ?? '', count = {for (final p in all) p['land'] as String: all.where((q) => q['land'] == p['land']).length};
    final lands = [for (final MapEntry(key: l, value: n) in count.entries) if (n >= enough) {'land': l, 'count': n, 'stars': all.where((p) => p['land'] == l).fold(0, (a, p) => a + (p['stars'] as int)) ~/ n}]..sort((a, b) => (b['stars'] as int) - (a['stars'] as int));
    final walkers = all.where((p) => (p['road'] as int) > 0);
    return {
      if (roads) 'far': {'mine': mine.isEmpty ? null : top(walkers.where((p) => p['land'] == mine), 'road'), 'all': top(walkers, 'road')},
      'land': mine, 'mine': mine.isEmpty ? null : top(all.where((p) => p['land'] == mine)), 'all': top(all), 'lands': lands, 'few': mine.isEmpty || count[mine]! >= enough ? null : {'count': count[mine], 'need': enough}, 'match': match,
    };
  }

  /// The accounts: Apple's or Google's word for him, and what is saved.
  final Map<String, ({String player, int rev, String? save})> logins = {};

  /// The secrets of his phones that are signed in.
  final Map<String, Set<String>> phones = {};

  /// A server from before `/v1/logout`.
  bool before = false;

  /// Who signs in next; null: he closes the window.
  String? person = 'aziz';
  final List<Way> signed = [];

  Cloud keep(App app) => Cloud(online: app.online!, restart: app.goOnWith, free: () => app.sim == null, ways: Way.values, signer: (way) async {
        signed.add(way);
        return person == null ? null : Pass(person!, nonce: 'n', code: way == Way.apple ? 'c' : null);
      });

  String? refuse;

  /// How the owner has set the game, the code for his page, and who has used it.
  String walk = 'ahead';

  /// What the phones said when they asked for it.
  final List<String> nows = [];
  String? code;
  final Set<String> owners = {};

  Online call(App app) => Online(profile: app.profile, store: app.store, today: () => app.today, address: 'http://lists', client: MockClient((q) async {
        final a = await _answer(q);
        return mute ? throw http.ClientException('lost') : a;
      }));

  static Map<String, dynamic> friend(String id, String name, {int hero = 0, int outfit = 0, int frame = 0, int? face, int today = 0, int week = 0, int metres = 0, List<int> medals = const [0, 0, 0], List<int> last = const [0, 0], int road = 0, int stars = 0, int wins = 0}) =>
      {'face': ?face, 'id': id, 'name': name, 'hero': hero, 'outfit': outfit, 'frame': frame, 'week': week, 'played': 1, 'today': today, 'metres': metres, 'medals': medals, 'last': last, 'road': road, 'stars': stars, 'wins': wins};

  void group(String code, String name, List<Map<String, dynamic>> friends) => groups[code] = {'code': code, 'name': name, 'owner': friends.isEmpty ? 'me' : friends.first['id'], 'members': [...friends]};

  Future<http.Response> _answer(http.Request q) async {
    http.Response say(Object j, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(j)), status);
    if (down) throw http.ClientException('no way');
    final body = q.body.isEmpty ? <String, dynamic>{} : jsonDecode(q.body) as Map<String, dynamic>, path = q.url.path, parts = path.split('/');
    if (path == '/v1/now') {
      nows.add(q.url.query);
      return say({'day': 0, 'now': {'walk': walk}});
    }
    asked.add((path, body));
    if (refuse case final r?) return say({'error': r}, 409);
    final [who0, secret, ...] = [...?q.headers['Authorization']?.split(' ')[1].split('.'), '', ''];
    if (phones[who0] case final his? when path != '/v1/login' && !his.contains(secret)) return say({'error': 'login'}, 401);
    if (path == '/v1/logout') {
      if (before) return say({'error': 'path'}, 404);
      if (!logins.values.any((l) => l.player == who0)) return say({'error': 'login'}, 403);
      body['others'] == true ? phones[who0] = {secret} : phones[who0]?.remove(secret);
      return say({'out': true});
    }
    if (path == '/v1/login') {
      final id = who0, l = logins.putIfAbsent('${body['kind']}:${body['token']}', () => (player: id, rev: 0, save: null));
      (phones[l.player] ??= {}).add(secret);
      return say({'player': l.player, 'rev': l.rev, 'save': ?l.save});
    }
    if (path == '/v1/save') {
      final id = q.headers['Authorization']!.split(' ')[1].split('.').first, at = logins.entries.where((e) => e.value.player == id).firstOrNull;
      if (at == null) return q.method == 'GET' ? say({'rev': 0}) : say({'error': 'login'}, 403);
      final l = at.value, rev = body['rev'] as int? ?? int.parse(q.url.queryParameters['rev']!);
      if (rev != l.rev) return say({'rev': l.rev, 'save': l.save, if (q.method == 'POST') 'other': true});
      if (q.method == 'POST') logins[at.key] = (player: id, rev: rev + 1, save: body['save'] as String);
      return say({'rev': logins[at.key]!.rev});
    }
    if (path == '/v1/admin') {
      if (body['code'] case final String c) {
        if (code == null || c.replaceAll('-', '').toUpperCase() != code) return say({'error': 'code'}, 403);
        code = null;
        owners.add(who0);
      }
      if (!owners.contains(who0)) return say({'error': 'admin'}, 403);
      if (body['set'] case {'walk': final String w}) walk = w;
      return say({
        ...const {'day': 0, 'week': 214, 'month': 388, 'fresh': 23, 'players': 1240, 'logins': 95, 'groups': 31, 'road': 40, 'hidden': 2},
        'days': const [18, 22, 31, 27, 35, 44, 52, 41, 47, 58, 66, 61, 74, 87], 'builds': const [['ios 14', 61], ['android 14', 26]], 'now': {'walk': walk},
      });
    }
    if (q.method == 'GET') {
      if (path == '/v1/world') return say({'day': 0, 'world': _world('')});
      if (path == '/v1/run') return runs[q.url.queryParameters['player']] == null ? say({'error': 'run'}, 404) : say({'run': runs[q.url.queryParameters['player']], 'points': 1});
      final g = groups[parts[3]];
      return g == null ? say({'error': 'group'}, 404) : say({'name': g['name'], 'owner': (g['members'] as List).firstOrNull?['name'] ?? '', 'count': (g['members'] as List).length});
    }
    final me = q.headers['Authorization']!.split(' ')[1].split('.').first, who = body['me'] as Map<String, dynamic>, day = body['day'] as int;
    List members(String code) => groups[code]!['members'] as List;
    if (path == '/v1/report') return say({'told': true});
    if (people case final all? when who['land'] != '') {
      all
        ..removeWhere((p) => p['id'] == me)
        ..add({'id': me, 'medals': [0, 0, 0], ...who});
    }
    if (path == '/v1/delete') {
      people?.removeWhere((p) => p['id'] == me);
      logins.removeWhere((_, l) => l.player == me);
      for (final g in groups.keys) {
        members(g).removeWhere((m) => m['id'] == me);
      }
      return say({'gone': true});
    }
    if (path == '/v1/groups') {
      final code = 'NEW${234 + groups.length}';
      group(code, body['name'] as String, [friend(me, who['name'] as String)]);
    } else if (parts.length == 5) {
      final code = parts[3], all = members(code);
      if (parts[4] == 'join' && !all.any((m) => m['id'] == me)) all.add(friend(me, who['name'] as String));
      if (parts[4] == 'leave') all.removeWhere((m) => m['id'] == me);
      if (parts[4] == 'remove') all.removeWhere((m) => m['id'] == body['player']);
    }
    for (final g in groups.values) {
      for (final m in g['members'] as List) {
        if (m['id'] != me) continue;
        m.addAll(who);
        for (final d in body['days'] as List) {
          if (d['day'] == day) {
            m['week'] = (m['week'] as int) - (m['today'] as int) + (d['points'] as int);
            m['today'] = d['points'];
          }
        }
        if (body['month'] case {'month': final int at, 'metres': final int to} when at == monthOf(day)) m['metres'] = to;
      }
    }
    return say({'day': day, 'groups': [for (final g in groups.values) if ((g['members'] as List).any((m) => m['id'] == me)) g], 'world': _world(me)});
  }
}
