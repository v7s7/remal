import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/online.dart';
import '../app/share.dart';
import '../core/lands.dart';
import 'duel.dart';
import 'friends.dart';
import 'kit.dart';
import 'medal.dart';
import 'pages.dart';

/// Whose list it is.
enum Side { friends, land, world, lands }

/// Who has the most stars, or has come furthest on the Endless Road: one list from the first to the last, the first three with their medals. He always sees
/// himself, in the list or below it.
class LeadersPage extends StatefulWidget {
  const LeadersPage({super.key, this.side, required this.onBack, required this.onWho, required this.onLand, required this.onFriends, required this.onAdd, required this.onMatch});

  /// Opens with this list.
  final Side? side;
  final VoidCallback onBack, onLand, onFriends, onAdd, onMatch;

  /// A tap on somebody, with his place in his country when that is known.
  final void Function(Ranked, int place) onWho;

  @override
  State<LeadersPage> createState() => _LeadersPageState();
}

class _LeadersPageState extends State<LeadersPage> {
  late Side? _side = widget.side;

  /// By the furthest metres instead of the stars.
  bool _road = false;
  final _button = GlobalKey();
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? AppScope.read(context).online?.look() : null);
  }

  Future<void> _invite() async {
    final app = AppScope.read(context);
    if (await sendText(app, '${app.s.landMessage}\n$gameLink', _button) && mounted) setState(() => _copied = true);
  }

  /// Himself, as he stands in the lists of the server.
  Ranked _me(App app) {
    final p = app.profile;
    return Ranked({'id': app.online!.me, 'name': p.name, 'hero': p.hero, 'outfit': p.outfits[p.hero], 'frame': p.frame, 'face': p.face, 'road': p.road, 'stars': app.online!.world?.stars ?? p.starTotal, 'wins': p.duelsWon, 'land': p.land, 'medals': app.online!.medals});
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, o = app.online!, p = app.profile, w = o.world, stage = Stage.of(context), room = pageRoom(stage);
    // his country first; without lists of the world only his friends are there
    final side = w == null ? Side.friends : (_side ?? (p.land.isNotEmpty ? Side.land : (o.groups.isNotEmpty ? Side.friends : Side.world)));
    final land = landOf[p.land];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Stack(fit: StackFit.expand, children: [
        const Pic('bg_home', fit: BoxFit.cover, align: Alignment(0.3, 1)),
        const DecoratedBox(decoration: BoxDecoration(color: Color(0x9932120A))),
        Padding(
          padding: EdgeInsets.fromLTRB(room.left, room.top + 10, room.right, room.bottom),
          child: Column(children: [
            Row(children: [
              BackButton(widget.onBack),
              const SizedBox(width: 14),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Semantics(header: true, child: InkWords(s.leaders, size: 31)))),
              const SizedBox(width: 22),
              if (w != null)
                Expanded(
                  flex: 4,
                  child: PageTabs<Side>(
                    fill: true,
                    now: side,
                    onTap: (t) => setState(() => _side = t),
                    all: [
                      (Side.friends, s.friends, null),
                      (Side.land, land == null ? s.myLand : s.landName(land), land == null ? null : Flag(land.code, size: 23)),
                      (Side.world, s.worldTab, null),
                      (Side.lands, s.landsTab, null),
                    ],
                  ),
                ),
            ]),
            const SizedBox(height: 9),
            // what counts. The countries have only their stars
            if (side != Side.lands && (side == Side.friends ? o.groups.isNotEmpty : w!.roads != null)) ...[
              PageTabs<bool>(
                width: 172,
                height: 36,
                now: _road,
                onTap: (v) => setState(() => _road = v),
                all: [(false, s.starsLabel, const Pic('ic_star', width: 21, height: 21)), (true, s.roadShort, const Pic('ic_road', width: 23, height: 23))],
              ),
              const SizedBox(height: 9),
            ],
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 780),
                child: switch (side) {
                  Side.friends => _friends(app, o),
                  Side.land => _land(app, w!, land),
                  Side.world => _world(app, w!),
                  Side.lands => _lands(app, w!),
                },
              ),
            ),
            // no internet: what is there is from the last time
            if (o.trouble != null) Padding(padding: const EdgeInsets.only(top: 6), child: Words(s.trouble(o.trouble!), size: 14, weight: 700, color: Look.gold)),
          ]),
        ),
      ]),
    );
  }

  String _name(App app, Ranked f) {
    final name = app.online!.nameOf(f);
    return name.isEmpty ? (f.id == app.online!.me ? app.s.you : app.s.player) : name;
  }

  void _look(App app, Ranked f, int place) {
    app.tap();
    widget.onWho(f, place);
  }

  // ---- the lists ----

  /// Everybody from the first one on. [top]: the list of a country or of the world, where he is told what is missing to
  /// the next one: in his own line when it can be seen at once, else in a line below the list.
  Widget _all(App app, List<Ranked> list, Side side, {Top? top, required bool road}) => LayoutBuilder(builder: (context, box) {
        final me = app.online!.me, at = list.indexWhere((f) => f.id == me), seen = at >= 0 && (at + 1) * _Row.high <= box.maxHeight;
        final rows = _Scroll([
          for (final (i, f) in list.indexed)
            // a friend who has never walked it has no place
            _Row(road && f.road == 0 ? 0 : i + 1, f, road: road, name: _name(app, f), flag: side == Side.world, me: i == at, under: i == at && seen && top != null ? _missing(app, top, side, road) : null, onTap: () => _look(app, f, side == Side.land && !road ? i + 1 : 0)),
        ]);
        if (top == null || seen) return Align(alignment: Alignment.topCenter, child: rows);
        final my = _me(app);
        return Column(children: [
          Flexible(child: rows),
          const SizedBox(height: 10),
          _Row(top.at, my, road: road, name: _name(app, my), me: true, under: _missing(app, top, side, road), alone: true, onTap: () => _look(app, my, side == Side.land && !road ? top.at : 0)),
        ]);
      });

  String _missing(App app, Top top, Side side, bool road) {
    final s = app.s, next = top.next;
    return (road ? app.profile.road : _me(app).stars) == 0 || top.at == 0
        ? (road ? s.firstRoad : s.firstStar)
        : top.at == 1
            ? s.onTop
            : next != null
                ? s.pass(road ? s.metres(next.$2) : s.starsOf(next.$2), next.$1.isEmpty ? s.player : next.$1)
                : (side == Side.land ? s.placeHere : s.placeWorld);
  }

  Widget _button2(String text, VoidCallback tap, {List<Color> colors = Look.red, Key? key, Sign? sign, bool pulse = false}) => Chunky(
        key: key,
        height: 48,
        width: double.infinity,
        colors: colors,
        pulse: pulse,
        onTap: tap,
        child: FittedBox(fit: BoxFit.scaleDown, child: Row(children: [if (sign != null) ...[SignIcon(sign, size: 18), const SizedBox(width: 9)], InkWords(text, size: 21)])),
      );

  /// A card in place of a list that is still short.
  Widget _card(String title, String text, Widget button, {String? land}) => Center(
        child: Slab(
          width: 380,
          pad: const EdgeInsets.fromLTRB(22, 14, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (land != null) Flag(land, size: 62) else const Pic('ic_medal', height: 64),
            const SizedBox(height: 7),
            FittedBox(fit: BoxFit.scaleDown, child: Words(title, size: 24, big: true)),
            const SizedBox(height: 3),
            Words(text, size: 15.5, weight: 600, color: Look.brown, align: TextAlign.center, lines: 3),
            const SizedBox(height: 12),
            button,
          ]),
        ),
      );

  Widget _friends(App app, Online o) {
    final s = app.s, list = _road ? o.walkers : o.friends;
    if (o.groups.isEmpty) return _card(s.compete, s.groupHow, AddFriend(onTap: widget.onAdd, height: 50, size: 23, pulse: true));
    return Column(children: [
      Expanded(child: _all(app, list, Side.friends, road: _road)),
      const SizedBox(height: 11),
      Row(children: [
        Expanded(child: _button2(s.weekAndMonth, widget.onFriends, colors: Look.teal)),
        const SizedBox(width: 12),
        Expanded(child: _button2(s.addFriend, widget.onAdd, colors: Look.amber, sign: Sign.plus)),
      ]),
    ]);
  }

  Widget _land(App app, World w, Land? land) {
    final s = app.s, road = _road && w.roads != null, top = road ? w.roads!.mine : w.mine;
    if (land == null) return _card(s.whichLand, s.landHow, _button2(s.pickLand, widget.onLand, pulse: true));
    if (top == null) return Center(child: Words(s.moment, size: 17, weight: 600, color: Look.cream));
    final name = s.landName(land);
    return Column(children: [
      Expanded(child: top.best.isEmpty ? _card(s.firstOnes(name), road ? s.firstRoad : s.landHow, const SizedBox(), land: land.code) : _all(app, top.best, Side.land, top: top, road: road)),
      // a country that is still small: how many are missing, and a way to call them
      if (w.need > 0) ...[
        const SizedBox(height: 11),
        Row(children: [
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(s.needPlayers(name, w.need), size: 16, weight: 700, color: Look.cream))),
          const SizedBox(width: 16),
          SizedBox(width: 220, child: _button2(_copied ? s.done : s.invite, _invite, key: _button)),
        ]),
      ],
    ]);
  }

  Widget _world(App app, World w) {
    final s = app.s, road = _road && w.roads != null, top = road ? w.roads!.all : w.all;
    return Column(children: [
      Expanded(child: _all(app, top.best, Side.world, top: app.profile.land.isEmpty ? null : top, road: road)),
      if (app.profile.land.isEmpty) ...[const SizedBox(height: 11), SizedBox(width: 420, child: _button2(s.pickLandToEnter, widget.onLand, pulse: true))],
    ]);
  }

  Widget _lands(App app, World w) {
    final s = app.s, m = w.match, land = app.profile.land, listed = w.lands.any((l) => l.$1 == land);
    return Column(children: [
      if (w.lands.isNotEmpty)
        Expanded(child: Align(alignment: Alignment.topCenter, child: _Scroll([for (final (i, (l, n)) in w.lands.indexed) _LandRow(i + 1, l, n, me: l == land)])))
      else
        Expanded(child: _card(
          s.landsTab,
          s.landsSoon,
          // the match below is the red button of this page
          _button2(land.isEmpty ? s.pickLand : s.invite, land.isEmpty ? widget.onLand : _invite, key: _button, colors: m == null ? Look.red : Look.amber),
        )),
      if (m != null) ...[
        const SizedBox(height: 11),
        Chunky(
          height: 54,
          width: double.infinity,
          onTap: widget.onMatch,
          label: s.versus(s.landName(landOf[m.a]!), s.landName(landOf[m.b]!)),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(children: [Flag(m.a, size: 31), const SizedBox(width: 14), InkWords(s.versus(s.landName(landOf[m.a]!), s.landName(landOf[m.b]!)), size: 22), const SizedBox(width: 14), Flag(m.b, size: 31)]),
          ),
        ),
      ],
      const SizedBox(height: 7),
      FittedBox(fit: BoxFit.scaleDown, child: Words(land.isNotEmpty && !listed && w.need > 0 && w.lands.isNotEmpty ? s.needPlayers(s.landName(landOf[land]!), w.need) : s.averageRule, size: 14, weight: 600, color: Look.cream)),
    ]);
  }
}

