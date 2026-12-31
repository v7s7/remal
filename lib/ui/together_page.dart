import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/online.dart' show Group, Ranked, Trouble;
import '../app/strings.dart';
import '../app/together.dart';
import '../core/balance.dart';
import '../core/sim.dart';
import '../core/team.dart';
import '../game/run_game.dart';
import 'duel.dart';
import 'faces.dart';
import 'figures.dart' hide WeaponPic;
import 'friends.dart' show sendText;
import 'kit.dart';
import 'numbers.dart';
import 'pages.dart';

String mateName(S s, Mate? m) => m == null || m.name.isEmpty ? s.friend : m.name;

/// Where friends meet before they play: first a room, a code, a friend or a whole group of the list, then all of them side by side,
/// until they are ready. As a team two stand behind each other, everybody for himself faces the others, and two against two stand in
/// two pairs: whoever he taps is his partner.
///
/// The room stays when he closes the page, and only the button for it gives it up.
class TogetherPage extends StatefulWidget {
  const TogetherPage({super.key, required this.onBack, required this.onGear});

  final VoidCallback onBack;

  /// To his gear, and back here after that.
  final VoidCallback onGear;

  @override
  State<TogetherPage> createState() => _TogetherPageState();
}

class _TogetherPageState extends State<TogetherPage> {
  final _button = GlobalKey();
  String _code = '';
  bool _wrong = false, _sent = false;

  /// He wants to write a code.
  bool _writes = false;

  /// He looks at the weapons and the length of a duel.
  bool _rules = false;

  /// He wanted one road for the two, and there are more than two.
  Timer? _only;

  /// He has pressed "invite": as soon as the room has its code, the phone asks whom to send it to.
  bool _inviting = false;

  /// Kept, so that the line stays while he writes in it.
  late final bool _nameless = AppScope.read(context).profile.name.isEmpty;

  void _enter(App app) => roomIn(_code) == null ? setState(() => _wrong = true) : app.meet(roomIn(_code));

  void _invite(App app) {
    _inviting = true;
    app.meet();
  }

  @override
  void dispose() {
    _only?.cancel();
    super.dispose();
  }

  void _choose(App app, Play mode) {
    _only?.cancel();
    final refused = mode == Play.team && (app.meeting?.count ?? 1) > 2;
    setState(() => _only = refused ? Timer(const Duration(seconds: 3), () => setState(() => _only = null)) : null);
    if (!refused) app.setMode(mode);
  }

  Future<void> _send(App app) async {
    if (await sendText(app, app.roomText, _button) && mounted) setState(() => _sent = true);
  }

