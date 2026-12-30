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
import 'faces.dart';
import 'kit.dart';
import 'medal.dart';
import 'pages.dart';

const _red = Color(0xFFB02B17);

String scoreText(S s, Board b, int n) => b == Board.week ? s.points(n) : s.metres(n);

// ---- the list ----

/// One friend: his place, his picture, his name and one number.
class _Row extends StatelessWidget {
  const _Row(this.place, this.f, this.board, {required this.me, this.onTap, this.onRemove, this.sure = false});

  static const height = 44.0;

  final int place;
  final Friend f;
  final Board board;
  final bool me, sure;
  final VoidCallback? onTap, onRemove;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, score = f.score(board), name = f.name.isEmpty ? (me ? s.you : s.friend) : f.name;
    return Semantics(
      button: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: LineBox(
            height: height - 4,
            gold: me,
            child: Row(children: [
              SizedBox(width: 28, height: 28, child: score > 0 && place <= 3 ? Medal(place) : Center(child: FittedBox(child: Words(score > 0 ? '$place' : '-', size: 18, big: true, color: Look.brown)))),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Avatar(hero: f.hero, outfit: f.outfit, frame: f.frame, face: f.face, size: 26)),
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(name, size: 18, weight: 700))),
              const SizedBox(width: 8),
              if (onRemove == null)
                InkWords(board == Board.week ? '$score' : s.metres(score), size: 21, color: me ? Look.cream : const Color(0xFFFFE9A0), width: 3.6)
              else
                Chunky(height: 28, width: sure ? 132 : 40, radius: 9, pad: const EdgeInsets.symmetric(horizontal: 5), colors: sure ? Look.red : Look.teal, label: s.takeOut(name), onTap: onRemove, child: sure ? FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.sure, size: 14)) : const SignIcon(Sign.close, size: 13)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The list from the top. Who is not among the first five sees himself, with two
/// above him and two below. [foot] comes after the last friend.
class _List extends StatefulWidget {
  const _List({super.key, required this.group, required this.board, required this.onLook, this.foot, this.manage = false});

  final Group group;
  final Board board;
  final void Function(Friend) onLook;
  final Widget? foot;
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
    _at = ScrollController(initialScrollOffset: i < _rows ? 0 : math.min(i - 2, all.length + (widget.foot == null ? 0 : 1) - _rows) * _Row.height);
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
      children: [
        for (final (place, f) in widget.group.ranked(widget.board))
          _Row(place, f, widget.board, me: f.id == me, sure: _sure == f.id, onTap: widget.manage ? null : () => widget.onLook(f), onRemove: widget.manage && owner && f.id != me ? () => _remove(f) : null),
        ?widget.foot,
      ],
    );
  }
}

// ---- the sheet ----

enum _Page { list, manage, name, group }

/// Three ways to compete: the list of the week, of the month, and 1 against 1.
class FriendsSheet extends StatefulWidget {
  const FriendsSheet({super.key, required this.onWho, required this.onTrainers, this.add = false});

  /// Opens the window with all trainers.
  final VoidCallback onTrainers;

  /// He came to add a friend: his link is ready to be sent at once.
  final bool add;

  /// Opens the page of a friend.
  final void Function(Ranked) onWho;

  @override
  State<FriendsSheet> createState() => _FriendsSheetState();
}

class _FriendsSheetState extends State<FriendsSheet> {
  int _tab = 0;
  _Page _page = _Page.list;
  String _name = '';
  bool _copied = false, _noLink = false, _busy = false, _adds = false;
  String? _sure;
  Timer? _calm;

  final _button = GlobalKey();

  Online get _online => AppScope.read(context).online!;

