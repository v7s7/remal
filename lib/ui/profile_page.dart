import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/online.dart';
import '../app/strings.dart';
import '../core/duel.dart';
import '../core/faces.dart';
import '../core/lands.dart';
import '../core/levels.dart';
import 'duel.dart';
import 'faces.dart';
import 'kit.dart';
import 'medal.dart';
import 'pages.dart';

/// The page of one player: the hero as he wears him, his name with his flag,
/// and four numbers. The same for himself and for anybody he looks at.
class _PlayerPage extends StatelessWidget {
  const _PlayerPage({required this.title, required this.onBack, this.end, required this.hero, required this.outfit, required this.arm, required this.frame, required this.face, this.onFace, required this.name, this.beside, required this.under, required this.stars, required this.road, required this.wins, this.hard, required this.medals, required this.foot});

  final String title, name;
  final VoidCallback onBack;

  /// Chooses another picture. Null for somebody else.
  final VoidCallback? onFace;
  final int hero, outfit, arm, frame, face, stars, road, wins;
  final List<int>? medals;

  /// How many levels he has won on hard, each a medal. Only his own phone knows it.
  final int? hard;
  final Widget? end, beside;
  final Widget under, foot;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget tile(String pic, String name, Widget value) => Expanded(
          child: Slab(
            pad: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Pic(pic, width: 50, height: 50),
              const SizedBox(width: 12),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Words(name, size: 15.5, weight: 600, color: Look.brown), const SizedBox(height: 1), value]),
                ),
              ),
            ]),
          ),
        );
    Widget number(String t) => Words(t, size: 27, big: true);
    return GamePage(
      title: title,
      onBack: onBack,
      end: end,
      child: Row(children: [
        Expanded(flex: 31, child: SceneCard(hero: hero, outfit: outfit, arm: arm)),
        const SizedBox(width: 20),
        Expanded(
          flex: 62,
          child: Column(children: [
            SizedBox(
              height: 92,
              child: Row(children: [
                _Picture(Avatar(hero: hero, outfit: outfit, frame: frame, face: face, size: 60), onTap: onFace),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 31, big: true))), if (beside != null) ...[const SizedBox(width: 14), beside!]]),
                    const SizedBox(height: 4),
                    FittedBox(fit: BoxFit.scaleDown, child: under),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 11),
            Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [tile('ic_star', s.starsLabel, number(thousands(stars))), const SizedBox(width: 12), tile('ic_road', s.roadShort, number(s.metres(road)))])),
            const SizedBox(height: 11),
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (hard != null || medals != null) ...[
                  tile(
                    'ic_medal',
                    s.medals,
                    Row(children: [
                      if (hard case final n?) Padding(padding: const EdgeInsetsDirectional.only(end: 14), child: number('$n/${allLevels.length}')),
                      // those of the friends' lists: on his own page only when he has one, or they look like medals that are missing
                      if (medals case final m? when hard == null || m.any((n) => n > 0))
                        for (final (i, n) in m.indexed) Padding(padding: const EdgeInsetsDirectional.only(end: 7), child: Medal(i + 1, count: n, size: 33)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                ],
                tile('ic_crit', s.duelsWon, number('$wins')),
              ]),
            ),
            const SizedBox(height: 13),
            foot,
          ]),
        ),
      ]),
    );
  }
}

/// The picture of a player. His own has a pencil on it: a tap chooses another one.
class _Picture extends StatelessWidget {
  const _Picture(this.avatar, {this.onTap});

  final Widget avatar;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), pic = Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: avatar);
    if (onTap == null) return pic;
    return Semantics(
      container: true,
      button: true,
      label: app.s.myFace,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          app.tap();
          onTap!();
        },
        child: Stack(alignment: Alignment.center, children: [
          pic,
          PositionedDirectional(
            end: 6,
            bottom: 2,
            child: Container(
              width: 29,
              height: 29,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Look.teal[1], shape: BoxShape.circle, border: Border.all(color: Look.ink, width: 2.2)),
              child: const SignIcon(Sign.edit, size: 14),
            ),
          ),
        ]),
      ),
    );
  }
}

/// "Place 12 in Bahrain", with the flag.
Widget landLine(S s, String land, int at) => Row(mainAxisSize: MainAxisSize.min, children: [
      Flag(land, size: 25),
      const SizedBox(width: 9),
      Words(at > 0 ? s.placeIn(at, s.landName(landOf[land]!)) : s.landName(landOf[land]!), size: 17, weight: 700),
    ]);