  static Widget _wide(String text, VoidCallback? tap, {Key? key, List<Color> colors = Look.red, double height = 56, double size = 25, bool pulse = false}) =>
      Chunky(key: key, height: height, width: double.infinity, colors: colors, pulse: pulse, onTap: tap, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: size)));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, m = app.meeting;
    if (_inviting && m != null && (m.code != null || m.trouble != null)) {
      _inviting = false;
      if (m.code != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _send(app) : null);
    }
    return GamePage(
      title: s.together,
      onBack: widget.onBack,
      end: m == null || m.trouble != null ? null : Pill(pad: const EdgeInsets.fromLTRB(13, 3, 13, 4), color: const Color(0xB3260E06), child: InkWords(s.ofSeats(m.count, m.places), size: 20, color: m.missing == 0 ? const Color(0xFFB9F07A) : Look.cream)),
      middle: m?.trouble != null ? null : PageTabs<Play>(now: app.mode, width: 132, onTap: (p) => _choose(app, p), all: [(Play.team, s.teamTab, null), (Play.solo, s.soloTab, null), (Play.sides, s.sidesTab, null)]),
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
            SizedBox(width: 260, child: _wide(app.s.close, app.cancelRoom, colors: Look.teal, size: 22)),
          ]),
        ),
      );

  /// What they wait for, in one line.
  String _line(App app, Meeting? m, String? lifted) {
    final s = app.s, mode = app.mode, rule = switch (mode) { Play.team => s.teamRule, Play.solo => s.versusRule(app.duelSeconds), Play.sides => s.sidesRule };
    String who(Guest g) => mateName(s, g.who);
    if (_only != null) return s.onlyTwo;
    if (m == null) return rule;
    if (!m.linked) return s.connecting;
    if (app.befriendFailed && !m.ready) return s.trouble(switch (app.online?.trouble) { null || Trouble.offline => Trouble.server, final t => t });
    if (m.guests.values.where((g) => g.agreed == true).firstOrNull case final g? when !m.ready && m.guests.values.every((g) => !g.ready)) return s.nowFriends(who(g));
    if (m.oldName case final old?) return s.oldGame(old.isEmpty ? s.friend : old);
    if (m.left) return s.mateLeft(m.leftName!.isEmpty ? s.friend : m.leftName!);
    if (m.guests.isEmpty) return app.sought.isEmpty ? s.roomStays : (app.soughtGroup ? s.seekingGroup(app.sought) : s.seeking(app.sought));
    final all = m.guests.values, away = [for (final g in all) if (!g.there) who(g)], slow = [for (final g in all) if (g.there && !g.ready) who(g)], quick = [for (final g in all) if (g.there && g.ready) who(g)];
    if (m.startsIn case final n?) return s.beginsIn(n);
    if (all.any((g) => g.plays)) return s.theyPlay;
    if (mode == Play.sides && m.missing > 0) return m.count == 3 && !m.ready ? '${s.missing(1)}. ${s.threeCan}' : s.missing(m.missing);
    if (quick.isNotEmpty && !m.ready) return quick.length == 1 ? s.mateReady(quick.first) : s.theyAreReady(s.names(quick));
    if (away.isNotEmpty && !m.there) return s.waitsFor(s.names(away));
    if (m.ready && slow.isNotEmpty) return s.waitsFor(s.names(slow));
    if (mode == Play.sides) return s.tapPartner;
    return lifted == null ? rule : s.lifted(lifted);
  }

  /// All stand in the evening sun: he himself, and his friends, or the shadows of those who are missing. Everybody for himself he faces
  /// the others; two against two his partner stands behind him and the other two across.
  /// What he writes in stands on the left: on an upright phone the keyboard covers the right half.
  Widget _desert(App app, Meeting? m) {
    final s = app.s, p = app.profile, mode = app.mode, team = mode == Play.team, code = m?.code, mate = m?.mate;
    final best = p.pairs.values.fold(0, math.max), far = !team ? 0 : (mate == null ? (m == null ? best : 0) : p.pairs[mate.id] ?? 0);
    // each with his own weapon, and the weaker one is made stronger
    final me = m?.me, both = !team || me == null || mate == null ? null : teamLoadouts([me, mate]), lifted = both == null ? -1 : both.indexWhere((l) => l.lift > 1.005);
    final friends = m == null ? app.seekable : const <Ranked>[], groups = m == null ? app.seekableGroups : const <Group>[];
    // who stands where: the seats of the others in this order, below 0 an empty place
    final others = m == null ? const <int>[] : (m.guests.keys.toList()..sort());
    final List<int> places;
    if (team) {
      places = [others.isEmpty ? -1 : others.first];
    } else if (mode == Play.sides && m?.seat != null) {
      final with_ = m!.partnerOf(m.seat!);
      places = [m.guests.containsKey(with_) ? with_ : -1, for (final o in others) if (o != with_) o];
    } else {
      places = [...others];
    }
    while (places.length < app.places - 1) {
      places.add(-places.length - 1);
    }
    return LayoutBuilder(builder: (context, box) {
      final room = pageRoom(Stage.of(context)), w = box.maxWidth, h = box.maxHeight, foot = room.bottom + 88.0, card = m == null && (_writes || _nameless);
      // the list stands on the side where he begins to read
      final list = (friends.isNotEmpty || groups.isNotEmpty) && !card;
      final from = card ? room.left + 316 : (list && !s.ar ? room.left + 190 : 0.0), to = list && s.ar ? w - room.right - 190 : w;
      final middle = team ? w / 2 + (card ? 150 : (list ? (s.ar ? -76 : 76) : 0)) : (from + to) / 2, apart = math.min(150.0, w * 0.17), wide = to - from;
      // on a square screen four of them would stand in each other
      final full = math.min(math.min(h - foot - (team ? 82 : 96), h * (team ? 0.6 : 0.5)), team ? h : wide * 0.27);
      // the places from left to right, as parts of the road
      double at(double part) => from + wide * part;
      final mine = team ? middle + apart : at(mode == Play.sides ? 0.355 : 0.15);
      double placeOf(int i) => team ? middle - apart : (mode == Play.sides ? at(const [0.135, 0.645, 0.865][i]) : at(const [0.45, 0.665, 0.88][i]));
      // they grow and shrink softly when he changes the way to play
      return TweenAnimationBuilder<double>(tween: Tween(end: full), duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic, builder: (context, tall, _) {
      Widget stands(Key key, double x, Widget figure, Widget over, {bool turned = false, Loadout? kit, VoidCallback? onTap, Widget? befriend}) => AnimatedPositioned(
            key: key,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            left: x - 110,
            width: 220,
            top: 0,
            bottom: foot,
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              // over his head, not over the end of his bow, and never over the edge of the screen
              Transform.translate(
                offset: Offset(team ? tall * (turned ? 0.13 : -0.13) : (turned ? math.min(tall * 0.13, w - 8 - wide * 0.1025 - x) : math.max(-tall * 0.13, 8 + wide * 0.1025 - x)), 0),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(height: 34, width: team ? 220 : wide * 0.205, child: FittedBox(fit: BoxFit.scaleDown, child: over)),
                  if (team) SizedBox(height: 30, child: kit == null ? null : _Kit(kit)),
                ]),
              ),
              const SizedBox(height: 4),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: SizedBox(
                  height: tall,
                  width: team ? 220 : wide * 0.205,
                  child: OverflowBox(
                    maxWidth: 220,
                    child: Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
                      Positioned(bottom: -5, child: Container(width: tall * 0.52, height: 13, decoration: const BoxDecoration(color: Color(0x553A1D0E), borderRadius: BorderRadius.all(Radius.elliptical(80, 7))))),
                      Transform.flip(flipX: turned, child: figure),
                      // at his feet, so that it is clear whom it means, and nobody's head is covered
                      if (befriend != null) Positioned(bottom: -4, width: math.min(118, team ? 118 : wide * 0.19), child: befriend),
                    ]),
                  ),
                ),
              ),
            ]),
          );
      Widget named(String name, bool ready, [int wins = 0]) => Row(mainAxisSize: MainAxisSize.min, children: [
            InkWords(name, size: 23),
            // how often he has won in this room
            if (wins > 0) ...[const SizedBox(width: 8), const Pic('ic_star', width: 21, height: 21), InkWords('$wins', size: 19, color: Look.gold)],
            if (ready) ...[const SizedBox(width: 8), PopIn(child: _Tick(s.ready))],
          ]);
      final empty = m == null || m.count < m.places, plate = code != null && empty;
      Widget friend(int i, int seat) {
        final g = m?.guests[seat], turned = !team && (mode == Play.solo || i > 0);
        if (g == null) {
          final hero = [for (var k = 0; k < heroes.length; k++) if (k != p.hero) k][i];
          return stands(
            ValueKey('empty$i'),
            placeOf(i),
            _Missing(hero: hero, height: tall, seeks: m != null && m.linked && (i == 0 || m.missing > 0), onTap: m == null ? () => _invite(app) : (code == null ? null : () => _send(app))),
            const SizedBox(),
            turned: turned,
          );
        }
        return stands(
          ValueKey('seat$seat'),
          placeOf(i),
          TweenAnimationBuilder<double>(
            key: ValueKey(g.who.id),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOutCubic,
            // he walks in from behind, or from the other side
            builder: (context, v, child) => Opacity(opacity: v * (g.there ? 1 : 0.45), child: Transform.translate(offset: Offset(-130 * (1 - v), 0), child: child)),
            child: HeroView(hero: g.who.hero, outfit: g.who.outfit, arm: team ? g.who.arm : 0, height: tall),
          ),
          named(mateName(s, g.who), g.there && g.ready, g.wins),
          turned: turned,
          kit: both?.last,
          befriend: g.agreed != null || !app.canBefriend(g.who) || g.invites != null
              ? null
              : g.asked
                  ? Center(child: FittedBox(fit: BoxFit.scaleDown, child: Pill(pad: const EdgeInsets.fromLTRB(11, 2, 11, 3), child: InkWords(s.asked, size: 16))))
                  : AddFriend(height: 38, size: 17, wait: app.befriending, onTap: () => app.befriend(seat)),
          onTap: mode == Play.sides && i > 0 ? () {
            app.tap();
            m!.choosePartner(seat);
          } : null,
        );
      }

      // on a square screen they stand so close that nothing can be read between their feet: there the name of a team stands over its heads
      final high = h - foot - full > 170;
      return Stack(fit: StackFit.expand, children: [
        // two against two: the ground of each team in its colour
        if (mode == Play.sides)
          for (final (x, color) in const [(0.245, Color(0xFF1E8C86)), (0.755, Color(0xFFC5341F))])
            Positioned(
              left: at(x) - wide * 0.225,
              width: wide * 0.45,
              bottom: foot - 21,
              child: IgnorePointer(child: CustomPaint(size: const Size(double.infinity, 27), painter: _Ground(color))),
            ),
        for (final (i, seat) in places.indexed) friend(i, seat),
        if (mode == Play.sides)
          for (final (x, name, color) in [(0.245, s.yourTeam, const Color(0xFF8CF5E2)), (0.755, s.theirTeam, const Color(0xFFFFB09A))])
            Positioned(left: at(x) - (high ? 90 : 50), width: high ? 180 : 100, bottom: high ? foot + tall + 48 : foot + 3, height: high ? 32 : 24, child: IgnorePointer(child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(name, size: high ? 25 : 18, width: 3.6, color: color)))),
        stands(
          const ValueKey('me'),
          mine,
          HeroView(hero: me?.hero ?? p.hero, outfit: me?.outfit ?? p.outfits[p.hero], arm: team ? p.arm : 0, height: tall),
          named(myName(app), m?.ready ?? false, m?.wins ?? 0),
          kit: both?.first ?? me?.loadout() ?? p.loadout(0),
        ),
        if (!team) Positioned(left: at(mode == Play.sides ? 0.5 : 0.3) - 34, width: 68, bottom: foot + tall * 0.24, child: IgnorePointer(child: PopIn(child: Column(mainAxisSize: MainAxisSize.min, children: [const Pic('ic_crit', width: 42, height: 42), InkWords(s.versusWord, size: 26, color: Look.gold)])))),
        if (far > 20) Positioned(left: middle - apart + 25, width: 2 * apart - 105, top: 12, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Pill(pad: const EdgeInsets.fromLTRB(16, 2, 16, 4), child: InkWords(s.pairBest(far), size: 17, color: Look.gold))))),
        // against each other: what everybody gets, and how long it takes
        if (!team && !card)
          Positioned(
            left: room.left + 240,
            right: room.right + 240,
            top: 6,
            child: Center(child: _RulesButton(key: const ValueKey('rules'), app.duelWeapon, app.duelSeconds, onTap: () => setState(() => _rules = true))),
          ),
        // over the empty place: it is for him. With more of them in the corner across from the prizes
        if (plate) Positioned(left: team ? middle - apart - 98 : (s.ar ? w - room.right - 224 : room.left), width: team ? 196 : 224, top: team ? 12 : 8, child: PopIn(child: _Plate(code, label: s.roomCode, below: _sent ? s.linkCopied : null, slim: !team))),
        // on the side of the list nobody stands: there is what a game brings today
        if (!card) PositionedDirectional(end: s.ar ? room.left : room.right, top: team ? 12 : 8, width: team ? 164 : 236, child: IgnorePointer(child: _Prizes(slim: !team))),
        if (card) Positioned(left: room.left, top: 14, width: 316, child: _card(app)),
        if (list) Positioned(left: s.ar ? null : room.left, right: s.ar ? room.right : null, top: 14, bottom: foot + 6, width: 190, child: _list(app, friends, groups)),
        Positioned(
          left: room.left,
          right: room.right,
          bottom: room.bottom,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(height: 26, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(_line(app, m, lifted < 0 ? null : (lifted == 0 ? myName(app) : mateName(s, mate))), size: 18.5, width: 3.6)))),
            const SizedBox(height: 4),
            if (m == null)
              Row(mainAxisAlignment: MainAxisAlignment.center, textDirection: TextDirection.ltr, children: [
                if (!_writes) ...[SizedBox(width: 200, child: _wide(s.haveCode, () => setState(() => _writes = true), colors: Look.teal, height: 54, size: 21)), const SizedBox(width: 14)],
                SizedBox(width: 300, child: _wide(s.invite, () => _invite(app), height: 54, pulse: !_writes)),
              ])
            else
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                SizedBox(width: 158, child: _wide(s.myGear, widget.onGear, colors: Look.amber, height: 54, size: 19)),
                const SizedBox(width: 12),
                // while places are free more friends can be called, also when the first ones are ready
                if (m.guests.isNotEmpty && empty && m.missing == 0) ...[SizedBox(width: 128, child: _wide(s.invite, code == null ? null : () => _send(app), key: _button, colors: Look.teal, height: 54, size: 19)), const SizedBox(width: 12)],
                SizedBox(
                  width: m.guests.isNotEmpty && empty && m.missing == 0 ? 220 : 300,
                  child: m.guests.isEmpty || m.missing > 0
                      ? _wide(s.sendInvite, code == null ? null : () => _send(app), key: _button, height: 54, pulse: !_sent)
                      : _wide(m.ready ? s.notReady : s.ready, () => m.setReady(!m.ready), height: 54, colors: m.ready ? Look.teal : Look.red, pulse: !m.ready && m.there),
                ),
                const SizedBox(width: 12),
                SizedBox(width: 158, child: _wide(s.cancelRoom, app.cancelRoom, colors: Look.teal, height: 54, size: 19)),
              ]),
          ]),
        ),
        if (_rules && !team)
          Positioned.fill(child: _RulesWindow(arm: app.duelWeapon, time: app.duelSeconds, onChoose: app.setDuel, onClose: () => setState(() => _rules = false)))
        else if (m?.guests.entries.where((g) => g.value.invites != null).firstOrNull case final g?)
          Positioned.fill(child: _Invited(key: ValueKey(g.value.invites), name: mateName(s, g.value.who), group: g.value.invites!.$2, answer: (yes) => app.answerFriend(g.key, yes))),
      ]);
      });
    });
  }

  /// His friends: one tap, and both are in the same room as soon as the other one does it too.
  Widget _list(App app, List<Ranked> friends, List<Group> groups) => Align(
        alignment: Alignment.topCenter,
        child: Slab(
          pad: const EdgeInsets.fromLTRB(12, 7, 12, 10),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Words(app.s.playWith, size: 18, big: true, color: Look.brown)),
            const SizedBox(height: 4),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  // a whole group meets in a room of its own, without a code
                  for (final g in groups)
                    if (app.mode != Play.team && g.friends.length > 2)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Chunky(
                          height: 46,
                          colors: Look.amber,
                          quiet: true,
                          pad: const EdgeInsets.symmetric(horizontal: 9),
                          onTap: () => app.seekGroup(g),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            FittedBox(fit: BoxFit.scaleDown, child: InkWords(app.s.wholeGroup, size: 16.5)),
                            FittedBox(fit: BoxFit.scaleDown, child: InkWords(g.name, size: 13, width: 2.8, color: Look.gold)),
                          ]),
                        ),
                      ),
                  for (final f in friends)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Chunky(
                        height: 46,
                        colors: Look.teal,
                        quiet: true,
                        pad: const EdgeInsets.symmetric(horizontal: 9),
                        onTap: () => app.seek(f),
                        child: Row(children: [
                          Avatar(hero: f.hero, outfit: f.outfit, frame: 0, face: f.face, size: 30),
                          const SizedBox(width: 10),
                          Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(f.name.isEmpty ? app.s.friend : f.name, size: 18)))),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          ]),
        ),
      );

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

