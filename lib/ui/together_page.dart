import 'dart:async';
import 'dart:math' as math;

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

  /// He wants to write a code.
  bool _writes = false;

  /// He has pressed "invite": as soon as the room has its code, the phone asks whom to send it to.
  bool _inviting = false;

  /// Kept, so that the line stays while he writes in it.
  late final bool _nameless = AppScope.read(context).profile.name.isEmpty;

  void _enter(App app) => roomIn(_code) == null ? setState(() => _wrong = true) : app.meet(roomIn(_code));

  void _invite(App app) {
    _inviting = true;
    app.meet();
  }

  Future<void> _send(App app) async {
    if (await sendText(app, app.roomText, _button) && mounted) setState(() => _sent = true);
  }

  static Widget _wide(String text, VoidCallback? tap, {Key? key, List<Color> colors = Look.red, double height = 56, double size = 25, bool pulse = false}) =>
      Chunky(key: key, height: height, width: double.infinity, colors: colors, pulse: pulse, onTap: tap, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: size)));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), m = app.meeting;
    if (_inviting && m != null && (m.code != null || m.trouble != null)) {
      _inviting = false;
      if (m.code != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _send(app) : null);
    }
    return GamePage(
      title: app.s.together,
      onBack: widget.onBack,
      scene: const Pic('bg_home', fit: BoxFit.cover, align: Alignment(0.3, 1)),
      child: m?.trouble != null ? _noRoom(app, m!.trouble!) : _desert(app, m),
    );
  }

  Widget _noRoom(App app, NoRoom why) => Center(
        child: Slab(
          pad: const EdgeInsets.fromLTRB(30, 20, 30, 22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Words(app.s.noRoom(why), size: 20, weight: 700, align: TextAlign.center),
            const SizedBox(height: 18),
            SizedBox(width: 260, child: _wide(app.s.close, app.closeTogether, colors: Look.teal, size: 22)),
          ]),
        ),
      );

  /// The two stand in the evening sun: he himself in front, and behind him his friend, or the shadow of one who is missing.
  /// What he writes in stands on the left: on an upright phone the keyboard covers the right half.
  Widget _desert(App app, Meeting? m) {
    final s = app.s, p = app.profile, code = m?.code, mate = m?.mate, here = m != null && m.there && !m.left, name = mateName(s, mate);
    final best = p.pairs.values.fold(0, math.max), far = mate == null ? (m == null ? best : 0) : p.pairs[mate.id] ?? 0;
    // one line at most: what the two of them wait for
    final line = m == null || here && !(m.ready && !m.mateReady)
        ? s.togetherRule
        : (!m.linked ? s.connecting : (m.left ? s.mateLeft(name) : (mate == null ? s.waitsFriend : s.waitsFor(name))));
    return LayoutBuilder(builder: (context, box) {
      final room = pageRoom(Stage.of(context)), w = box.maxWidth, h = box.maxHeight, foot = room.bottom + 88.0, tall = math.min(h - foot - 52, h * 0.62), card = m == null && (_writes || _nameless);
      final middle = w / 2 + (card ? 150 : 0), apart = math.min(150.0, w * 0.17);
      Widget stands(Key key, double x, Widget figure, Widget over) => AnimatedPositioned(
            key: key,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            left: x - 110,
            width: 220,
            bottom: foot,
            height: tall + 40,
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              // over his head, not over the end of his bow
              Transform.translate(offset: Offset(-tall * 0.13, 0), child: SizedBox(height: 34, child: FittedBox(fit: BoxFit.scaleDown, child: over))),
              const SizedBox(height: 4),
              Expanded(
                child: Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
                  Positioned(bottom: -5, child: Container(width: tall * 0.52, height: 13, decoration: const BoxDecoration(color: Color(0x553A1D0E), borderRadius: BorderRadius.all(Radius.elliptical(80, 7))))),
                  figure,
                ]),
              ),
            ]),
          );
      Widget named(String name, bool ready) => Row(mainAxisSize: MainAxisSize.min, children: [InkWords(name, size: 23), if (ready) ...[const SizedBox(width: 9), PopIn(child: _Tick(s.ready))]]);
      return Stack(fit: StackFit.expand, children: [
        // his friend walks in from behind
        stands(
          const ValueKey('friend'),
          middle - apart,
          mate == null
              ? _Missing(hero: p.hero == 1 ? 0 : 1, height: tall, onTap: m == null ? () => _invite(app) : null)
              : TweenAnimationBuilder<double>(
                  key: ValueKey(mate.id),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, child) => Opacity(opacity: v * (here ? 1 : 0.45), child: Transform.translate(offset: Offset(-130 * (1 - v), 0), child: child)),
                  child: HeroView(hero: mate.hero, outfit: mate.outfit, arm: 0, height: tall),
                ),
          mate == null ? const SizedBox() : named(name, m!.mateReady),
        ),
        stands(const ValueKey('me'), middle + apart, HeroView(hero: m?.me.hero ?? p.hero, outfit: m?.me.outfit ?? p.outfits[p.hero], arm: p.arm, height: tall), named(myName(app), m?.ready ?? false)),
        if (far > 20) Positioned(left: middle - apart + 25, width: 2 * apart - 105, top: 12, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Pill(pad: const EdgeInsets.fromLTRB(16, 2, 16, 4), child: InkWords(s.pairBest(far), size: 17, color: Look.gold))))),
        if (code != null && mate == null) Positioned(left: middle - apart + 14, width: 2 * apart - 96, top: 14, child: PopIn(child: _Plate(code, label: s.roomCode, below: _sent ? s.linkCopied : null))),
        if (card) Positioned(left: room.left, top: 14, width: 316, child: _card(app)),
        Positioned(
          left: room.left,
          right: room.right,
          bottom: room.bottom,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(height: 26, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(line, size: 18.5, width: 3.6)))),
            const SizedBox(height: 4),
            if (m == null)
              Row(mainAxisAlignment: MainAxisAlignment.center, textDirection: TextDirection.ltr, children: [
                if (!_writes) ...[SizedBox(width: 200, child: _wide(s.haveCode, () => setState(() => _writes = true), colors: Look.teal, height: 54, size: 21)), const SizedBox(width: 14)],
                SizedBox(width: 300, child: _wide(s.invite, () => _invite(app), height: 54, pulse: !_writes)),
              ])
            else
              SizedBox(
                width: 340,
                child: mate == null || m.left
                    ? _wide(s.sendInvite, code == null ? null : () => _send(app), key: _button, height: 54, pulse: !_sent)
                    : _wide(m.ready ? s.notReady : s.ready, () => m.setReady(!m.ready), height: 54, colors: m.ready ? Look.teal : Look.red, pulse: !m.ready && here),
              ),
          ]),
        ),
      ]);
    });
  }

  /// His name, when his friend would not see who it is, and the code he was sent.
  Widget _card(App app) {
    final s = app.s;
    return PopIn(
      child: Slab(
        pad: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (_nameless) NameField(onDone: () => setState(() {})),
          if (_nameless && _writes) const SizedBox(height: 10),
          if (_writes) ...[
            LineField(
                hint: s.codeHint,
                letters: 80,
                onText: (v) => setState(() {
                      _code = v;
                      _wrong = false;
                    }),
                onDone: () => _enter(app)),
            SizedBox(height: 24, child: _wrong ? Center(child: Words(s.wrongCode, size: 14, weight: 700, color: const Color(0xFFB02B17))) : null),
            _wide(s.enterRoom, () => _enter(app), colors: Look.teal, height: 50, size: 22),
          ],
        ]),
      ),
    );
  }
}

