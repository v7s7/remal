import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/levels.dart';
import '../core/profile.dart';
import 'away.dart';
import 'online.dart';
import 'sign_in.dart';
import 'store.dart';

/// His progress as text, for the server. What belongs to this phone stays
/// here: language, sounds, and above all the secret.
String saveText(Profile p) {
  final j = p.toJson();
  _ofPhone.forEach(j.remove);
  j['ladder'] = {...j['ladder'] as Map<String, dynamic>}
    ..remove('id')
    ..remove('key');
  return jsonEncode(j);
}

const _ofPhone = ['lang', 'sound', 'vibration', 'aimLine', 'upNumbers', 'dev', 'hidden', 'thumb'];

/// The other way round. [here] is the player on this phone.
Profile readSave(String text, Profile here) {
  final j = jsonDecode(text) as Map<String, dynamic>, own = here.toJson();
  // a game with more levels saved this: going on here would throw them away
  if ((j['stars'] as List).length > allLevels.length) throw const NewerSave();
  for (final k in _ofPhone) {
    j[k] = own[k];
  }
  j['ladder'] = {...j['ladder'] as Map<String, dynamic>, 'id': here.ladder.id, 'key': here.ladder.key};
  return Profile.fromJson(j);
}

class NewerSave implements Exception {
  const NewerSave();
}

/// Keeps his progress on the server for a player who signed in. Without a
/// login nothing of it happens, and nobody is ever asked at the door.
class Cloud extends ChangeNotifier {
  Cloud({required this.online, required this.restart, required this.free, List<Way>? ways, this.signer = signInWith}) : ways = ways ?? waysHere {
    final j = _store.loadCloud();
    way = Way.values.where((w) => w.name == j?['way']).firstOrNull;
    _rev = j?['rev'] as int? ?? 0;
    _sent = j?['sent'] as String? ?? '';
    seen = j?['seen'] == true;
    _asked = j?['asked'] as int? ?? 0;
    _times = j?['times'] as int? ?? 0;
    savedAt = switch (j?['at']) { final int at => DateTime.fromMillisecondsSinceEpoch(at), _ => null };
    _store.onSaved = _soon;
    look();
  }

  final Online online;
  final Signer signer;

  /// Starts the game again with other progress.
  final void Function(Profile) restart;

  /// False during a run: nothing may change under his feet.
  final bool Function() free;
  final List<Way> ways;

  Profile get _me => online.profile;
  Store get _store => online.store;

  /// Set while he is signed in.
  Way? way;
  int _rev = 0;
  String _sent = '';

  /// He has opened the page once: no more sign on his picture.
  bool seen = false;
  bool busy = false;
  Trouble? trouble;

  /// This iPhone knows no Apple account. The page says what to do.
  bool noApple = false;

  /// When the server took his progress the last time.
  DateTime? savedAt;

  /// The day he was asked the last time, and how often he said "later".
  int _asked = 0, _times = 0;

  /// He has won this many levels: about five minutes of playing, enough to lose. (Before, the window came only after the
  /// first boss, and whoever stopped before it was never asked.)
  static const askAfter = 3;
  bool get _hasSome => _me.stars[askAfter - 1] > 0;

  /// The small window on Home that offers to save his progress. Never at the door, three days apart, and three times at most.
  bool get asks => !on && !busy && other == null && ways.isNotEmpty && _hasSome && _times < 3 && online.today() - _asked >= 3;
  void later() {
    _asked = online.today();
    _times++;
    seen = true;
    _keep();
    _tell();
  }

  /// Another phone has saved something else. He sees both and chooses.
  Profile? other;

  Timer? _timer;
  bool _over = false;

  bool get on => way != null;

  /// The red sign on his picture: he has to choose, or he has something to
  /// lose and does not know this page yet.
  bool get calls => other != null || !on && !seen && _hasSome;

  void _keep() => _store.saveCloud({'way': way?.name, 'rev': _rev, 'sent': _sent, 'seen': seen, 'asked': _asked, 'times': _times, 'at': savedAt?.millisecondsSinceEpoch});
  void _tell() => _over ? null : notifyListeners();

  void open() {
    trouble = null;
    noApple = alone = false;
    // what the page says is true now, not from the last time
    save();
    if (seen) return;
    seen = true;
    _keep();
    _tell();
  }

  @override
  void dispose() {
    if (_over) return;
    _over = true;
    _timer?.cancel();
    if (_store.onSaved == _soon) _store.onSaved = null;
    super.dispose();
  }

  // ---- signing in and out ----

  Future<void> signIn(Way w) => _work(() async => _enter(w, await signer(w)));

  /// A browser leaves the page to ask him (`away.dart`). This is the other half, after the game has started again.
  Future<void> cameBack(Answer answer) => _work(() => _enter(answer.$1, answer.$2));