// ---- rows ----

/// The list, as high as it needs to be and no higher.
class _Scroll extends StatelessWidget {
  const _Scroll(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Slab(
        pad: const EdgeInsets.all(2.4),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [for (final (i, r) in rows.indexed) ...[if (i > 0) const Seam(), r]]),
        ),
      );
}

/// His place: a medal for the first three.
class _Number extends StatelessWidget {
  const _Number(this.place, {required this.me});

  final int place;
  final bool me;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 46,
        child: Center(
          child: place >= 1 && place <= 3 ? Medal(place, size: 35) : FittedBox(fit: BoxFit.scaleDown, child: Words(place > 0 ? thousands(place) : '-', size: 20, big: true, color: me ? Look.ink : Look.brown)),
        ),
      );
}

/// Place, picture, name and one number.
class _Row extends StatelessWidget {
  const _Row(this.place, this.f, {required this.name, required this.road, this.flag = false, this.me = false, this.alone = false, this.under, required this.onTap});

  static const double high = 46;

  final int place;
  final Ranked f;
  final String name;
  /// His metres stand there and not his stars.
  final bool road;
  final bool flag, me;

  /// In a frame of its own, below the list.
  final bool alone;
  final String? under;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s, inside = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13),
      child: Row(children: [
        _Number(place, me: me),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 17), child: Avatar(hero: f.hero, outfit: f.outfit, frame: f.frame, face: f.face, size: 26)),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(children: [
              Words(name, size: 18.5, weight: 700),
              if (flag && f.land.isNotEmpty) ...[const SizedBox(width: 11), Flag(f.land, size: 23), const SizedBox(width: 8), Words(s.landName(landOf[f.land]!), size: 14.5, weight: 600, color: Look.brown)],
              if (under != null) ...[const SizedBox(width: 12), Words(under!, size: 14.5, weight: 600, color: Look.brown)],
            ]),
          ),
        ),
        const SizedBox(width: 10),
        if (road) Words(f.road == 0 ? '-' : s.metres(f.road), size: 20, big: true) else Stars(f.stars, size: 21),
      ]),
    );
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: alone ? Slab(height: 51, colors: Slab.gold, child: inside) : Container(height: _Row.high, color: me ? Look.gold : null, child: inside),
      ),
    );
  }
}

