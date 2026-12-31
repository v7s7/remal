import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/together.dart' show Play;
import '../core/art_data.g.dart';
import '../core/balance.dart';
import '../core/duel.dart';
import '../core/faces.dart';
import '../core/sim.dart';
import '../core/team.dart' show Mate;
import '../core/versus.dart';
import '../game/art.dart';
import '../game/run_game.dart';
import 'faces.dart';
import 'figures.dart';
import 'kit.dart';
import 'pages.dart';
import 'trainers.dart';
import 'together_page.dart' show OnlineTag, OnlineWon;

// ---- a player's picture ----

/// The picture a player chose, or the head of his hero, round and with the frame
/// he wears. [size] is the round picture; a cloth frame reaches over it by about a
/// third on every side.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.hero, required this.outfit, this.frame = 0, this.face = 0, required this.size, this.dim = false});

  Avatar.of(DuelRun r, {super.key, required this.size})
      : hero = r.hero,
        outfit = r.outfit,
        frame = r.frame,
        face = 0,
        dim = false;

  /// [face]: a number in [faces], 0 for the head of the hero.
  final int hero, outfit, frame, face;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final art = ArtScope.of(context), head = 'av_${heroes[hero].id}_$outfit', pic = faceOf(face)?.pic;
    if (pic == null) return CustomPaint(size: Size.square(size), painter: _AvatarPainter(art, head, frame, dim));
    // it comes when somebody has it; until then the head of the hero is there
    return ListenableBuilder(
      listenable: art,
      builder: (context, _) {
        if (!art.has(pic)) art.need([pic]).ignore();
        return CustomPaint(size: Size.square(size), painter: _AvatarPainter(art, art.has(pic) ? pic : head, frame, dim));
      },
    );
  }
}

class _AvatarPainter extends CustomPainter {
  const _AvatarPainter(this.art, this.pic, this.frame, this.dim);

  final Art art;
  final String pic;
  final int frame;
  final bool dim;

  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = s.width / 2, box = Rect.fromCircle(center: m, radius: r);
    final p = Paint()..filterQuality = FilterQuality.medium;
    void draw(String name, Rect to) {
      final img = art[name];
      c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), to, p);
    }

    c.drawCircle(m, r, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE7B0), Color(0xFFD98A45)]).createShader(box));
    c.save();
    c.clipPath(Path()..addOval(box));
    if (dim) p.color = const Color(0x66FFFFFF);
    draw(pic, box);
    c.restore();
    if (frame == 0) {
      c.drawCircle(m, r, Paint()..style = PaintingStyle.stroke..strokeWidth = math.max(3, r * 0.17)..color = Look.ink);
      c.drawCircle(m, r, Paint()..style = PaintingStyle.stroke..strokeWidth = math.max(1.4, r * 0.08)..color = Look.gold);
      return;
    }
    final (w, h, x, y) = frameShape[frameNames[frame]]!;
    p.color = Color(dim ? 0x66FFFFFF : 0xFFFFFFFF);
    draw('fr_${frameNames[frame]}', Rect.fromLTWH(m.dx - x * r, m.dy - y * r, w * r, h * r));
  }

  @override
  bool shouldRepaint(_AvatarPainter old) => old.pic != pic || old.frame != frame || old.dim != dim;
}

/// What the other player is called.
String rivalName(App app, DuelRun r) => r.name.isEmpty ? app.s.friend : r.name;
String myName(App app) => app.profile.name.isEmpty ? app.s.you : app.profile.name;

// ---- during the duel ----

/// All who play, their points and the clock: one against one with their names beside them, two against two in pairs, and three or four
/// for themselves with a small place for each of the others. The measures are those of [BarSize]: what he sends flies to these pictures.
class DuelBar extends StatelessWidget {
  const DuelBar(this.game, {super.key});

  final RunGame game;