/// His own page.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.onBack, required this.onLand, required this.onKeep, required this.onDeed, required this.onGift});

  final VoidCallback onBack, onLand, onKeep;

  /// Lead to the place where a picture or a frame is earned.
  final void Function(Deed, int) onDeed;
  final VoidCallback onGift;

  @override
  State<ProfilePage> createState() => ProfilePageState();
}

class ProfilePageState extends State<ProfilePage> {
  bool _naming = false, _framing = false, _facing = false;

  void _close() => setState(() => _naming = _framing = _facing = false);

  /// Back closes a small window first. Returns false when none was open.
  bool back() {
    if (!_naming && !_framing && !_facing) return false;
    _close();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile, cloud = app.cloud, world = app.online?.world;
    return Stack(fit: StackFit.expand, children: [
      _PlayerPage(
        title: s.profile,
        onBack: widget.onBack,
        hero: p.hero,
        outfit: p.outfits[p.hero],
        arm: p.arm,
        frame: p.frame,
        face: p.face,
        onFace: () => setState(() => _facing = true),
        name: p.name.isEmpty ? s.yourName : p.name,
        beside: Chunky(width: 44, height: 44, radius: 12, pad: EdgeInsets.zero, colors: Look.amber, label: s.yourName, onTap: () => setState(() => _naming = true), child: const SignIcon(Sign.edit, size: 20)),
        under: p.land.isNotEmpty
            ? Semantics(button: true, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onLand, child: landLine(s, p.land, world?.mine?.at ?? 0)))
            : world == null
                ? Words(s.levelsWon(p.stars.where((n) => n > 0).length), size: 17, weight: 700, color: Look.brown)
                : Chunky(height: 36, radius: 11, colors: Look.teal, onTap: widget.onLand, child: InkWords(s.pickLand, size: 17)),
        stars: p.starTotal,
        road: p.road,
        wins: p.duelsWon,
        hard: p.medals.fold<int>(0, (a, b) => a + b),
        medals: app.online?.medals,
        foot: Row(children: [
          if (cloud != null) ...[
            Expanded(
              child: cloud.on
                  ? Semantics(
                      button: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          app.tap();
                          widget.onKeep();
                        },
                        child: Slab(
                          height: 50,
                          border: Look.green[1],
                          colors: const [Color(0xFFE4F0CB), Color(0xFFE4F0CB)],
                          pad: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(children: [
                            const SignIcon(Sign.check, size: 21, color: Color(0xFF8CC63F)),
                            const SizedBox(width: 11),
                            Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(s.kept, size: 18, weight: 700, color: Look.green[2]))),
                          ]),
                        ),
                      ),
                    )
                  : Chunky(height: 52, width: double.infinity, colors: Look.amber, pulse: cloud.calls, onTap: widget.onKeep, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.keepIt, size: 21))),
            ),
            const SizedBox(width: 12),
          ],
          for (final (i, (text, open)) in [(s.faces, () => setState(() => _facing = true)), (s.frames, () => setState(() => _framing = true))].indexed) ...[
            if (i > 0) const SizedBox(width: 12),
            SizedBox(width: 132, child: Chunky(height: 52, width: double.infinity, colors: Look.teal, onTap: open, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(text, size: 21)))),
          ],
        ]),
      ),
      Shown(_naming ? _NameWindow(onDone: _close) : (_framing ? _Frames(onDone: _close, onTrainer: (n) => widget.onDeed(Deed.trainer, n), onGift: widget.onGift) : (_facing ? FaceWindow(onDone: _close, onDeed: widget.onDeed) : null))),
    ]);
  }
}

/// Where he writes his name: high up, and on an upright phone at the left,
/// where no keyboard covers it.
class _NameWindow extends StatelessWidget {
  const _NameWindow({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return SmallWindow(
      top: true,
      width: 390,
      onClose: onDone,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Words(s.yourName, size: 22, big: true),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: NameField(onDone: onDone)),
          const SizedBox(width: 10),
          Chunky(height: 48, width: 92, onTap: onDone, child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(s.done, size: 21))),
        ]),
        const SizedBox(height: 7),
        Words(s.nameHint, size: 14, weight: 600, color: Look.brown),
      ]),
    );
  }
}