class _LandRow extends StatelessWidget {
  const _LandRow(this.place, this.land, this.stars, {required this.me});

  final int place, stars;
  final String land;
  final bool me;

  @override
  Widget build(BuildContext context) => Container(
        height: _Row.high,
        color: me ? Look.gold : null,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: Row(children: [
          _Number(place, me: me),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 9), child: Flag(land, size: 31)),
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(AppScope.of(context).s.landName(landOf[land]!), size: 18.5, weight: 700))),
          Stars(stars, size: 21),
        ]),
      );
}

// ---- two countries ----

/// Bahrain against Saudi Arabia: the new stars of this week.
class MatchPage extends StatelessWidget {
  const MatchPage(this.match, {super.key, required this.onBack});

  final Match match;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, m = match, stage = Stage.of(context), room = pageRoom(stage), a = s.landName(landOf[m.a]!), b = s.landName(landOf[m.b]!), all = m.x + m.y, own = m.a == app.profile.land;
    Widget side(String land, String name, int stars, List<Ranked> best) => Expanded(
          child: Column(children: [
            Expanded(
              flex: 10,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(children: [
                    Flag(land, size: 96),
                    const SizedBox(width: 18),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [InkWords(name, size: 29), InkWords(thousands(stars), size: 54, color: const Color(0xFFFFE9A0))]),
                  ]),
                ),
              ),
            ),
            Expanded(
              flex: 9,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final f in best.take(3))
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Slab(
                      width: 94,
                      pad: const EdgeInsets.fromLTRB(5, 11, 5, 5),
                      child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        Avatar(hero: f.hero, outfit: f.outfit, frame: f.frame, face: f.face, size: 32),
                        FittedBox(fit: BoxFit.scaleDown, child: Words(app.online!.nameOf(f).isEmpty ? s.player : app.online!.nameOf(f), size: 15.5, weight: 700)),
                        Stars(f.stars, size: 16),
                      ]),
                    ),
                  ),
              ]),
            ),
          ]),
        );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: CustomPaint(
        painter: _HalvesPainter(s.ar),
        child: Column(children: [
          SizedBox(
            height: 62 + room.top,
            child: Padding(
              padding: EdgeInsets.fromLTRB(room.left, room.top, room.right, 0),
              child: Row(children: [
                BackButton(onBack),
                Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Semantics(header: true, child: InkWords(s.versus(a, b), size: 30))))),
                const SizedBox(width: 48),
              ]),
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: room.left),
              child: Stack(children: [
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [side(m.a, a, m.x, m.best[0]), const SizedBox(width: 50), side(m.b, b, m.y, m.best[1])]),
                Align(alignment: const Alignment(0, -0.5), child: SizedBox.square(dimension: 64, child: CustomPaint(painter: const _AgainstPainter(), child: Center(child: Words(s.against2, size: 21, big: true))))),
              ]),
            ),
          ),
          Padding(padding: EdgeInsets.fromLTRB(room.left + 20, 13, room.right + 20, 13), child: _Balance(all == 0 ? 0.5 : m.x / all, s.ar)),
          Container(
            height: 76 + room.bottom - 14,
            padding: EdgeInsets.fromLTRB(room.left + 20, 0, room.right + 20, room.bottom - 14),
            color: const Color(0x6B1E0A06),
            child: Row(children: [
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Words(s.matchRule, size: 16, weight: 600, color: Look.cream)),
                  const SizedBox(height: 2),
                  Words(s.matchEnds(m.days), size: 16, weight: 700, color: const Color(0xFFFFE9A0)),
                ]),
              ),
              if (own) ...[const SizedBox(width: 16), Chunky(height: 54, width: 230, pulse: true, onTap: app.newRun, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.playFor(a), size: 24)))],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// How the stars are shared between the two.