  @override
  Widget build(BuildContext context) {
    final sim = game.sim, app = game.app, r = game.rival, l = game.live, left = math.max(0, (sim.length - sim.time).ceil()), mine = game.mineNow, theirs = game.hisNow;
    final last = sim.lastPart && sim.phase != Phase.won, against = l?.now.lineup!.rivals ?? const <int>[];
    Widget face(int seat) {
      final m = l!.two[seat];
      return Opacity(opacity: l.goneOf(seat) ? 0.45 : 1, child: Avatar(hero: m.hero, outfit: m.outfit, frame: m.frame, face: m.face, size: BarSize.picture));
    }

    final streak = Transform.scale(scale: 1 + 0.16 * game.streakPulse, child: _ToSend(sim));
    final Widget me, others;
    if (l != null && l.pairs) {
      final foes = [...against]..sort();
      me = _Side(picture: myAvatar(app, size: BarSize.picture), second: face(l.partner!), name: app.s.yourTeam, points: mine, pulse: math.max(game.pulses[l.seat], game.pulses[l.partner!]), leads: mine > theirs, end: true);
      others = _Side(picture: face(foes.first), second: face(foes.last), name: app.s.theirTeam, points: theirs, pulse: math.max(game.pulses[foes.first], game.pulses[foes.last]), leads: theirs > mine);
    } else {
      final self = _Side(picture: myAvatar(app, size: BarSize.picture), name: myName(app), points: mine, pulse: game.minePulse, leads: (r != null || l != null) && mine > theirs, end: true), many = l != null && against.length > 1;
      // the names of three opponents stand where his row of headshots would hang, so it hangs below himself
      me = many ? Column(mainAxisSize: MainAxisSize.min, children: [self, const SizedBox(height: 4), streak]) : self;
      if (many) {
        others = Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [for (final s in against) _Among(l.two[s], game.nameOf(s), l.pointsOf(s), pulse: game.pulses[s], leads: l.pointsOf(s) > mine && l.pointsOf(s) == theirs, gone: l.goneOf(s))]);
      } else {
        // against a friend who is live his picture, else the head of his hero
        others = r == null ? const SizedBox() : _Side(picture: l != null ? face(against.first) : Opacity(opacity: r.sim.phase == Phase.lost ? 0.5 : 1, child: Avatar.of(r.run, size: BarSize.picture)), name: rivalName(app, r.run), points: theirs, pulse: game.theirsPulse, leads: theirs > mine);
      }
    }
    // the clock stays in the middle, however many stand on one side
    final wide = l == null || against.length < 2 ? null : math.max(BarSize.alone - BarSize.clock - BarSize.gap + BarSize.picture / 2 + BarSize.edge + (l.pairs ? BarSize.second : 0), l.pairs ? 0.0 : math.max(160.0, BarSize.narrow * against.length));
    Widget half(Widget it, {required bool end}) => wide == null ? it : SizedBox(width: wide, child: Align(alignment: end ? AlignmentDirectional.topEnd : AlignmentDirectional.topStart, child: it));
    final row = Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      half(me, end: true),
      const SizedBox(width: BarSize.gap),
      Pill(
        pad: const EdgeInsets.fromLTRB(11, 1, 11, 2),
        child: SizedBox(width: 2 * BarSize.clock - 22, child: Center(child: InkWords('${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}', size: 25, color: (left <= 10 || last) && sim.phase == Phase.running ? const Color(0xFFFF8A5C) : Look.cream))),
      ),
      const SizedBox(width: BarSize.gap),
      half(others, end: false),
    ]);
    if (!sim.clash) return row;
    final alone = !(l?.pairs ?? true) && against.length > 1;
    // it hangs below the clock and does not move the row
    return Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
      row,
      Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (!alone) streak,
          if (last) ...[if (!alone) const SizedBox(width: 6), const Pill(pad: EdgeInsets.fromLTRB(8, 1, 8, 2), child: InkWords('×2', size: 17, color: Color(0xFFFF8A5C)))],
        ]),
      ),
    ]);
  }
}

/// One of two or three opponents: his picture, his points, and his name below it.
class _Among extends StatelessWidget {
  const _Among(this.who, this.name, this.points, {required this.pulse, required this.leads, required this.gone});

  final Mate who;
  final String name;
  final int points;
  final double pulse;
  final bool leads, gone;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: gone ? 0.45 : 1,
        child: SizedBox(
          width: BarSize.narrow,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 5),
            Avatar(hero: who.hero, outfit: who.outfit, frame: 0, face: who.face, size: 30),
            Transform.scale(scale: 1 + 0.22 * pulse, child: InkWords('$points', size: 19, width: 3.6, color: leads ? Look.gold : Look.cream)),
            SizedBox(width: BarSize.narrow - 6, height: 15, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(name, size: 12, width: 2.8))),
          ]),
        ),
      );
}

/// How many headshots in a row he has of those that send an enemy to his friend, and which one it will be.
class _ToSend extends StatelessWidget {
  const _ToSend(this.sim);

  final Sim sim;

