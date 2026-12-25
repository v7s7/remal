import 'dart:math' as math;

import 'duel.dart';

/// The friends' lists. The week counts skill: every day has one road, the same
/// for everybody, with three tries that count, and the best five days add up.
/// The month counts the furthest metres on the Endless Road. `server/worker.js`
/// has the same numbers, and `test/ladder_test.dart` compares them.
const int ladderTries = 3, countedDays = 5;

/// Weeks begin on Sunday, months on their first day.
int weekOf(int day) => (day + 4) ~/ 7;
int monthOf(int day) {
  final d = DateTime.fromMillisecondsSinceEpoch(day * 86400000, isUtc: true);
  return d.year * 12 + d.month - 1;
}

int weekEnds(int day) => (weekOf(day) + 1) * 7 - 4 - day;
int monthEnds(int day) {
  final d = DateTime.fromMillisecondsSinceEpoch(day * 86400000, isUtc: true);
  return DateTime.utc(d.year, d.month + 1).millisecondsSinceEpoch ~/ 86400000 - day;
}

/// The road of a day. The weapon changes every day and the world too, so
/// every pair of them comes once in 24 days.
int daySeed(int day) => 24 * ((day * 7919 + 4243) % 89000000) + 8 * (day % 3) + day % 8;

/// His best five days.
int weekScore(Iterable<int> points) => ([...points]..sort((a, b) => b - a)).take(countedDays).fold(0, (a, b) => a + b);

/// What he did on the road of one day.
class DayBest {
  DayBest({this.tries = 0, this.points = 0, this.run = '', this.sent = true});

  /// Tries that he has begun. Leaving one halfway does not bring it back.
  int tries, points;

  /// The code of his best run, so that a friend can walk beside it.
  String run;
  bool sent;
}

/// His side of the lists, as it is kept on the phone.
class Ladder {
  /// Made by the game itself: nobody signs up. The key never leaves the phone
  /// except to prove who he is.
  String id = '', key = '';

  /// The list he looked at last.
  String group = '';
  final Map<int, DayBest> days = {};
  int month = 0, metres = 0;
  bool monthSent = true;

  int triesLeft(int day) => math.max(0, ladderTries - (days[day]?.tries ?? 0));
  int pointsOn(int day) => days[day]?.points ?? 0;
  int weekOn(int day) => weekScore([for (final e in days.entries) if (weekOf(e.key) == weekOf(day)) e.value.points]);
  int metresOn(int day) => monthOf(day) == month ? metres : 0;
  bool get unsent => !monthSent || days.values.any((d) => !d.sent);

  /// Takes one of the tries of this day. False when there is none left.
  bool begin(int day) {
    if (triesLeft(day) == 0) return false;
    days.putIfAbsent(day, DayBest.new).tries++;
    return true;
  }

  /// True when it was his best of that day.
  bool record(int day, int points, String run) {
    final d = days.putIfAbsent(day, DayBest.new);
    if (points <= d.points) return false;
    d
      ..points = points
      ..run = run
      ..sent = false;
    return true;
  }

  bool walked(int day, int to) {
    final m = monthOf(day);
    if (to <= metresOn(day)) return false;
    month = m;
    metres = to;
    monthSent = false;
    return true;
  }

  /// Forgets what no list takes any more, and days from a wrong clock.
  void tidy(int today) {
    days.removeWhere((day, _) => weekOf(day) < weekOf(today - 1) || day > today + 7);
    if (month > monthOf(today + 1)) {
      month = metres = 0;
      monthSent = true;
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id, 'key': key, 'group': group,
        'days': [for (final MapEntry(key: day, value: d) in days.entries) [day, d.tries, d.points, d.run, d.sent]],
        'month': [month, metres, monthSent],
      };

  void load(Object? j) {
    if (j is! Map) return;
    id = j['id'] as String? ?? '';
    key = j['key'] as String? ?? '';
    group = j['group'] as String? ?? '';
    for (final d in j['days'] as List? ?? const []) {
      if (d case [final int day, final int tries, final int points, final String run, final bool sent]) days[day] = DayBest(tries: tries, points: points, run: run, sent: sent);
    }
    if (j['month'] case [final int m, final int to, final bool sent]) {
      month = m;
      metres = to;
      monthSent = sent;
    }
  }
}

/// The weapon of the road of a day.
int dayArm(int day) => duelArm(daySeed(day));