/// The weapon of all who play against each other, and how long it takes. A tap opens the window for both.
class _RulesButton extends StatelessWidget {
  const _RulesButton(this.arm, this.time, {super.key, required this.onTap});

  final int? arm;
  final double time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Chunky(
        height: 46,
        colors: Look.amber,
        label: AppScope.of(context).s.duelRules,
        onTap: onTap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 56, height: 32, child: arm == null ? Center(child: InkWords(AppScope.of(context).s.ar ? '؟' : '?', size: 27)) : _pic(arm!)),
            const SizedBox(width: 12),
            InkWords(clockOf(time), size: 23),
          ]),
        ),
      );
}

/// A weapon lying flat, as large as there is room.
Widget _pic(int arm) => FittedBox(child: RotatedBox(quarterTurns: weapons[arm].isBow ? 1 : 0, child: WeaponPic(arm, 40)));

String clockOf(double seconds) => '${seconds ~/ 60}:${(seconds.round() % 60).toString().padLeft(2, '0')}';

/// All see it at once, and everybody may change it. After a change all say again that they are ready.
class _RulesWindow extends StatelessWidget {
  const _RulesWindow({required this.arm, required this.time, required this.onChoose, required this.onClose});

  final int? arm;
  final double time;
  final void Function(int? arm, double time) onChoose;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s;
    Widget one(int? k) => Semantics(
          button: true,
          selected: k == arm,
          label: k == null ? s.anyWeapon : s.weaponName(k),
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey('weapon $k'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              app.tap();
              onChoose(k, time);
            },
            child: Slab(
              width: 104,
              height: 66,
              colors: k == arm ? Slab.gold : const [Color(0xFFFFF9EA), Color(0xFFF6E3BC)],
              glow: k == arm,
              radius: 12,
              child: Column(children: [
                const SizedBox(height: 3),
                SizedBox(width: 84, height: 36, child: k == null ? Center(child: InkWords(s.ar ? '؟' : '?', size: 30)) : _pic(k)),
                Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: FittedBox(fit: BoxFit.scaleDown, child: Words(k == null ? s.anyWeapon : s.weaponName(k), size: 13.5, weight: 700)))),
              ]),
            ),
          ),
        );
    const all = <int?>[null, 0, 1, 4, 5, 2, 6, 3, 7];
    return Stack(alignment: Alignment.center, children: [
      const Shade(alpha: 0.6),
      Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onClose)),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: PopIn(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Slab(
              pad: const EdgeInsets.fromLTRB(18, 8, 18, 14),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Words(s.duelRules, size: 23, big: true, color: Look.brown),
                Words(s.sameWeapon, size: 14.5, weight: 600, color: Look.brown),
                const SizedBox(height: 9),
                for (final row in [all.sublist(0, 5), all.sublist(5)]) ...[
                  Row(mainAxisSize: MainAxisSize.min, children: [for (final (i, k) in row.indexed) ...[if (i > 0) const SizedBox(width: 9), one(k)]]),
                  const SizedBox(height: 9),
                ],
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Words(s.howLong, size: 18, big: true, color: Look.brown),
                  for (final t in clashTimes) ...[
                    const SizedBox(width: 10),
                    Chunky(key: ValueKey('time ${t.round()}'), width: 104, height: 46, colors: t == time ? Look.teal : Look.grey, onTap: () => onChoose(arm, t), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(clockOf(t), size: 21))),
                  ],
                  const SizedBox(width: 26),
                  Chunky(width: 120, height: 46, onTap: onClose, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.done, size: 21))),
                ]),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// A friend in the room wants to have him among his friends. He says yes or later, and is not asked again.