class _Balance extends StatelessWidget {
  const _Balance(this.share, this.fromRight);

  final double share;
  final bool fromRight;

  @override
  Widget build(BuildContext context) => SizedBox(height: 21, child: CustomPaint(size: Size.infinite, painter: _BalancePainter(share, fromRight)));
}

const _ours = [Color(0xFFD9472B), Color(0xFFB52F1B)], _theirs = [Color(0xFF2F9A5C), Color(0xFF1C7344)];

class _BalancePainter extends CustomPainter {
  const _BalancePainter(this.share, this.fromRight);

  final double share;
  final bool fromRight;

  @override
  void paint(Canvas c, Size s) {
    final all = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(s.height / 2)), inner = all.deflate(2.4), w = inner.width * share, at = fromRight ? inner.right - w : inner.left + w;
    c.drawRRect(all, Paint()..color = Look.ink);
    c.save();
    c.clipRRect(inner);
    c.drawRect(Rect.fromLTRB(inner.left, inner.top, at, inner.bottom), Paint()..color = fromRight ? const Color(0xFF49B878) : const Color(0xFFF26A4B));
    c.drawRect(Rect.fromLTRB(at, inner.top, inner.right, inner.bottom), Paint()..color = fromRight ? const Color(0xFFF26A4B) : const Color(0xFF49B878));
    c.drawRect(Rect.fromCenter(center: Offset(at, s.height / 2), width: 3, height: s.height), Paint()..color = Look.ink);
    c.restore();
  }

  @override
  bool shouldRepaint(_BalancePainter old) => old.share != share || old.fromRight != fromRight;
}

