import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../core/lands.dart';
import 'duel.dart';
import 'kit.dart';
import 'pages.dart';

/// Which country he plays for: the flags to choose from, and the one he looks
/// at, large. Nothing is chosen for him, and once a month he may change it.
class LandPage extends StatefulWidget {
  const LandPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<LandPage> createState() => _LandPageState();
}

class _LandPageState extends State<LandPage> {
  bool _ready = false, _others = false;
  String _land = '', _find = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final own = AppScope.of(context).profile.land, here = (View.of(context).platformDispatcher.locale.countryCode ?? '').toLowerCase();
    // the country of the phone is only looked at first
    _land = own.isNotEmpty ? own : (landOf.containsKey(here) ? here : lands.first.code);
    _others = lands.indexWhere((l) => l.code == _land) >= arabLands;
  }

  void _take(App app) {
    if (_land != app.profile.land) app.online?.playFor(_land);
    app.sfx.play('mission');
    app.buzz(2);
    app.changed();
    widget.onBack();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), s = app.s, own = app.profile.land, wait = app.profile.landWait(app.today), it = landOf[_land]!, upright = Stage.of(context).upright;
    final find = _find.trim().toLowerCase(), list = [for (final (i, l) in lands.indexed) if (find.isNotEmpty ? l.ar.contains(find) || l.en.toLowerCase().contains(find) : (i >= arabLands) == _others) l];
    final locked = wait > 0 && _land != own;
    return GamePage(
      title: s.pickLand,
      onBack: widget.onBack,
      middle: PageTabs<bool>(
        width: 150,
        now: _others,
        onTap: (v) => setState(() {
          _others = v;
          _find = '';
        }),
        all: [(false, s.arabLands, null), (true, s.otherLands, null)],
      ),
      child: Row(
        // on an upright phone the keyboard covers the right half
        textDirection: _others && upright ? TextDirection.rtl : null,
        children: [
          SizedBox(
            width: 236,
            child: Slab(
              height: double.infinity,
              colors: const [Color(0xFFFFE08A), Color(0xFFF8BC48)],
              pad: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(children: [
                Expanded(child: Center(child: PopIn(key: ValueKey(_land), from: 0.86, child: LayoutBuilder(builder: (context, box) => Flag(_land, size: box.maxHeight.clamp(60, 146)))))),
                const SizedBox(height: 6),
                FittedBox(fit: BoxFit.scaleDown, child: Words(s.landName(it), size: 29, big: true)),
                const SizedBox(height: 3),
                SizedBox(height: 58, child: Center(child: Words(locked ? s.landLater(wait) : s.landRule, size: 14.5, weight: 600, color: Look.brown, align: TextAlign.center, lines: 3))),
                const SizedBox(height: 8),
                Chunky(height: 52, width: double.infinity, onTap: locked ? null : () => _take(app), child: InkWords(s.choose, size: 24)),
              ]),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Directionality(
              textDirection: s.ar ? TextDirection.rtl : TextDirection.ltr,
              child: Column(children: [
                if (_others) ...[LineField(hint: s.findLand, letters: 20, onText: (v) => setState(() => _find = v), onDone: () {}), const SizedBox(height: 10)],
                Expanded(
                  child: GridView.builder(
                    padding: EdgeInsets.zero,
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 106, mainAxisExtent: 79, crossAxisSpacing: 9, mainAxisSpacing: 9),
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final l = list[i], on = l.code == _land;
                      return Semantics(
                        container: true,
                        button: true,
                        selected: on,
                        label: s.landName(l),
                        excludeSemantics: true,
                        onTap: () => setState(() => _land = l.code),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            app.tap();
                            setState(() => _land = l.code);
                          },
                          child: Slab(
                            radius: 13,
                            border: on ? Look.ink : const Color(0xFFDDC28C),
                            colors: on ? Slab.gold : const [Color(0xFFFFF9EA), Color(0xFFFFF9EA)],
                            pad: const EdgeInsets.fromLTRB(5, 6, 5, 4),
                            child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Flag(l.code, size: 41), FittedBox(fit: BoxFit.scaleDown, child: Words(s.landName(l), size: 14.5, weight: 600))]),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
