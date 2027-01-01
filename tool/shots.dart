// Pictures of the real app for checking the design:
//   flutter test tool/shots.dart --dart-define=SET=run   (home, run, later, tricks, worlds, road, daily, end, sizes, heroes, motion, jumps, levels, first, golem, back, door, cards, duel, team, pause, friends, login, pages, train, notes, book)
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rimal/core/lands.dart';
import 'package:rimal/core/art_data.g.dart';
import 'package:rimal/app/cloud.dart';
import 'package:rimal/app/share.dart';
import 'package:rimal/app/together.dart';
import 'package:rimal/core/balance.dart';
import 'package:rimal/core/book.dart';
import 'package:rimal/core/bot.dart';
import 'package:rimal/core/duel.dart';
import 'package:rimal/core/faces.dart';
import 'package:rimal/core/gear.dart';
import 'package:rimal/core/levels.dart';
import 'package:rimal/core/ladder.dart';
import 'package:rimal/core/profile.dart';
import 'package:rimal/core/sim.dart';
import 'package:rimal/game/art.dart';
import 'package:rimal/game/golem.dart';
import 'package:rimal/game/hero.dart';
import 'package:rimal/ui/book_tab.dart';
import 'package:rimal/ui/gear_tab.dart';
import 'package:rimal/ui/duel.dart' show DuelResult;
import 'package:rimal/ui/figures.dart' show FoePic;
import 'package:rimal/ui/home_screen.dart';
import 'package:rimal/ui/kit.dart';
import 'package:rimal/ui/sheets.dart';

import '../test/support/harness.dart';
import '../test/support/lists.dart';
import '../test/support/rooms.dart';

const _set = String.fromEnvironment('SET', defaultValue: 'run');