/// Every frame there is. What he has not earned says how.
class _Frames extends StatelessWidget {
  const _Frames({required this.onDone, required this.onTrainer, required this.onGift});

  final VoidCallback onDone, onGift;
  final void Function(int) onTrainer;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile;
    void way(int f) => trainerOfFrame(f) == 0 ? onGift() : onTrainer(trainerOfFrame(f));
    Widget one(int f) {
      final own = p.frames.contains(f), on = p.frame == f;
      return Expanded(
        child: Semantics(
          container: true,
          button: true,
          selected: on,
          label: own ? s.frameName(f) : '${s.frameName(f)}: ${s.frameHow(f)}',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              app.tap();
              if (!own) return way(f);
              p.frame = f;
              app.changed();
            },
            child: Slab(
              height: 156,
              colors: on ? Slab.gold : (own ? const [Color(0xFFFFF9EA), Color(0xFFFFF9EA)] : const [Color(0xFFEAD8AE), Color(0xFFEAD8AE)]),
              pad: const EdgeInsets.fromLTRB(5, 8, 5, 6),
              child: Column(children: [
                SizedBox(height: 86, child: Center(child: myAvatar(app, frame: f, size: 50, dim: !own))),
                FittedBox(fit: BoxFit.scaleDown, child: Words(s.frameName(f), size: 16, weight: 700)),
                const SizedBox(height: 3),
                if (own)
                  on ? const SignIcon(Sign.check, size: 21, color: Color(0xFF8CC63F)) : const SizedBox()
                else
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: WayButton(s.frameHow(f), height: 32, size: 13.5, lines: 1, onTap: () => way(f))),
              ]),
            ),
          ),
        ),
      );
    }

    return SmallWindow(
      width: 620,
      onClose: onDone,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Words(s.frames, size: 25, big: true),
        const SizedBox(height: 10),
        Row(children: [for (var f = 0; f < frameNames.length; f++) ...[if (f > 0) const SizedBox(width: 10), one(f)]]),
        const SizedBox(height: 13),
        Chunky(height: 46, width: 170, colors: Look.teal, onTap: onDone, child: InkWords(s.done, size: 21)),
      ]),
    );
  }
}

/// Somebody he found in a list. A friend can be challenged; about a stranger he
/// can only say that the name is not all right.
class OtherPage extends StatefulWidget {
  const OtherPage(this.who, {super.key, this.place = 0, required this.onBack});

  final Ranked who;

  /// His place in his country, when it is known.
  final int place;
  final VoidCallback onBack;

  @override
  State<OtherPage> createState() => _OtherPageState();
}

class _OtherPageState extends State<OtherPage> {
  bool _sure = false, _asked = false;

  /// Whether the server heard it, once he has reported.
  bool? _told;

  Future<void> _report() async {
    if (!_sure) return setState(() => _sure = true);
    setState(() {
      _sure = false;
      _asked = true;
    });
    final ok = await AppScope.read(context).online!.report(widget.who);
    if (!mounted) return;
    setState(() {
      _told = ok;
      _asked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, f = widget.who, o = app.online!, friend = o.friends.any((x) => x.id == f.id), name = o.nameOf(f).isEmpty ? (friend ? s.friend : s.player) : o.nameOf(f);
    return _PlayerPage(
      title: friend ? s.friend : s.player,
      onBack: widget.onBack,
      end: friend
          ? null
          : _told != null
              ? Words(_told! ? s.reported : s.hiddenHere, size: 16, weight: 700, color: Look.cream)
              : Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _asked ? null : _report,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(children: [const SignIcon(Sign.flag, size: 19), const SizedBox(width: 8), Words(_sure ? s.reportSure : s.report, size: 16, weight: 700, color: _sure ? Look.gold : Look.cream)]),
                    ),
                  ),
                ),
      hero: f.hero,
      outfit: f.outfit,
      arm: 0,
      frame: f.frame,
      face: f.face,
      name: name,
      under: f.land.isEmpty ? const SizedBox() : landLine(s, f.land, widget.place),
      stars: f.stars,
      road: f.road,
      wins: f.wins,
      medals: f.medals,
      foot: friend ? Chunky(height: 54, width: double.infinity, onTap: app.playDuel, child: InkWords(s.challenge, size: 24)) : const SizedBox(),
    );
  }
}
