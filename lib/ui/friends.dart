import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/online.dart';
import '../app/share.dart';
import '../app/strings.dart';
import '../core/balance.dart';
import '../core/ladder.dart';
import '../game/art.dart';
import 'duel.dart';
import 'kit.dart';

const _red = Color(0xFFB02B17);

String scoreText(S s, Board b, int n) => b == Board.week ? s.points(n) : s.metres(n);

// ---- the list ----

/// One friend: his place, his picture, his medals and his score.
class _Row extends StatelessWidget {
  const _Row(this.place, this.f, this.board, {required this.me, this.onRemove, this.sure = false});

  static const height = 42.0;

  final int place;
  final Friend f;
  final Board board;
  final bool me, sure;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, score = f.score(board), name = f.name.isEmpty ? (me ? s.you : s.friend) : f.name;
    return Container(
      height: height - 4,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: me ? const [Color(0xFFFFE68F), Color(0xFFF6B540)] : const [Color(0xFFFFF9E8), Color(0xFFF6E4BC)]),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: Look.ink, width: me ? 2.4 : 1.5),
      ),
      child: Row(children: [
        SizedBox(width: 27, height: 27, child: score > 0 && place <= 3 ? _Medal(place) : Center(child: FittedBox(child: Words(score > 0 ? '$place' : '-', size: 17, big: true, color: Look.brown)))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 15), child: Avatar(hero: f.hero, outfit: f.outfit, frame: f.frame, size: 25)),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Words(name, size: 16.5, weight: 700),
              if (board == Board.week && f.today > 0) Words(s.todayBest(f.today), size: 11.5, weight: 600, color: Look.brown),
            ]),
          ),
        ),
        for (final (i, n) in f.medals.indexed)
          if (n > 0) Padding(padding: const EdgeInsetsDirectional.only(end: 5), child: _Medal(i + 1, count: n, size: 19)),
        const SizedBox(width: 4),
        if (onRemove == null)
          InkWords(board == Board.week ? '$score' : s.metres(score), size: 20, color: me ? Look.cream : const Color(0xFFFFE9A0), width: 3.6)
        else
          Chunky(height: 28, width: sure ? 132 : 40, radius: 9, pad: const EdgeInsets.symmetric(horizontal: 5), colors: sure ? Look.red : Look.teal, label: s.takeOut(name), onTap: onRemove, child: sure ? FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.sure, size: 14)) : const SignIcon(Sign.close, size: 13)),
      ]),
    );
  }
}

/// Gold, silver or bronze: an eight-point star with a number, his place or how
/// many he has.
class _Medal extends StatelessWidget {
  const _Medal(this.place, {this.count, this.size = 27});

  final int place;
  final int? count;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _MedalPainter(place), child: Center(child: InkWords('${count ?? place}', size: size * 0.52, width: 2.4))),
      );
}

class _MedalPainter extends CustomPainter {
  const _MedalPainter(this.place);

  final int place;

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero), r = s.width / 2;
    c.drawPath(star8(at, r), Paint()..color = Look.ink);
    c.drawPath(star8(at, r * 0.8), Paint()..color = const [Color(0xFFFFC22E), Color(0xFFC9CDD2), Color(0xFFCB8147)][place - 1]);
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.place != place;
}

/// The list, opened where he stands: two above him and two below.
class _List extends StatefulWidget {
  const _List({super.key, required this.group, required this.board, this.manage = false});

  final Group group;
  final Board board;
  final bool manage;

  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  static const _rows = 5;
  late final ScrollController _at;
  String? _sure;
  Timer? _calm;

  @override
  void initState() {
    super.initState();
    final all = widget.group.ranked(widget.board), i = all.indexWhere((r) => r.$2.id == AppScope.read(context).online!.me);
    _at = ScrollController(initialScrollOffset: math.max(0, math.min(i - 2, all.length - _rows)) * _Row.height);
  }

  @override
  void dispose() {
    _calm?.cancel();
    _at.dispose();
    super.dispose();
  }

