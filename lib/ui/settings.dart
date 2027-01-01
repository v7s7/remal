import 'dart:async';

import 'package:flutter/widgets.dart';

import '../app/app.dart';
import '../app/hook.dart';
import '../app/live.dart';
import '../app/share.dart';
import '../core/balance.dart';
import '../core/lands.dart';
import 'keep_page.dart';
import 'kit.dart';
import 'pages.dart';

/// Sound, vibration and the aim line: on this page and in the pause panel.
List<Widget> _switches(App app, {required Widget Function(String, Widget) row}) {
  final p = app.profile, s = app.s;
  Widget one(String name, bool on, VoidCallback turn) => row(
        name,
        Toggle(
          label: name,
          on: on,
          onTap: () {
            turn();
            app.changed();
          },
        ),
      );
  return [
    one(s.sound, p.sound, () => p.sound = app.sfx.enabled = !p.sound),
    one(s.vibration, p.vibration, () {
      p.vibration = !p.vibration;
      app.buzz(2);
    }),
    one(s.aimLine, p.aimLine, () => p.aimLine = !p.aimLine),
  ];
}

/// Only the switches, for the pause panel.
class SwitchList extends StatelessWidget {
  const SwitchList({super.key});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: _switches(AppScope.of(context), row: (name, end) => Padding(padding: const EdgeInsets.symmetric(vertical: 2.5), child: Row(children: [Expanded(child: Words(name, size: 17, weight: 600)), end]))),
      );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.onBack, required this.onAccount, required this.onLand, required this.onAdmin});

  /// [onAdmin]: the page of the owner. It stands here for him alone; on a phone without a login five taps on the version open it.
  final VoidCallback onBack, onAccount, onLand, onAdmin;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Timer? _sure, _sureLists;
  bool _told = false;
  int _taps = 0;
  Live? _live;

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    _live = app.live?..addListener(_changed);
    if (app.cloud?.on ?? false) _live?.look();
  }

  void _changed() => mounted ? setState(() {}) : null;

  @override
  void dispose() {
    _live?.removeListener(_changed);
    _sure?.cancel();
    _sureLists?.cancel();
    super.dispose();
  }

  void _reset(App app) {
    if (_sure == null) return setState(() => _sure = Timer(const Duration(seconds: 4), () => setState(() => _sure = null)));
    _sure!.cancel();
    setState(() => _sure = null);
    app.resetProgress();
  }

  /// Who plays for a country without a group or a login finds it only here.
  Future<void> _forget(App app) async {
    if (_sureLists == null) return setState(() => _sureLists = Timer(const Duration(seconds: 4), () => setState(() => _sureLists = null)));
    _sureLists!.cancel();
    setState(() => _sureLists = null);
    await app.online!.forget();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s, cloud = app.cloud, land = landOf[p.land], online = app.online;
    Widget list(String title, List<Widget> lines) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(alignment: AlignmentDirectional.centerStart, child: Words(title, size: 20, big: true)),
            const SizedBox(height: 7),
            Slab(child: Column(mainAxisSize: MainAxisSize.min, children: [for (final (i, l) in lines.indexed) ...[if (i > 0) const Seam(), l]])),
          ]),
        );
    return GamePage(
      title: s.settings,
      onBack: widget.onBack,
      end: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: app.live == null ? null : () => ++_taps % 5 == 0 ? widget.onAdmin() : null,
        child: SizedBox(height: 48, child: Center(child: Words('${s.version} ($buildNumber)', size: 14, weight: 600, color: const Color(0xCCFFF4DC)))),
      ),
      child: SingleChildScrollView(
        child: Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            list(s.theGame, [
              ..._switches(app, row: (name, end) => ListLine(name, end: end)),
              // only here: in a run there are no upgrades to look at
              ListLine(
                s.upNumbers,
                end: Toggle(
                  label: s.upNumbers,
                  on: p.upNumbers,
                  onTap: () {
                    p.upNumbers = !p.upNumbers;
                    app.changed();
                  },
                ),
              ),
              ListLine(
                s.language,
                end: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
                  for (final (code, name) in const [('ar', 'العربية'), ('en', 'English')])
                    Padding(
                      padding: const EdgeInsets.only(left: 7),
                      child: Chunky(
                        width: 92,
                        height: 37,
                        radius: 12,
                        colors: p.lang == code ? Look.teal : Look.grey,
                        onTap: () {
                          p.lang = code;
                          app.changed();
                        },
                        child: InkWords(name, size: 18),
                      ),
                    ),
                ]),
              ),
            ]),
            const SizedBox(width: 20),
            list(s.accountHelp, [
              if (cloud != null) ListLine(s.account, end: Words(cloud.on ? s.isSaved : s.notSaved, size: 16, weight: 700, color: cloud.on ? Look.green[2] : const Color(0xFFB3261E)), onTap: widget.onAccount),
              if (land != null || app.online?.world != null)
                ListLine(s.myLand, end: land == null ? null : Row(children: [Flag(land.code, size: 25), const SizedBox(width: 9), Words(s.landName(land), size: 16, weight: 600, color: Look.brown)]), onTap: widget.onLand),
              ListLine(_told ? s.tutorialReset : s.showTutorial, onTap: () {
                p.tutorialDone = false;
                app.changed();
                setState(() => _told = true);
              }),
              if (app.live?.admin ?? false) ListLine(s.adminPage, onTap: widget.onAdmin),
              ListLine(s.privacy, onTap: () => openLink('$privacyLink#${s.ar ? 'ar' : 'en'}')),
              ListLine(s.writeUs, onTap: () => openLink(mailLink)),
            ]),
          ]),
          const SizedBox(height: 3),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            QuietButton(_sure == null ? s.reset : s.resetSure, onTap: () => _reset(app), color: const Color(0xFFB3261E), line: _sure == null),
            // with a login it is on the page of his account
            if (online != null && !(cloud?.on ?? false))
              ListenableBuilder(
                listenable: online,
                builder: (context, _) => online.takesPart
                    ? QuietButton(_sureLists == null ? s.forgetMe : s.sure, onTap: online.busy ? null : () => _forget(app), color: const Color(0xFFB3261E), line: _sureLists == null)
                    : const SizedBox.shrink(),
              ),
          ]),
          if (online?.trouble case final t? when online!.takesPart) Words(s.trouble(t), size: 15, weight: 700, color: const Color(0xFFB3261E)),
          if (devTools) const _DevTools(),
        ]),
      ),
    );
  }
}

