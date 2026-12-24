import '../core/balance.dart';
import 'app.dart';

/// Test hook, only in builds made with `--dart-define=HOOK=true`. It reads the
/// address of the web page, so a bot or a screenshot can start anywhere:
/// `?bot=0.6&era=1&seed=3&lang=en&gold=900&weapon=5&rate=3&screen=run&tutorial=1`
const hookOn = bool.fromEnvironment('HOOK');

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
  if (era > 0) p.wins[0] = 1;
  p.era = era;
  final best = number('best');
  if (best != null) p.best[era] = best / 100;
  if (h.containsKey('tutorial')) p.tutorialDone = h['tutorial'] != '1';
  if (h['screen'] == 'run') app.newRun(seed: number('seed') ?? 1);
}