class _Invited extends StatefulWidget {
  const _Invited({super.key, required this.name, required this.group, required this.answer});

  final String name, group;
  final Future<bool> Function(bool yes) answer;

  @override
  State<_Invited> createState() => _InvitedState();
}

class _InvitedState extends State<_Invited> {
  bool _failed = false;

  Future<void> _yes() async {
    final ok = await widget.answer(true);
    if (mounted) setState(() => _failed = !ok);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s;
    return Stack(alignment: Alignment.center, children: [
      const Shade(alpha: 0.6),
      PopIn(
        child: Slab(
          width: 430,
          pad: const EdgeInsets.fromLTRB(24, 16, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Words(s.wantsYou(widget.name), size: 23, big: true, color: Look.brown)),
            const SizedBox(height: 4),
            Words(_failed ? s.trouble(app.online?.trouble ?? Trouble.server) : s.joinsList(widget.group), size: 16, weight: 600, align: TextAlign.center, color: _failed ? const Color(0xFFB02B17) : Look.brown),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _TogetherPageState._wide(s.notNow, () => widget.answer(false), colors: Look.teal, height: 50, size: 21)),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: _TogetherPageState._wide(app.befriending ? s.moment : s.agree, app.befriending ? null : _yes, height: 50, size: 22)),
            ]),
          ]),
        ),
      ),
    ]);
  }
}