/// Only in test builds.
class _DevTools extends StatelessWidget {
  const _DevTools();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), p = app.profile, s = app.s;
    return SizedBox(
      width: 420,
      child: Column(children: [
        Row(children: [
          Expanded(child: Words(s.dev, size: 16, weight: 600)),
          Toggle(
            label: s.dev,
            on: p.dev,
            onTap: () {
              p.dev = !p.dev;
              app.changed();
            },
          ),
        ]),
        if (p.dev)
          Row(children: [
            Expanded(
              child: Chunky(
                height: 40,
                colors: Look.amber,
                onTap: () {
                  p.gold += 5000;
                  app.changed();
                },
                child: InkWords(s.devGold, size: 16),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Chunky(
                height: 40,
                colors: Look.amber,
                onTap: () {
                  p.levels[Upgrade.weapon] = 15;
                  p.levels[Upgrade.rate] = handLevel;
                  p.levels[Upgrade.income] = 10;
                  final arm = p.arm, hero = p.hero, outfit = p.outfits[hero];
                  for (var i = 0; i < weapons.length; i++) {
                    p.grant(arm: i);
                  }
                  for (var i = 0; i < heroes.length; i++) {
                    p.grant(hero: i, outfit: 2);
                    p.grant(hero: i, outfit: 1);
                  }
                  p.grant(arm: arm);
                  p.grant(hero: hero, outfit: outfit);
                  app.changed();
                },
                child: InkWords(s.devMax, size: 16),
              ),
            ),
          ]),
      ]),
    );
  }
}
