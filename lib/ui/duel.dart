import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/art_data.g.dart';
import '../core/balance.dart';
import '../core/duel.dart';
import '../core/sim.dart';
import '../game/art.dart';
import '../game/run_game.dart';
import 'kit.dart';

// ---- a player's picture ----

/// The head of a hero in a round picture, with the frame he wears. [size] is the
/// round picture; a cloth frame reaches over it by about a third on every side.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.hero, required this.outfit, this.frame = 0, required this.size, this.dim = false});

  Avatar.of(DuelRun r, {super.key, required this.size})
      : hero = r.hero,
        outfit = r.outfit,
        frame = r.frame,
        dim = false;

  final int hero, outfit, frame;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _AvatarPainter(ArtScope.of(context), hero, outfit, frame, dim));
}

class _AvatarPainter extends CustomPainter {
  const _AvatarPainter(this.art, this.hero, this.outfit, this.frame, this.dim);

  final Art art;
  final int hero, outfit, frame;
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
    draw('av_${heroes[hero].id}_$outfit', box);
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
  bool shouldRepaint(_AvatarPainter old) => old.hero != hero || old.outfit != outfit || old.frame != frame || old.dim != dim;
}

/// What the other player is called.
String rivalName(App app, DuelRun r) => r.name.isEmpty ? app.s.friend : r.name;
String myName(App app) => app.profile.name.isEmpty ? app.s.you : app.profile.name;

// ---- during the duel ----

/// Both players, their points and the clock.
class DuelBar extends StatelessWidget {
  const DuelBar(this.game, {super.key});

  final RunGame game;

  @override
  Widget build(BuildContext context) {
    final sim = game.sim, app = game.app, r = game.rival, p = app.profile, left = math.max(0, (duelTime - sim.time).ceil()), mine = sim.points, theirs = r?.sim.points ?? 0;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      _Side(picture: Avatar(hero: p.hero, outfit: p.outfits[p.hero], frame: p.frame, size: 36), name: myName(app), points: mine, pulse: game.minePulse, leads: r != null && mine > theirs, end: true),
      const SizedBox(width: 9),
      Pill(
        pad: const EdgeInsets.fromLTRB(11, 1, 11, 2),
        child: SizedBox(width: 50, child: Center(child: InkWords('${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}', size: 25, color: left <= 10 && sim.phase == Phase.running ? const Color(0xFFFF8A5C) : Look.cream))),
      ),
      const SizedBox(width: 9),
      if (r != null) _Side(picture: Opacity(opacity: r.sim.phase == Phase.lost ? 0.5 : 1, child: Avatar.of(r.run, size: 36)), name: rivalName(app, r.run), points: theirs, pulse: game.theirsPulse, leads: theirs > mine),
    ]);
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.picture, required this.name, required this.points, required this.pulse, required this.leads, this.end = false});

  final Widget picture;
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
    final pic = Padding(padding: const EdgeInsets.symmetric(horizontal: 13), child: picture);
    return Row(mainAxisSize: MainAxisSize.min, children: end ? [pic, words] : [words, pic]);
  }
}

// ---- the menu ----

/// Duels: send a road to friends, or play against the next trainer.
class DuelMenu extends StatefulWidget {
  const DuelMenu({super.key, this.low = false});

  /// Under the tabs of the friends' lists there is less room.
  final bool low;

  @override
  State<DuelMenu> createState() => _DuelMenuState();
}

class _DuelMenuState extends State<DuelMenu> {
  bool _noLink = false;
  int? _points;
  Timer? _count;

  @override
  void initState() {
    super.initState();
    // his run is played once to know its points: after the sheet has come in
    _count = Timer(const Duration(milliseconds: 340), () {
      final app = AppScope.of(context), step = math.min(app.profile.trainer + 1, trainers);
      setState(() => _points = trainerRun(step, name: app.s.trainerName(step)).points);
    });
  }

