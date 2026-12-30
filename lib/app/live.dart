import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/ladder.dart';
import 'online.dart';
import 'store.dart';

/// The number of this build, the same as in `pubspec.yaml` (a test looks after that). The owner sees which ones are played.
const buildNumber = 21;

/// The numbers on the page of the owner.
class Numbers {
  Numbers(Map<String, dynamic> j)
      : days = (j['days'] as List).cast<int>(),
        week = j['week'] as int,
        month = j['month'] as int,
        fresh = j['fresh'] as int,
        players = j['players'] as int,
        logins = j['logins'] as int,
        groups = j['groups'] as int,
        hidden = j['hidden'] as int,
        builds = [for (final b in j['builds'] as List) ((b as List)[0] as String, b[1] as int)];

  /// Phones on each of the last 14 days, today is the last. A phone that played on three days of a week counts once in [week].
  final List<int> days;
  final int week, month;

  /// Phones that came today for the first time.
  final int fresh;

  /// Players in the lists, those who signed in, groups of friends, and names that wait for him.
  final int players, logins, groups, hidden;
  final List<(String build, int phones)> builds;
  int get today => days.last;
}

/// What the owner chooses for all players while they play, and his own page for it (`server/live.js`).
///
/// Every phone asks when the game opens, when it comes back, before a run and now and then during one, and keeps the last
/// answer for the time without internet. The server says how often: with many players less often, because the free plan
/// has a limit for a day.
class Live extends ChangeNotifier {
  Live({required this.online, required this.store, required this.today, required bool played}) {
    final j = store.loadLive();
    _back = j?['walk'] == 'back';
    admin = j?['admin'] == true;
    _day = j?['day'] as int? ?? -1;
    // a player from before this was counted is not a new one
    _known = j != null || played;
  }

  final Online online;
  final Store store;
  final int Function() today;

  /// Everybody walks backwards.
  bool get back => _back;
  bool _back = false;

  /// This phone has opened the page of the owner before. The server decides every time.
  bool admin = false;

  Numbers? numbers;
  Trouble? trouble;
  bool busy = false;

  /// The last day this phone was counted.
  int _day = -1;
  bool _known = false;
  DateTime? _asked;
  int _every = 120;

  void _keep() => store.saveLive({'walk': _back ? 'back' : 'ahead', 'day': _day, if (admin) 'admin': true});

  void _take(Object? now) {
    if (now case {'walk': final String w}) _back = w == 'back';
  }

  static String get _os => kIsWeb ? 'web' : switch (defaultTargetPlatform) { TargetPlatform.iOS => 'ios', TargetPlatform.android => 'android', _ => 'other' };

  /// [playing]: he is in the middle of a run, and this comes all the time.
  Future<void> ask({bool playing = false}) async {
    final last = _asked;
    if (last != null && DateTime.now().difference(last).inSeconds < (playing ? _every : 30)) return;
    _asked = DateTime.now();
    final d = today(), first = d != _day;
    final j = await online.how(!first ? '' : '?d${_day < 0 || weekOf(d) != weekOf(_day) ? '&w' : ''}${_day < 0 || monthOf(d) != monthOf(_day) ? '&m' : ''}${_known ? '' : '&n'}&b=$_os$buildNumber');
    if (j == null) return;
    if (j['every'] case final int s) _every = s.clamp(60, 7200);
    final was = _back;
    _take(j['now']);
    if (!first && was == _back) return;
    _day = d;
    _known = true;
    _keep();
    notifyListeners();
  }

  // ---- the owner ----

  /// Who has signed in may be the owner on a new phone: the settings ask once, and then his page stands there by itself.
  Future<void> look() async {
    if (admin || _looked) return;
    _looked = true;
    await manage();
    trouble = null;
  }

  bool _looked = false;

  /// Brings the numbers; with a [code] he becomes the owner, with [walkBack] he changes it for everybody. True when it worked.
  Future<bool> manage({String? code, bool? walkBack}) async {
    if (busy) return false;
    busy = true;
    // a page asks for it while it is being built
    scheduleMicrotask(notifyListeners);
    final (j, why) = await online.ask('/v1/admin', {'code': ?code, if (walkBack != null) 'set': {'walk': walkBack ? 'back' : 'ahead'}});
    busy = false;
    trouble = why;
    if (j != null) {
      admin = true;
      numbers = Numbers(j);
      _take(j['now']);
      _keep();
    } else if (why == Trouble.admin && admin) {
      admin = false;
      _keep();
    }
    notifyListeners();
    return j != null;
  }
}
