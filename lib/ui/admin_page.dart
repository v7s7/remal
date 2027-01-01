import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/live.dart';
import '../app/online.dart';
import '../app/strings.dart';
import 'duel.dart' show LineField;
import 'kit.dart';
import 'keep_page.dart' show ListLine;
import 'pages.dart';

/// The page of the owner: how many play. Who has not been here before needs the
/// code that `node server/admin.js code` prints.
class AdminPage extends StatefulWidget {
  const AdminPage(this.live, {super.key, required this.onBack});

  final Live live;
  final VoidCallback onBack;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  Live get _live => widget.live;
  String _code = '';

  /// He has sent a code, so he hears about it when it is wrong. The first question only asks whether this account is the owner.
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _live
      ..trouble = null
      ..manage();
  }

  Future<void> _enter() async {
    if (_code.trim().isEmpty) return;
    _sent = true;
    await _live.manage(code: _code);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _live,
        builder: (context, _) {
          final app = AppScope.of(context), s = app.s;
          return GamePage(title: s.adminPage, onBack: widget.onBack, child: !_live.admin ? _door(app) : (_live.numbers == null ? _trouble(s, _live.trouble) : _numbers(s, _live.numbers!)));
        },
      );

  Widget _trouble(S s, Trouble? t) => SizedBox(height: 24, child: t == null ? null : Center(child: FittedBox(fit: BoxFit.scaleDown, child: Words(t == Trouble.offline ? s.offline : s.trouble(t), size: 15, weight: 700, color: const Color(0xFFB3261E)))));

  /// On the left: on an upright phone the keyboard covers the right half.
  Widget _door(App app) {
    final s = app.s;
    return Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 360,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Words(s.adminCode, size: 24, big: true),
          const SizedBox(height: 8),
          LineField(hint: 'ABCDE-23456', letters: 14, onText: (v) => _code = v, onDone: _enter),
          _trouble(s, _sent ? _live.trouble : null),
          Chunky(height: 50, colors: Look.red, onTap: _live.busy ? null : _enter, child: InkWords(s.enter, size: 23)),
        ]),
      ),
    );
  }

  Widget _numbers(S s, Numbers n) {
    Widget box(String name, int v) => Expanded(
          child: Slab(
            pad: const EdgeInsets.fromLTRB(6, 5, 6, 4),
            child: Column(children: [
              FittedBox(fit: BoxFit.scaleDown, child: Words(name, size: 13.5, weight: 600, color: Look.brown)),
              FittedBox(fit: BoxFit.scaleDown, child: Text(thousands(v), textDirection: TextDirection.ltr, style: lalezar(25).copyWith(height: 1.25))),
            ]),
          ),
        );
    Widget number(int v) => Text(thousands(v), textDirection: TextDirection.ltr, style: lalezar(19));
    final most = n.days.reduce(math.max);
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [box(s.playersToday, n.today), const SizedBox(width: 9), box(s.newToday, n.fresh)]),
        const SizedBox(height: 9),
        Row(children: [box(s.thisWeek, n.week), const SizedBox(width: 9), box(s.thisMonth, n.month)]),
        const SizedBox(height: 9),
        Slab(
          pad: const EdgeInsets.fromLTRB(12, 6, 12, 9),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Expanded(child: Words(s.last14, size: 13.5, weight: 600, color: Look.brown)), Text(thousands(most), textDirection: TextDirection.ltr, style: rubik(12.5, weight: 600, color: Look.brown))]),
            const SizedBox(height: 5),
            SizedBox(
              height: 62,
              // time goes on in the direction he reads
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final (i, v) in n.days.indexed)
                  Expanded(
                    child: Semantics(
                      label: '$v',
                      child: Container(
                        height: 3 + 59 * (most == 0 ? 0 : v / most),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(color: i == n.days.length - 1 ? const Color(0xFFD9482B) : const Color(0xFFD9A441), borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
                      ),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 9),
        Slab(
          child: Column(children: [
            for (final (i, (name, end)) in [
              (s.inLists, number(n.players)),
              (s.signedIn, number(n.logins)),
              (s.friendGroups, number(n.groups)),
              if (n.hidden > 0) (s.namesWait, number(n.hidden)),
              for (final (build, phones) in n.builds) (_build(build), number(phones)),
            ].indexed) ...[if (i > 0) const Seam(), ListLine(name, end: end, height: 36)],
          ]),
        ),
      ]),
    );
  }

  static String _build(String name) => name.replaceFirst('ios', 'iPhone').replaceFirst('android', 'Android').replaceFirst('web', 'Web');
}