/// The weapon he brings along, and how much it does. An arrow up when it was made stronger for this road.
class _Kit extends StatelessWidget {
  const _Kit(this.kit);

  final Loadout kit;

  @override
  Widget build(BuildContext context) {
    final up = kit.lift > 1.005;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Pill(
        pad: const EdgeInsets.fromLTRB(11, 1, 11, 2),
        child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
          SizedBox(height: 20, child: FittedBox(child: RotatedBox(quarterTurns: weapons[kit.arm].isBow ? 1 : 0, child: WeaponPic(kit.arm, 40)))),
          const SizedBox(width: 8),
          InkWords(statText(AppScope.of(context).s, Stat.damage, kit.stat(Stat.damage)), size: 18, color: up ? const Color(0xFFB9F07A) : Look.gold),
          if (up) ...[const SizedBox(width: 5), Transform.rotate(angle: -math.pi / 2, child: const SignIcon(Sign.play, size: 12, color: Color(0xFFB9F07A)))],
        ]),
      ),
    );
  }
}

/// The room waits while he does something else: his picture, that of his friend or an empty place, and how many are there. One tap
/// and he is back.
class RoomPill extends StatelessWidget {
  const RoomPill({super.key, this.height = 44});

  final double height;

  /// Whether there is a room to go back to.
  static bool shows(App app) => app.meeting != null && !app.inRoom && !app.sharing;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, m = app.meeting;
    if (m == null) return const SizedBox();
    final full = m.guests.values.any((g) => g.there), size = height * 0.52, all = [for (final g in m.guests.values) if (g.there) g.who];
    return Chunky(
      height: height,
      radius: 14,
      quiet: true,
      pulse: full,
      colors: full ? Look.green : Look.amber,
      pad: const EdgeInsets.symmetric(horizontal: 11),
      label: '${s.backToRoom}: ${s.ofSeats(m.count, m.places)}',
      onTap: app.toRoom,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        // three or four lie over each other
        SizedBox(
          width: size * (1 + (all.length < 2 ? 1.2 : 0.62 * all.length)),
          height: size,
          child: Stack(children: [
            if (all.isEmpty)
              PositionedDirectional(
                start: size * 1.2,
                child: Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x663A1D0E), border: Border.all(color: Look.ink, width: 1.8)), child: Center(child: InkWords('؟', size: size * 0.7, width: 2.4))),
              )
            else
              for (final (i, g) in all.indexed.toList().reversed) PositionedDirectional(start: size * (all.length == 1 ? 1.2 : 0.62 * (i + 1)), child: Avatar(hero: g.hero, outfit: g.outfit, frame: 0, face: g.face, size: size)),
            myAvatar(app, size: size, frame: 0),
          ]),
        ),
        const SizedBox(width: 9),
        InkWords(s.ofSeats(m.count, m.places), size: height * 0.44, width: 3.4),
        if (m.mateReady) ...[const SizedBox(width: 6), SignIcon(Sign.check, size: size * 0.8)],
      ]),
    );
  }
}