  @override
  Widget build(BuildContext context) {
    final has = sim.streak % clashEvery, id = Sim.sentKind(sim.era, sim.nextKind);
    return Pill(
      pad: const EdgeInsets.fromLTRB(9, 2, 9, 2),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < clashEvery; i++) Padding(padding: const EdgeInsetsDirectional.only(end: 3), child: Opacity(opacity: i < has ? 1 : 0.32, child: const Pic('ic_crit', width: 21, height: 21))),
        const SizedBox(width: 3),
        SizedBox(width: 34, height: 24, child: FittedBox(child: FoePic(id, height: 40))),
      ]),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.picture, this.second, required this.name, required this.points, required this.pulse, required this.leads, this.end = false});

  /// [second]: his partner, a little behind him on the outer side.
  final Widget picture;
  final Widget? second;
  final String name;
  final int points;
  final double pulse;

  /// [end]: the picture stands on the outer side, away from the clock.
  final bool leads, end;

  @override
  Widget build(BuildContext context) {
    final words = SizedBox(
      width: 64,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        FittedBox(fit: BoxFit.scaleDown, child: InkWords(name, size: 14.5, width: 3.2)),
        Transform.scale(
          scale: 1 + 0.22 * pulse,
          alignment: end ? AlignmentDirectional.centerEnd.resolve(Directionality.of(context)) : AlignmentDirectional.centerStart.resolve(Directionality.of(context)),
          child: InkWords('$points', size: 24, color: leads ? Look.gold : Look.cream),
        ),
      ]),
    );
    final pic = Padding(
      padding: const EdgeInsets.symmetric(horizontal: BarSize.edge),
      child: second == null
          ? picture
          : SizedBox(
              width: BarSize.picture + BarSize.second,
              height: BarSize.picture,
              child: Stack(children: [
                PositionedDirectional(start: end ? 0 : null, end: end ? null : 0, child: second!),
                PositionedDirectional(end: end ? 0 : null, start: end ? null : 0, child: picture),
              ]),
            ),
    );
    return Row(mainAxisSize: MainAxisSize.min, children: end ? [pic, words] : [words, pic]);
  }
}

// ---- the menu ----

/// Two ways to duel: against a friend, or against the next trainer.
class DuelMenu extends StatefulWidget {
  const DuelMenu({super.key, this.onAdd, required this.onTrainers});

  /// Opens the window with all trainers.
  final VoidCallback onTrainers;

  /// Adds a friend to his list. Null where there is no server for it.
  final VoidCallback? onAdd;

  @override
  State<DuelMenu> createState() => _DuelMenuState();
}

class _DuelMenuState extends State<DuelMenu> {
  bool _noLink = false;