  Future<Trouble?> _enter(Way w, Pass? pass) async {
    if (pass == null) return null;
    final (j, why) = await online.ask('/v1/login', {'kind': w.name[0], 'token': pass.token, 'nonce': pass.nonce});
    if (j == null) return why;
    way = w;
    online.become(j['player'] as String);
    _rev = j['rev'] as int;
    _sent = '';
    seen = true;
    _keep();
    if (j['save'] case final String save) return _meet(save, fresh: _me.starCount == 0 && _me.road == 0);
    return _send();
  }

  /// His progress stays on this phone, but nothing is saved any more.
  Future<void> signOut() => _work(() async {
        final why = await _send();
        // without internet the last hours would be missing on the other phone
        if (why != null || other != null || !on) return why;
        // the secret of this phone opens nothing any more. A server from before does not know this question
        final (_, no) = await online.ask('/v1/logout', {});
        if (no == Trouble.offline || no == Trouble.busy) return no;
        _end();
        online.part();
        return null;
      });

  /// True after he has signed out his other phones, until he comes back to this page.
  bool alone = false;

  /// He lost a phone, or sold it: only this one stays signed in. What is on the
  /// others stays there.
  Future<void> outOthers() => _work(() async {
        final (j, why) = await online.ask('/v1/logout', {'others': true});
        alone = j != null;
        return alone ? null : _gone(why);
      });

  /// Login, lists and saved progress are gone from the server. The game on this
  /// phone goes on.
  Future<bool> delete() async {
    var done = false;
    await _work(() async {
      // Apple wants to hear it too, and that takes a new letter from him. In a browser he would have to leave the page once
      // more: there only his data goes
      Pass? pass;
      if (way == Way.apple && !kIsWeb) {
        try {
          pass = await signer(Way.apple);
          if (pass == null) return null;
        } catch (e) {
          // this phone knows no Apple account any more: his data goes all the same
          debugPrint('Apple: $e');
        }
      }
      done = await online.forget(apple: pass?.code);
      if (done) _end();
      return done ? null : online.trouble;
    });
    return done;
  }

  void _end() {
    way = null;
    _rev = 0;
    _sent = '';
    other = null;
    savedAt = null;
    _keep();
  }

  Future<void> _work(Future<Trouble?> Function() what) async {
    if (busy) return;
    busy = true;
    trouble = null;
    noApple = false;
    _tell();
    try {
      trouble = await what();
    } on NoAppleAccount {
      noApple = true;
    } catch (e) {
      debugPrint('Sign-in: $e');
      trouble = Trouble.server;
    }
    busy = false;
    _tell();
  }

  // ---- saving ----

  /// Something changed. It goes out a little later, together with what follows:
  /// the server has so and so many questions a day. When he puts the phone
  /// away it goes out at once.
  void _soon() {
    if (!on || other != null || (_timer?.isActive ?? false)) return;
    _timer = Timer(const Duration(minutes: 2), save);
  }

  /// Sends what is new.
  Future<void> save() async {
    _timer?.cancel();
    if (!on || busy || other != null) return;
    await _work(_send);
  }

  Future<Trouble?> _send() async {
    final text = saveText(_me);
    if (text == _sent) return null;
    final (j, why) = await online.ask('/v1/save', {'rev': _rev, 'save': text});
    if (j == null) return _gone(why);
    _rev = j['rev'] as int;
    if (j['other'] == true) {
      _keep();
      if (j['save'] case final String save) return _meet(save, fresh: false);
      return Trouble.server;
    }
    _sent = text;
    savedAt = DateTime.now();
    _keep();
    return null;
  }

  /// Has another phone been faster? Asked when the game opens.
  Future<void> look() async {
    if (!on || busy) return;
    await _work(() async {
      final (j, why) = await online.ask('/v1/save?rev=$_rev');
      if (j == null) return _gone(why);
      if (j['save'] case final String save) {
        _rev = j['rev'] as int;
        _keep();
        return _meet(save, fresh: saveText(_me) == _sent);
      }
      // his account is gone: nothing is there of what this phone had saved
      if (j['rev'] != _rev) return _gone(Trouble.out);
      return _send();
    });
  }

  /// He deleted his account on another phone. What is on this one stays.
  Trouble? _gone(Trouble? why) {
    if (why != Trouble.out) return why;
    _end();
    online.part();
    return null;
  }

  /// Progress from another phone. [fresh]: here is nothing that could get lost.
  Trouble? _meet(String save, {required bool fresh}) {
    final Profile p;
    try {
      p = readSave(save, _me);
    } on NewerSave {
      return Trouble.old;
    }
    final text = saveText(p);
    if (text == saveText(_me)) {
      _sent = text;
      _keep();
    } else if (fresh && free()) {
      _take(p);
    } else {
      other = p;
    }
    return null;
  }

  void _take(Profile p) {
    _sent = saveText(p);
    other = null;
    _keep();
    restart(p);
  }

  void takeOther() => other == null ? null : _take(other!);

  /// What is on this phone counts, and takes the place of the other one.
  Future<void> keepMine() async {
    other = null;
    await save();
  }
}
