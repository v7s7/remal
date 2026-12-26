import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/strings.dart';
import '../app/together.dart';
import '../core/sim.dart';
import '../core/team.dart';
import '../game/run_game.dart';
import 'duel.dart';
import 'faces.dart';
import 'figures.dart';
import 'friends.dart' show sendText;
import 'kit.dart';
import 'pages.dart';

String mateName(S s, Mate? m) => m == null || m.name.isEmpty ? s.friend : m.name;

/// Where two friends meet before they walk one road together: first a room or a code, then the two of
/// them side by side, until both are ready.
class TogetherPage extends StatefulWidget {
  const TogetherPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<TogetherPage> createState() => _TogetherPageState();
}

class _TogetherPageState extends State<TogetherPage> {
  final _button = GlobalKey();
  String _code = '';
  bool _wrong = false, _sent = false;

  /// Kept, so that the line stays while he writes in it.
  late final bool _nameless = AppScope.read(context).profile.name.isEmpty;

  void _enter(App app) => roomIn(_code) == null ? setState(() => _wrong = true) : app.meet(roomIn(_code));

  Future<void> _send(App app) async {
    if (await sendText(app, app.roomText, _button) && mounted) setState(() => _sent = true);
  }

  static Widget _wide(String text, VoidCallback? tap, {Key? key, List<Color> colors = Look.red, double height = 56, double size = 25, bool pulse = false}) =>
      Chunky(key: key, height: height, width: double.infinity, colors: colors, pulse: pulse, onTap: tap, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: size)));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, m = app.meeting;
    return GamePage(
      title: s.together,
      onBack: widget.onBack,
      child: m == null ? _start(app) : (m.trouble != null ? _noRoom(app, m.trouble!) : _room(app, m)),
    );
  }

  /// Make a room, or go into one. What he writes in stands on the left: on an upright phone the keyboard
  /// covers the right half.
  Widget _start(App app) {
    final s = app.s;
    Widget box(List<Widget> children) => Expanded(
          child: Container(
            constraints: const BoxConstraints(maxHeight: 268),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: BoxDecoration(color: const Color(0x33C98A2E), borderRadius: BorderRadius.circular(14)),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        );
    return Column(children: [
      FittedBox(fit: BoxFit.scaleDown, child: Words(s.togetherRule, size: 17, weight: 600, color: Look.brown)),
      const SizedBox(height: 12),
      Row(textDirection: TextDirection.ltr, crossAxisAlignment: CrossAxisAlignment.start, children: [
        box([
          Words(s.haveCode, size: 22, big: true),
          const SizedBox(height: 10),
          LineField(
              hint: s.codeHint,
              letters: 80,
              onText: (v) => setState(() {
                    _code = v;
                    _wrong = false;
                  }),
              onDone: () => _enter(app)),
          SizedBox(height: 26, child: _wrong ? Center(child: Words(s.wrongCode, size: 14, weight: 700, color: const Color(0xFFB02B17))) : null),
          _wide(s.enterRoom, () => _enter(app), colors: Look.teal, height: 50, size: 22),
        ]),
        const SizedBox(width: 16),
        box([
          Words(s.makeRoom, size: 22, big: true),
          const SizedBox(height: 10),
          // his friend should see who it is
          if (_nameless) ...[NameField(onDone: () {}), const SizedBox(height: 26)] else SizedBox(height: 72, child: Center(child: myAvatar(app, size: 58))),
          _wide(s.invite, app.meet, height: 50, size: 24, pulse: true),
        ]),
      ]),
    ]);
  }

  Widget _noRoom(App app, NoRoom why) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Words(app.s.noRoom(why), size: 20, weight: 700, align: TextAlign.center),
          const SizedBox(height: 18),
          SizedBox(width: 260, child: _wide(app.s.close, app.closeTogether, colors: Look.teal, size: 22)),
        ]),
      );

  Widget _room(App app, Meeting m) {
    final s = app.s, code = m.code, mate = m.mate, name = mateName(s, mate), here = m.there && !m.left;
    // one line at most: what the two of them wait for
    final line = !m.linked
        ? s.connecting
        : (m.left ? s.mateLeft(name) : (mate == null ? s.waitsFriend : (!here ? s.waitsFor(name) : (m.ready && !m.mateReady ? s.waitsFor(name) : s.togetherRule))));
    return Column(children: [
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final tall = (box.maxHeight - 48).clamp(90.0, 210.0);
          Widget one(Widget figure, String name, bool ready, {bool pale = false}) => Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Opacity(opacity: pale ? 0.45 : 1, child: SizedBox(height: tall, child: figure)),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 34,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        InkWords(name, size: 22),
                        if (ready) ...[const SizedBox(width: 9), PopIn(child: _Tick(s.ready))],
                      ]),
                    ),
                  ),
                ]),
              );
          final me = one(HeroView(hero: m.me.hero, outfit: m.me.outfit, arm: app.profile.arm, height: tall * 0.8), myName(app), m.ready);
          return Row(textDirection: TextDirection.ltr, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (mate == null) one(_Empty(tall), s.friend, false) else one(HeroView(hero: mate.hero, outfit: mate.outfit, arm: 0, height: tall * 0.8), name, m.mateReady, pale: !here),
            SizedBox(
              width: 250,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Words(s.roomCode, size: 16, weight: 600, color: Look.brown),
                SizedBox(
                  height: 54,
                  child: code == null
                      ? null
                      : Semantics(
                          label: code,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [for (final c in code.split('')) Padding(padding: const EdgeInsets.symmetric(horizontal: 3.5), child: InkWords(c, size: 40, color: Look.gold))]),
                          ),
                        ),
                ),
                if (_sent && mate == null) PopIn(child: Words(s.linkCopied, size: 14, weight: 700, color: const Color(0xFF4E7F1E))),
              ]),
            ),
            me,
          ]);
        }),
      ),
      SizedBox(height: 32, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Words(line, size: 17, weight: 600, color: Look.brown)))),
      const SizedBox(height: 4),
      SizedBox(
        width: 340,
        child: mate == null || m.left
            ? _wide(s.sendInvite, code == null ? null : () => _send(app), key: _button, pulse: !_sent)
            : _wide(m.ready ? s.notReady : s.ready, () => m.setReady(!m.ready), colors: m.ready ? Look.teal : Look.red, pulse: !m.ready && here),
      ),
    ]);
  }
}