  Future<void> _paste(App app) async {
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } catch (_) {
      // the browser or the phone did not allow it
    }
    if (!mounted) return;
    if (text == null || !app.openInvite(text)) setState(() => _noLink = true);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile, done = p.trainer >= trainers, step = math.min(p.trainer + 1, trainers), gap = app.canMeet ? 10.0 : 14.0, t = trainerRun(step, name: s.trainerName(step)), prize = trainerFrame(step) != null || trainerFace(step) > 0;
    ArtScope.of(context).need(Art.fight(t.hero, t.outfit));
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        height: 236,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // both at once, live. Only where there is a server for the rooms
          if (app.canMeet) ...[
            Expanded(
              child: _Choice(
                picture: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  myAvatar(app, size: 54),
                  const SizedBox(width: 22),
                  Opacity(opacity: 0.55, child: Avatar(hero: (p.hero + 2) % heroes.length, outfit: 0, size: 54)),
                ]),
                online: true,
                title: s.together,
                about: Words(s.togetherRule, size: 14.5, weight: 600, color: Look.brown, align: TextAlign.center, lines: 2),
                button: Chunky(height: 54, width: double.infinity, pulse: true, onTap: () => app.openTogether(mode: Play.team), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.playTogether, size: 25))),
              ),
            ),
            SizedBox(width: gap),
          ],
          Expanded(
            child: _Choice(
              picture: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                myAvatar(app, size: 54),
                Padding(padding: EdgeInsets.symmetric(horizontal: app.canMeet ? 9 : 20), child: const Pic('ic_crit', width: 34, height: 34)),
                if (app.canMeet)
                  // up to three of them
                  SizedBox(
                    width: 92,
                    height: 54,
                    child: Stack(alignment: Alignment.center, children: [
                      for (final (i, x) in const [(3, 52.0), (2, 26.0), (1, 0.0)]) PositionedDirectional(start: x, child: Opacity(opacity: 0.7, child: Avatar(hero: (p.hero + i) % heroes.length, outfit: 0, size: 40))),
                    ]),
                  )
                else
                  Opacity(opacity: 0.55, child: Avatar(hero: (p.hero + 1) % heroes.length, outfit: 0, size: 54)),
              ]),
              online: app.canMeet,
              title: s.withFriend,
              about: Words(app.canMeet ? s.versusLive : s.duelRule, size: 14.5, weight: 600, color: Look.brown, align: TextAlign.center, lines: 2),
              button: Chunky(height: 54, width: double.infinity, pulse: !app.canMeet, onTap: app.canMeet ? () => app.openTogether(mode: app.mode == Play.sides ? Play.sides : Play.solo) : app.playDuel, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(app.canMeet ? s.playVersus : s.playAndSend, size: 25))),
            ),
          ),
          SizedBox(width: gap),
          Expanded(
            child: _Choice(
              picture: Avatar.of(t, size: 54),
              title: s.trainers,
              about: Column(mainAxisSize: MainAxisSize.min, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Words(done ? s.trainersDone : s.trainersBeaten(p.trainer, trainers), size: 14, weight: 600, color: Look.brown)),
                if (!done)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    GoldText(trainerGold(step), size: 18, plus: true),
                    if (prize) ...[const SizedBox(width: 10), TrainerPrize(step, size: 28)],
                  ]),
              ]),
              button: Chunky(height: 54, width: double.infinity, colors: Look.amber, onTap: widget.onTrainers, child: InkWords(s.play, size: 25)),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (widget.onAdd != null) ...[AddFriend(onTap: widget.onAdd!, width: app.canMeet ? 178 : 220, height: 44), const SizedBox(width: 10)],
        // he plays now and his friend later, from a link
        if (app.canMeet) ...[Chunky(height: 44, width: 212, colors: Look.teal, onTap: app.playDuel, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.byLink, size: 17))), const SizedBox(width: 10)],
        Chunky(height: 44, width: app.canMeet ? 178 : 270, colors: Look.teal, onTap: () => _paste(app), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(_noLink ? s.noLink : s.pasteLink, size: 17))),
      ]),
    ]);
  }
}

/// The button that adds a friend. It looks the same everywhere.
class AddFriend extends StatelessWidget {
  const AddFriend({super.key, required this.onTap, this.width = double.infinity, this.height = 46, this.size = 19, this.pulse = false, this.wait = false});

  final VoidCallback onTap;
  final double width, height, size;

  /// [wait]: his group is just being made.
  final bool pulse, wait;

  @override
  Widget build(BuildContext context) => Chunky(
        height: height,
        width: width,
        radius: 12,
        colors: Look.amber,
        pulse: pulse && !wait,
        onTap: wait ? null : onTap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (!wait) ...[SignIcon(Sign.plus, size: size * 0.9), SizedBox(width: size * 0.45)],
            InkWords(wait ? AppScope.of(context).s.moment : AppScope.of(context).s.addFriend, size: size),
          ]),
        ),
      );
}

/// Somebody to play against: who, one thing to know, one button.
class _Choice extends StatelessWidget {
  const _Choice({required this.picture, required this.title, required this.about, required this.button, this.online = false});

  /// Live with a friend: his prize for it stands on the upper edge.
  final bool online;

  final Widget picture, about, button;
  final String title;

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Container(
        padding: const EdgeInsets.fromLTRB(13, 8, 13, 12),
        decoration: BoxDecoration(color: const Color(0x33C98A2E), borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          SizedBox(height: 88, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: picture))),
          FittedBox(fit: BoxFit.scaleDown, child: Words(title, size: 23, big: true)),
          Expanded(child: Center(child: about)),
          button,
        ]),
      ),
        if (online) const Positioned(top: -2, child: OnlineTag()),
      ]);
}

/// A bow stands upright, a gun lies across.
class WeaponPic extends StatelessWidget {
  const WeaponPic(this.arm, this.size, {super.key});

  final int arm;
  final double size;

  @override
  Widget build(BuildContext context) => weapons[arm].isBow ? Pic('wp_$arm', height: size) : Pic('wp_$arm', width: size * 1.7);
}

