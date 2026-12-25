import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/duel.dart';
import '../core/levels.dart';
import 'duel.dart';
import 'keep_page.dart';
import 'kit.dart';

/// One line of a list or of a profile. [gold]: the one that matters most here.
class LineBox extends StatelessWidget {
  const LineBox({super.key, required this.height, this.gold = false, required this.child});

  final double height;
  final bool gold;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: gold ? const [Color(0xFFFFE68F), Color(0xFFF6B540)] : const [Color(0xFFFFF9E8), Color(0xFFF6E4BC)]),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Look.ink, width: gold ? 2.4 : 1.5),
        ),
        child: child,
      );
}

/// Gold, silver or bronze: an eight-point star with a number, his place or how
/// many he has.
class Medal extends StatelessWidget {
  const Medal(this.place, {super.key, this.count, this.size = 28});

  final int place;
  final int? count;
  final double size;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: count == 0 ? 0.45 : 1,
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(painter: _MedalPainter(place), child: Center(child: InkWords('${count ?? place}', size: size * 0.52, width: 2.4))),
        ),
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

/// What a player has reached, four lines at most. The same for himself and for
/// a friend he looks at.
class PlayerLines extends StatelessWidget {
  const PlayerLines({super.key, required this.road, required this.medals, required this.stars, required this.wins});

  /// Furthest metres ever on the Endless Road, stars, duels won.
  final int road, stars, wins;

  /// First, second and third places. Null when there are no lists.
  final List<int>? medals;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    Widget line(String pic, String name, Widget value, {bool gold = false}) => LineBox(
          height: 52,
          gold: gold,
          child: Row(children: [
            Pic(pic, width: 38, height: 38),
            const SizedBox(width: 11),
            Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Words(name, size: 18, weight: 700))),
            const SizedBox(width: 8),
            value,
          ]),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      line('ic_road', s.road, InkWords(s.metres(road), size: 28), gold: true),
      if (medals case final m?) ...[
        const SizedBox(height: 8),
        line('ic_medal', s.medals, Row(children: [for (final (i, n) in m.indexed) Padding(padding: const EdgeInsetsDirectional.only(start: 7), child: Medal(i + 1, count: n, size: 36))])),
      ],
      const SizedBox(height: 8),
      line('ic_star', s.starsLabel, InkWords('$stars/${allLevels.length * 3}', size: 24, color: const Color(0xFFFFE9A0))),
      const SizedBox(height: 8),
      line('ic_crit', s.duelsWon, InkWords('$wins', size: 24, color: const Color(0xFFFFE9A0))),
    ]);
  }
}

/// How wide the side with the picture and the name is.
const double playerSide = 220;

/// His own profile: picture, name and frame on one side, what he reached on the
/// other.
class ProfileCard extends StatefulWidget {
  const ProfileCard({super.key});

  @override
  State<ProfileCard> createState() => _ProfileCardState();
}

class _ProfileCardState extends State<ProfileCard> {
  /// The locked frame he tapped: the line below says how to earn it.
  int? _asked;

  /// The page of his saved progress is open.
  bool _keeping = false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile, cloud = app.cloud;
    if (cloud != null && (_keeping || cloud.other != null)) return KeepPage(cloud, onBack: () => setState(() => _keeping = false));
    final row = Row(
      // on an upright phone the keyboard covers the right half
      textDirection: Stage.of(context).upright ? TextDirection.ltr : null,
      children: [
        SizedBox(
          width: playerSide,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: EdgeInsets.only(top: cloud == null ? 18 : 10, bottom: cloud == null ? 30 : 16), child: Avatar(hero: p.hero, outfit: p.outfits[p.hero], frame: p.frame, size: 84)),
            const NameField(),
            const SizedBox(height: 10),
            Row(children: [
              for (var f = 0; f < frameNames.length; f++)
                Expanded(
                  child: _Frame(f, onTap: () {
                    setState(() => _asked = p.frames.contains(f) ? null : f);
                    app.tap();
                    if (_asked != null) return;
                    p.frame = f;
                    app.changed();
                  }),
                ),
            ]),
            const SizedBox(height: 3),
            SizedBox(height: 18, child: FittedBox(fit: BoxFit.scaleDown, child: Words(_asked == null ? s.frameName(p.frame) : s.frameHow(_asked!), size: 14, weight: 600, color: Look.brown))),
          ]),
        ),
        const SizedBox(width: 20),
        Expanded(child: PlayerLines(road: p.road, medals: app.online?.medals, stars: p.starCount, wins: p.duelsWon)),
      ],
    );
    if (cloud == null) return row;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      row,
      const SizedBox(height: 11),
      Chunky(
        height: 40,
        width: double.infinity,
        colors: Look.teal,
        pulse: cloud.calls,
        onTap: () {
          cloud.open();
          setState(() => _keeping = true);
        },
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (cloud.on) ...[const SignIcon(Sign.check, size: 18), const SizedBox(width: 9)],
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: InkWords(cloud.on ? s.kept : s.keepIt, size: 19))),
        ]),
      ),
    ]);
  }
}

/// A frame around his own picture, small. Locked ones are pale.
class _Frame extends StatelessWidget {
  const _Frame(this.frame, {required this.onTap});

  final int frame;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, p = app.profile, own = p.frames.contains(frame), on = p.frame == frame;
    return Semantics(
      button: true,
      selected: on,
      label: own ? s.frameName(frame) : '${s.frameName(frame)}: ${s.frameHow(frame)}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 52,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: on ? BoxDecoration(gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE68F), Color(0xFFF6B540)]), borderRadius: BorderRadius.circular(12), border: Border.all(color: Look.ink, width: 2)) : null,
          child: Stack(alignment: Alignment.center, children: [
            Avatar(hero: p.hero, outfit: p.outfits[p.hero], frame: frame, size: 27, dim: !own),
            if (!own) const Positioned(bottom: 2, child: SignIcon(Sign.lock, size: 15)),
          ]),
        ),
      ),
    );
  }
}