  void _remove(Friend f) {
    _calm?.cancel();
    if (_sure == f.id) {
      AppScope.read(context).online!.remove(widget.group, f);
      return setState(() => _sure = null);
    }
    setState(() => _sure = f.id);
    _calm = Timer(const Duration(seconds: 3), () => setState(() => _sure = null));
  }

  @override
  Widget build(BuildContext context) {
    final me = AppScope.of(context).online!.me, owner = widget.group.owner == me;
    return ListView(
      controller: _at,
      padding: EdgeInsets.zero,
      children: [for (final (place, f) in widget.group.ranked(widget.board)) _Row(place, f, widget.board, me: f.id == me, sure: _sure == f.id, onRemove: widget.manage && owner && f.id != me ? () => _remove(f) : null)],
    );
  }
}

// ---- the sheet ----

enum _Page { list, manage, name, group }

/// Three ways to compete: the list of the week, of the month, and 1 against 1.
class FriendsSheet extends StatefulWidget {
  const FriendsSheet({super.key});

  @override
  State<FriendsSheet> createState() => _FriendsSheetState();
}

class _FriendsSheetState extends State<FriendsSheet> {
  int _tab = 0;
  _Page _page = _Page.list;
  String _name = '';
  bool _copied = false, _noLink = false, _busy = false;
  String? _sure;
  Timer? _calm;
  final _button = GlobalKey();

  Online get _online => AppScope.read(context).online!;

  @override
  void initState() {
    super.initState();
    // after the sheet has come in
    _calm = Timer(const Duration(milliseconds: 300), _refresh);
  }

  Future<void> _refresh() async {
    final o = _online;
    await o.sync();
    await o.fetchAhead();
  }

  @override
  void dispose() {
    _calm?.cancel();
    super.dispose();
  }

  void _go(_Page p) => setState(() {
        _page = p;
        _online.calm();
        _sure = null;
        _copied = _noLink = false;
      });

  /// Runs [act] at the second tap within three seconds.
  void _twice(String what, VoidCallback act) {
    _calm?.cancel();
    if (_sure == what) {
      setState(() => _sure = null);
      return act();
    }
    setState(() => _sure = what);
    _calm = Timer(const Duration(seconds: 3), () => setState(() => _sure = null));
  }

  Future<void> _create() async {
    final app = AppScope.read(context);
    if (_page == _Page.name) return app.profile.name.isEmpty ? null : _go(_Page.group);
    if (_name.trim().isEmpty || _busy) return;
    _busy = true;
    final ok = await _online.make(_name.trim());
    _busy = false;
    if (ok && mounted) _go(_Page.list);
  }