class ParchmentBox extends StatelessWidget {
  const ParchmentBox({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(13, 5, 13, 11),
        decoration: BoxDecoration(color: const Color(0x33C98A2E), borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          Words(title, size: 20, big: true, color: Look.brown),
          const SizedBox(height: 9),
          Expanded(child: child),
        ]),
      );
}

// ---- a link came in ----

/// "Ali challenges you", with the points to beat.
class DuelInvite extends StatefulWidget {
  const DuelInvite({super.key});

  @override
  State<DuelInvite> createState() => _DuelInviteState();
}

class _DuelInviteState extends State<DuelInvite> {
  late final DuelRun? _run = AppScope.of(context).invite;
  int? _points;
  Timer? _count;

  @override
  void initState() {
    super.initState();
    _count = Timer(const Duration(milliseconds: 420), () => _run == null ? null : setState(() => _points = _run.points));
  }

  @override
  void dispose() {
    _count?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, r = _run;
    if (r != null) ArtScope.of(context).need(Art.fight(r.hero, r.outfit));
    return Stack(alignment: Alignment.center, children: [
      const Shade(alpha: 0.66),
      PopIn(
        child: Panel(
          width: 500,
          pad: const EdgeInsets.fromLTRB(26, 22, 26, 20),
          child: r == null
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Words(s.oldLink, size: 18, weight: 600, align: TextAlign.center),
                  const SizedBox(height: 16),
                  Chunky(height: 50, width: 200, colors: Look.teal, onTap: app.closeInvite, child: InkWords(s.close, size: 22)),
                ])
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Words(s.inviteFrom(r.name), size: 31, big: true)),
                  const SizedBox(height: 24),
                  Avatar.of(r, size: 84),
                  const SizedBox(height: 30),
                  SizedBox(height: 42, child: _points == null ? null : PopIn(child: InkWords(s.toBeat(_points!), size: 30, color: Look.gold))),
                  Words(s.duelRule, size: 15, weight: 600, color: Look.brown, align: TextAlign.center),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(flex: 5, child: Chunky(height: 58, pulse: true, onTap: () => app.playDuel(friend: r), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.accept, size: 28)))),
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: Chunky(height: 58, colors: Look.teal, onTap: app.closeInvite, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.close, size: 20)))),
                  ]),
                ]),
        ),
      ),
    ]);
  }
}

// ---- his name ----

/// The line where he writes his name.
class NameField extends StatelessWidget {
  const NameField({super.key, this.onDone});

  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return LineField(
      text: app.profile.name,
      hint: app.s.yourName,
      onText: (v) {
        app.profile.name = cleanName(v);
        app.store.saveProfile(app.profile);
      },
      onDone: () {
        app.changed();
        onDone?.call();
      },
    );
  }
}

/// One line to write in.
class LineField extends StatefulWidget {
  const LineField({super.key, this.text = '', required this.hint, this.letters = 12, required this.onText, required this.onDone});

  final String text, hint;
  final int letters;
  final void Function(String) onText;
  final VoidCallback onDone;

  @override
  State<LineField> createState() => _LineFieldState();
}

class _LineFieldState extends State<LineField> {
  late final TextEditingController _text = TextEditingController(text: widget.text);
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _focus.requestFocus,
        child: Container(
          height: 46,
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: const Color(0xFFFFFAEC), borderRadius: BorderRadius.circular(12), border: Border.all(color: _focus.hasFocus ? const Color(0xFFB8741A) : Look.ink, width: 2.4)),
          child: Stack(alignment: AlignmentDirectional.centerStart, children: [
            if (_text.text.isEmpty) Words(widget.hint, size: 18, weight: 500, color: const Color(0x886B3A1C)),
            EditableText(
              controller: _text,
              focusNode: _focus,
              style: rubik(20, weight: 700, color: Look.ink),
              cursorColor: Look.brown,
              backgroundCursorColor: Look.brown,
              cursorWidth: 2.4,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              inputFormatters: [LengthLimitingTextInputFormatter(widget.letters)],
              onChanged: (v) {
                widget.onText(v);
                setState(() {});
              },
              onSubmitted: (_) {
                _focus.unfocus();
                widget.onDone();
              },
            ),
          ]),
        ),
      );
}

// ---- the result ----

/// Both players side by side, how close it was, and the link for his friends.
class DuelResult extends StatefulWidget {
  const DuelResult({super.key, required this.result});

  final RunResult result;

  @override
  State<DuelResult> createState() => _DuelResultState();
}