/// The place where the friend will stand.
class _Empty extends StatelessWidget {
  const _Empty(this.tall);

  final double tall;

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: tall * 0.52,
          height: tall * 0.52,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x33C98A2E), border: Border.all(color: const Color(0x99A5601E), width: 3)),
          child: SignIcon(Sign.plus, size: tall * 0.2, color: Look.brown),
        ),
      );
}

class _Tick extends StatelessWidget {
  const _Tick(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(label: label, child: const SignIcon(Sign.check, size: 24, color: Color(0xFF8CC63F)));
}

// ---- during the run ----

/// Both friends, how many each has beaten, and how far they are.
class TeamBar extends StatelessWidget {
  const TeamBar(this.game, {super.key});

  final RunGame game;

  @override
  Widget build(BuildContext context) {
    final sim = game.sim, app = game.app, s = app.s, t = game.team!, m = t.mate, boss = sim.boss, best = sim.loadout.bestRoad;
    Widget side(Widget picture, String name, Fighter f, {bool end = false}) {
      final words = SizedBox(
        width: 66,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: end ? CrossAxisAlignment.start : CrossAxisAlignment.end, children: [
          FittedBox(fit: BoxFit.scaleDown, child: InkWords(name, size: 14.5, width: 3.2)),
          InkWords('${f.kills}', size: 21),
        ]),
      );
      final pic = Padding(padding: const EdgeInsets.symmetric(horizontal: 13), child: Opacity(opacity: f.away ? 0.45 : 1, child: picture));
      return Row(mainAxisSize: MainAxisSize.min, children: end ? [pic, words] : [words, pic]);
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        side(myAvatar(app, size: 36), myName(app), sim.me, end: true),
        const SizedBox(width: 8),
        Pill(pad: const EdgeInsets.fromLTRB(10, 1, 10, 2), child: SizedBox(width: 74, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.metres(sim.metres), size: 23))))),
        const SizedBox(width: 8),
        side(Avatar(hero: m.hero, outfit: m.outfit, frame: m.frame, face: m.face, size: 36), mateName(s, m), sim.fighters[t.other]),
      ]),
      if (boss != null && sim.phase != Phase.choosing)
        SizedBox(
          width: 280,
          child: Column(children: [
            InkWords(s.enemyName(boss.def.id), size: 18),
            const SizedBox(height: 2),
            InkBar(value: boss.hp / boss.maxHp, height: 17, colors: Look.red),
          ]),
        )
      else if (best > 20 && !sim.passedBest && sim.phase != Phase.choosing)
        InkWords(s.pairBest(best), size: 13, color: Look.gold, width: 3.2),
    ]);
  }
}