  Future<void> _paste() async {
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } catch (_) {
      // the browser or the phone did not allow it
    }
    if (!mounted) return;
    if (text == null || !AppScope.read(context).openInvite(text)) setState(() => _noLink = true);
  }

  Future<void> _invite(Group g) async {
    final app = AppScope.read(context), text = '${app.s.groupMessage(g.name)}\n${groupLink(g.code)}';
    if (await sendText(app, text, _button) && mounted) setState(() => _copied = true);
  }

  Widget _wide(String text, VoidCallback? tap, {List<Color> colors = Look.red, double height = 46, double size = 20, bool pulse = false, Key? key}) =>
      Chunky(key: key, height: height, width: double.infinity, colors: colors, pulse: pulse, onTap: tap, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: size)));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, o = app.online!, board = _tab == 1 ? Board.month : Board.week, writing = _page == _Page.name || _page == _Page.group;
    return SizedBox(
      height: 344,
      child: Column(children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 30),
          child: Row(children: [
            for (final (i, t) in [s.week, s.month, s.duelTitle].indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  selected: _tab == i,
                  child: Chunky(
                    height: 38,
                    radius: 12,
                    colors: _tab == i ? Look.red : Look.teal,
                    onTap: () => setState(() {
                      _tab = i;
                      _page = _Page.list;
                    }),
                    child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(t, size: 19)),
                  ),
                ),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 9),
        Expanded(
          child: _tab == 2
              ? const DuelMenu(low: true)
              : writing
                  ? _writing(app)
                  : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: o.group == null ? _empty(s, o) : _board(app, o, o.group!, board)),
                      const SizedBox(width: 13),
                      SizedBox(width: 244, child: _page == _Page.manage && o.group != null ? _manage(s, o, o.group!) : (board == Board.week ? const _DayRoad() : const _MonthRoad())),
                    ]),
        ),
      ]),
    );
  }

  /// He is in no group yet.
  Widget _empty(S s, Online o) => ParchmentBox(
        title: s.compete,
        child: Column(children: [
          const Expanded(child: Center(child: Pic('ic_medal', height: 74))),
          Words(s.groupHow, size: 15, weight: 600, align: TextAlign.center, lines: 3),
          const SizedBox(height: 12),
          _wide(s.newGroup, () => _go(AppScope.read(context).profile.name.isEmpty ? _Page.name : _Page.group), height: 52, size: 24, pulse: true),
          const SizedBox(height: 8),
          _wide(_noLink ? s.noLink : s.pasteLink, _paste, colors: Look.teal, height: 42, size: 17),
        ]),
      );

  Widget _board(App app, Online o, Group g, Board b) {
    final s = app.s, i = o.groups.indexWhere((x) => x.code == g.code), many = o.groups.length > 1, next = g.next(b, o.me), mine = g.friends.where((f) => f.id == o.me).firstOrNull?.score(b) ?? 0;
    final best = [for (final f in g.friends) if (f.last[b.index] == 1) f].firstOrNull;
    final what = o.trouble != null
        ? s.trouble(o.trouble!)
        : _copied
            ? s.linkCopied
            : g.friends.length == 1
                ? s.aloneHere
                : next != null
                    ? s.pass(scoreText(s, b, next.$2), next.$1.name.isEmpty ? s.friend : next.$1.name)
                    : (mine > 0 ? s.onTop : (b == Board.week ? s.weekRule : s.monthRule));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        if (many) _Arrow(s.ar ? Sign.next : Sign.back, () => o.look(o.groups[(i - 1) % o.groups.length])),
        Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Words(g.name, size: 22, big: true))),
        if (many) _Arrow(s.ar ? Sign.back : Sign.next, () => o.look(o.groups[(i + 1) % o.groups.length])),
        const SizedBox(width: 8),
        Chunky(key: _button, height: 36, width: 118, radius: 11, colors: Look.amber, pad: const EdgeInsets.symmetric(horizontal: 7), pulse: g.friends.length == 1 && !_copied, onTap: () => _invite(g), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.invite, size: 17))),
        const SizedBox(width: 7),
        Chunky(height: 36, width: 40, radius: 11, pad: EdgeInsets.zero, colors: Look.teal, label: s.settings, onTap: () => _go(_page == _Page.manage ? _Page.list : _Page.manage), child: SignIcon(_page == _Page.manage ? Sign.check : Sign.gear, size: 20)),
      ]),
      const SizedBox(height: 7),
      Expanded(child: _List(key: ValueKey((g.code, b, g.friends.length)), group: g, board: b, manage: _page == _Page.manage)),
      const SizedBox(height: 3),
      Center(child: FittedBox(fit: BoxFit.scaleDown, child: Words(what, size: 15, weight: 700, color: o.trouble != null ? _red : Look.ink))),
      Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Words([s.endsIn(b == Board.week ? weekEnds(app.today) : monthEnds(app.today)), if (best != null) s.lastBest(best.name.isEmpty ? s.friend : best.name, month: b == Board.month)].join('  ·  '), size: 12.5, weight: 600, color: Look.brown),
        ),
      ),
    ]);
  }

  Widget _manage(S s, Online o, Group g) => ParchmentBox(
        title: s.settings,
        child: Column(children: [
          _wide(s.newGroup, () => _go(_Page.group), colors: Look.amber, height: 42, size: 18),
          const SizedBox(height: 7),
          _wide(_noLink ? s.noLink : s.pasteLink, _paste, colors: Look.teal, height: 42, size: 16),
          const SizedBox(height: 7),
          _wide(
            _sure == 'leave' ? s.sure : s.leaveGroup,
            () => _twice('leave', () async {
              if (await o.leave(g) && mounted) _go(_Page.list);
            }),
            colors: _sure == 'leave' ? Look.red : Look.teal,
            height: 42,
            size: 16,
          ),
          const Spacer(),
          _wide(
            _sure == 'forget' ? s.sure : s.forgetMe,
            () => _twice('forget', () async {
              if (await o.forget() && mounted) _go(_Page.list);
            }),
            colors: _sure == 'forget' ? Look.red : Look.teal,
            height: 38,
            size: 15,
          ),
        ]),
      );

  /// His name, or the name of a new group: at the top and, on an upright phone,
  /// at the left, where no keyboard covers it.
  Widget _writing(App app) {
    final s = app.s, name = _page == _Page.name, t = app.online!.trouble;
    return Align(
      alignment: Stage.of(context).upright ? Alignment.topLeft : Alignment.topCenter,
      child: SizedBox(
        width: 390,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Words(name ? s.yourName : s.groupName, size: 21, big: true),
          const SizedBox(height: 7),
          Row(children: [
            Expanded(child: name ? NameField(key: const ValueKey('name'), onDone: _create) : LineField(key: const ValueKey('group'), hint: s.groupName, letters: 20, onText: (v) => _name = v, onDone: _create)),
            const SizedBox(width: 9),
            Chunky(height: 48, width: 104, onTap: _create, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(name ? s.goOn : s.create, size: 21))),
          ]),
          const SizedBox(height: 8),
          if (t != null) Words(s.trouble(t), size: 15, weight: 700, color: _red) else if (name) Words(s.nameHint, size: 14, weight: 600, color: Look.brown),
          const SizedBox(height: 10),
          Chunky(height: 40, width: 130, colors: Look.teal, onTap: () => _go(_Page.list), child: InkWords(s.back, size: 18)),
        ]),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow(this.sign, this.onTap);

  final Sign sign;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Chunky(height: 32, width: 32, radius: 10, pad: EdgeInsets.zero, colors: Look.teal, onTap: onTap, child: SignIcon(sign, size: 15));
}