void main() {
  if (_set == 'run' || _set == 'later') {
    for (final era in _set == 'run' ? [0, 1, 2] : [3, 4, 5, 6]) {
      testWidgets('run $era', (t) async {
        final p = await Player.open(t, bot: 0.75, setup: (p) {
          p.lang = era == 1 ? 'en' : 'ar';
          p.wins.fillRange(0, era, 1);
          p.era = era;
          p.best[era] = 0.62;
          p.grant(arm: [1, 4, 6, 8, 10, 11, 12][era], hero: [0, 2, 4, 5, 6, 5, 0][era], outfit: [0, 1, 0, 0, 1, 2, 2][era]);
          p.levels[Upgrade.weapon] = 13 + 4 * era;
          p.levels[Upgrade.rate] = 12;
          p.reach(era * levelsPerWorld + 9, step: 4);
        });
        p.app.newRun(seed: 21);
        await p.run(0.2);
        final sim = p.app.sim!;
        await p.run(30, until: () => sim.foes.any((e) => e.x < 700));
        await p.shot('run${era}_a');
        await p.run(60, until: () => sim.kills > 3 && sim.foes.any((e) => e.x < 620));
        await p.shot('run${era}_b');
        await p.run(60, until: () => sim.time > sim.length * 0.62 && sim.foes.length > 2);
        await p.shot('run${era}_c');
        await p.run(60, until: () => sim.boss != null);
        await p.run(0.9);
        await p.shot('run${era}_boss1');
        await p.run(60, until: () => sim.boss == null || sim.boss!.x < 700);
        await p.shot('run${era}_boss2');
        await p.run(200, until: () => p.game.ended);
        for (final (i, s) in [0.45, 0.6, 0.9].indexed) {
          await p.run(s);
          await p.shot('run${era}_end$i');
        }
        await p.run(4);
        await p.shot('run${era}_result');
        debugPrint('era $era ${sim.phase} ${(sim.distance * 100).round()}% kills ${sim.kills} heads ${sim.headshots} streak ${sim.bestStreak}');
        await p.close();
      });
    }
  }

  // the endless road goes on through all six worlds, and then into the first again
  if (_set == 'later') {
    testWidgets('road through all worlds', (t) async {
      final p = await Player.open(t, bot: 1, setup: (p) => p
        ..wins.fillRange(0, eras.length, 1)
        ..grant(arm: 11, hero: hunter)
        ..endless = true
        ..dev = true
        ..levels[Upgrade.weapon] = 60
        ..levels[Upgrade.rate] = 12);
      p.app.newRun(seed: 9);
      await p.run(0.3);
      final sim = p.app.sim!;
      for (var lap = 1; lap <= eras.length; lap++) {
        final there = await p.run(300, until: () => sim.lap >= lap);
        // ignore: avoid_print
        print('lap $lap reached: $there, ${sim.metres} m, ${sim.phase}');
        for (final (i, s) in [0.3, 0.7, 2.4].indexed) {
          await p.run(s);
          await p.shot('cross${lap}_$i');
        }
      }
      await p.close();
    });
  }

  // the enemies of the later worlds, one at a time, and the new weapons and heroes
  if (_set == 'tricks') {
    for (final (name, id, x, arm, hero, every) in [
      ('dig', 'dhabb', 640.0, 8, 0, 0.42), ('king', 'king_dhabb', 640.0, 8, 0, 0.42), ('swoop', 'owl', 620.0, 9, 6, 0.3), ('sling', 'slinger', 560.0, 9, 6, 0.33), //
      ('flag', 'bearer', 600.0, 0, 6, 0.3), ('roll', 'porcupine', 560.0, 10, 5, 0.4), ('leap', 'king_leopard', 600.0, 10, 5, 0.17), ('volcano', 'volcano', 620.0, 11, 5, 0.5), //
      ('mend', 'fixer', 640.0, 12, 0, 0.3), ('carry', 'lantern', 520.0, 12, 0, 0.22), ('mirage', 'gazelle', 670.0, 12, 6, 0.2), ('refill', 'sentinel', 560.0, 12, 0, 0.45), //
      ('camel', 'camel', 540.0, 12, 0, 0.22), ('falcon', 'big_hawk', 640.0, 9, 0, 0.35), ('lion', 'lion', 640.0, 12, 5, 0.42), ('ray', 'camel', 760.0, 12, 0, 0.05), //
      ('rider', 'rider', 520.0, 11, 6, 0.25), ('stone', 'basalt', 520.0, 11, 6, 0.25), ('dog', 'marine', 470.0, 1, 5, 0.17), ('viper', 'viper', 560.0, 0, 5, 0.1), //
    ]) {
      testWidgets('trick $name', (t) async {
        final era = name == 'falcon' ? 6 : eras.indexWhere((e) => [e.weak, e.medium, e.tank, e.flyer, e.boss, e.jumper, e.shielded].contains(id));
        final p = await Player.open(t, setup: (p) => p
          ..wins.fillRange(0, eras.length, 1)
          ..era = era
          ..grant(arm: arm, hero: hero)
          ..levels[Upgrade.weapon] = 12
          ..reach(era * levelsPerWorld + 9));
        p.app.newRun(seed: 5);
        await p.run(0.4);
        final sim = p.app.sim!;
        while (sim.phase == Phase.choosing) {
          sim.choose(sim.offer.first);
        }
        sim
          ..spawnIn = 999
          ..helpIn = name == 'dog' ? 0.3 : 99
          ..aim = name == 'ray' ? 0.12 : 1.0;
        await p.run(4, until: () => sim.phase == Phase.running);
        final d = enemies[id]!, fall = const {'rider', 'stone', 'camel'}.contains(name), e = Enemy(d, x, d.flies ? 200 : 0, fall ? 1 : 900, 900, 901, 0.0)
          ..act = name == 'mend' ? 1.9 : 0.3
          ..clock = name == 'roll' ? 1.9 : (d.trick == Trick.dig ? 1.8 : 0);
        sim.foes.add(e);
        if (name == 'flag') sim.foes.addAll([Enemy(enemies['mongoose']!, 500, 0, 900, 900, 902, 0.3), Enemy(enemies['caracal']!, 700, 0, 900, 900, 903, 0.6)]);
        if (name == 'mend') sim.foes.addAll([Enemy(enemies['fennec']!, 520, 0, 300, 900, 902, 0.3), Enemy(enemies['camel']!, 760, 0, 800, 900, 903, 0.6)]);
        if (name == 'carry' || name == 'refill') sim.foes.add(Enemy(enemies['fennec']!, 400, 0, 900, 900, 902, 0.3));
        await p.run(0.1);
        if (name == 'ray') await p.run(20, until: () => sim.rayNext && sim.reload > 0.9);
        for (var i = 0; i < 9; i++) {
          sim.xp = -999;
          if (name == 'refill' && i == 1) sim.shots.add(Shot(e.x - 60, sim.enemyBase(e) + d.h * 0.5, 1500, 0, 0));
          if (name == 'mirage' && i == 5) {
            for (final o in sim.foes.where((o) => o.fake).take(1)) {
              sim.shots.add(Shot(o.x - 60, sim.enemyBase(o) + d.h * 0.4, 1500, 0, 0));
            }
          }
          if (fall && i == 1) sim.shots.add(Shot(e.x - 60, sim.enemyBase(e) + d.h * 0.4, 1500, 0, 0));
          if ((name == 'sling' || name == 'swoop') && i == 2) sim.shots.add(Shot(e.x - 60, sim.enemyBase(e) + d.h * 0.5, 1500, 0, 0));
          await p.shot('trick_${name}_$i');
          await p.run(every);
        }
        await p.close();
      });
    }
  }

  void rich(Profile p) {
    p.gold = 1250;
    p.wins[0] = 1;
    p.wins[1] = 1;
    p.best = [1, 1, 0.38];
    p.road = 412;
    p.levels[Upgrade.weapon] = 9;
    p.levels[Upgrade.rate] = 12;
    p.levels[Upgrade.income] = 3;
    p.giftDay = dayNumber(DateTime(2026, 12, 23));
    p.giftStreak = 3;
    p.missions = [Mission(MissionKind.kills, 1, 14), Mission(MissionKind.streak, 0, 3), Mission(MissionKind.bosses, 0)];
  }

  // every screen of a player in the later worlds
  if (_set == 'worlds') {
    for (final (name, lang, size) in const [('ar', 'ar', Size(844, 390)), ('en', 'en', Size(844, 390)), ('up', 'ar', Size(390, 844)), ('small', 'en', Size(667, 375))]) {
      testWidgets('later worlds $name', (t) async {
        final p = await Player.open(t, size: size, setup: (p) {
          rich(p);
          p
            ..lang = lang
            ..gold = 21400
            ..best = [1, 1, 1, 1, 1, 1, 0.4]
            ..reach(65, step: 4)
            ..grant(arm: 9, hero: hunter, outfit: 1)
            ..grant(arm: 8, hero: tracker);
          for (final (i, id) in enemies.keys.indexed) {
            p.felled[id] = i * 7 % 60 + 1;
          }
        }), s = p.app.s;
        Future<void> tap(Finder f) async {
          await t.tap(f.last);
          await p.run(0.5);
        }

        // a row further down in the bag
        Future<void> row(String label) async {
          final list = find.descendant(of: find.byType(Rows), matching: find.byType(Scrollable)), at = t.state<ScrollableState>(list).position;
          for (var y = 0.0; y <= at.maxScrollExtent + 50; y += 50) {
            final it = find.descendant(of: list, matching: find.bySemanticsLabel(label));
            if (it.evaluate().isNotEmpty && t.getRect(list).contains(t.getCenter(it.last))) return tap(it);
            at.jumpTo(math.min(y, at.maxScrollExtent));
            await t.pump();
          }
        }

        await p.shot('w_home6_$name');
        for (final i in [5, 4, 3]) {
          await tap(find.bySemanticsLabel(s.previousWorld));
          await p.shot('w_home${i}_$name');
        }
        for (var i = 0; i < 4; i++) {
          await tap(find.bySemanticsLabel(s.nextWorld));
        }
        await p.shot('w_road_$name');
        await tap(find.bySemanticsLabel(s.previousWorld));
        await tap(find.text(s.map));
        await p.shot('w_map6_$name');
        for (final i in [5, 4, 3]) {
          await tap(find.bySemanticsLabel(s.previousWorld));
          await p.shot('w_map${i}_$name');
        }
        await tap(find.bySemanticsLabel(s.close));
        await tap(find.text(s.collection));
        await p.shot('w_gear_$name');
        await piece(p, 20);
        await p.shot('w_gear3_$name');
        await piece(p, 33);
        await p.shot('w_gear5_$name');
        await piece(p, 39);
        await p.shot('w_gear6_$name');
        await tap(find.text(s.enemiesHere));
        for (final id in ['owl', 'slinger', 'basalt', 'volcano', 'gazelle', 'lion']) {
          await row(s.enemyName(id));
          await p.shot('w_book_${id}_$name');
        }
        await tap(find.text(s.heroesTab));
        for (final i in [hunter, tracker]) {
          await tap(find.bySemanticsLabel(s.heroName(i)));
          await p.shot('w_hero${i}_$name');
        }
        await tap(find.text(s.weaponsTab));
        for (var i = 8; i < weapons.length; i++) {
          await tap(find.bySemanticsLabel(s.weaponName(i)));
          await p.shot('w_arm${i}_$name');
        }
        await p.close();
      });
    }
  }

  // every row of the enemy book, and the giants on the map: nobody may look like somebody else
  if (_set == 'book') {
    for (final (name, lang, size) in const [('ar', 'ar', Size(844, 390)), ('en', 'en', Size(667, 375)), ('tab', 'ar', Size(1180, 820)), ('new', 'ar', Size(844, 390))]) {
      testWidgets('book $name', (t) async {
        final p = await Player.open(t, size: size, setup: (p) {
          rich(p);
          p
            ..lang = lang
            ..best = [1, 1, 1, 1, 1, 1, 0.4]
            ..reach(name == 'new' ? 24 : 69, step: 2);
          for (final (i, id) in enemies.keys.indexed) {
            if (name != 'new' || i % 3 > 0) p.felled[id] = i * 7 % 60 + 1;
          }
        }), s = p.app.s;
        Future<void> tap(Finder f) async {
          await t.tap(f.last);
          await p.run(0.5);
        }

        await tap(find.text(s.collection));
        await tap(find.text(s.enemiesHere));
        for (var w = 0; w < book.length; w++) {
          final id = book[w].firstWhere((id) => enemies[id]!.own || enemies[id]!.buckler, orElse: () => book[w].first);
          t.widget<BookTab>(find.byType(BookTab)).onChoose(id);
          await p.run(0.5);
          final list = find.descendant(of: find.byType(Rows), matching: find.byType(Scrollable)), at = t.state<ScrollableState>(list).position;
          at.jumpTo(math.min(at.maxScrollExtent, w * at.maxScrollExtent / (book.length - 3)));
          await p.run(0.2);
          await p.shot('book${w + 1}_$name');
        }
        await p.close();
      });
    }
    testWidgets('pictures for gold', (t) async {
      final p = await Player.open(t, setup: (p) => p
        ..lang = 'ar'
        ..reach(12, step: 2)
        ..gold = 9000), s = p.app.s;
      await t.tap(find.text(s.shop).last);
      await p.run(0.5);
      await t.tap(find.text(s.faces).last);
      await p.run(0.5);
      final all = find.descendant(of: find.byType(HomeScreen), matching: find.byType(Scrollable));
      if (all.evaluate().isNotEmpty) await t.drag(all.last, const Offset(1500, 0));
      await p.run(0.4);
      await p.shot('book_faces');
      await p.close();
    });
  }

  // signing in, what is saved, and two phones that both have something
  if (_set == 'login') {
    for (final (name, lang, size) in const [('ar', 'ar', Size(844, 390)), ('en', 'en', Size(844, 390)), ('up', 'ar', Size(390, 844)), ('small', 'en', Size(568, 320))]) {
      testWidgets('login $name', (t) async {
        final lists = FakeLists(), far = Profile(seed: 9)
          ..reach(33, step: 3)
          ..gold = 5240
          ..name = 'Aziz';
        final p = await Player.open(t, size: size, online: lists.call, cloud: lists.keep, setup: (p) => p
          ..lang = lang
          ..name = 'عزيز'
          ..reach(12, step: 2)
          ..gold = 730);
        Future<void> tap(Finder f) async {
          await t.tap(f.last);
          await p.run(0.7);
        }

        await p.shot('login_home_$name');
        await tap(find.text(p.app.s.notNow));
        await tap(find.bySemanticsLabel(p.app.s.profile));
        await p.shot('login_profile_$name');
        await tap(find.text(p.app.s.keepIt));
        await p.shot('login_in_$name');
        await tap(find.text(p.app.s.signWith(true)));
        await p.shot('login_on_$name');
        // meanwhile another phone has saved something
        lists.logins['a:aziz'] = (player: p.app.profile.ladder.id, rev: 7, save: saveText(far));
        p.app.profile.gold = 760;
        await p.app.cloud!.save();
        await p.run(0.4);
        await p.shot('login_two_$name');
        lists.down = true;
        await tap(find.text(p.app.s.goOnWithIt));
        await p.shot('login_sure_$name');
        await p.close();
      });
    }
  }

  // every page behind Home, with lists of countries that are only made up here
  if (_set == 'pages') {
    const only = String.fromEnvironment('ONLY');
    for (final (name, lang, size, safe) in const [
      ('ar', 'ar', Size(874, 402), EdgeInsets.fromLTRB(59, 0, 59, 20)), ('en', 'en', Size(667, 375), EdgeInsets.zero), //
      ('tab', 'ar', Size(1180, 820), EdgeInsets.zero), ('up', 'ar', Size(390, 844), EdgeInsets.fromLTRB(0, 47, 0, 34)),
    ]) {
      if (only.isNotEmpty && only != name) continue;
      testWidgets('pages $name', (t) async {
        final fake = FakeLists()..people = _people();
        final p = await Player.open(t, size: size, safe: safe, online: fake.call, cloud: fake.keep, setup: (p) {
          p
            ..lang = lang
            ..name = lang == 'ar' ? 'عزيز' : 'Aziz'
            ..earnFrame(1)
            ..frame = 1
            ..reach(23, step: 3)
            ..gold = 5240
            ..road = 2310
            ..duelsWon = 14
            ..levels[Upgrade.weapon] = 9
            ..levels[Upgrade.rate] = 6
            ..grant(hero: 2)
            ..grant(hero: 1, outfit: 1)
            ..grant(arm: 5)
            ..grant(arm: 3);
          // with --dart-define=TOP=true with very high levels of the three upgrades
          if (!const bool.fromEnvironment('TOP')) return;
          p
            ..gold = 987654321098
            ..levels[Upgrade.weapon] = 123456
            ..levels[Upgrade.rate] = 98765
            ..levels[Upgrade.income] = 123456;
        });
        final home = t.state<HomeScreenState>(find.byType(HomeScreen)), s = p.app.s;
        Future<void> look(String what) async {
          await p.run(0.7);
          // flags come from files, which takes real time
          for (var i = 0; i < 3; i++) {
            await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
            await p.run(0.1);
          }
          await p.shot('page_${what}_$name');
        }

        Future<void> tap(String text) async {
          await t.tap(find.text(text).last);
          await p.run(0.4);
        }

        Future<void> show(SheetKind kind) async {
          while (home.back()) {}
          home.show(kind);
          await look(kind.name);
        }

        await look('home');
        await show(SheetKind.shop);
        await tap(s.heroesTab);
        await look('shop_heroes');
        await tap(s.outfits);
        await look('shop_outfits');
        await tap(s.faces);
        await look('shop_faces');
        await show(SheetKind.bag);
        await tap(s.heroesTab);
        await look('bag_heroes');
        await tap(s.weaponsTab);
        // the one in his hand, a weaker one of his, some that gold buys, one that is too dear, and one behind a boss
        await look('arm_mine');
        for (final (what, i) in const [('weaker', 1), ('buy', 7), ('three', 6), ('two', 10), ('dear', 9), ('locked', 8), ('best', 12)]) {
          await t.tap(find.bySemanticsLabel(s.weaponName(i)).last);
          await look('arm_$what');
        }
        await tap(s.enemiesHere);
        await look('bag_foes');
        await show(SheetKind.settings);
        fake.code = 'ABCDE23456';
        await show(SheetKind.admin);
        await t.enterText(find.byType(EditableText), 'abcde-23456');
        await tap(s.enter);
        await look('admin_in');
        await show(SheetKind.account);
        await tap(s.signWith(true));
        await look('account_on');
        fake.logins['a:aziz'] = (player: p.app.profile.ladder.id, rev: 7, save: saveText(Profile(seed: 9)..reach(33, step: 3)..gold = 760));
        p.app.profile.gold = 5230;
        await p.app.cloud!.save();
        await look('account_two');
        await tap(s.goOnWithIt);
        await p.run(5);
        // without a country, then with one
        await show(SheetKind.leaders);
        await tap(s.myLand);
        await look('leaders_none');
        await show(SheetKind.land);
        await tap(s.arabLands);
        await look('land_arab');
        await tap(s.otherLands);
        await look('land_others');
        await p.app.online!.playFor('om');
        await show(SheetKind.leaders);
        await look('leaders_few');
        p.app.profile
          ..land = ''
          ..landDay = 0;
        fake.group('ABCD23', 'ربع الجمعة', [
          FakeLists.friend('a', 'عبود', hero: 2, frame: 2, face: 4, today: 1510, week: 5230, metres: 1240, medals: [2, 1, 0], road: 2310, stars: 101, wins: 7),
          FakeLists.friend('b', 'سعود', hero: 3, outfit: 1, week: 3100, metres: 830, stars: 77),
          FakeLists.friend('c', 'بو يوسف', hero: 4, frame: 3, face: 13, week: 2790, metres: 610, stars: 41),
          FakeLists.friend('d', '', hero: 0, outfit: 2, today: 300, week: 900, metres: 200, stars: 12),
        ]);
        fake.match = {'a': 'bh', 'b': 'sa', 'x': 412, 'y': 388, 'days': 3, 'best': [_people().where((p) => p['land'] == 'bh').take(3).toList(), _people().where((p) => p['land'] == 'sa').take(3).toList()]};
        await p.app.online!.playFor('bh');
        await p.app.online!.join('ABCD23');
        await show(SheetKind.leaders);
        await tap(s.friends);
        await look('leaders_friends');
        await tap(s.roadShort);
        await look('leaders_friends_road');
        await tap(s.worldTab);
        await look('leaders_world_road');
        await t.tap(find.text(s.landName(landOf['bh']!)).first);
        await p.run(0.4);
        await look('leaders_land_road');
        await tap(s.worldTab);
        await tap(s.starsLabel);
        await look('leaders_world');
        await tap(s.landsTab);
        await look('leaders_lands');
        await show(SheetKind.match);
        await show(SheetKind.leaders);
        await tap('سعود المالكي');
        await look('other');
        for (var i = 0; i < 23; i++) {
          p.app.profile.medals[i] = 1;
        }
        await show(SheetKind.profile);
        await look('profile');
        await t.tap(find.bySemanticsLabel(s.yourName).last);
        await look('profile_name');
        FocusManager.instance.primaryFocus?.unfocus();
        while (home.back()) {}
        await show(SheetKind.profile);
        await tap(s.frames);
        await look('profile_frames');
        home.back();
        await p.run(0.4);
        await tap(s.faces);
        await look('profile_faces');
        for (final (what, n) in const [('wear', 11), ('buy', 4), ('locked', 27)]) {
          final all = find.byType(GridView).last, one = find.descendant(of: all, matching: find.bySemanticsLabel(s.faceName(faceOf(n)!)));
          await t.scrollUntilVisible(one, 60, scrollable: find.descendant(of: all, matching: find.byType(Scrollable)));
          await t.ensureVisible(one);
          await p.run(0.1);
          await t.tap(one);
          await look('profile_faces_$what');
        }
        home.back();
        await look('profile_face');
        while (home.back()) {}
        await look('home_land');
        await p.close();
      });
    }
    testWidgets('page keep', (t) async {
      final fake = FakeLists();
      final p = await Player.open(t, size: const Size(874, 402), safe: const EdgeInsets.fromLTRB(59, 0, 59, 20), online: fake.call, cloud: fake.keep, setup: (p) => p
        ..lang = 'ar'
        ..reach(10)
        ..wins[0] = 1);
      await p.run(0.7);
      await p.shot('page_keep');
      await p.close();
    });
  }

  // the dog beside the hunter, and where he trains it (also the falcon and the net)
  if (_set == 'train') {
    for (final (name, lang, size, safe) in const [
      ('ar', 'ar', Size(874, 402), EdgeInsets.fromLTRB(59, 0, 59, 20)), ('en', 'en', Size(667, 375), EdgeInsets.zero), //
      ('tab', 'ar', Size(1180, 820), EdgeInsets.zero), ('up', 'ar', Size(390, 844), EdgeInsets.fromLTRB(0, 47, 0, 34)),
    ]) {
      testWidgets('train $name', (t) async {
        final p = await Player.open(t, size: size, safe: safe, setup: (p) => p
          ..lang = lang
          ..reach(30, step: 3)
          ..gold = 5240
          ..grant(arm: 5)
          ..grant(hero: falconer)
          ..trained[falconer] = trainSteps
          ..grant(hero: hunter)
          ..trained[hunter] = 1);
        final s = p.app.s, home = t.state<HomeScreenState>(find.byType(HomeScreen));
        await p.run(1);
        await p.shot('train_home_$name');
        home.show(SheetKind.bag);
        await p.run(0.6);
        await t.tap(find.text(s.heroesTab).last);
        await p.run(0.8);
        await p.shot('train_bag_$name');
        for (final (h, i) in const [(Helper.hound, hunter), (Helper.net, nokhatha), (Helper.falcon, falconer)]) {
          await t.tap(find.bySemanticsLabel(RegExp('^${RegExp.escape(s.heroName(i))}')).last);
          await p.run(0.4);
          if (name == 'ar') await p.shot('train_bag_${h.name}_$name');
          await t.tap(find.text(s.trainHelper(h)).last);
          await p.run(0.5);
          await p.shot('train_${h.name}_$name');
          home.back();
          await p.run(0.4);
        }
        await p.close();
      });
    }
  }

  // taking a piece of gear apart, the weights in the enemy book, and what the dog does now
  if (_set == 'apart') {
    for (final (name, lang, size, safe) in const [
      ('ar', 'ar', Size(874, 402), EdgeInsets.fromLTRB(59, 0, 59, 20)), ('en', 'en', Size(667, 375), EdgeInsets.zero), //
      ('tab', 'ar', Size(1180, 820), EdgeInsets.zero), ('up', 'ar', Size(390, 844), EdgeInsets.fromLTRB(0, 47, 0, 34)),
    ]) {
      testWidgets('apart $name', (t) async {
        final p = await Player.open(t, size: size, safe: safe, setup: (p) => p
          ..lang = lang
          ..reach(48, step: 4)
          ..gold = 1240
          ..felled.addAll({for (final e in enemies.values) if (!e.small) e.id: 20}));
        final s = p.app.s, home = t.state<HomeScreenState>(find.byType(HomeScreen));
        await p.run(1);
        home.show(SheetKind.bag);
        await p.run(0.8);
        // an old piece, a vest with its extra line, and the one he wears at the last step
        for (final (i, step) in [(1, 7), (5, 10), (24, 10)]) {
          p.app.profile.gearStep[i] = step;
          await piece(p, i);
          await p.run(0.3);
          await p.shot('apart_gear${i}_$name');
        }
        await piece(p, 1);
        await p.run(0.3);
        await t.tap(find.text(s.apart).last);
        await p.run(0.6);
        await p.shot('apart_window_$name');
        await t.tap(find.text(s.apart).last);
        await p.run(0.6);
        await p.shot('apart_done_$name');
        await t.tap(find.text(s.enemiesHere).last);
        await p.run(0.5);
        for (final id in ['scorpion', 'hyena', 'ibex', 'golem']) {
          await t.tap(find.bySemanticsLabel(s.enemyName(id)).last);
          await p.run(0.3);
          await p.shot('apart_book_${id}_$name');
        }
        await p.close();
      });
    }
  }

  // levels, the map, his gear, and the enemies that jump, charge and hide
  if (_set == 'levels') {
    for (final lang in ['ar', 'en']) {
      testWidgets('map $lang', (t) async {
        final p = await Player.open(t, setup: (p) {
          rich(p);
          p.lang = lang;
          p.reach(17, step: 3);
          p.gearStep[7] = 0;
          p.wears.remove(Slot.boots);
          p.gearStep[6] = 5;
          p.newGear.add(8);
          p.felled.addAll({'scorpion': 212, 'hyena': 64, 'kite': 31, 'locust': 18, 'ibex': 9, 'big_ibex': 1, 'golem': 2, 'corsair': 44, 'marine': 12});
          p.bookTaken.addAll({'scorpion': 2, 'hyena': 1});
        });
        await p.shot('home_$lang');
        await t.tap(find.text(p.app.s.map).last);
        await p.run(0.8);
        await p.shot('map_$lang');
        await t.tap(find.bySemanticsLabel(p.app.s.nextWorld).last);
        await p.run(0.5);
        await p.shot('map_closed_$lang');
        await t.tap(find.bySemanticsLabel(p.app.s.close).last);
        await p.run(0.4);
        await t.tap(find.text(p.app.s.collection).last);
        await p.run(0.8);
        await p.shot('gear_$lang');
        await piece(p, 6);
        await p.run(0.3);
        await p.shot('gear_worn_$lang');
        await piece(p, 16);
        await p.run(0.3);
        await p.shot('gear_closed_$lang');
        await t.tap(find.text(p.app.s.enemiesHere).last);
        await p.run(0.5);
        await p.shot('book_$lang');
        await t.tap(find.bySemanticsLabel(p.app.s.enemyName('golem')).last);
        await p.run(0.5);
        await p.shot('book_boss_$lang');
        await t.tap(find.byWidgetPredicate((w) => w is FoePic && w.id == 'vulture').last);
        await p.run(0.5);
        await p.shot('book_closed_$lang');
        await t.tap(find.text(p.app.s.showLevel).last);
        await p.run(0.8);
        await t.tap(find.bySemanticsLabel(p.app.s.previousWorld).last);
        await p.run(0.3);
        await t.tap(find.bySemanticsLabel(p.app.s.previousWorld).last);
        await p.run(0.5);
        await p.shot('map_prize_$lang');
        await p.close();
      });
    }
    for (final lang in ['ar', 'en']) {
      testWidgets('hard $lang', (t) async {
        final p = await Player.open(t, bot: 0.95, setup: (p) => p
          ..lang = lang
          ..reach(13, step: 6)
          ..medals.setAll(0, [1, 1, 1, 0, 1])
          ..levels[Upgrade.weapon] = 15
          ..levels[Upgrade.rate] = 12);
        await t.tap(find.text(p.app.s.map).last);
        await p.run(0.8);
        await t.tap(find.bySemanticsLabel(p.app.s.previousWorld).last);
        await p.run(0.4);
        await t.tap(find.bySemanticsLabel(p.app.s.levelName(3)).last);
        await p.run(0.4);
        await p.shot('hard_off_$lang');
        await t.tap(find.text(p.app.s.hard).last);
        await p.run(0.4);
        await p.shot('hard_map_$lang');
        await t.tap(find.text(p.app.s.play).last);
        await p.run(1);
        await p.run(40, until: () => p.app.sim!.foes.any((e) => e.strong && e.x < 860));
        await p.shot('hard_run_$lang');
        await p.run(120, until: () => p.app.sim!.phase == Phase.won || p.app.sim!.phase == Phase.lost);
        await p.run(3);
        await p.shot('hard_result_$lang');
        await p.close();
      });
      testWidgets('boss won $lang', (t) async {
        final p = await Player.open(t, bot: 1, setup: (p) => p
          ..lang = lang
          ..reach(9, step: 6)
          ..chooseLevel(9)
          ..levels[Upgrade.weapon] = 26
          ..levels[Upgrade.rate] = 12);
        p.app.newRun(seed: 5);
        await p.run(200, until: () => p.app.sim!.phase == Phase.won || p.app.sim!.phase == Phase.lost);
        await p.run(4);
        await p.shot('boss_won_$lang');
        await p.close();
      });
    }
    for (final (at, id) in [(5, 'locust'), (7, 'ibex'), (4, 'big_ibex'), (13, 'crab'), (15, 'marine_s'), (14, 'big_brute'), (23, 'baboon'), (24, 'big_bear')]) {
      testWidgets('level $at $id', (t) async {
        final p = await Player.open(t, bot: 0.35, setup: (p) => p
          ..lang = at.isEven ? 'en' : 'ar'
          ..reach(at)
          ..dev = true
          ..levels[Upgrade.weapon] = 3 + at ~/ 2);
        p.app.newRun(seed: 7);
        await p.run(0.2);
        final sim = p.app.sim!;
        Enemy? one() => sim.foes.where((e) => e.def.id == id).firstOrNull;
        await p.run(60, until: () => one() != null);
        await p.run(1);
        await p.shot('level${at}_a');
        for (var i = 0; i < 4; i++) {
          await p.run(id.startsWith('big') || id == 'ibex' ? 1.3 : 0.55);
          await p.shot('level${at}_${'bcde'[i]}');
        }
        await p.run(120, until: () => p.game.ended);
        await p.run(8);
        await p.shot('level${at}_result');
        await p.close();
      });
    }
  }

  // frame by frame around one shot
  if (_set == 'motion') {
    for (final (name, arm, era, hero) in [('bow', 2, 0, 0), ('gun', 6, 2, 4)]) {
      testWidgets('motion $name', (t) async {
        final p = await Player.open(t, ratio: 2, bot: 0.9, setup: (p) {
          p.wins.fillRange(0, 3, 1);
          p.era = era;
          p.grant(arm: arm, hero: hero);
          p.levels[Upgrade.weapon] = 14;
          p.levels[Upgrade.rate] = 8;
          p.reach(era * levelsPerWorld + 9, step: 4);
        });
        p.app.newRun(seed: 21);
        await p.run(0.2);
        final sim = p.app.sim!;
        await p.run(60, until: () => sim.time > sim.length * 0.55 && sim.foes.any((e) => e.x < 640 && e.def.w > 60) && sim.sinceShot < 0.02);
        for (var i = 0; i < 24; i++) {
          await p.shot('motion_${name}_${i.toString().padLeft(2, '0')}');
          await p.run(1 / 30);
        }
        await p.close();
      });
    }
  }

  // moments where a picture or a place changes at once: nothing may jump
  if (_set == 'jumps') {
    Future<Player> start(WidgetTester t, {int era = 0, int arm = 1}) async {
      final p = await Player.open(t, setup: (p) => p
        ..wins.fillRange(0, 3, 1)
        ..era = era
        ..grant(arm: arm)
        ..levels[Upgrade.weapon] = 30
        ..reach(era * levelsPerWorld + 9));
      p.app.newRun(seed: 5);
      await p.run(0.4);
      final sim = p.app.sim!;
      while (sim.phase == Phase.choosing) {
        sim.choose(sim.offer.first);
      }
      sim.spawnIn = 999;
      await p.run(4, until: () => sim.phase == Phase.running);
      return p;
    }

    Future<void> film(Player p, String name, int n, {double every = 1 / 60}) async {
      for (var i = 0; i < n; i++) {
        await p.shot('jump_${name}_${i.toString().padLeft(2, '0')}');
        await p.run(every);
      }
      await p.close();
    }

    testWidgets('second wind', (t) async {
      final p = await start(t), sim = p.app.sim!;
      sim.secondWinds = 1;
      sim.foes.add(Enemy(enemies['hyena']!, 330, 0, 900, 900, 901, 0.2));
      sim.foes.add(Enemy(enemies['ibex']!, 420, 0, 900, 900, 902, 0.2));
      await p.run(20, until: () => sim.secondWinds == 0);
      await film(p, 'wind', 12, every: 1 / 30);
    });
    testWidgets('killed in the air', (t) async {
      final p = await start(t), sim = p.app.sim!;
      final e = Enemy(enemies['hyena']!, 480, 0, 1, 9, 901, 0.2);
      sim.foes.add(e);
      await p.run(3, until: () => Sim.lift(e) > 14.5);
      final (x, y) = sim.headOf(e);
      sim.shots.add(Shot(x - 25, y, 1500, 0, 0));
      await film(p, 'leap', 12, every: 1 / 22);
    });
    testWidgets('a bird falls', (t) async {
      final p = await start(t), sim = p.app.sim!;
      final e = Enemy(enemies['kite']!, 480, 60, 1, 9, 901, 0.2);
      sim.foes.add(e);
      await p.run(0.2);
      final (x, y) = sim.headOf(e);
      sim.shots.add(Shot(x - 25, y, 1500, 0, 0));
      await film(p, 'bird', 12, every: 1 / 22);
    });
    testWidgets('a boulder hits him', (t) async {
      final p = await start(t), sim = p.app.sim!;
      sim.foes.add(Enemy(enemies['golem']!, 640, 0, 9000, 9000, 901, 0.2)..act = 0.05);
      await p.run(20, until: () => sim.stun > 0);
      await film(p, 'rock', 12, every: 1 / 30);
    });
    // what the levels brought: a jump, a charge, a shield that breaks
    for (final (name, id, x) in [('hop', 'locust', 560.0), ('crab', 'crab', 560.0), ('baboon', 'baboon', 560.0), ('charge', 'ibex', 590.0), ('shield', 'marine_s', 470.0), ('strong', 'wolf', 520.0)]) {
      testWidgets(name, (t) async {
        final p = await start(t, era: id == 'crab' ? 1 : (id == 'baboon' ? 2 : 0)), sim = p.app.sim!;
        sim.aim = 0.9;
        final d = enemies[id]!, e = Enemy(d, x, 0, 900, 900, 901, 0.0)
          ..shield = d.shield > 0 ? 1 : 0
          ..act = 0.1
          ..strong = name == 'strong';
        sim.foes.add(e);
        await p.run(0.1);
        for (var i = 0; i < 12; i++) {
          if (name == 'shield' && i == 4) sim.shots.add(Shot(e.x - 60, sim.enemyBase(e) + d.h * 0.45, 1500, 0, 0));
          await p.shot('jump_${name}_${i.toString().padLeft(2, '0')}');
          await p.run(name == 'shield' ? 0.05 : (name == 'charge' ? 0.16 : 0.125));
        }
        await p.close();
      });
    }
    testWidgets('victory', (t) async {
      final p = await start(t), sim = p.app.sim!;
      final b = Enemy(enemies['golem']!, 600, 0, 1, 9, 901, 0.2);
      sim.foes.add(b);
      final (x, y) = sim.headOf(b);
      sim.shots.add(Shot(x - 25, y, 1500, 0, 0));
      await p.run(5, until: () => p.game.ended);
      await p.run(0.5);
      await film(p, 'win', 12);
    });
  }

  if (_set == 'home') {
    testWidgets('loading', (t) async {
      for (final (i, size) in const [Size(844, 390), Size(390, 844), Size(1024, 768)].indexed) {
        final p = await Player.open(t, size: size, loading: true);
        await p.shot('loading$i');
        await p.close();
      }
    });
    for (final lang in ['ar', 'en']) {
      testWidgets('home $lang', (t) async {
        final p = await Player.open(t, setup: (p) {
          rich(p);
          p.lang = lang;
          p.era = 1;
        });
        await p.shot('home_$lang');
        for (var i = 2; i < 4; i++) {
          await t.tap(find.bySemanticsLabel(p.app.s.nextWorld).first);
          await p.run(0.5);
          await p.shot('home_world${i}_$lang');
        }
        await t.tap(find.text(p.app.s.collection).last);
        await p.run(0.8);
        await t.tap(find.text(p.app.s.heroesTab).last);
        await p.run(0.4);
        await p.shot('heroes_$lang');
        await t.tap(find.bySemanticsLabel(p.app.s.heroName(3)).last);
        await p.run(0.3);
        await p.shot('heroes_closed_$lang');
        await t.tap(find.bySemanticsLabel(p.app.s.heroName(1)).last);
        await p.run(0.3);
        await p.shot('heroes_price_$lang');
        await t.tap(find.text(p.app.s.weaponsTab).last);
        await p.run(0.3);
        await t.tap(find.bySemanticsLabel(p.app.s.weaponName(6)).last);
        await p.run(0.3);
        await p.shot('weapons_$lang');
        await t.tap(find.bySemanticsLabel(p.app.s.back).last);
        await p.run(0.3);
        for (final (i, name) in [p.app.s.missions, p.app.s.gift].indexed) {
          await t.tap(find.text(name).last);
          await p.run(0.6);
          await p.shot('sheet$i$lang');
          await t.tapAt(const Offset(700, 200));
          await p.run(0.3);
        }
        await t.tap(find.bySemanticsLabel(p.app.s.settings).first);
        p.app.profile.dev = true;
        await p.run(0.6);
        await p.shot('sheet2$lang');
        await t.tapAt(const Offset(60, 200));
        await p.run(0.3);
        while (t.state<HomeScreenState>(find.byType(HomeScreen)).back()) {}
        await p.run(0.4);
        // buying weapon level 10 shows the new bow
        await t.tap(find.byWidgetPredicate((w) => w is Chunky && w.colors == Look.green).first);
        await p.run(1.2);
        await p.shot('reveal_$lang');
        await p.close();
      });
    }
  }

  if (_set == 'daily') {
    for (final lang in ['ar', 'en']) {
      testWidgets('daily challenge $lang', (t) async {
        final p = await Player.open(t, bot: 0.8, now: DateTime(2026, 12, lang == 'ar' ? 24 : 27), setup: (p) {
          rich(p);
          p
            ..lang = lang
            ..allStars = 17
            ..allKills = 1346
            ..allHeads = 402
            ..allBosses = 21
            ..longestStreak = 14;
        });
        await t.tap(find.text(p.app.s.daily).last);
        await p.run(0.8);
        await p.shot('daily_$lang');
        await t.tap(find.text(p.app.s.play).last);
        for (var i = 0; i < 3; i++) {
          await p.run(0.15);
          await p.shot('daily_door${i}_$lang');
        }
        await p.run(0.6);
        final sim = p.app.sim!;
        await p.run(300, until: () => sim.metres > p.app.dailyToday.goals[0]);
        await p.run(0.5);
        await p.shot('daily_star_$lang');
        await p.run(900, until: () => p.game.ended);
        await p.run(4.5);
        await p.shot('daily_result_$lang');
        await p.close();
      });
    }
  }

  if (_set == 'end') {
    testWidgets('lesson, bodies and loss', (t) async {
      final p = await Player.open(t, setup: (p) {
        p.lang = 'ar';
        p.tutorialDone = false;
        p.best[0] = 0.3;
      });
      p.app.newRun(seed: 5);
      await p.run(1);
      final sim = p.app.sim!;
      sim.choose(sim.offer.first);
      await p.run(30, until: () => p.game.lesson);
      await p.run(0.8);
      await p.shot('lesson');
      final g = await t.startGesture(const Offset(300, 200));
      await g.moveBy(const Offset(0, -60));
      await p.run(0.4);
      await p.shot('lesson_after');
      await t.tap(find.bySemanticsLabel(p.app.s.paused).first);
      await p.run(0.6);
      await p.shot('pause');
      await t.tapAt(const Offset(20, 200));
      await p.run(0.3);
      await p.run(60, until: () => sim.danger > 0.6);
      await p.shot('danger');
      await p.run(60, until: () => p.game.ended);
      for (final (i, s) in [0.2, 0.5, 0.9].indexed) {
        await p.run(s);
        await p.shot('loss$i');
      }
      await p.run(3);
      await p.shot('loss_result');
      await p.close();
    });
    testWidgets('bodies', (t) async {
      for (final era in [0, 1, 2]) {
        final p = await Player.open(t, setup: (p) => p
          ..lang = 'en'
          ..wins.fillRange(0, era, 1)
          ..era = era
          ..levels[Upgrade.weapon] = 15);
        p.app.newRun(seed: 5);
        await p.run(0.5);
        final sim = p.app.sim!;
        sim.choose(sim.offer.first);
        sim.powers[Power.thorns] = 1;
        sim.spawnIn = 999;
        final e = eras[era];
        for (final (i, id) in [e.weak, e.medium, e.tank, e.flyer, e.boss].indexed) {
          final d = enemies[id]!, x = 250.0 + i * 135;
          sim.foes.add(Enemy(d, x, d.flies ? 60 : 0, d.isBoss ? 500 : 9, 500, 100 + i, 0.3)..sting = 2);
        }
        await p.run(0.4);
        await p.shot('foes$era');
        for (final f in [...sim.foes]) {
          final (x, y) = sim.headOf(f);
          final (mx, my) = sim.muzzle(0);
          sim.shots.add(Shot(x - 30, y, 1500, 0, 0));
          if (mx > my) f.hp = 1;
        }
        await p.run(0.35);
        await p.shot('fall$era');
        await p.run(0.9);
        await p.shot('bodies$era');
        await p.close();
      }
    });
  }

  if (_set == 'road') {
    testWidgets('helpers, boulders and the next world', (t) async {
      final p = await Player.open(t, bot: 0.8, setup: (p) => p
        ..wins[0] = 1
        ..grant(arm: 7, hero: falconer)
        ..endless = true
        ..road = 60
        ..levels[Upgrade.weapon] = 16
        ..levels[Upgrade.rate] = 9);
      p.app.newRun(seed: 4);
      await p.run(0.4);
      final sim = p.app.sim!;
      Future<void> after(String name, Ev type, List<double> times, double most) async {
        sim.events.clear();
        var seen = false;
        await p.run(most, until: () {
          seen = seen || p.heard.contains(type);
          return seen;
        });
        for (final (i, s) in times.indexed) {
          await p.run(s);
          await p.shot('road_$name$i');
        }
        p.heard.clear();
      }

      p.listen();
      await after('falcon', Ev.falcon, [0.2, 0.22, 0.4], 60);
      await after('windup', Ev.windUp, [0.4, 0.4], 200);
      await after('rock', Ev.rock, [0.3, 0.9], 60);
      await after('lap', Ev.lap, [0.3, 0.7, 1.6], 200);
      await p.close();
    });
    testWidgets('the net, a landing boulder and the golden chest', (t) async {
      final p = await Player.open(t, setup: (p) => p..grant(arm: 3, hero: nokhatha, outfit: 2));
      p.app.newRun(seed: 4);
      await p.run(0.4);
      final sim = p.app.sim!;
      sim.choose(sim.offer.first);
      sim.spawnIn = 99;
      sim.foes.add(Enemy(enemies['wolf']!, 330, 0, 500, 500, 900, 0.2));
      sim.foes.add(Enemy(enemies['golem']!, 640, 0, 500, 500, 901, 0.2)..act = 1.2);
      sim.helpIn = 0;
      sim.chests.add(Chest(500, 1, golden: true));
      for (final (i, s) in [0.12, 0.3, 0.25, 0.3, 0.35, 1.5, 0.35, 0.3].indexed) {
        await p.run(s);
        await p.shot('road_net$i');
      }
      await p.close();
    });
  }

  if (_set == 'heroes') {
    testWidgets('every hero in every pose', (t) async {
      late Art art;
      final p = await Player.open(t, ratio: 2.6);
      art = (t.widget(find.byType(ArtScope)) as ArtScope).art;
      for (var page = 0; page < 3; page++) {
        await t.pumpWidget(RepaintBoundary(key: Player.key, child: ColoredBox(color: const Color(0xFFD9BE94), child: CustomPaint(size: Size.infinite, painter: _Poses(art, page)))));
        await p.shot('poses$page');
      }
      await p.close();
    });
  }

  // the sand giant: every pose on one sheet, then his steps and a throw in the game
  if (_set == 'golem') {
    testWidgets('poses', (t) async {
      final p = await Player.open(t, ratio: 2);
      final art = (t.widget(find.byType(ArtScope)) as ArtScope).art;
      for (var page = 0; page < 4; page++) {
        await t.pumpWidget(RepaintBoundary(key: Player.key, child: ColoredBox(color: const Color(0xFF8FB7C9), child: CustomPaint(size: Size.infinite, painter: _Giant(art, page)))));
        await p.shot('golem_poses$page');
      }
      await p.close();
    });
    for (final (name, act, every, n) in [('walk', 9.0, 1.9 / 12, 12), ('lift', 0.92, 0.075, 16), ('throw', 0.02, 1 / 30, 12)]) {
      testWidgets(name, (t) async {
        final p = await Player.open(t, setup: (p) => p
          ..wins.fillRange(0, 3, 1)
          ..grant(arm: 1)
          ..reach(9));
        p.app.newRun(seed: 5);
        await p.run(0.4);
        final sim = p.app.sim!;
        while (sim.phase == Phase.choosing) {
          sim.choose(sim.offer.first);
        }
        sim.spawnIn = 99;
        sim.aim = 0.9;
        sim.foes.add(Enemy(enemies['golem']!, 600, 0, 9000, 9000, 901, 0.2)..act = act + 0.3);
        await p.run(0.3);
        for (var i = 0; i < n; i++) {
          await p.shot('golem_${name}_${i.toString().padLeft(2, '0')}');
          await p.run(every);
        }
        await p.close();
      });
    }
    // he gets angry at half health, and he is beaten with the boulder over his head
    for (final (name, hp, act, every) in [('angry', 4501.0, 5.0, 0.08), ('fall', 1.0, 0.55, 0.07)]) {
      testWidgets(name, (t) async {
        final p = await Player.open(t, setup: (p) => p
          ..wins.fillRange(0, 3, 1)
          ..grant(arm: 1)
          ..reach(9));
        p.app.newRun(seed: 5);
        await p.run(0.4);
        final sim = p.app.sim!;
        while (sim.phase == Phase.choosing) {
          sim.choose(sim.offer.first);
        }
        sim.spawnIn = 99;
        sim.aim = 0.9;
        final b = Enemy(enemies['golem']!, 600, 0, hp, 9000, 901, 0.2)..act = act;
        sim.foes.add(b);
        await p.run(0.35);
        final (x, y) = sim.headOf(b);
        sim.shots.add(Shot(x - 25, y, 1500, 0, 0));
        for (var i = 0; i < 12; i++) {
          await p.shot('golem_${name}_${i.toString().padLeft(2, '0')}');
          await p.run(every);
        }
        await p.close();
      });
    }
  }

  // the first minutes of a new player, and the numbers of upgrades, weapons and gear
  if (_set == 'pause') {
    for (final lang in ['ar', 'en']) {
      testWidgets('pause $lang', (t) async {
        final p = await Player.open(t, setup: (p) => p.lang = lang);
        await t.tap(find.text(p.app.s.play).last);
        await p.run(1.2);
        final sim = p.app.sim!;
        sim.choose(sim.offer.first);
        await p.run(0.5);
        for (final n in [1, 5, Power.values.length]) {
          for (final (i, w) in Power.values.take(n).indexed) {
            sim.powers[w] = 1 + i % w.max;
          }
          await t.tap(find.bySemanticsLabel(p.app.s.paused).first);
          await p.run(0.6);
          await p.shot('pause_${n}_$lang');
          await t.tap(find.text(p.app.s.resume).last);
          await p.run(0.4);
        }
        await p.close();
      });
    }
  }

  if (_set == 'friends') {
    for (final (lang, size, safe) in [('ar', const Size(844, 390), const EdgeInsets.fromLTRB(47, 0, 47, 21)), ('en', const Size(667, 375), EdgeInsets.zero), ('ar', const Size(390, 844), EdgeInsets.zero), ('en', const Size(1180, 820), EdgeInsets.zero)]) {
      final tag = '${lang}_${size.width.round()}';
      testWidgets('friends $tag', (t) async {
        final fake = FakeLists(), seed = daySeed(20811), theirs = playDuel(0.9, seed), ar = lang == 'ar';
        fake.runs['b'] = DuelRun(seed: seed, name: 'x', hero: 3, outfit: 1, picks: theirs.picks, aims: theirs.aims).code;
        final p = await Player.open(t, bot: 0.8, size: size, safe: safe, online: fake.call, setup: (p) {
          p.lang = lang;
          p.earnFrame(1);
          p.frame = 1;
          p.grant(hero: 1, outfit: 0);
          p.reach(12);
          p.wins[0] = 1;
          p.road = 1240;
          p.duelsWon = 4;
        });
        final home = t.state<HomeScreenState>(find.byType(HomeScreen));
        Future<void> look(String name) async {
          await p.run(0.7);
          await p.shot('friends_${name}_$tag');
        }

        home.show(SheetKind.friends);
        await look('empty');
        await t.tap(find.text(p.app.s.addFriend).last);
        await look('name');
        await t.enterText(find.byKey(const ValueKey('name')), ar ? 'عزيز' : 'Aziz');
        await p.run(0.2);
        await t.tap(find.text(p.app.s.goOn).last);
        await p.run(0.8);
        await look('alone');
        home.back();
        await p.run(0.4);
        fake.group('ABCD23', ar ? 'ربع الجمعة' : 'Friday Friends', [
          FakeLists.friend('a', ar ? 'عبود' : 'Abood', hero: 2, frame: 2, today: 1510, week: 5230, metres: 1240, medals: [2, 1, 0], last: [1, 2], road: 2310, stars: 58, wins: 7),
          FakeLists.friend('b', ar ? 'سعود' : 'Saud', hero: 3, outfit: 1, today: theirs.points, week: 3100, metres: 830, medals: [0, 1, 3], last: [2, 1]),
          FakeLists.friend('c', ar ? 'بو يوسف' : 'Bu Yousif', hero: 4, frame: 3, week: 2790, metres: 610),
          FakeLists.friend('d', '', hero: 0, outfit: 2, today: 300, week: 900, metres: 200),
          FakeLists.friend('e', ar ? 'خالد' : 'Khalid', hero: 1, outfit: 1, week: 0),
        ]);
        p.app.openInvite(groupLink('ABCD23'));
        await look('invite');
        await t.tap(find.text(p.app.s.join).last);
        await p.run(1);
        await look('new');
        p.app.profile.ladder
          ..record(20811, 620, 'A' * 40)
          ..walked(20811, 700);
        for (var d = 20807; d < 20811; d++) {
          p.app.profile.ladder.record(d, 500, 'A' * 40);
        }
        fake.group('ZZZZ22', ar ? 'العائلة' : 'Family', [FakeLists.friend(p.app.online!.me, 'x')]);
        await p.app.online!.sync(now: true);
        await p.app.online!.fetchAhead();
        await look('week');
        await t.tap(find.text(ar ? 'عبود' : 'Abood').last);
        await look('friend');
        await t.tap(find.bySemanticsLabel(p.app.s.back).last);
        await p.run(0.3);
        await t.tap(find.text(p.app.s.month).last);
        await look('month');
        await t.tap(find.bySemanticsLabel(p.app.s.settings).last);
        await look('manage');
        await t.tap(find.text(p.app.s.duelTitle).last);
        await look('duel');
        home.show(SheetKind.profile);
        await look('profile');
        home.back();
        p.app.playDay(counted: true);
        await p.run(20, until: () => p.app.sim!.time > 12 && p.app.sim!.phase == Phase.running);
        await look('run');
        await t.tap(find.bySemanticsLabel(p.app.s.paused).first);
        await look('pause');
        await t.tap(find.text(p.app.s.resume).last);
        await p.run(150, until: () => p.game.ended);
        await p.run(8);
        await look('result');
        p.app.playDay();
        await p.run(2);
        await p.run(150, until: () => p.game.ended);
        await p.run(5);
        await look('practice');
        await p.close();
      });
    }
  }

  // two friends on one road: the menu, the room, the run, a friend who is gone, the result
  if (_set == 'team') {
    const only = String.fromEnvironment('ONLY');
    for (final (name, lang, size) in [('ar', 'ar', const Size(844, 390)), ('en', 'en', const Size(844, 390)), ('tab', 'ar', const Size(1024, 768)), ('up', 'ar', const Size(390, 844))]) {
      if (only.isNotEmpty && only != name) continue;
      testWidgets('team $name', (t) async {
        final rooms = Rooms(delay: const Duration(milliseconds: 60)), ar = lang == 'ar';
        Meeting.clock = () => t.binding.clock.now().microsecondsSinceEpoch / 1e6;
        final p = await Player.open(t, bot: 0.8, size: size, dial: rooms.dial('me'), setup: (p) => p
          ..lang = lang
          ..name = ar ? 'عزيز' : 'Aziz'
          ..trainer = 3
          ..pairs['abcdefabcdef'] = 312
          ..levels[Upgrade.weapon] = 8
          ..levels[Upgrade.rate] = 6
          ..reach(6));
        Future<void> look(String what) => p.shot('team_${what}_$name');
        final home = t.state<HomeScreenState>(find.byType(HomeScreen));
        await look('home');
        home.show(SheetKind.duel);
        await p.run(1.2);
        await look('menu');
        p.app.openTogether();
        await p.run(1.2);
        await look('start');
        await t.tap(find.text(p.app.s.haveCode).last);
        await p.run(1);
        await look('code');
        await t.tap(find.text(p.app.s.invite).last);
        await p.run(1.2);
        await look('room');
        await t.tap(find.text(p.app.s.myGear).last);
        await p.run(1);
        await look('gear');
        home.back();
        await p.run(0.8);
        await look('homewaits');
        final f = BotFriend(rooms, code: p.app.meeting!.code, name: ar ? 'عبود' : 'Abood', skill: 0.8, arm: 4, weapon: 14, rate: 9);
        await p.run(1.2);
        await look('homefull');
        p.app.toRoom();
        await p.run(1.2);
        p.app.meeting!.setReady(true);
        await p.run(0.8);
        await look('ready');
        f.frozen = true;
        f.room.setReady(true);
        await p.run(1.4);
        await look('cards');
        await p.run(1.4);
        await look('chooses');
        f.frozen = false;
        final sim = p.app.sim!, play = p.app.meeting!.play!;
        await p.run(60, until: () => sim.phase == Phase.running && sim.foes.where((e) => e.x < 640).length > 1 && sim.shots.length > 1);
        await look('run1');
        await t.tap(find.bySemanticsLabel(p.app.s.teamSigns));
        await p.run(0.3);
        await look('signs');
        await t.tap(find.text(p.app.s.teamSign(1)).last);
        f.room.play!.sign(3);
        await p.run(0.4);
        await look('called');
        await p.run(90, until: () => sim.tick > 22000 && sim.phase == Phase.running && sim.foes.length > 3 && sim.shots.length > 3);
        await look('run2');
        p.screen.pause();
        await p.run(1);
        await look('pause');
        p.screen.resume();
        await p.run(1);
        rooms.cut('friend');
        await p.run(5);
        await look('waits');
        await p.run(12, until: () => play.alone);
        await p.run(0.7);
        await look('gone');
        await p.run(3);
        await look('alone');
        rooms.mend('friend');
        await p.run(14, until: () => !play.alone);
        await p.run(0.8);
        await look('back');
        await p.run(900, until: () => sim.boss != null && sim.boss!.x < 700 && sim.phase == Phase.running || p.game.ended);
        await look('boss');
        await p.run(900, until: () => p.game.ended);
        for (final (i, s) in [0.4, 0.5, 0.6].indexed) {
          await p.run(s);
          await look('end$i');
        }
        await p.run(4);
        await look('result');
        debugPrint('$name ${sim.metres} m, ${[for (final f in sim.fighters) f.kills]}');
        f.close();
        await p.run(0.7);
        await look('left');
        p.app.closeResults();
        await p.run(0.5);
        await p.close();
      });
    }
  }

  // 1 against 1 at the same time, and everything a friend sees of it
  if (_set == 'versus') {
    const only = String.fromEnvironment('ONLY');
    for (final (name, lang, size) in [('ar', 'ar', const Size(844, 390)), ('en', 'en', const Size(844, 390)), ('tab', 'ar', const Size(1024, 768)), ('up', 'ar', const Size(390, 844))]) {
      if (only.isNotEmpty && only != name) continue;
      testWidgets('versus $name', (t) async {
        final rooms = Rooms(delay: const Duration(milliseconds: 60)), ar = lang == 'ar';
        Meeting.clock = () => t.binding.clock.now().microsecondsSinceEpoch / 1e6;
        final p = await Player.open(t, bot: 0.5, size: size, dial: rooms.dial('me'), setup: (p) => p
          ..lang = lang
          ..name = ar ? 'عزيز' : 'Aziz'
          ..reach(6));
        Future<void> look(String what) => p.shot('versus_${what}_$name');
        final home = t.state<HomeScreenState>(find.byType(HomeScreen));
        await look('home');
        for (final k in [SheetKind.gift, SheetKind.missions, SheetKind.daily, SheetKind.duel]) {
          home.show(k);
          await p.run(1);
          await look('window_${k.name}');
          if (k != SheetKind.duel) home.back();
        }
        p.app.openTogether(mode: Play.solo);
        await p.run(1.2);
        await look('start');
        await t.tap(find.text(p.app.s.invite).last);
        await p.run(1.2);
        await look('room');
        final f = BotFriend(rooms, code: p.app.meeting!.code, name: ar ? 'عبود' : 'Abood', skill: 0.9);
        await p.run(1.2);
        f.room.setReady(true);
        await p.run(0.6);
        await look('ready');
        p.app.meeting!.setReady(true);
        await p.run(4, until: () => p.app.sim?.offer.isNotEmpty ?? false);
        await p.run(0.8);
        await look('cards');
        final sim = p.app.sim!;
        await p.run(60, until: () => sim.phase == Phase.running && sim.time > 9 && sim.foes.where((e) => e.x < 640).length > 1 && sim.shots.isNotEmpty);
        f.live.sign(3);
        await p.run(0.4);
        await look('run');
        p.screen.pause();
        await p.run(1);
        await look('pause');
        p.screen.resume();
        // the friend stood still for some seconds, so he is through later
        f.frozen = true;
        await p.run(7);
        f.frozen = false;
        await p.run(200, until: () => p.game.waitsForHim || p.game.ended);
        await p.run(1.4);
        await look('waits');
        await p.run(100, until: () => find.byType(DuelResult).evaluate().isNotEmpty);
        await p.run(1.5);
        await look('result');
        p.app.again();
        await p.run(1);
        await look('again');
        f.room.setReady(true);
        await p.run(8);
        f.room.quit();
        await p.run(1);
        await look('left');
        await p.run(200, until: () => find.byType(DuelResult).evaluate().isNotEmpty);
        await p.run(1.5);
        await look('left_result');
        f.close();
        p.app.closeResults();
        await p.run(0.5);
        await p.close();
      });
    }
  }

  // three, four and two against two: the room, the cards with a shuffle, the run and the end
  // a friend in the room who is in no list yet, the window for weapon and time, and whose shots are whose
  if (_set == 'room') {
    const only = String.fromEnvironment('ONLY');
    for (final (name, lang, size) in [('ar', 'ar', const Size(844, 390)), ('en', 'en', const Size(844, 390)), ('se', 'ar', const Size(667, 375)), ('tab', 'ar', const Size(1024, 768)), ('up', 'ar', const Size(390, 844)), ('fold', 'en', const Size(884, 800))]) {
      if (only.isNotEmpty && !only.split(',').contains(name)) continue;
      testWidgets('room $name', (t) async {
        final rooms = Rooms(delay: const Duration(milliseconds: 60)), ar = lang == 'ar';
        Meeting.clock = () => t.binding.clock.now().microsecondsSinceEpoch / 1e6;
        final p = await Player.open(t, bot: 0.8, size: size, dial: rooms.dial('me'), online: FakeLists().call, setup: (p) => p
          ..lang = lang
          ..name = ar ? 'عزيز' : 'Aziz'
          ..levels[Upgrade.weapon] = 8
          ..levels[Upgrade.rate] = 6
          ..reach(6));
        Future<void> look(String what) => p.shot('room_${what}_$name');
        p.app
          ..openTogether(mode: Play.team)
          ..meet();
        await p.run(1);
        final f = BotFriend(rooms, code: p.app.meeting!.code, name: ar ? 'عبود' : 'Abood', skill: 0.8, arm: name == 'en' ? 4 : 0, weapon: 14, rate: 9);
        await p.run(1.2);
        await look('team');
        await p.app.befriend(f.room.seat!);
        await p.run(0.5);
        await look('asked');
        f.room.askFriend(p.app.meeting!.seat!, 'K7PQ2M', ar ? 'ربع عبود' : 'Team Abood');
        await p.run(0.6);
        await look('invited');
        p.app.meeting!.answerFriend(f.room.seat!, false);
        p.app.setMode(Play.solo);
        final g = BotFriend(rooms, code: p.app.meeting!.code, name: ar ? 'أم سالم' : 'Umm Salem', id: 'bbcdefabcdef', hero: 1, dial: rooms.dial('g')), h = BotFriend(rooms, code: p.app.meeting!.code, name: ar ? 'خالد' : 'Khalid', id: 'cbcdefabcdef', hero: 5, dial: rooms.dial('h'));
        await p.run(1.2);
        await look('solo');
        p.app.setMode(Play.sides);
        await p.run(0.8);
        await look('sides');
        await t.tap(find.byKey(const ValueKey('rules')));
        await p.run(0.6);
        await t.tap(find.byKey(const ValueKey('weapon 4')));
        await p.run(0.4);
        await look('rules');
        await t.tap(find.text(p.app.s.done).last);
        await p.run(0.6);
        await look('chosen');
        g.close();
        h.close();
        await p.run(0.5);
        p.app.setMode(Play.team);
        await p.run(0.5);
        p.app.meeting!.setReady(true);
        f.room.setReady(true);
        await p.run(3, until: () => p.app.sim != null);
        final sim = p.app.sim!;
        for (var i = 0; i < 3; i++) {
          final from = sim.tick + 1500;
          await p.run(60, until: () => sim.tick > from && sim.phase == Phase.running && {for (final s in sim.shots) s.who}.length == 2 && sim.foes.any((e) => e.x < 700));
          await look('run$i');
        }
        f.close();
        await p.run(0.5);
        p.app.cancelRoom();
        await p.close();
      });
    }
  }
  if (_set == 'four') {
    const only = String.fromEnvironment('ONLY'), part = String.fromEnvironment('PART');
    for (final (name, lang, size) in [('ar', 'ar', const Size(844, 390)), ('en', 'en', const Size(844, 390)), ('se', 'ar', const Size(667, 375)), ('tab', 'ar', const Size(1024, 768)), ('up', 'ar', const Size(390, 844)), ('fold', 'en', const Size(884, 800))]) {
      if (only.isNotEmpty && !only.split(',').contains(name)) continue;
      for (final mode in [Play.solo, Play.sides]) {
        if (part.isNotEmpty && part != mode.name) continue;
        testWidgets('${mode.name} $name', (t) async {
          final rooms = Rooms(delay: const Duration(milliseconds: 60)), ar = lang == 'ar';
          Meeting.clock = () => t.binding.clock.now().microsecondsSinceEpoch / 1e6;
          final p = await Player.open(t, bot: 0.8, size: size, dial: rooms.dial('me'), setup: (p) => p
            ..lang = lang
            ..name = ar ? 'عزيز' : 'Aziz'
            ..reach(6));
          Future<void> look(String what) => p.shot('four_${mode.name}_${what}_$name');
          final home = t.state<HomeScreenState>(find.byType(HomeScreen));
          home.show(SheetKind.duel);
          await p.run(1.2);
          if (mode == Play.solo) await look('menu');
          p.app.openTogether(mode: mode);
          await p.run(1.2);
          await look('0start');
          p.app.meet();
          await p.run(1.2);
          await look('1room');
          final names = ar ? ['عبود', 'أم سالم', 'خالد الكبير'] : ['Abood', 'Umm Salem', 'Khalid'], friends = <BotFriend>[];
          for (final (i, n) in names.indexed) {
            friends.add(BotFriend(rooms, code: p.app.meeting!.code, name: n, id: '${i}bcdefabcdef', hero: const [3, 1, 5][i], skill: const [0.8, 0.6, 0.9][i], dial: rooms.dial('friend$i')));
            await p.run(1.2);
            await look('${i + 2}people');
          }
          for (final f in friends.take(2)) {
            f.room.setReady(true);
          }
          await p.run(0.6);
          await look('5ready');
          p.app.meeting!.setReady(true);
          friends.last
            ..frozen = true
            ..room.setReady(true);
          await p.run(6, until: () => p.app.sim?.offer.isNotEmpty ?? false);
          await p.run(0.8);
          await look('6cards');
          p.game.live!.shuffle();
          await p.run(1.6);
          await look('7shuffled');
          friends.last.frozen = false;
          final sim = p.app.sim!;
          await p.run(60, until: () => sim.phase == Phase.running && sim.time > 14 && sim.foes.where((e) => e.x < 640).length > 1 && sim.shots.isNotEmpty);
          friends[1].live.sign(3);
          await p.run(0.4);
          await look('8run');
          p.screen.pause();
          await p.run(1);
          await look('9pause');
          p.screen.resume();
          await p.run(200, until: () => find.byType(DuelResult).evaluate().isNotEmpty);
          await p.run(2.5);
          await look('result');
          p.app.again();
          await p.run(1);
          await look('again');
          debugPrint('$name ${mode.name}: ${[for (var i = 0; i < 4; i++) friends.first.live.pointsOf(i)]}');
          for (final f in friends) {
            f.close();
          }
          await p.run(0.5);
          p.app.cancelRoom();
          await p.run(0.5);
          await p.close();
        });
      }
    }
  }

  // the ten trainers, and every way that leads to them
  if (_set == 'trainers') {
    for (final (lang, size, safe) in [('ar', const Size(844, 390), const EdgeInsets.fromLTRB(47, 0, 47, 21)), ('en', const Size(667, 375), EdgeInsets.zero), ('ar', const Size(390, 844), const EdgeInsets.fromLTRB(0, 47, 0, 34)), ('en', const Size(1180, 820), EdgeInsets.zero)]) {
      final tag = '${lang}_${size.width.round()}';
      testWidgets('trainers $tag', (t) async {
        final p = await Player.open(t, bot: 1, size: size, safe: safe, online: FakeLists().call, dial: size.width == 667 ? null : Rooms().dial('me'), setup: (p) => p
          ..lang = lang
          ..name = lang == 'ar' ? 'عزيز' : 'Aziz'
          ..reach(6)
          ..gold = 900);
        final home = t.state<HomeScreenState>(find.byType(HomeScreen)), s = p.app.s, pr = p.app.profile;
        Future<void> look(String what) async {
          await p.run(0.9);
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
          await p.run(0.5);
          await p.shot('trainers_${what}_$tag');
        }

        // to the last pictures, also on a screen that is turned
        void toEnd() {
          final at = t.state<ScrollableState>(find.descendant(of: find.byType(GridView).last, matching: find.byType(Scrollable)).last).position;
          at.jumpTo(at.maxScrollExtent);
        }

        home.show(SheetKind.duel);
        await look('menu');
        await t.tap(find.text(s.play).last);
        await look('new');
        await t.tap(find.bySemanticsLabel(s.trainerIs(3, s.trainerName(3))).last);
        await look('later');
        home
          ..back()
          ..back()
          ..show(SheetKind.profile);
        await p.run(0.5);
        await t.tap(find.text(s.frames).last);
        await look('frames');
        await t.tap(find.text(s.frameHow(1)).last);
        await look('goal');
        home
          ..back()
          ..back();
        await p.run(0.5);
        await t.tap(find.text(s.faces).last);
        await p.run(0.6);
        toEnd();
        await p.run(0.6);
        await t.tap(find.bySemanticsLabel(s.faceName(faceOf(13)!)).last);
        await look('faces');
        home
          ..back()
          ..back()
          ..show(SheetKind.shop);
        await p.run(0.5);
        await t.tap(find.text(s.faces).last);
        await p.run(0.6);
        toEnd();
        await look('shop');
        await t.tap(find.text(s.faceHow(faceOf(16)!)).last);
        await look('boss');
        home
          ..back()
          ..show(SheetKind.shop);
        await p.run(0.5);
        await t.tap(find.text(s.faces).last);
        await p.run(0.6);
        toEnd();
        await p.run(0.5);
        await t.tap(find.text(s.faceHow(faceOf(28)!)).last);
        await look('road');
        pr.trainer = 7;
        home.show(SheetKind.trainers);
        await look('seven');
        home.back();
        pr.trainer = 10;
        home.show(SheetKind.trainers);
        await look('all');
        home.back();
        if (size.width == 844 || size.width == 667) {
          // the picture that trainer 8 brings
          pr.trainer = 7;
          p.app.playDuel(step: 8);
          await p.run(1);
          await p.run(120, until: () => p.game.ended);
          await p.run(6);
          await look('won');
        }
        await p.close();
      });
    }
  }

  if (_set == 'duel') {
    for (final lang in ['ar', 'en']) {
      testWidgets('duel $lang', (t) async {
        final p = await Player.open(t, bot: 0.9, setup: (p) {
          p.lang = lang;
          p.name = lang == 'ar' ? 'عزيز' : 'Aziz';
          p.earnFrame(1);
          p.frame = 1;
          p.trainer = 4;
          p.giftStreak = 3;
          p.giftDay = 20810;
          p.grant(hero: 1, outfit: 0);
          p.reach(6);
        });
        await p.shot('duel_home_$lang');
        final home = t.state<HomeScreenState>(find.byType(HomeScreen));
        for (final kind in [SheetKind.duel, SheetKind.profile, SheetKind.gift]) {
          home.show(kind);
          await p.run(1.2);
          await p.shot('duel_${kind.name}_$lang');
          home.back();
          await p.run(0.4);
        }
        final friend = DuelRun(seed: 424242, name: lang == 'ar' ? 'عبود' : 'Abood', hero: 3, outfit: 1, frame: 3, picks: playDuel(0.8, 424242).picks, aims: playDuel(0.8, 424242).aims);
        p.app.openInvite(duelLink(friend.code));
        await p.run(1.4);
        await p.shot('duel_invite_$lang');
        p.app.playDuel(friend: friend);
        await p.run(8);
        await p.shot('duel_run0_$lang');
        final sim = p.app.sim!;
        await p.run(60, until: () => sim.time > 30 && sim.phase == Phase.running && sim.foes.length > 1 || p.game.ended);
        await p.shot('duel_run1_$lang');
        await p.run(60, until: () => sim.time > 60 && sim.phase == Phase.running || p.game.ended);
        await p.shot('duel_run2_$lang');
        await p.run(60, until: () => p.game.ended);
        await p.run(1.2);
        await p.shot('duel_end_$lang');
        await p.run(8);
        await p.shot('duel_result_$lang');
        debugPrint('$lang: ${sim.phase} at ${sim.time.toStringAsFixed(1)} s, ${sim.points} against ${friend.points}');
        await p.close();
      });
    }
  }

  if (_set == 'first') {
    for (final lang in ['ar', 'en']) {
      testWidgets('first minutes $lang', (t) async {
        final p = await Player.open(t, bot: 0.85, setup: (p) => p.lang = lang);
        await p.shot('first_home_$lang');
        await t.tap(find.text(p.app.s.play).last);
        await p.run(0.9);
        await p.shot('first_cards_$lang');
        final sim = p.app.sim!;
        await p.run(200, until: () => p.game.ended);
        await p.run(8);
        await p.shot('first_result_$lang');
        debugPrint('first $lang: ${sim.phase} stars ${p.app.profile.stars[0]}');
        await t.tap(find.text(p.app.s.home).last);
        await p.run(1);
        await p.shot('first_home2_$lang');
        await t.tap(find.text(p.app.s.collection).last);
        await p.run(0.8);
        await p.shot('first_bag_$lang');
        await p.close();
      });
      testWidgets('a weaker first try $lang', (t) async {
        final p = await Player.open(t, bot: 0.3, setup: (p) => p.lang = lang);
        await t.tap(find.text(p.app.s.play).last);
        await p.run(0.9);
        final sim = p.app.sim!;
        await p.run(30, until: () => sim.foes.any((e) => e.x < 700));
        await p.shot('first_run_$lang');
        await p.run(200, until: () => p.game.ended);
        await p.run(5);
        await p.shot('first_weak_$lang');
        debugPrint('weak $lang: ${sim.phase} heads ${sim.headKills} closest ${sim.closest}');
        await p.close();
      });
      testWidgets('share $lang', (t) async {
        final p = await Player.open(t, bot: 0.8, setup: (p) {
          rich(p);
          p.lang = lang;
          p.endless = true;
        });
        p.app.newRun(seed: 4);
        await p.run(1);
        final sim = p.app.sim!;
        await p.run(60, until: () => sim.metres > 40);
        sim.foes.add(Enemy(enemies['hyena']!, heroX + 30, 0, 9999, 9999, 900, 0.1));
        await p.run(20, until: () => p.game.ended);
        await p.run(8);
        await p.shot('share_result_$lang');
        await t.tap(find.text(p.app.s.share).last);
        await p.run(1);
        await p.shot('share_sheet_$lang');
        await p.close();
      });
      testWidgets('numbers $lang', (t) async {
        final p = await Player.open(t, setup: (p) {
          rich(p);
          p.lang = lang;
          p.reach(17, step: 3);
          p.gearStep[6] = 5;
        });
        await p.shot('num_home_$lang');
        await t.tap(find.text(p.app.s.collection).last);
        await p.run(0.8);
        await piece(p, 6);
        await p.run(0.3);
        await p.shot('num_improve_$lang');
        await piece(p, 0);
        await p.run(0.3);
        await p.shot('num_wear_$lang');
        await t.tap(find.text(p.app.s.weaponsTab).last);
        await p.run(0.4);
        await p.shot('num_weapon_$lang');
        await t.tap(find.bySemanticsLabel(p.app.s.weaponName(5)).last);
        await p.run(0.3);
        await p.shot('num_gun_$lang');
        await t.tap(find.text(p.app.s.heroesTab).last);
        await p.run(0.4);
        await t.tap(find.bySemanticsLabel(p.app.s.heroName(2)).last);
        await p.run(0.3);
        await p.shot('num_hero_$lang');
        await p.close();
      });
    }
  }

  if (_set == 'sizes') {
    const sizes = {
      'small': (Size(667, 375), EdgeInsets.zero),
      'notch': (Size(932, 430), EdgeInsets.fromLTRB(59, 0, 59, 21)),
      'wide': (Size(1000, 412), EdgeInsets.zero),
      'tablet': (Size(1024, 768), EdgeInsets.zero),
      'upright': (Size(390, 844), EdgeInsets.fromLTRB(0, 47, 0, 34)),
      // a phone that folds open, held upright and on its side
      'fold': (Size(707, 823), EdgeInsets.only(top: 40)),
      'foldwide': (Size(823, 707), EdgeInsets.zero),
    };
    for (final MapEntry(key: name, value: (size, safe)) in sizes.entries) {
      testWidgets('size $name', (t) async {
        final p = await Player.open(t, size: size, safe: safe, bot: 0.8, setup: rich);
        await p.shot('size_${name}_home');
        p.app.newRun(seed: 8);
        await p.run(0.9);
        await p.shot('size_${name}_cards');
        await p.run(30, until: () => p.app.sim!.kills > 1 && p.app.sim!.foes.isNotEmpty);
        await p.shot('size_${name}_run');
        await p.close();
      });
    }
  }

  // Home with the three quick upgrades: a new player who cannot pay yet, one with large numbers and a run he left
  // halfway, and one near the last level of all three
  if (_set == 'quick') {
    for (final (name, size, safe) in const [
      ('tiny', Size(568, 320), EdgeInsets.zero), ('small', Size(667, 375), EdgeInsets.zero), ('notch', Size(932, 430), EdgeInsets.fromLTRB(59, 0, 59, 21)), //
      ('wide', Size(1000, 400), EdgeInsets.zero), ('tablet', Size(1024, 768), EdgeInsets.zero), ('up', Size(390, 844), EdgeInsets.fromLTRB(0, 47, 0, 34)),
    ]) {
      for (final lang in ['ar', 'en']) {
        testWidgets('quick $name $lang', (t) async {
          for (final (i, name0) in ['new', 'far', 'top'].indexed) {
            final far = i > 0;
            final p = await Player.open(t, size: size, safe: safe, setup: (p) {
              p.lang = lang;
              if (!far) return;
              p
                ..reach(37, step: 3)
                ..gold = i == 2 ? 987654321098 : 1234567
                ..name = lang == 'ar' ? 'عبدالرحمن ١٢' : 'Abdulrahman1'
                ..land = 'bh'
                ..levels[Upgrade.weapon] = i == 2 ? 123456 : 22
                ..levels[Upgrade.rate] = i == 2 ? 98765 : 19
                ..levels[Upgrade.income] = i == 2 ? 123456 : 14
                ..grant(arm: i == 2 ? 11 : 9, face: 15);
            });
            if (far) {
              p.app
                ..saved = Sim.level(allLevels[37], loadout: p.app.profile.loadout(3), seed: 3)
                ..changed();
              await p.run(0.3);
            }
            await p.shot('quick_${name}_${name0}_$lang');
            // with the numbers he can switch on in the settings
            p.app.profile.upNumbers = true;
            p.app.changed();
            await p.run(0.5);
            await p.shot('quick_${name}_${name0}_numbers_$lang');
            await p.close();
          }
        });
      }
    }
  }

  // what calls him back: the flag at his best, the headshots in a row, the
  // sign on today's challenge and the star prize on the result
  // what waits for him: the caravan, the chest of the day, and his row of won levels
  if (_set == 'return') {
    const only = String.fromEnvironment('ONLY');
    for (final (name, lang, size) in [('ar', 'ar', const Size(844, 390)), ('en', 'en', const Size(844, 390)), ('tab', 'ar', const Size(1024, 768)), ('up', 'en', const Size(390, 844)), ('se', 'en', const Size(667, 375))]) {
      if (only.isNotEmpty && only != name) continue;
      testWidgets('return $name', (t) async {
        final now = DateTime(2026, 12, 25, 18), today = dayNumber(now);
        final p = await Player.open(t, bot: 1, size: size, now: now, setup: (p) => p
          ..lang = lang
          ..reach(6)
          ..levels[Upgrade.weapon] = 12
          ..levels[Upgrade.rate] = 9
          ..levels[Upgrade.income] = 9
          ..winRow = 2
          ..gold = 340
          ..playedDay = today
          ..playedRuns = 1
          ..playedHeads = 18
          ..dailyDay = today
          ..caravanAt = now.millisecondsSinceEpoch - 4 * 3600000 - 1200000);
        Future<void> look(String what) => p.shot('return_${what}_$name');
        await look('home');
        final home = t.state<HomeScreenState>(find.byType(HomeScreen)), pr = p.app.profile;
        home.show(SheetKind.missions);
        await p.run(1);
        await look('chest0');
        pr
          ..claimGift(today)
          ..playedRuns = 3
          ..playedHeads = 40
          ..caravanAt = 0;
        p.app.changed();
        await p.run(0.5);
        await look('chest1');
        home.back();
        await p.run(0.5);
        await look('full');
        home.show(SheetKind.missions);
        await p.run(0.5);
        await t.tap(find.text('+${brief(pr.chestLoad)}').last);
        await p.run(0.5);
        await look('chest2');
        home.back();
        p.app.newRun(seed: 5);
        await p.run(1.5);
        await look('run');
        p.screen.pause();
        await p.run(0.8);
        await look('pause');
        p.app.leaveRun();
        await p.run(1.5);
        await look('waits');
        p.app.continueRun();
        await p.run(1);
        await p.run(200, until: () => p.game.ended);
        await p.run(8);
        await look('result');
        pr.winRow = 4;
        p.app.newRun(seed: 6);
        await p.run(3);
        p.app.sim!.foes.add(Enemy(enemies['hyena']!, heroX + 30, 0, 9999, 9999, 900, 0.1));
        await p.run(60, until: () => p.game.ended);
        await p.run(5);
        await look('over');
        await p.close();
      });
    }
  }

  if (_set == 'back') {
    for (final lang in ['ar', 'en']) {
      testWidgets('flag and streak $lang', (t) async {
        final p = await Player.open(t, bot: 0.8, now: DateTime(2026, 12, 25), setup: (p) {
          rich(p);
          p
            ..lang = lang
            ..endless = true
            ..road = 60;
        });
        await p.shot('back_home_$lang');
        p.app.newRun(seed: 4);
        await p.run(1);
        final sim = p.app.sim!;
        for (final (i, m) in [18, 50, 62].indexed) {
          await p.run(90, until: () => sim.metres >= m);
          sim.streak = 7 + 3 * i;
          await p.run(0.06);
          await p.shot('back_flag${i}_$lang');
        }
        // the first mark of the road, and what the result says about it
        await p.run(120, until: () => sim.metres >= 101);
        await p.run(0.5);
        await p.shot('back_mark_$lang');
        sim.foes.add(Enemy(enemies['hyena']!, heroX + 30, 0, 9999, 9999, 900, 0.1));
        await p.run(60, until: () => p.game.ended);
        await p.run(8);
        await p.shot('back_roadresult_$lang');
        await t.tap(find.text(p.app.s.home).last);
        await p.run(1);
        await p.shot('back_home2_$lang');
        await p.close();
      });
    }
    testWidgets('the goals of the daily challenge', (t) async {
      final p = await Player.open(t, bot: 0.8, now: DateTime(2026, 12, 24), setup: (p) {
        rich(p);
        // one star short of the first prize of the week
        p
          ..lang = 'ar'
          ..weekId = weekOf(dayNumber(DateTime(2026, 12, 24)))
          ..weekStars = 4;
      });
      await t.tap(find.text(p.app.s.daily).last);
      await p.run(0.8);
      await p.shot('back_week_sheet');
      await t.tap(find.text(p.app.s.play).last);
      await p.run(1);
      final sim = p.app.sim!, goal = p.app.dailyToday.goals[0];
      await p.run(400, until: () => sim.metres >= goal - 45);
      sim.streak = 4;
      await p.run(0.06);
      await p.shot('back_daily0');
      await p.run(400, until: () => sim.metres >= goal - 8);
      await p.shot('back_daily1');
      await p.run(900, until: () => p.game.ended);
      await p.run(4.5);
      debugPrint('week: stars ${p.app.profile.weekStars}, prizes ${p.app.profile.weekTaken}');
      await p.shot('back_week_result');
      await p.close();
    });
    for (final lang in ['ar', 'en']) {
      testWidgets('star prize on the result $lang', (t) async {
        final p = await Player.open(t, bot: 0.9, setup: (p) {
          rich(p);
          p
            ..lang = lang
            ..stars[0] = 3
            ..stars[1] = 3
            ..stars[2] = 2;
        });
        p.app.playLevel(0);
        await p.run(1);
        final sim = p.app.sim!;
        await p.run(300, until: () => p.game.ended);
        await p.run(8);
        debugPrint('star hint $lang: ${sim.phase}, stars in world ${p.app.profile.starsIn(0)}');
        await p.shot('back_result_$lang');
        await p.close();
      });
    }
  }

  // the star door half open over a screen held still, and the three cards:
  // the clock of his animal over the strike, an enemy he has not met yet, and what two powers are worth
  if (_set == 'notes') {
    for (final (name, lang, hero, size, left) in [('ar', 'ar', falconer, const Size(844, 390), false), ('en', 'en', nokhatha, const Size(844, 390), true), ('up', 'ar', hunter, const Size(390, 844), false)]) {
      testWidgets('notes $name', (t) async {
        final p = await Player.open(t, size: size, safe: size.width > 800 ? const EdgeInsets.fromLTRB(47, 0, 47, 21) : EdgeInsets.zero, setup: (p) {
          rich(p);
          p
            ..lang = lang
            ..reach(14)
            ..told = 0xffff
            ..hero = hero
            ..leftThumb = left;
        });
        p.app.newRun(seed: 5);
        final sim = p.app.sim!, s = p.app.s;
        sim
          ..offer = [Power.twin, Power.pierce, Power.crit]
          ..level = 1;
        await p.run(1);
        await p.shot('notes_cards_$name');
        await t.tapAt(t.getCenter(find.text(s.powerName(Power.twin))));
        await p.run(8, until: () => sim.phase == Phase.running && sim.helpIn < 2.4);
        await p.shot('notes_clock_$name');
        await p.run(8, until: () => sim.helpIn <= 0);
        await p.shot('notes_ready_$name');
        sim.charge = 1;
        await p.run(0.5);
        await p.shot('notes_full_$name');
        sim.powers.addAll(const {Power.twin: 2, Power.pierce: 2});
        await t.tap(find.bySemanticsLabel(s.paused).first);
        await p.run(0.8);
        await t.tap(find.text(s.powerName(Power.pierce)).last);
        await p.run(0.3);
        await p.shot('notes_pierce_$name');
        await t.tap(find.text(s.powerName(Power.twin)).last);
        await p.run(0.3);
        await p.shot('notes_twin_$name');
        await p.close();
      });
      testWidgets('secret $name', (t) async {
        final p = await Player.open(t, size: size, setup: (p) => p
          ..lang = lang
          ..reach(22));
        final s = p.app.s, home = t.state<HomeScreenState>(find.byType(HomeScreen));
        Future<void> tap(Finder f) async {
          await t.tap(f);
          await p.run(0.7);
        }

        home.show(SheetKind.bag);
        await p.run(0.7);
        await tap(find.text(s.enemiesHere).last);
        await tap(find.bySemanticsLabel(s.unknown).first);
        await p.shot('notes_book_$name');
        home.back();
        await p.run(0.5);
        await tap(find.text(s.map).last);
        await p.shot('notes_map3_$name');
        await tap(find.bySemanticsLabel(s.nextWorld).last);
        await tap(find.bySemanticsLabel(s.levelName(30)).last);
        await p.shot('notes_map4_$name');
        await tap(find.bySemanticsLabel(s.levelName(39)).last);
        await p.shot('notes_boss_$name');
        await p.close();
      });
    }
  }

  // as they come, under a finger, and picked
  // the power cards of a hero with an animal, a pair of powers, and what they do
  if (_set == 'cards') {
    // Twin Shot with a gun of three balls and with one of two bullets
    for (final arm in [6, 10]) {
      testWidgets('twin $arm', (t) async {
        final p = await Player.open(t, setup: (p) => p
          ..lang = 'ar'
          ..grant(arm: arm));
        p.app.newRun(seed: 5);
        p.app.sim!.offer = [Power.twin, Power.quick, Power.pierce];
        await p.run(1);
        await p.shot('cards_twin_$arm');
        await p.close();
      });
    }
    for (final (lang, hero) in [('ar', falconer), ('en', hunter), ('ar', nokhatha)]) {
      testWidgets('cards $lang $hero', (t) async {
        final p = await Player.open(t, setup: (p) {
          rich(p);
          p
            ..lang = lang
            ..hero = hero;
        });
        final name = 'cards_${lang}_$hero';
        p.app.newRun(seed: 5);
        final sim = p.app.sim!, s = p.app.s;
        sim.offer = [Power.claw, Power.twin, Power.call];
        await p.run(1);
        await p.shot('${name}_1');
        await t.tapAt(t.getCenter(find.text(s.powerName(Power.claw, sim.loadout.helper))));
        await p.run(4.5);
        for (final (i, (offer, own)) in [
          ([Power.call, Power.pierce, Power.crit], const {Power.twin: 1, Power.thorns: 1, Power.trade: 1}),
          ([Power.marksman, Power.sandstorm, Power.heavy], const {Power.quick: 2, Power.crit: 1}),
        ].indexed) {
          sim.powers.addAll(own);
          sim
            ..level = i + 2
            ..offer = offer
            ..phase = Phase.choosing;
          await p.run(1);
          await p.shot('${name}_${i + 2}');
          await t.tapAt(t.getCenter(find.text(s.powerName(offer.first, sim.loadout.helper))));
          await p.run(0.9);
          await p.shot('${name}_${i + 2}_after');
          await p.run(3);
        }
        // the pair at work: both on their way, then the marks
        sim.foes.clear();
        for (final (i, id) in ['hyena', 'scorpion', 'hyena'].indexed) {
          sim.foes.add(Enemy(enemies[id]!, heroX + (hero == hunter ? 170 + 60 * i : 330 + 110 * i), 0, 900, 900, 700 + i, 0.2 * i));
        }
        sim
          ..aim = aimMax
          ..helpIn = 0;
        await p.run(0.26);
        await p.shot('${name}_pair');
        await p.run(0.8);
        await p.shot('${name}_marked');
        await t.tap(find.bySemanticsLabel(s.paused).first);
        await p.run(0.6);
        await p.shot('${name}_pause');
        await p.close();
      });
    }
  }

  if (_set == 'door') {
    testWidgets('door and cards', (t) async {
      final p = await Player.open(t, setup: (p) {
        rich(p);
        p.lang = 'ar';
      });
      await p.run(1);
      p.app.newRun(seed: 5);
      await t.pump();
      for (var i = 1; i <= 3; i++) {
        await t.pump(const Duration(milliseconds: 140));
        await p.shot('door_$i');
      }
      await p.run(0.8);
      await p.shot('door_cards');
      final sim = p.app.sim!, at = t.getCenter(find.text(p.app.s.powerName(sim.offer[1])));
      final g = await t.startGesture(at);
      await t.pump(const Duration(milliseconds: 100));
      await p.shot('door_pressed');
      await g.up();
      await t.pump(const Duration(milliseconds: 180));
      await p.shot('door_picked');
      await p.run(0.6);
      await p.shot('door_after');
      // and back home: the run is the screen that is held still
      p.app.leaveRun();
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      await p.shot('door_home');
      await p.close();
    });
  }
}