  @override
  void dispose() {
    _count?.cancel();
    super.dispose();
  }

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
    final app = AppScope.of(context), s = app.s, p = app.profile, done = p.trainer >= trainers, step = math.min(p.trainer + 1, trainers), t = trainerRun(step, name: s.trainerName(step)), prize = trainerFrame(step);
    ArtScope.of(context).need(Art.fight(t.hero, t.outfit));
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        height: widget.low ? 262 : 286,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: ParchmentBox(
              title: s.friends,
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Avatar(hero: p.hero, outfit: p.outfits[p.hero], frame: p.frame, size: widget.low ? 42 : 56),
                  const Padding(padding: EdgeInsets.symmetric(horizontal: 22), child: Pic('ic_medal', width: 36, height: 36)),
                  Opacity(opacity: 0.55, child: Avatar(hero: (p.hero + 1) % heroes.length, outfit: 0, size: widget.low ? 42 : 56)),
                ]),
                SizedBox(height: widget.low ? 12 : 20),
                Expanded(child: Center(child: Words(s.friendsHow, size: 14, weight: 500, align: TextAlign.center, lines: 3))),
                const SizedBox(height: 8),
                Chunky(height: 54, width: double.infinity, pulse: true, onTap: app.playDuel, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.playAndSend, size: 25))),
                const SizedBox(height: 8),
                Chunky(height: 42, width: double.infinity, colors: Look.teal, onTap: () => _paste(app), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(_noLink ? s.noLink : s.pasteLink, size: 17))),
              ]),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: ParchmentBox(
              title: s.trainers,
              child: Column(children: [
                Row(children: [
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Avatar.of(t, size: 60)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Words(t.name, size: 23, big: true),
                      Words(done ? s.trainersDone : s.trainerOf(step, trainers), size: 13, weight: 600, color: Look.brown, lines: 2),
                    ]),
                  ),
                ]),
                const SizedBox(height: 8),
                _Steps(p.trainer),
                Expanded(
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Words(_points == null ? '' : s.toBeat(_points!), size: 18, big: true),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          WeaponPic(duelArm(t.seed), 40),
                          if (!done) ...[
                            const SizedBox(width: 12),
                            GoldText(trainerGold(step), size: 18, plus: true),
                            if (prize != null) ...[const SizedBox(width: 12), Pic('fr_${frameNames[prize]}', width: 32, height: 32)],
                          ],
                        ]),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 8),
                Chunky(height: 54, width: double.infinity, colors: Look.amber, onTap: () => app.playDuel(step: step), child: InkWords(s.play, size: 25)),
              ]),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 9),
      Words(s.duelRule, size: 13.5, weight: 600, color: Look.brown, align: TextAlign.center),
    ]);
  }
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

/// Ten small bars: the trainers he has beaten.
class _Steps extends StatelessWidget {
  const _Steps(this.won);

  final int won;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 0; i < trainers; i++)
          Expanded(
            child: Container(
              height: 9,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(color: i < won ? const Color(0xFFF2A32B) : const Color(0xFFD9BE8F), borderRadius: BorderRadius.circular(3), border: Border.all(color: Look.ink, width: 1.5)),
            ),
          ),
      ]);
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
                  const SizedBox(height: 22),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Avatar.of(r, size: 80),
                    const SizedBox(width: 46),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(height: 40, child: _points == null ? null : PopIn(child: InkWords(s.toBeat(_points!), size: 28, color: Look.gold))),
                      const SizedBox(height: 4),
                      Row(children: [WeaponPic(duelArm(r.seed), 48), const SizedBox(width: 10), Words(s.weaponName(duelArm(r.seed)), size: 16, weight: 600, color: Look.brown)]),
                    ]),
                  ]),
                  const SizedBox(height: 36),
                  Words(s.duelRule, size: 14.5, weight: 500, align: TextAlign.center),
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

// ---- his profile ----

class ProfileCard extends StatelessWidget {
  const ProfileCard({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: 8),
      Row(children: [
        Padding(padding: const EdgeInsets.fromLTRB(32, 18, 32, 18), child: Avatar(hero: p.hero, outfit: p.outfits[p.hero], frame: p.frame, size: 84)),
        const SizedBox(width: 6),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const NameField(),
            const SizedBox(height: 3),
            Words(s.nameHint, size: 13, weight: 600, color: Look.brown),
            const SizedBox(height: 9),
            Row(children: [
              for (final (name, value) in [(s.duelsWon, '${p.duelsWon}'), (s.trainers, '${p.trainer}/$trainers'), (s.daysInRow, '${p.giftMissed(app.today) ? 0 : p.giftStreak}')])
                Expanded(
                  child: Column(children: [
                    FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 13, weight: 600, color: Look.brown)),
                    InkWords(value, size: 24),
                  ]),
                ),
            ]),
          ]),
        ),
      ]),
      const SizedBox(height: 6),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var f = 0; f < frameNames.length; f++) ...[if (f > 0) const SizedBox(width: 9), Expanded(child: _FrameChoice(f))],
      ]),
    ]);
  }
}

class _FrameChoice extends StatelessWidget {
  const _FrameChoice(this.frame);