/// While he walks a road of his own: for a moment it is said that his friend has come. It is no button, a run has only one.
class RoomNews extends StatefulWidget {
  const RoomNews({super.key});

  @override
  State<RoomNews> createState() => _RoomNewsState();
}

class _RoomNewsState extends State<RoomNews> {
  late final ValueNotifier<int> _news = AppScope.read(context).roomNews..addListener(_tell);
  Timer? _on;

  void _tell() {
    _on?.cancel();
    setState(() => _on = Timer(const Duration(seconds: 5), () => setState(() => _on = null)));
  }

  @override
  void initState() {
    super.initState();
    _news;
  }

  @override
  void dispose() {
    _news.removeListener(_tell);
    _on?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, m = app.meeting, name = mateName(s, m?.newest ?? m?.mate), ready = [for (final g in m?.guests.values ?? const <Guest>[]) if (g.there && g.ready) mateName(s, g.who)];
    return IgnorePointer(
      child: Shown(_on == null || m == null || m.count < 2
          ? null
          : Align(
              alignment: Alignment.topCenter,
              child: PopIn(
                child: Pill(
                  pad: const EdgeInsets.fromLTRB(20, 4, 20, 6),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(mainAxisSize: MainAxisSize.min, children: [InkWords(ready.isEmpty ? s.mateCame(name) : (ready.length == 1 ? s.mateReady(ready.first) : s.theyAreReady(s.names(ready))), size: 21, color: Look.gold), const SizedBox(width: 12), InkWords(s.ofSeats(m.count, m.places), size: 19)]),
                    InkWords(s.pauseToGo, size: 14.5, width: 3.2),
                  ]),
                ),
              ),
            )),
    );
  }
}

/// The code of the room on a leather plate.
class _Plate extends StatelessWidget {
  const _Plate(this.code, {required this.label, this.below, this.slim = false});

  /// Label and code stand in one line.
  final bool slim;

  final String code, label;
  final String? below;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: slim ? const EdgeInsets.fromLTRB(14, 3, 14, 4) : const EdgeInsets.fromLTRB(20, 4, 20, 6),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: barColors),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Look.ink, width: 2.8),
            boxShadow: const [BoxShadow(color: Color(0x553A1D0E), offset: Offset(0, 4))],
          ),
          foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: seam.withValues(alpha: 0.9), width: 1.3, strokeAlign: -5)),
          child: Flex(direction: slim ? Axis.horizontal : Axis.vertical, mainAxisSize: MainAxisSize.min, spacing: slim ? 9 : 0, children: [
            Words(label, size: 13.5, weight: 600, color: const Color(0xFFF3D9A4)),
            Flexible(flex: slim ? 1 : 0, child: Semantics(
              label: code,
              excludeSemantics: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [for (final c in code.split('')) Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: InkWords(c, size: slim ? 27 : 34, color: Look.gold))]),
              ),
            )),
          ]),
        ),
        if (below case final b?) Padding(padding: const EdgeInsets.only(top: 5), child: PopIn(child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(b, size: 14.5, width: 3.2)))),
      ]);
}