/// The road of the day: its weapon, a star for every try he still has, and his
/// best.
class _DayRoad extends StatelessWidget {
  const _DayRoad();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, o = app.online!, l = app.profile.ladder, day = app.today, left = l.triesLeft(day), best = l.pointsOn(day), arm = dayArm(day), ahead = o.ahead, run = ahead == null ? null : o.runOf(ahead);
    if (run != null) ArtScope.of(context).need(Art.fight(run.hero, run.outfit));
    return ParchmentBox(
      title: s.dayRoad,
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          WeaponPic(arm, 44),
          const SizedBox(width: 10),
          Flexible(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Words(s.weaponName(arm), size: 15, weight: 700)),
              Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < ladderTries; i++) Padding(padding: const EdgeInsetsDirectional.only(end: 4), child: StarMark(i < left, size: 19))]),
            ]),
          ),
        ]),
        Expanded(
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (best > 0) Words(s.todayBest(best), size: 18, big: true),
              Words(left == 0 ? s.noTries : (run != null ? s.walksWith('${ahead!.name.isEmpty ? s.friend : ahead.name} (${ahead.today})') : s.dayHow), size: 13.5, weight: 600, color: Look.brown, align: TextAlign.center, lines: 3),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        if (left > 0) ...[
          Chunky(
            height: 58,
            width: double.infinity,
            pulse: true,
            onTap: () => app.playDay(counted: true),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [InkWords(s.play, size: 25), Transform.translate(offset: const Offset(0, -4), child: InkWords(s.tryOf(ladderTries - left + 1, ladderTries), size: 14.5, width: 3, color: const Color(0xFFFFE9A0)))]),
            ),
          ),
          const SizedBox(height: 7),
        ],
        Chunky(height: left > 0 ? 38 : 50, width: double.infinity, colors: Look.teal, onTap: app.playDay, child: InkWords(s.practice, size: left > 0 ? 17 : 22)),
      ]),
    );
  }
}

