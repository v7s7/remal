import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rimal2/app/app.dart';
import 'package:rimal2/app/online.dart';
import 'package:rimal2/core/ladder.dart';

/// Stands in for the server in the tests of the app: the same questions and the
/// same answers, but no rules of its own. Those are tested in `server/`.
class FakeLists {
  /// Friends by group: id, name, hero, frame, points of today, of the week, metres, medals.
  final Map<String, Map<String, dynamic>> groups = {};
  final Map<String, String> runs = {};
  final List<(String path, Map<String, dynamic> body)> asked = [];
  bool down = false;
  String? refuse;

  Online call(App app) => Online(profile: app.profile, store: app.store, today: () => app.today, address: 'http://lists', client: MockClient(_answer));

  static Map<String, dynamic> friend(String id, String name, {int hero = 0, int outfit = 0, int frame = 0, int today = 0, int week = 0, int metres = 0, List<int> medals = const [0, 0, 0], List<int> last = const [0, 0], int road = 0, int stars = 0, int wins = 0}) =>
      {'id': id, 'name': name, 'hero': hero, 'outfit': outfit, 'frame': frame, 'week': week, 'played': 1, 'today': today, 'metres': metres, 'medals': medals, 'last': last, 'road': road, 'stars': stars, 'wins': wins};

  void group(String code, String name, List<Map<String, dynamic>> friends) => groups[code] = {'code': code, 'name': name, 'owner': friends.isEmpty ? 'me' : friends.first['id'], 'members': [...friends]};

  Future<http.Response> _answer(http.Request q) async {
    http.Response say(Object j, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(j)), status);
    if (down) throw http.ClientException('no way');
    final body = q.body.isEmpty ? <String, dynamic>{} : jsonDecode(q.body) as Map<String, dynamic>, path = q.url.path, parts = path.split('/');
    asked.add((path, body));
    if (refuse case final r?) return say({'error': r}, 409);
    if (q.method == 'GET') {
      if (path == '/v1/run') return runs[q.url.queryParameters['player']] == null ? say({'error': 'run'}, 404) : say({'run': runs[q.url.queryParameters['player']], 'points': 1});
      final g = groups[parts[3]];
      return g == null ? say({'error': 'group'}, 404) : say({'name': g['name'], 'owner': (g['members'] as List).firstOrNull?['name'] ?? '', 'count': (g['members'] as List).length});
    }
    final me = q.headers['Authorization']!.split(' ')[1].split('.').first, who = body['me'] as Map<String, dynamic>, day = body['day'] as int;
    List members(String code) => groups[code]!['members'] as List;
    if (path == '/v1/delete') {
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
    return say({'day': day, 'groups': [for (final g in groups.values) if ((g['members'] as List).any((m) => m['id'] == me)) g]});
  }
}