  final int frame;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile, own = p.frames.contains(frame), on = p.frame == frame;
    return Semantics(
      button: own,
      selected: on,
      label: s.frameName(frame),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: !own || on
            ? null
            : () {
                p.frame = frame;
                app
                  ..tap()
                  ..changed();
              },
        child: Container(
          height: 122,
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 5),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: on ? const [Color(0xFFFFE68F), Color(0xFFF6B540)] : const [Color(0xFFFFF9E8), Color(0xFFF3DDB0)]),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Look.ink, width: on ? 3 : 2),
          ),
          child: Column(children: [
            Expanded(child: Center(child: Avatar(hero: p.hero, outfit: p.outfits[p.hero], frame: frame, size: 38, dim: !own))),
            FittedBox(fit: BoxFit.scaleDown, child: Words(s.frameName(frame), size: 14, weight: 700)),
            SizedBox(
              height: 20,
              child: own
                  ? (on ? const SignIcon(Sign.check, size: 18, color: Color(0xFF6FA82F)) : null)
                  : FittedBox(fit: BoxFit.scaleDown, child: Row(children: [const SignIcon(Sign.lock, size: 13, color: Look.brown), const SizedBox(width: 4), Words(s.frameHow(frame), size: 13, weight: 600, color: Look.brown)])),
            ),
          ]),
        ),
      ),
    );
  }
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
    final app = AppScope.of(context), s = app.s, r = widget.result, d = r.duel!, rival = d.rival, run = rival?.run, p = app.profile, won = rival != null && d.lead > 0, trainer = d.step > 0;
    final next = trainer && won && d.step < trainers;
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
              InkWords(rival == null ? s.duelFirst : (d.lead == 0 ? s.duelDraw : (won ? s.duelWon : s.duelLost)), size: 50, gradient: won || rival == null ? const [Color(0xFFFFF7C2), Color(0xFFF29A1F)] : const [Color(0xFFFFFFFF), Color(0xFFE2C9A0)]),
              Panel(
                width: 580,
                pad: const EdgeInsets.fromLTRB(26, 20, 26, 20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedBuilder(
                    animation: _count,
                    builder: (context, _) {
                      final k = Curves.easeOut.transform(_count.value);
                      return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Expanded(child: _Player(Avatar(hero: p.hero, outfit: p.outfits[p.hero], frame: p.frame, size: 68), myName(app), (d.mine * k).round(), r.sim, best: d.lead >= 0)),
                        if (run != null) ...[
                          Column(children: [
                            const Pic('ic_crit', width: 46, height: 46),
                            if (d.lead > 0) Words('+${s.points(d.lead)}', size: 14, weight: 700, color: Look.brown),
                          ]),
                          Expanded(child: _Player(Avatar.of(run, size: 68), rivalName(app, run), (d.theirs * k).round(), run.played, best: d.lead <= 0)),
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
                  for (final m in r.missions.take(1))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const SignIcon(Sign.check, size: 19, color: Color(0xFF8CC63F)),
                        const SizedBox(width: 8),
                        Flexible(child: Words(s.mission(m.kind, m.target), size: 15.5, weight: 600, lines: 1)),
                        const SizedBox(width: 10),
                        GoldText(m.reward, size: 17, plus: true),
                      ]),
                    ),
                  if (rival != null && d.lead < 0) ...[const SizedBox(height: 9), Words(s.behind(-d.lead), size: 18, weight: 700, color: const Color(0xFFB02B17))],
                  if (rival == null || won && !trainer) ...[const SizedBox(height: 9), Words(s.sendNow, size: 15.5, weight: 600, color: Look.brown, align: TextAlign.center)],
                  const SizedBox(height: 13),
                  Row(children: [
                    if (rival == null || !trainer && d.lead >= 0) ...[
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
              // away from the keyboard
              Positioned(
                top: Stage.of(context).safe.top + 16,
                left: Stage.of(context).upright ? Stage.of(context).safe.left + 16 : 0,
                right: Stage.of(context).upright ? null : 0,
                child: Center(
                  widthFactor: Stage.of(context).upright ? 1 : null,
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

/// One player on the result: his picture, name, points and what he hit.
class _Player extends StatelessWidget {
  const _Player(this.picture, this.name, this.points, this.sim, {required this.best});

  final Widget picture;
  final String name;
  final int points;
  final Sim sim;
  final bool best;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(0, 14, 0, 27), child: picture),
      FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 20, big: true)),
      InkWords('$points', size: 42, color: best ? Look.gold : Look.cream),
      FittedBox(fit: BoxFit.scaleDown, child: Words('${s.kills}: ${sim.kills}   ${s.byHead}: ${sim.headKills}', size: 13.5, weight: 600, color: Look.brown)),
    ]);
  }
}