/// The Endless Road, for the list of the month.
class _MonthRoad extends StatelessWidget {
  const _MonthRoad();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile, to = p.ladder.metresOn(app.today);
    return ParchmentBox(
      title: s.road,
      child: Column(children: [
        const Pic('ic_road', height: 58),
        Expanded(
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (to > 0) Words('${s.thisMonth}: ${s.metres(to)}', size: 18, big: true),
              const SizedBox(height: 3),
              Words(p.roadOpen ? s.monthRule : s.beatToOpen(eras[0].boss), size: 13.5, weight: 600, color: Look.brown, align: TextAlign.center, lines: 4),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Chunky(
          height: 58,
          width: double.infinity,
          pulse: p.roadOpen,
          onTap: p.roadOpen
              ? () {
                  p.endless = true;
                  app.newRun();
                }
              : null,
          child: p.roadOpen ? InkWords(s.play, size: 25) : const SignIcon(Sign.lock, size: 26),
        ),
      ]),
    );
  }
}

/// Copies [text] and opens the phone's share sheet at [button]. True when it is
/// at least copied.
Future<bool> sendText(App app, String text, GlobalKey button) async {
  final box = button.currentContext?.findRenderObject() as RenderBox?;
  var at = box == null ? Rect.zero : MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size), copied = true;
  if (at.isEmpty) at = const Rect.fromLTWH(0, 0, 1, 1);
  try {
    await Clipboard.setData(ClipboardData(text: text));
  } catch (_) {
    copied = false;
  }
  try {
    await app.share(null, text, at);
  } catch (_) {
    // nothing to share with here, or he closed the sheet
  }
  return copied;
}

// ---- a link to a group came in ----

class GroupInvite extends StatefulWidget {
  const GroupInvite({super.key, required this.onJoined});

  final VoidCallback onJoined;

  @override
  State<GroupInvite> createState() => _GroupInviteState();
}

class _GroupInviteState extends State<GroupInvite> {
  late final App _app = AppScope.read(context);
  late final String _code = _app.groupInvite!;

  /// Kept, so that the line stays while he writes in it.
  late final bool _nameless = _app.profile.name.isEmpty;
  GroupCard? _card;
  Trouble? _trouble;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _look();
  }

  Future<void> _look() async {
    setState(() => _trouble = null);
    final (c, why) = await _app.online!.peek(_code);
    if (!mounted) return;
    setState(() {
      _card = c;
      _trouble = why;
    });
  }

  Future<void> _join() async {
    if (_busy || _app.profile.name.isEmpty) return;
    _busy = true;
    final ok = await _app.online!.join(_code);
    _busy = false;
    if (!mounted) return;
    if (!ok) return setState(() => _trouble = _app.online!.trouble);
    _app.sfx.play('mission');
    _app.closeInvite();
    widget.onJoined();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, c = _card, t = _trouble, stage = Stage.of(context);
    return Stack(children: [
      const Shade(alpha: 0.66),
      Positioned(
        top: stage.safe.top + (_nameless ? 14 : 70),
        left: stage.upright ? stage.safe.left + 16 : 0,
        right: stage.upright ? null : 0,
        child: Center(
          widthFactor: stage.upright ? 1 : null,
          child: PopIn(
            child: Panel(
              width: 440,
              pad: const EdgeInsets.fromLTRB(24, 16, 24, 18),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Words(s.joinTo(c?.owner ?? ''), size: 20, weight: 700)),
                const SizedBox(height: 4),
                SizedBox(
                  height: 42,
                  child: c == null
                      ? (t == null ? null : Center(child: Words(t == Trouble.offline ? s.offline : s.trouble(t), size: 16, weight: 700, color: _red, align: TextAlign.center)))
                      : FittedBox(fit: BoxFit.scaleDown, child: Row(children: [InkWords(c.name, size: 30, color: Look.gold), const SizedBox(width: 14), Words(s.inIt(c.count), size: 16, weight: 600, color: Look.brown)])),
                ),
                if (c != null && _nameless) ...[const SizedBox(height: 8), NameField(onDone: _join)],
                if (c != null && t != null) ...[const SizedBox(height: 8), Words(s.trouble(t), size: 15, weight: 700, color: _red)],
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(flex: 5, child: Chunky(height: 54, pulse: c != null, onTap: c != null ? _join : (t == null ? null : _look), child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(c == null && t != null ? s.tryAgain : s.join, size: 26)))),
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: Chunky(height: 54, colors: Look.teal, onTap: _app.closeInvite, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.close, size: 20)))),
                ]),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}