class _DuelResultState extends State<DuelResult> with SingleTickerProviderStateMixin {
  late final AnimationController _count = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..forward();
  final _button = GlobalKey();
  bool _naming = false, _sent = false, _busy = false;

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final app = AppScope.of(context);
    // his friends should see who it is
    if (app.profile.name.isEmpty && !_naming) return setState(() => _naming = true);
    if (_busy) return;
    _busy = true;
    final text = app.duelText(widget.result.duel!), from = _button.currentContext?.findRenderObject() as RenderBox?;
    var at = from == null ? Rect.zero : MatrixUtils.transformRect(from.getTransformTo(null), Offset.zero & from.size);
    if (at.isEmpty) at = const Rect.fromLTWH(0, 0, 1, 1);
    setState(() => _naming = false);
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      // the share sheet has the words too
    }
    try {
      await app.share(null, text, at);
    } catch (_) {
      // nothing to share with here, or he closed the sheet: the link is copied
    }
    _busy = false;
    if (mounted) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, r = widget.result, d = r.duel!, rival = d.rival, run = rival?.run, won = (rival != null || d.live != null) && d.lead > 0 && !d.cut, trainer = d.step > 0, live = d.live;
    final next = trainer && won && d.step < trainers, many = live != null && live.two.length > 2;
    // among three or four for themselves he is told his place
    final rank = many && !live.pairs ? _placeOf(live, live.seat) : 0;
    Widget send(List<Color> colors, String text, {bool main = false}) => Chunky(key: _button, height: 56, colors: colors, pulse: main && !_sent, onTap: _send, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: main ? 25 : 20)));
    Widget button(String text, VoidCallback tap, {List<Color> colors = Look.red, bool main = false}) => Chunky(height: 56, colors: colors, pulse: main, onTap: tap, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: main ? 25 : 20)));
    return Stack(alignment: Alignment.center, children: [
      const Shade(alpha: 0.66),
      if (won) const IgnorePointer(child: OverflowBox(maxWidth: 1200, maxHeight: 1200, child: Rays(size: 1000))),
      Padding(
        padding: Stage.of(context).safe.copyWith(top: 8, bottom: 8),
        child: PopIn(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              InkWords(d.cut ? s.noWinner : rival == null && live == null ? s.duelFirst : (d.lead == 0 ? s.duelDraw : (won ? s.duelWon : (rank > 1 ? s.place(rank) : s.duelLost))), size: 50, gradient: won || rival == null && live == null ? const [Color(0xFFFFF7C2), Color(0xFFF29A1F)] : const [Color(0xFFFFFFFF), Color(0xFFE2C9A0)]),
              Panel(
                width: 580,
                pad: const EdgeInsets.fromLTRB(26, 20, 26, 20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedBuilder(
                    animation: _count,
                    builder: (context, _) {
                      final k = Curves.easeOut.transform(_count.value);
                      if (many) return live.pairs ? _Teams(live, k) : _Ranks(live, k);
                      return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Expanded(child: _Player(myAvatar(app, size: 68), myName(app), (d.mine * k).round(), best: d.lead >= 0, sent: live?.now)),
                        if (run != null) ...[
                          Column(children: [
                            const Pic('ic_crit', width: 46, height: 46),
                            if (d.lead > 0 && !(live?.left ?? false)) Words('+${s.points(d.lead)}', size: 14, weight: 700, color: Look.brown),
                          ]),
                          Expanded(child: _Player(live != null ? _faceOf(live.mate, 68) : Avatar.of(run, size: 68), trainer ? s.trainerIs(d.step, run.name) : rivalName(app, run), (d.theirs * k).round(), best: d.lead <= 0, sent: rival?.live ?? false ? rival!.sim : null)),
                        ],
                      ]);
                    },
                  ),
                  if (d.gold > 0 || d.frame != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 5, 16, 6),
                      decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFE68F), Color(0xFFF6B540)]), borderRadius: BorderRadius.circular(13), border: Border.all(color: Look.ink, width: 2.2)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        GoldText(d.gold, size: 25, plus: true),
                        if (d.frame case final f?) ...[const SizedBox(width: 20), Pic('fr_${frameNames[f]}', width: 46, height: 46), const SizedBox(width: 9), Words('${s.newFrame} ${s.frameName(f)}', size: 16, weight: 700)],
                      ]),
                    ),
                  ],
                  if (faceOf(d.face) case final f?)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [myAvatar(app, face: d.face, frame: 0, size: 42), const SizedBox(width: 11), Words('${s.newFace} ${s.faceName(f)}', size: 16, weight: 700)]),
                    ),
                  if (r.online case final o?) OnlineWon(o),
                  for (final m in r.missions.take(1))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const SignIcon(Sign.check, size: 19, color: Color(0xFF8CC63F)),
                        const SizedBox(width: 8),
                        Flexible(child: Words(s.mission(m.kind, m.target), size: 15.5, weight: 600, lines: 1)),
                        const SizedBox(width: 10),
                        GoldText(m.reward(AppScope.of(context).profile.worth), size: 17, plus: true),
                      ]),
                    ),
                  if (live != null && (d.cut || live.left)) ...[const SizedBox(height: 9), Words(d.cut ? s.noWinnerText : (many ? s.allLeft : s.mateLeft(rivalName(app, run!))), size: 17, weight: 700, color: Look.brown)] else if ((rival != null || live != null) && d.lead < 0) ...[const SizedBox(height: 9), Words(s.behind(-d.lead), size: 18, weight: 700, color: const Color(0xFFB02B17)), if (trainer) Words(s.headDouble, size: 15.5, weight: 600, color: Look.brown)],
                  if (live == null && (rival == null || won && !trainer)) ...[const SizedBox(height: 9), Words(s.sendNow, size: 15.5, weight: 600, color: Look.brown, align: TextAlign.center)],
                  const SizedBox(height: 13),
                  Row(children: [
                    // live: back into the room, and he is ready there for the next one
                    if (live != null) ...[
                      Expanded(flex: 4, child: button(app.meeting?.left ?? true ? s.backToRoom : s.playAgain, app.meeting?.left ?? true ? app.toRoom : app.again, main: true)),
                    ] else if (rival == null || !trainer && d.lead >= 0) ...[
                      Expanded(flex: 4, child: send(Look.red, rival == null ? s.sendFriends : s.sendBack, main: true)),
                      const SizedBox(width: 10),
                      Expanded(flex: 3, child: button(s.tryAgain, app.again, colors: Look.amber)),
                    ] else ...[
                      Expanded(flex: 4, child: next ? button(s.nextTrainer, () => app.playDuel(step: d.step + 1), main: true) : button(s.tryAgain, app.again, main: true)),
                      if (won) ...[const SizedBox(width: 10), Expanded(flex: 3, child: send(Look.amber, s.sendFriends))],
                    ],
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: button(s.home, app.closeResults, colors: Look.teal)),
                  ]),
                  if (_sent) Padding(padding: const EdgeInsets.only(top: 9), child: PopIn(child: Words(s.linkCopied, size: 15, weight: 700, color: const Color(0xFF4E7F1E)))),
                ]),
              ),
            ]),
          ),
        ),
      ),
      Shown(!_naming
          ? null
          : Stack(children: [
              Shade(onTap: () => setState(() => _naming = false)),
              Positioned.fill(
                top: Stage.of(context).safe.top + 16,
                left: Stage.of(context).safe.left + 16,
                right: Stage.of(context).safe.right + 16,
                child: BesideKeys(
                  high: true,
                  child: Panel(
                    width: 470,
                    pad: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Words('${s.yourName}، ${s.nameHint}'.replaceAll('،', s.ar ? '،' : ','), size: 17, weight: 700),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(child: NameField(onDone: _send)),
                        const SizedBox(width: 10),
                        Chunky(height: 48, width: 118, onTap: _send, child: InkWords(s.send, size: 22)),
                      ]),
                    ]),
                  ),
                ),
              ),
            ])),
    ]);
  }
}

