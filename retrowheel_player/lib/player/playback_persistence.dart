import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../library/library_controller.dart';
import 'playback_controller.dart';

/// Saves the queue/position periodically and on every state change, and
/// restores it (paused) on the next launch.
class PlaybackPersistence implements PlaybackObserver {
  PlaybackPersistence(this._prefs, this._pb, this._lib);

  static const key = 'playback.state.v1';
  final SharedPreferences _prefs;
  final PlaybackController _pb;
  final LibraryController _lib;
  Timer? _timer;

  void start() {
    _pb.observers.add(this);
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => save());
  }

  Future<void> save() async {
    final s = _pb.snapshot();
    if (s == null) return;
    await _prefs.setString(key, jsonEncode(s.toJson()));
  }

  /// Returns ids that no longer resolve (moved/deleted files).
  Future<List<String>> restore() async {
    try {
      final raw = _prefs.getString(key);
      if (raw == null) return const [];
      final s = PlaybackSnapshot.tryFromJson(jsonDecode(raw));
      if (s == null) return const [];
      return await _pb.restore(s, _lib.byStableId);
    } catch (_) {
      return const []; // Never block launch on a bad snapshot.
    }
  }

  @override
  void onPlaybackEvent(PlaybackEvent e) {
    if (e.type != PlaybackEventType.buffering && e.type != PlaybackEventType.resumed) save();
  }

  void dispose() => _timer?.cancel();
}