  @override
  void initState() {
    super.initState();
    // after the sheet has come in
    _calm = Timer(const Duration(milliseconds: 300), () async {
      if (widget.add) await _add();
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    if (!mounted) return;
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
        _adds = false;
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
    if (_page == _Page.name) return app.profile.name.isEmpty ? null : (_adds ? _add() : _go(_Page.group));
    if (_name.trim().isEmpty || _busy) return;
    _busy = true;
    final ok = await _online.make(_name.trim());
    _busy = false;
    if (ok && mounted) _go(_Page.list);
  }

  /// One tap: his friend needs a link, the link needs a group, and the group needs his name. What is missing comes by itself.
  Future<void> _add() async {
    final app = AppScope.read(context);
    if (_busy) return;
    if (_tab == 2) setState(() => _tab = 0);
    if (app.profile.name.isEmpty) {
      _go(_Page.name);
      _adds = true;
      return;
    }
    _adds = false;
    if (_page != _Page.list) _go(_Page.list);
    if (_online.group == null) {
      setState(() => _busy = true);
      final ok = await _online.make(app.s.groupOf(app.profile.name));
      if (!mounted) return;
      setState(() => _busy = false);
      if (!ok) return;
    }
    // the list has to stand there first: the sheet of the phone opens at its button
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (_online.group case final g?) await _invite(g);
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
    final app = AppScope.of(context), s = app.s, o = app.online!, g = o.group, board = _tab == 1 ? Board.month : Board.week, i = o.groups.indexWhere((x) => x.code == g?.code), many = o.groups.length > 1;
    return SizedBox(
      height: 344,
      child: Column(children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 30),
          child: Row(children: [
            for (final (i, t) in [s.week, s.month, app.canMeet ? s.together : s.duelTitle].indexed)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 7),
                child: Semantics(
                  selected: _tab == i,
                  child: Chunky(
                    height: 40,
                    width: 96,
                    radius: 12,
                    colors: _tab == i ? Look.teal : Look.grey,
                    onTap: () {
                      setState(() => _tab = i);
                      _go(_Page.list);
                    },
                    child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(t, size: 19)),
                  ),
                ),
              ),
            if (_tab < 2 && g != null) ...[
              if (many) _Arrow(s.ar ? Sign.next : Sign.back, () => o.choose(o.groups[(i - 1) % o.groups.length])),
              Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Words(g.name, size: 21, big: true)))),
              if (many) _Arrow(s.ar ? Sign.back : Sign.next, () => o.choose(o.groups[(i + 1) % o.groups.length])),
              const SizedBox(width: 8),
              Chunky(height: 40, width: 42, radius: 12, pad: EdgeInsets.zero, colors: Look.teal, label: s.settings, onTap: () => _go(_page == _Page.manage ? _Page.list : _Page.manage), child: SignIcon(_page == _Page.manage ? Sign.check : Sign.gear, size: 21)),
            ],
          ]),
        ),
        const SizedBox(height: 11),
        Expanded(
          child: _tab == 2
              ? Align(alignment: Alignment.topCenter, child: DuelMenu(onAdd: _add, onTrainers: widget.onTrainers))
              : switch (_page) {
                  _Page.name || _Page.group => _writing(app),
                  _ when g == null => _empty(s),
                  _Page.manage => Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: _List(key: ValueKey((g.code, 'manage', g.friends.length)), group: g, board: board, onLook: _look, manage: true)),
                      const SizedBox(width: 14),
                      SizedBox(width: 240, child: _manage(s, o, g)),
                    ]),
                  _ => _board(app, o, g, board),
                },
        ),
      ]),
    );
  }

  /// He is in no group yet.
  Widget _empty(S s) => Center(
        child: SizedBox(
          width: 400,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Pic('ic_medal', height: 84),
            const SizedBox(height: 6),
            Words(s.compete, size: 28, big: true),
            if (_online.trouble case final t?)
              Words(t == Trouble.offline ? s.offline : s.trouble(t), size: 15.5, weight: 700, color: _red, align: TextAlign.center, lines: 2)
            else
              Words(s.groupHow, size: 15.5, weight: 600, color: Look.brown, align: TextAlign.center, lines: 2),
            const SizedBox(height: 14),
            AddFriend(onTap: _add, height: 54, size: 25, pulse: true, wait: _busy),
            const SizedBox(height: 9),
            _wide(_noLink ? s.noLink : s.pasteLink, _paste, colors: Look.teal, height: 40, size: 17),
          ]),
        ),
      );

  void _look(Friend f) {
    AppScope.read(context).tap();
    widget.onWho(f);
  }

  Widget _board(App app, Online o, Group g, Board b) {
    final s = app.s, next = g.next(b, o.me), mine = g.friends.where((f) => f.id == o.me).firstOrNull?.score(b) ?? 0, begun = g.friends.any((f) => f.score(b) > 0);
    final best = [for (final f in g.friends) if (f.last[b.index] == 1) f].firstOrNull, closed = b == Board.month && !app.profile.roadOpen, tired = b == Board.week && app.profile.ladder.triesLeft(app.today) == 0;
    final what = o.trouble != null
        ? s.trouble(o.trouble!)
        : _copied
            ? s.linkCopied
            : closed
                ? s.beatToOpen(eras[0].boss)
                : g.friends.length == 1
                    ? s.aloneHere
                    : next != null
                        ? s.pass(scoreText(s, b, next.$2), next.$1.name.isEmpty ? s.friend : next.$1.name)
                        : (mine > 0 ? s.onTop : (b == Board.week ? s.weekRule : s.monthRule));
    final when = tired
        ? s.noTries
        : !begun && best != null
            ? s.lastBest(best.name.isEmpty ? s.friend : best.name, month: b == Board.month)
            : s.endsIn(b == Board.week ? weekEnds(app.today) : monthEnds(app.today));
    return Column(children: [
      Expanded(
        child: _List(
          // a new place in the list: it opens there again
          key: ValueKey((g.code, b, g.friends.length, g.ranked(b).indexWhere((r) => r.$2.id == o.me))),
          group: g,
          board: b,
          onLook: _look,
          // alone in it: here is room to say how
          foot: g.friends.length > 1
              ? null
              : Padding(
                  padding: const EdgeInsets.fromLTRB(70, 14, 70, 0),
                  child: Column(children: [
                    Words(s.groupHow, size: 15.5, weight: 600, color: Look.brown, align: TextAlign.center, lines: 2),
                    const SizedBox(height: 12),
                    AddFriend(key: _button, onTap: _add, height: 54, size: 25, pulse: !_copied),
                  ]),
                ),
        ),
      ),
      const SizedBox(height: 9),
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Words(what, size: 18, weight: 700, color: o.trouble != null ? _red : Look.ink)),
            const SizedBox(height: 1),
            FittedBox(fit: BoxFit.scaleDown, child: Words(when, size: 14, weight: 600, color: Look.brown)),
          ]),
        ),
        const SizedBox(width: 10),
        if (g.friends.length > 1) ...[AddFriend(key: _button, onTap: _add, width: 150, height: 56), const SizedBox(width: 10)],
        SizedBox(width: 190, child: b == Board.week ? const _PlayDay() : const _PlayRoad()),
      ]),
    ]);
  }

  Widget _manage(S s, Online o, Group g) => ParchmentBox(
        title: s.settings,
        child: Column(children: [
          _wide(s.newGroup, () => _go(_Page.group), colors: Look.amber, height: 42, size: 18),
          const SizedBox(height: 8),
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
            _sure == 'forget' ? s.sure : (AppScope.of(context).cloud?.on ?? false ? s.deleteAccount : s.forgetMe),
            () => _twice('forget', () async {
              // the login goes too: Google and Apple want it to be one step
              final cloud = AppScope.read(context).cloud;
              if (await (cloud?.on ?? false ? cloud!.delete() : o.forget()) && mounted) _go(_Page.list);
            }),
            colors: _sure == 'forget' ? Look.red : Look.teal,
            height: 38,
            size: 15,
          ),
        ]),
      );

  /// His name, or the name of a new group: at the top, where no keyboard covers it.
  Widget _writing(App app) {
    final s = app.s, name = _page == _Page.name, t = app.online!.trouble;
    return BesideKeys(
      high: true,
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

/// Starts the road of the day: a try that counts, or practice when none is left.
class _PlayDay extends StatelessWidget {
  const _PlayDay();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, o = app.online!, left = app.profile.ladder.triesLeft(app.today), ahead = o.ahead, run = ahead == null ? null : o.runOf(ahead);
    // the friend who walks beside him is ready before he taps
    if (run != null) ArtScope.of(context).need(Art.fight(run.hero, run.outfit));
    return left > 0 ? _PlayButton(s.play, s.tryOf(ladderTries - left + 1, ladderTries), () => app.playDay(counted: true)) : Chunky(height: 56, width: double.infinity, colors: Look.teal, onTap: app.playDay, child: InkWords(s.practice, size: 24));
  }
}

/// Starts the Endless Road, for the list of the month.
class _PlayRoad extends StatelessWidget {
  const _PlayRoad();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile;
    if (!p.roadOpen) return const Chunky(height: 56, width: double.infinity, onTap: null, child: SignIcon(Sign.lock, size: 26));
    return _PlayButton(s.play, s.road, () {
      p.endless = true;
      app.newRun();
    });
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton(this.text, this.under, this.onTap);

  final String text, under;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Chunky(
        height: 56,
        width: double.infinity,
        pulse: true,
        onTap: onTap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: [InkWords(text, size: 25), Transform.translate(offset: const Offset(0, -4), child: InkWords(under, size: 14.5, width: 3, color: const Color(0xFFFFE9A0)))]),
        ),
      );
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
      Positioned.fill(
        top: stage.safe.top + 14,
        bottom: stage.safe.bottom + 14,
        left: stage.safe.left + 16,
        right: stage.safe.right + 16,
        child: BesideKeys(
          high: _nameless,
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
                        Padding(padding: const EdgeInsets.fromLTRB(0, 10, 0, 20), child: myAvatar(app, size: 58)),
                        AnimatedBuilder(animation: _count, builder: (context, _) => InkWords('${(d.mine * Curves.easeOut.transform(_count.value)).round()}', size: 44, color: Look.gold)),
                        if (!best) Words(s.todayBest(p.ladder.pointsOn(d.day!)), size: 15, weight: 600, color: Look.brown),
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
                          if (app.online!.trouble case final t?) Words(s.trouble(t), size: 13, weight: 700, color: _red),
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
                        GoldText(m.reward(AppScope.of(context).profile.worth), size: 17, plus: true),
                      ]),
                    ),
                  if (left == 0) Padding(padding: const EdgeInsets.only(top: 8), child: Words(s.noTries, size: 15, weight: 600, color: Look.brown)),
                  const SizedBox(height: 13),
                  Row(children: [
                    Expanded(flex: 4, child: left > 0 ? button(s.tryOf(ladderTries - left + 1, ladderTries), () => app.playDay(counted: true), main: true) : button(s.practice, app.playDay, colors: Look.amber)),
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