/// Five heroes by all the moments of a shot, aiming at three heights.
/// The sand giant in every pose, with the place the rules give his head.
class _Giant extends CustomPainter {
  const _Giant(this.art, this.page);

  final Art art;
  final int page;

  @override
  void paint(Canvas c, Size s) {
    final d = enemies['golem']!, g = Golem(d, art[d.art], art['fx_boulder'], spriteSize['fx_boulder']!);
    for (var i = 0; i < 8; i++) {
      c.save();
      if (page == 0) {
        c.translate(56 + i * 104.0, 300);
        c.scale(0.78);
      } else {
        c.translate(110 + (i % 4) * 208.0, 180 + (i ~/ 4) * 196.0);
        c.scale(1.06);
      }
      switch (page) {
        case 0:
          g
            ..lift = 0
            ..threw = 9
            ..rage = 9;
          g.draw(c, i * GolemPose.stride / 8, 0);
        case 1:
          g
            ..lift = i / 7
            ..threw = 9;
          g.draw(c, 0.5, 0);
        case 2:
          g
            ..lift = 0
            ..threw = i * 0.05;
          g.draw(c, 0.5, 0);
        default:
          g
            ..lift = 0
            ..threw = 9
            ..rage = i * 0.12;
          g.draw(c, 0.5, 0, flash: i == 7 ? 1 : 0, tint: i >= 5 ? const ColorFilter.mode(Color(0x4DD42A10), BlendMode.srcATop) : null);
      }
      final (hx, hy) = ((d.head.$1 - 0.5) * d.w, (d.head.$2 - 1) * d.h);
      c.drawCircle(Offset(hx, hy), d.headR, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = const Color(0xFF00E5FF));
      c.drawLine(const Offset(-60, 0), const Offset(60, 0), Paint()..color = const Color(0x99000000));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Giant old) => true;
}

class _Poses extends CustomPainter {
  const _Poses(this.art, this.page);