// ---- the result of the road of the day ----

class DayResult extends StatefulWidget {
  const DayResult({super.key, required this.result});

  final RunResult result;

  @override
  State<DayResult> createState() => _DayResultState();
}

class _DayResultState extends State<DayResult> with SingleTickerProviderStateMixin {
  late final AnimationController _count = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..forward();

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, d = widget.result.duel!, p = app.profile, left = p.ladder.triesLeft(app.today), counted = d.attempt > 0, best = counted && d.mine > d.before, rival = d.self ? null : d.rival?.run, name = rival == null ? '' : rivalName(app, rival);
    final g = app.online?.group, all = g?.ranked(Board.week) ?? const [], at = all.indexWhere((r) => r.$2.id == app.online?.me), from = math.max(0, math.min(at - 1, all.length - 3));
    Widget button(String text, VoidCallback tap, {List<Color> colors = Look.red, bool main = false}) => Chunky(height: 56, colors: colors, pulse: main, onTap: tap, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: main ? 25 : 20)));
    return Stack(alignment: Alignment.center, children: [
      const Shade(alpha: 0.66),
      if (best) const IgnorePointer(child: OverflowBox(maxWidth: 1200, maxHeight: 1200, child: Rays(size: 1000))),
      Padding(
        padding: Stage.of(context).safe.copyWith(top: 8, bottom: 8),
        child: PopIn(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              InkWords(!counted ? s.practice : (best ? s.newBestToday : s.roadDone), size: 46, gradient: best ? const [Color(0xFFFFF7C2), Color(0xFFF29A1F)] : const [Color(0xFFFFFFFF), Color(0xFFE2C9A0)]),
              Panel(
                width: 640,
                pad: const EdgeInsets.fromLTRB(24, 18, 24, 18),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Expanded(
                      child: Column(children: [
                        Padding(padding: const EdgeInsets.fromLTRB(0, 10, 0, 20), child: Avatar(hero: p.hero, outfit: p.outfits[p.hero], frame: p.frame, size: 58)),
                        AnimatedBuilder(animation: _count, builder: (context, _) => InkWords('${(d.mine * Curves.easeOut.transform(_count.value)).round()}', size: 44, color: Look.gold)),
                        Words(s.todayBest(p.ladder.pointsOn(d.day!)), size: 15, weight: 600, color: Look.brown),
                        if (rival != null) Words(d.lead > 0 ? s.passed(name) : s.pass(s.points(1 - d.lead), name), size: 16, weight: 700, color: d.lead > 0 ? const Color(0xFF4E7F1E) : _red),
                      ]),
                    ),
                    if (g != null) ...[
                      const SizedBox(width: 18),
                      SizedBox(
                        width: 350,
                        child: Column(children: [
                          FittedBox(fit: BoxFit.scaleDown, child: Words('${g.name}  ·  ${s.week}', size: 17, big: true, color: Look.brown)),
                          const SizedBox(height: 5),
                          for (final (place, f) in all.skip(from).take(3)) _Row(place, f, Board.week, me: f.id == app.online!.me),
                          if (app.online!.trouble case final t?) Words(s.trouble(t), size: 13, weight: 700, color: _red) else Words(s.weekRule, size: 13, weight: 600, color: Look.brown),
                        ]),
                      ),
                    ],
                  ]),
                  for (final m in widget.result.missions.take(1))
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
                  if (left == 0) Padding(padding: const EdgeInsets.only(top: 8), child: Words(s.noTries, size: 15, weight: 600, color: Look.brown)),
                  const SizedBox(height: 13),
                  Row(children: [
                    if (left > 0) ...[Expanded(flex: 4, child: button(s.tryOf(ladderTries - left + 1, ladderTries), () => app.playDay(counted: true), main: true)), const SizedBox(width: 10)],
                    Expanded(flex: 3, child: button(s.practice, app.playDay, colors: Look.amber)),
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: button(s.home, app.closeResults, colors: Look.teal)),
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