/// One player on the result: his picture, name and points.
class _Player extends StatelessWidget {
  const _Player(this.picture, this.name, this.points, {required this.best, this.sent});

  final Widget picture;
  final String name;
  final int points;
  final bool best;

  /// His run in a live duel: how many enemies he sent.
  final Sim? sent;

  @override
  Widget build(BuildContext context) => Column(children: [
      Padding(padding: EdgeInsets.fromLTRB(0, 14, 0, sent == null ? 27 : 20), child: picture),
      FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 20, big: true)),
      InkWords('$points', size: 42, color: best ? Look.gold : Look.cream),
      if (sent case final s?) Words('${AppScope.of(context).s.sentWord}: ${s.sends.length}', size: 14, weight: 600, color: Look.brown),
    ]);
}

Widget _faceOf(Mate m, double size, {int? frame}) => Avatar(hero: m.hero, outfit: m.outfit, frame: frame ?? m.frame, face: m.face, size: size);

/// His place among all, from 1 on.
int _placeOf(LiveDuel l, int seat) => l.leftOf(seat) ? l.ranking.indexOf(seat) + 1 : 1 + [for (var i = 0; i < l.two.length; i++) if (!l.leftOf(i) && l.pointsOf(i) > l.pointsOf(seat)) i].length;
String _nameIn(App app, LiveDuel l, int seat) => seat == l.seat ? myName(app) : (l.nameOf(seat).isEmpty ? app.s.friend : l.nameOf(seat));

