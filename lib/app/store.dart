import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/profile.dart';
import '../core/sim.dart';
import 'hook.dart';

/// Keeps progress and the run in progress on the phone, in separate slots.
class Store {
  Store(this._prefs, {this.dev = devTools});

  static Future<Store> open() async => Store(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  /// False for players: a saved developer switch is then ignored.
  final bool dev;

  /// A page opened with test options has a save of its own: a test never
  /// touches what somebody really played.
  ///
  /// The game was called Rimal 2 once. This name stays, or everybody loses his progress.
  static final _slot = hook.isEmpty ? 'rimal2' : 'rimal2.test';
  static final _profile = '$_slot.profile', _run = '$_slot.run', _lists = '$_slot.lists', _cloud = '$_slot.cloud', _live = '$_slot.live', _room = '$_slot.room';

  /// Whose progress this is. After progress came from another phone, nothing
  /// that is still on its way may write the old one again.
  Profile? owner;

  /// Told after every save, see `cloud.dart`.
  void Function()? onSaved;

  /// Null when the game was never played on this phone.
  Profile? loadProfile() {
    final p = _read(_profile, Profile.fromJson);
    if (!dev) p?.dev = false;
    return p;
  }

  Sim? loadRun(Profile p) => _read(_run, (j) => Sim.fromJson(j, p.loadout(j['era'] as int)));

  T? _read<T>(String slot, T Function(Map<String, dynamic>) make) {
    final text = _prefs.getString(slot);
    if (text == null) return null;
    try {
      return make(jsonDecode(text) as Map<String, dynamic>);
    } catch (e) {
      // Never crash on a damaged save, and never throw it away either.
      debugPrint('Could not read $slot: $e');
      _prefs.setString('$slot.damaged', text);
      _prefs.remove(slot);
      return null;
    }
  }

  Future<void> saveProfile(Profile p) async {
    if (owner != null && owner != p) return;
    final done = _prefs.setString(_profile, jsonEncode(p.toJson()));
    onSaved?.call();
    await done;
  }

  Future<void> saveRun(Sim s) => _prefs.setString(_run, jsonEncode(s.toJson()));
  Future<void> clearRun() => _prefs.remove(_run);

  /// His login and what was saved last, see `cloud.dart`.
  Map<String, dynamic>? loadCloud() => _read(_cloud, (j) => j);
  Future<void> saveCloud(Map<String, dynamic> j) => _prefs.setString(_cloud, jsonEncode(j));

  /// How the owner has set the game, see `live.dart`.
  Map<String, dynamic>? loadLive() => _read(_live, (j) => j);
  Future<void> saveLive(Map<String, dynamic> j) => _prefs.setString(_live, jsonEncode(j));

  /// The room where he waits for a friend. It belongs to this phone and not to his progress.
  Map<String, dynamic>? loadRoom() => _read(_room, (j) => j);
  Future<void> saveRoom(Map<String, dynamic> j) => _prefs.setString(_room, jsonEncode(j));

  /// The last answer of the server, to show without internet.
  Map<String, dynamic>? loadLists() => _read(_lists, (j) => j);
  Future<void> saveLists(Map<String, dynamic>? j) => j == null ? _prefs.remove(_lists) : _prefs.setString(_lists, jsonEncode(j));
}