/// The ground on which a team stands: a soft light in its colour.
class _Ground extends CustomPainter {
  const _Ground(this.color);

  final Color color;

  @override
  void paint(Canvas c, Size s) {
    c.translate(s.width / 2, s.height / 2);
    c.scale(1, s.height / s.width);
    c.drawCircle(Offset.zero, s.width / 2, Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.85), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: Offset.zero, radius: s.width / 2)));
  }

  @override
  bool shouldRepaint(_Ground old) => old.color != color;
}

/// The dark shape of a friend who is not there yet.
class _Missing extends StatelessWidget {
  const _Missing({required this.hero, required this.height, this.seeks = false, this.onTap});

  final int hero;
  final double height;

  /// The room is open and waits for him.
  final bool seeks;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(alignment: const Alignment(-0.12, 0.05), clipBehavior: Clip.none, children: [
          Opacity(opacity: 0.42, child: ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xFF3A1D0E), BlendMode.srcIn), child: HeroView(hero: hero, outfit: 0, arm: 0, height: height))),
          if (seeks)
            _Seeking(height * 0.25)
          else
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

/// Rings that go out from the empty place: the room is open, and he is being waited for.
class _Seeking extends StatefulWidget {
  const _Seeking(this.size);

  final double size;

  @override
  State<_Seeking> createState() => _SeekingState();
}

class _SeekingState extends State<_Seeking> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400), animationBehavior: AnimationBehavior.preserve);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.value = 0.4 : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(widget.size), painter: _Rings(_c));
}

class _Rings extends CustomPainter {
  _Rings(this.t) : super(repaint: t);

  final Animation<double> t;

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero), r = s.width / 2;
    for (var i = 0; i < 3; i++) {
      final k = (t.value + i / 3) % 1;
      c.drawCircle(at, r * (0.7 + 1.9 * k), Paint()..style = PaintingStyle.stroke..strokeWidth = 4 * (1 - k) + 0.6..color = Look.gold.withValues(alpha: 0.85 * (1 - k)));
    }
    c.drawCircle(at, r * 0.72, Paint()..color = Look.ink);
    c.drawCircle(at, r * 0.62, Paint()..color = Look.gold);
    // three points that light up one after the other
    for (var i = 0; i < 3; i++) {
      final on = 0.5 + 0.5 * math.sin(2 * math.pi * (t.value * 2 - i * 0.16));
      c.drawCircle(at + Offset((i - 1) * r * 0.34, 0), r * (0.09 + 0.05 * on), Paint()..color = Look.ink.withValues(alpha: 0.45 + 0.55 * on));
    }
  }

  @override
  bool shouldRepaint(_Rings old) => old.t != t;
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
    widget.game.shared!.sign(i);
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

/// What the friend does, or that nothing is heard of him: one line in the middle. Whenever a number runs down, the words beside it
/// say what happens then (his brother and he did not know what it meant, 28 December 2026).
class RunNews extends StatelessWidget {
  const RunNews(this.game, {super.key});

  final RunGame game;

  @override
  Widget build(BuildContext context) {
    // of three or four the one who has been silent for longest
    final p = game.shared!, t = game.team, l = game.live, s = game.app.s, name = l == null ? mateName(s, p.mate) : game.nameOf(l.slowest), linked = game.app.meeting?.linked ?? false, left = p.patience.ceil();
    final (String, String)? say;
    if (t != null) {
      say = t.broken
          ? (s.runsDiffer, '')
          : t.outside
              ? (s.comingBack, '')
              : t.alone
                  ? null
                  : !linked && t.quiet > 2
                      ? (s.noLine, '')
                      : t.hisPause
                          ? (s.matePaused(name), left <= 20 ? s.aloneIn(left) : s.waitsStill(left))
                          : (t.waiting || t.hisTurn) && t.quiet > 1
                              ? (s.mateSilent(name), s.aloneIn(left))
                              : t.hisTurn
                                  ? (s.mateChooses(name), '')
                                  : null;
    } else if (game.waitsForHim) {
      say = !linked
          ? (s.noLine, '')
          : l!.hisPause
              ? (s.matePaused(name), s.waitsStill(left))
              : l.quiet > 3
                  ? (s.mateSilent(name), s.waitsStill(left))
                  : (s.stillPlays(name), s.hisTime(l.hisSeconds));
    } else {
      say = l!.hisTurn ? (l.hisPause ? (s.matePaused(name), s.aloneIn(left)) : l.quiet > 2 ? (s.mateSilent(name), s.aloneIn(left)) : (l.choosers.length < 2 ? s.mateChooses(l.choosers.isEmpty ? name : game.nameOf(l.choosers.first)) : s.theyChoose(s.names([for (final c in l.choosers) game.nameOf(c)])), '')) : null;
    }
    if (say == null) return const SizedBox();
    final (text, under) = say;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      IgnorePointer(
        child: PopIn(
          key: ValueKey(text),
          child: Pill(
            pad: const EdgeInsets.fromLTRB(22, 6, 22, 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [InkWords(text, size: 25), if (under.isNotEmpty) InkWords(under, size: 18.5, color: Look.gold, width: 3.6)]),
          ),
        ),
      ),
      if (game.waitsForHim) ...[
        const SizedBox(height: 10),
        Chunky(height: 44, width: 190, colors: Look.teal, onTap: game.app.leaveRun, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.backToRoom, size: 19))),
      ],
    ]);
  }
}