/// Three or four who played for themselves, the best first: his place, picture, name and points. His own place is marked.
class _Ranks extends StatelessWidget {
  const _Ranks(this.live, this.part);

  final LiveDuel live;

  /// 0-1: how far the points have been counted.
  final double part;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), order = live.ranking, wide = order.length == 3 ? 150.0 : 126.0;
    return Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final (i, seat) in order.indexed)
        Container(
          width: wide,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
          decoration: seat == live.seat ? BoxDecoration(color: const Color(0x59FFC94A), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFA5601E), width: 1.6)) : null,
          child: Opacity(
            opacity: live.leftOf(seat) ? 0.5 : 1,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // two with the same points have the same place
              _Place(_placeOf(live, seat)),
              const SizedBox(height: 13),
              seat == live.seat ? myAvatar(app, size: i == 0 ? 62 : 52) : _faceOf(live.two[seat], i == 0 ? 62 : 52),
              const SizedBox(height: 11),
              FittedBox(fit: BoxFit.scaleDown, child: Words(_nameIn(app, live, seat), size: 18, big: true)),
              InkWords('${(live.pointsOf(seat) * part).round()}', size: i == 0 ? 38 : 31, color: i == 0 ? Look.gold : Look.cream),
              Words('${app.s.sentWord}: ${live.simOf(seat).sends.length}', size: 12.5, weight: 600, color: Look.brown),
            ]),
          ),
        ),
    ]);
  }
}

/// A place from first to fourth on a round plate: gold, silver, bronze, leather.
class _Place extends StatelessWidget {
  const _Place(this.place);

  final int place;

  @override
  Widget build(BuildContext context) => Container(
        width: 31,
        height: 31,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Look.ink, width: 2.4),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: switch (place) { 1 => const [Color(0xFFFFE68F), Color(0xFFF2A52B)], 2 => const [Color(0xFFF7F4EC), Color(0xFFB9B6AE)], 3 => const [Color(0xFFF0B27A), Color(0xFFB66A33)], _ => const [Color(0xFF9A6A4A), Color(0xFF6B3A1C)] }),
        ),
        child: InkWords('$place', size: 19, width: 3),
      );
}

/// Two against two: both teams with what they have together, and below it what each of them brought.
class _Teams extends StatelessWidget {
  const _Teams(this.live, this.part);

  final LiveDuel live;
  final double part;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s;
    Widget team(List<int> seats, String name, int points, bool best) => Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Words(name, size: 19, big: true, color: Look.brown),
            InkWords('${(points * part).round()}', size: 46, color: best ? Look.gold : Look.cream),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final i in seats)
                Opacity(
                  opacity: live.leftOf(i) ? 0.5 : 1,
                  child: SizedBox(
                    width: 112,
                    child: Column(children: [
                      i == live.seat ? myAvatar(app, size: 50) : _faceOf(live.two[i], 50),
                      const SizedBox(height: 10),
                      FittedBox(fit: BoxFit.scaleDown, child: Words(_nameIn(app, live, i), size: 17, big: true)),
                      Words(s.points((live.pointsOf(i) * part).round()), size: 14, weight: 700, color: Look.brown),
                      Words('${s.sentWord}: ${live.simOf(i).sends.length}', size: 12, weight: 600, color: Look.brown),
                    ]),
                  ),
                ),
            ]),
          ]),
        );
    final mine = live.mineNow, theirs = live.hisNow;
    return Row(children: [
      team([live.seat, live.partner!], s.yourTeam, mine, mine >= theirs),
      const Pic('ic_crit', width: 44, height: 44),
      team([...live.now.lineup!.rivals]..sort(), s.theirTeam, theirs, theirs >= mine),
    ]);
  }
}
