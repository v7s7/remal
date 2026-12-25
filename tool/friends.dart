import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:rimal2/core/bot.dart';
import 'package:rimal2/core/duel.dart';
import 'package:rimal2/core/ladder.dart';
import 'package:rimal2/core/profile.dart';

/// Computer friends for the lists, to test the game against the server on this
/// computer (`node server/dev.js`). Never point it at a real server.
///
///     dart run tool/friends.dart                a new group, prints its code
///     dart run tool/friends.dart ABCD23         they join the group ABCD23
const _server = 'http://localhost:8787';
const _friends = [('عبود', 2, 0, 2, 0.95, 1240), ('سعود', 3, 1, 0, 0.8, 830), ('بو يوسف', 4, 0, 3, 0.55, 610), ('خالد', 1, 1, 0, 0.2, 200)];

Future<void> main(List<String> args) async {
  final today = dayNumber(DateTime.now()), first = today - 7 + weekEnds(today);
  var code = args.firstOrNull;
  for (final (i, (name, hero, outfit, frame, skill, metres)) in _friends.indexed) {
    Future<Map<String, dynamic>> post(String path, [Map<String, dynamic> more = const {}]) async {
      final r = await http.post(Uri.parse('$_server$path'),
          headers: {'Authorization': 'Bearer testfriend0$i.${'$i' * 24}', 'Content-Type': 'application/json'},
          body: jsonEncode({'rules': duelRules, 'day': today, 'me': {'name': name, 'hero': hero, 'outfit': outfit, 'frame': frame, 'road': metres * 2, 'stars': metres ~/ 14, 'wins': i * 3}, ...more}));
      if (r.statusCode != 200) throw '${r.statusCode} ${r.body}';
      return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    }

    if (code == null) {
      code = ((await post('/v1/groups', {'name': 'ربع الجمعة'}))['groups'] as List).last['code'] as String;
    } else {
      await post('/v1/groups/$code/join');
    }
    final days = [
      for (var d = first; d <= today; d++)
        if ((d + i) % 4 != 0 || d == today)
          () {
            final r = playDuel(skill, daySeed(d), hero: hero, outfit: outfit);
            return {'day': d, 'points': r.points, 'run': r.code};
          }(),
    ];
    await post('/v1/sync', {'days': days, 'month': {'month': monthOf(today), 'metres': metres}});
    stdout.writeln('$name: ${days.map((d) => d['points']).join(' + ')}');
  }
  stdout.writeln('#g=$code');
}