/// What the friend does, or that nothing is heard of him: one line in the middle.
class TeamNews extends StatelessWidget {
  const TeamNews(this.game, {super.key});

  final RunGame game;

  @override
  Widget build(BuildContext context) {
    final t = game.team!, s = game.app.s, name = mateName(s, t.mate), linked = game.app.meeting?.linked ?? false;
    final text = t.broken
        ? s.runsDiffer
        : t.outside
            ? s.comingBack
            : !linked && t.quiet > 2 && !t.alone
                ? s.noLine
                : t.hisPause && !t.alone
                    ? s.matePaused(name)
                    : (t.waiting || t.hisTurn) && t.quiet > 1 && !t.alone
                        ? s.waitsFor(name)
                        : t.hisTurn && !t.alone
                            ? s.mateChooses(name)
                            : null;
    if (text == null) return const SizedBox();
    return PopIn(
      key: ValueKey(text),
      child: Pill(
        pad: const EdgeInsets.fromLTRB(22, 6, 22, 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          InkWords(text, size: 25),
          // how long until he goes on alone
          if ((t.waiting || t.hisTurn) && t.quiet > 1 && linked && !t.outside && !t.hisPause) InkWords('${(teamPatience - t.quiet).clamp(0, teamPatience).ceil()}', size: 30, color: Look.gold),
        ]),
      ),
    );
  }
}

// ---- the result ----

/// How far the two came, and how many each of them has beaten.
class TeamResult extends StatelessWidget {
  const TeamResult({super.key, required this.result});

  final RunResult result;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, sim = result.sim, m = app.meeting, best = result.bestBefore.round(), mate = m?.mate, name = mateName(s, mate), gone = m == null || m.left;
    Widget one(Widget picture, String name, Fighter f) => Expanded(
          child: Column(children: [
            Padding(padding: const EdgeInsets.fromLTRB(0, 14, 0, 24), child: picture),
            FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 20, big: true)),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Pic('ic_marksman', width: 24, height: 24), const SizedBox(width: 7), InkWords('${f.kills}', size: 30)]),
          ]),
        );
    final other = sim.fighters[1 - sim.seat];
    return Stack(alignment: Alignment.center, children: [
      const Shade(alpha: 0.66),
      if (result.newBest) const IgnorePointer(child: OverflowBox(maxWidth: 1200, maxHeight: 1200, child: Rays(size: 1000))),
      Padding(
        padding: Stage.of(context).safe.copyWith(top: 8, bottom: 8),
        child: PopIn(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              InkWords(s.metres(sim.metres), size: 58, gradient: const [Color(0xFFFFF7C2), Color(0xFFF29A1F)]),
              Panel(
                width: 520,
                pad: const EdgeInsets.fromLTRB(26, 16, 26, 20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (result.newBest)
                    InkWords(s.newPairBest, size: 24, color: Look.gold)
                  else if (best > 20)
                    Words(s.pairBest(best), size: 17, weight: 700, color: Look.brown),
                  Row(children: [
                    one(myAvatar(app, size: 66), myName(app), sim.me),
                    one(mate == null ? Avatar(hero: other.loadout.hero, outfit: other.loadout.outfit, size: 66) : Avatar(hero: mate.hero, outfit: mate.outfit, frame: mate.frame, face: mate.face, size: 66), name, other),
                  ]),
                  if (gone) ...[const SizedBox(height: 8), Words(s.mateLeft(name), size: 16, weight: 600, color: Look.brown)],
                  const SizedBox(height: 14),
                  Row(children: [
                    if (!gone) ...[Expanded(flex: 4, child: _TogetherPageState._wide(s.tryAgain, app.again, pulse: true)), const SizedBox(width: 10)],
                    Expanded(flex: 2, child: _TogetherPageState._wide(s.home, app.closeResults, colors: Look.teal, size: 20)),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }
}