/// The code of the room on a leather plate.
class _Plate extends StatelessWidget {
  const _Plate(this.code, {required this.label, this.below});

  final String code, label;
  final String? below;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: barColors),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Look.ink, width: 2.8),
            boxShadow: const [BoxShadow(color: Color(0x553A1D0E), offset: Offset(0, 4))],
          ),
          foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: seam.withValues(alpha: 0.9), width: 1.3, strokeAlign: -5)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Words(label, size: 13.5, weight: 600, color: const Color(0xFFF3D9A4)),
            Semantics(
              label: code,
              excludeSemantics: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [for (final c in code.split('')) Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: InkWords(c, size: 34, color: Look.gold))]),
              ),
            ),
          ]),
        ),
        if (below case final b?) Padding(padding: const EdgeInsets.only(top: 5), child: PopIn(child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(b, size: 14.5, width: 3.2)))),
      ]);
}

/// The dark shape of a friend who is not there yet.
class _Missing extends StatelessWidget {
  const _Missing({required this.hero, required this.height, this.onTap});

  final int hero;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(alignment: const Alignment(-0.12, 0.05), children: [
          Opacity(opacity: 0.42, child: ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xFF3A1D0E), BlendMode.srcIn), child: HeroView(hero: hero, outfit: 0, arm: 0, height: height))),
          Container(
            width: height * 0.25,
            height: height * 0.25,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Look.gold, border: Border.all(color: Look.ink, width: 2.8)),
            child: SignIcon(Sign.plus, size: height * 0.15, color: Look.ink),
          ),
        ]),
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
      else if (sim.pairs > 0 && game.pairPulse > 0)
        Transform.scale(scale: 1 + 0.25 * game.pairPulse, child: InkWords(s.pairHits(sim.pairs), size: 15, color: const Color(0xFF7FF0DC), width: 3.4))
      else if (best > 20 && !sim.passedBest && sim.phase != Phase.choosing)
        InkWords(s.pairBest(best), size: 13, color: Look.gold, width: 3.2),
    ]);
  }
}