// ---- what it brings ----

/// The sign that a prize is double.
class Twice extends StatelessWidget {
  const Twice({super.key, this.size = 17});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: size * 0.36),
        decoration: BoxDecoration(color: Look.red[1], borderRadius: BorderRadius.circular(size * 0.5), border: Border.all(color: Look.ink, width: 2)),
        child: Text('×2', textDirection: TextDirection.ltr, style: lalezar(size, color: Look.cream).copyWith(height: 1.25)),
      );
}

/// The prize of his next game with a friend. Nothing when he has all of today.
class OnlineTag extends StatelessWidget {
  const OnlineTag({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, had = p.onlineOn(app.today);
    if (had >= onlinePrizes.length) return const SizedBox();
    return Pill(
      pad: const EdgeInsets.fromLTRB(9, 1, 9, 2),
      child: Row(mainAxisSize: MainAxisSize.min, children: [if (had == 0) ...[const Twice(size: 14), const SizedBox(width: 7)], GoldText(p.onlineRow[had], size: 17, plus: true, short: true)]),
    );
  }
}

/// The three prizes of the day in the room, those he has with a tick.
class _Prizes extends StatelessWidget {
  const _Prizes({this.slim = false});

  /// All of it in one line, so that nobody's head is covered.
  final bool slim;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, row = app.profile.onlineRow, had = app.profile.onlineOn(app.today);
    if (slim) {
      return Pill(
        pad: const EdgeInsets.fromLTRB(12, 5, 12, 6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(children: [
            InkWords(s.onlineToday, size: 15, width: 3),
            for (final (i, gold) in row.indexed) ...[
              const SizedBox(width: 9),
              Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                Opacity(opacity: i < had ? 0.4 : 1, child: const Pic('ic_coin', width: 24, height: 24)),
                if (i < had) const SignIcon(Sign.check, size: 20, color: Color(0xFF8CC63F)) else if (i == 0) const PositionedDirectional(top: -8, start: -9, child: Twice(size: 11)),
              ]),
              const SizedBox(width: 2),
              InkWords('+${brief(gold)}', size: 15.5, width: 3, color: i == had ? Look.gold : Look.cream),
            ],
          ]),
        ),
      );
    }
    return Pill(
      pad: const EdgeInsets.fromLTRB(9, 5, 9, 7),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.onlineTitle, size: 15, width: 3)),
        const SizedBox(height: 7),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final (i, gold) in row.indexed)
            SizedBox(
              width: 47,
              child: Column(children: [
                Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                  Opacity(opacity: i < had ? 0.4 : 1, child: Pic('ic_coin', width: i == 0 ? 33 : 27, height: 33)),
                  if (i < had) const SignIcon(Sign.check, size: 24, color: Color(0xFF8CC63F)) else if (i == 0) const PositionedDirectional(top: -7, end: -11, child: Twice(size: 13)),
                ]),
                FittedBox(fit: BoxFit.scaleDown, child: InkWords('+${brief(gold)}', size: 16, width: 3, color: i == had ? Look.gold : Look.cream)),
              ]),
            ),
        ]),
        const SizedBox(height: 1),
        FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.onlineBoth, size: 13, width: 2.8)),
      ]),
    );
  }
}

/// What the game that is over has brought him.
class OnlineWon extends StatelessWidget {
  const OnlineWon(this.online, {super.key});

  final (int gold, int game) online;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final (gold, game) = online;
    if (game == 0) return Padding(padding: const EdgeInsets.only(top: 9), child: Words(s.onlineShort(onlineLeast.round()), size: 15, weight: 600, color: Look.brown));
    if (gold == 0) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 3, 16, 4),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFE68F), Color(0xFFF6B540)]), borderRadius: BorderRadius.circular(13), border: Border.all(color: Look.ink, width: 2.2)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Words(s.onlineGame(game, onlinePrizes.length), size: 16, weight: 700),
          // beside the words and not beside the gold: the 60 are double already
          if (game == 1) ...[const SizedBox(width: 8), const Twice()],
          const SizedBox(width: 16),
          GoldText(gold, size: 25, plus: true),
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
                  if (result.online case final o?) OnlineWon(o),
                  if (gone) ...[const SizedBox(height: 8), Words(s.mateLeft(name), size: 16, weight: 600, color: Look.brown)],
                  const SizedBox(height: 14),
                  Row(children: [
                    if (!gone) ...[Expanded(flex: 4, child: _TogetherPageState._wide(s.playAgain, app.again, pulse: true)), const SizedBox(width: 10)],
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