  final Art art;
  final int page;

  @override
  void paint(Canvas c, Size s) {
    const bow = [0.0, 0.08, 0.15, 0.30, 0.36, 0.46, 0.58, 0.70, 1.0], gun = [0.0, 0.07, 0.18, 0.30, 0.48, 0.9];
    const k = 0.46;
    for (var h = 0; h < heroes.length; h++) {
      for (var i = 0; i < bow.length + gun.length + 1; i++) {
        final isBow = i < bow.length, m = HeroPainter(art, hero: h, outfit: page, arm: (isBow ? const [0, 1, 2, 3, 8, 9] : const [4, 5, 6, 7, 10, 11])[(h + page) % 6], small: true);
        c.save();
        c.translate(24 + i * 53.5, 51 + h * 55.0);
        c.scale(k);
        c.translate(0, -waistY + 26);
        if (i == bow.length + gun.length) {
          c.translate(0, waistY);
          m.win(c);
        } else {
          final arms = isBow ? Arms.bow(bow[i]) : Arms.gun(gun[i - bow.length], 1);
          m.legs(c, i / 8, 1, (x) => 0.1 * x);
          c.rotate(m.turn([0.0, 0.5, -0.4][page]));
          m.body(c, arms, t: i * 0.2);
        }
        c.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_Poses old) => true;
}

/// Looks at a piece in his bag: first its place on him, then the piece.
Future<void> piece(Player p, int i) async {
  final s = p.app.s;
  await p.t.tap(find.descendant(of: find.byType(GearSlots), matching: find.bySemanticsLabel(s.slotName(gear[i].slot))).last);
  await p.run(0.2);
  await p.t.tap(find.descendant(of: find.byType(GearTab), matching: find.bySemanticsLabel(s.gearName(i))).last);
  await p.run(0.2);
}

List<Map<String, dynamic>> _people() => [
      for (final (i, (name, land, stars)) in const [
        ('سعود المالكي', 'bh', 214), ('Faisal', 'sa', 210), ('أبو ناصر', 'kw', 206), ('نواف', 'sa', 201), ('Hamad', 'qa', 190), ('خليفة', 'ae', 188), ('بو يوسف', 'bh', 176), //
        ('سالم', 'om', 171), ('Yousif', 'bh', 168), ('عبود', 'bh', 160), ('ماجد', 'sa', 158), ('مشعل', 'kw', 151), ('راشد', 'ae', 149), ('خالد', 'bh', 142), ('تميم', 'qa', 140), //
        ('عمر', 'eg', 133), ('ليث', 'jo', 131), ('بدر', 'kw', 126), ('جاسم', 'bh', 118), ('حمزة', 'eg', 110), ('زيد', 'ae', 104), ('أنس', 'jo', 99), ('ناصر', 'qa', 95), ('علي', 'eg', 90), ('كرم', 'jo', 71),
      ].indexed)
        FakeLists.citizen('w$i', name, land, stars, hero: i % 7, outfit: i % 3, frame: const [0, 1, 0, 2, 3][i % 5], face: const [4, 0, 10, 0, 16, 7, 0][i % 7], road: stars * 11, wins: i, medals: [i % 3, 1, 0]),
    ];