/// His side red, the other one green, parted by a slanting line.
class _HalvesPainter extends CustomPainter {
  const _HalvesPainter(this.ar);

  final bool ar;

  @override
  void paint(Canvas c, Size s) {
    Paint side(List<Color> k) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: k).createShader(Offset.zero & s);
    c.save();
    if (!ar) {
      c.translate(s.width, 0);
      c.scale(-1, 1);
    }
    final m = s.width / 2;
    c.drawRect(Offset.zero & s, side(_theirs));
    c.drawPath(
      Path()
        ..moveTo(m + 32, 0)
        ..lineTo(s.width, 0)
        ..lineTo(s.width, s.height)
        ..lineTo(m - 32, s.height)
        ..close(),
      side(_ours),
    );
    c.drawLine(Offset(m + 32, 0), Offset(m - 32, s.height), Paint()
      ..color = Look.ink
      ..strokeWidth = 4);
    c.restore();
  }

  @override
  bool shouldRepaint(_HalvesPainter old) => old.ar != ar;
}

class _AgainstPainter extends CustomPainter {
  const _AgainstPainter();

  @override
  void paint(Canvas c, Size s) {
    final at = s.center(Offset.zero), r = s.width / 2;
    c.drawPath(star8(at, r), Paint()..color = Look.ink);
    c.drawPath(star8(at, r * 0.88), Paint()..color = const Color(0xFFE9A32A));
    c.drawPath(star8(at, r * 0.72), Paint()..color = const Color(0xFFFFE28A));
  }

  @override
  bool shouldRepaint(_AgainstPainter old) => false;
}