/// A small button at the left edge: four things he can call to his friend, without a chat.
class TeamSigns extends StatefulWidget {
  const TeamSigns(this.game, {super.key});

  final RunGame game;

  @override
  State<TeamSigns> createState() => _TeamSignsState();
}

class _TeamSignsState extends State<TeamSigns> {
  Timer? _open;

  @override
  void dispose() {
    _open?.cancel();
    super.dispose();
  }

  void _toggle() => setState(() {
        final was = _open;
        was?.cancel();
        // it closes by itself, so that it never stands in the way
        _open = was != null ? null : Timer(const Duration(seconds: 4), () => setState(() => _open = null));
      });

  void _say(int i) {
    widget.game.team!.sign(i);
    _open?.cancel();
    setState(() => _open = null);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.game.app.s;
    Widget word(int i) => Padding(
          padding: const EdgeInsets.only(right: 7, bottom: 8),
          child: Chunky(width: 98, height: 44, radius: 13, pad: const EdgeInsets.symmetric(horizontal: 7), colors: Look.amber, quiet: true, onTap: () => _say(i), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.teamSign(i), size: 19))),
        );
    return Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Chunky(onTap: _toggle, width: 46, height: 46, radius: 15, pad: EdgeInsets.zero, colors: Look.teal, label: s.teamSigns, child: const SignIcon(Sign.talk, size: 25)),
      const SizedBox(width: 9),
      if (_open != null)
        PopIn(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final row in const [[0, 1], [2, 3]]) Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [for (final i in row) word(i)]),
          ]),
        ),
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
    Widget one(Widget figure, String name) => SizedBox(
          width: 150,
          child: Column(children: [SizedBox(height: 158, child: figure), const SizedBox(height: 5), FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 21, big: true))]),
        );
    // his number on his side, that of the friend on the other, and the better one in gold
    Widget line(String pic, String what, int left, int right) {
      Widget n(int v, bool more) => SizedBox(width: 64, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: InkWords('$v', size: 29, color: more ? Look.gold : Look.cream))));
      return SizedBox(
        height: 50,
        child: Row(textDirection: TextDirection.ltr, mainAxisAlignment: MainAxisAlignment.center, children: [
          n(left, left > right),
          SizedBox(width: 84, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Pic(pic, width: 25, height: 25), FittedBox(fit: BoxFit.scaleDown, child: Words(what, size: 12.5, weight: 600, color: Look.brown))])),
          n(right, right > left),
        ]),
      );
    }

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
                width: 580,
                pad: const EdgeInsets.fromLTRB(26, 14, 26, 18),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (result.newBest)
                    InkWords(s.newPairBest, size: 24, color: Look.gold)
                  else if (best > 20)
                    Words(s.pairBest(best), size: 17, weight: 700, color: Look.brown),
                  // as they walked: he who made the room is not always the one in front, but on his own phone he stands on the right
                  Row(textDirection: TextDirection.ltr, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    one(HeroView(hero: other.loadout.hero, outfit: other.loadout.outfit, arm: other.loadout.arm, height: 150), name),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      line('ic_marksman', s.beaten, other.kills, sim.me.kills),
                      line('ic_crit', s.headsHit, other.headKills, sim.me.headKills),
                      if (sim.pairs > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(14, 1, 14, 3),
                            decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: Slab.gold), borderRadius: BorderRadius.circular(14), border: Border.all(color: Look.ink, width: 2.2)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [Words(s.hitsTogether, size: 15, weight: 700), const SizedBox(width: 9), Text('${sim.pairs}', textDirection: TextDirection.ltr, style: lalezar(23))]),
                          ),
                        ),
                    ]),
                    one(HeroView(hero: sim.me.loadout.hero, outfit: sim.me.loadout.outfit, arm: sim.me.loadout.arm, height: 150), myName(app)),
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
