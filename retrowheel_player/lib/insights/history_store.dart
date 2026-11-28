import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'listen_models.dart';

/// Local-only listening history for one listening profile.
///
/// Stored as compact JSON in app preferences, namespaced per profile.
/// History never leaves the device unless the user opts in to sync.
class HistoryStore extends ChangeNotifier {
  HistoryStore(this._prefs, {this.profile = 'me', this.maxSessions = 20000}) {
    _load();
  }

  final SharedPreferences _prefs;
  final String profile;
  final int maxSessions;
  final List<ListenSession> _sessions = [];
  final Map<String, Feedback> _feedback = {};
  final Set<String> _ids = {};

  /// Bumped on any change; derived caches key on it. Deletions bump
  /// [generation] so profiles and mixes rebuild from scratch.
  int revision = 0;
  int generation = 0;

  String get _kS => 'history.$profile.sessions.v1';
  String get _kF => 'history.$profile.feedback.v1';
  String get _kR => 'history.$profile.retentionDays';

  int get retentionDays => _prefs.getInt(_kR) ?? 0; // 0 = keep forever

  List<ListenSession> get sessions => List.unmodifiable(_sessions);
  Iterable<Feedback> get feedback => _feedback.values;

  void _load() {
    try {
      for (final s in (jsonDecode(_prefs.getString(_kS) ?? '[]') as List).map(ListenSession.tryFromJson).whereType<ListenSession>()) {
        if (_ids.add(s.id)) _sessions.add(s);
      }
      for (final f in (jsonDecode(_prefs.getString(_kF) ?? '[]') as List).map(Feedback.tryFromJson).whereType<Feedback>()) {
        _feedback[f.id] = f;
      }
    } catch (_) {}
    _sessions.sort((a, b) => a.startedAtUtc.compareTo(b.startedAtUtc));
    applyRetention(DateTime.now());
  }

  Future<void> _save() async {
    await _prefs.setString(_kS, jsonEncode(_sessions.map((s) => s.toJson()).toList()));
    await _prefs.setString(_kF, jsonEncode(_feedback.values.map((f) => f.toJson()).toList()));
  }

  void _changed({bool destructive = false}) {
    revision++;
    if (destructive) generation++;
    notifyListeners();
    _save();
  }

  /// Adds sessions (local or synced). Duplicate ids are ignored.
  int add(Iterable<ListenSession> items) {
    var n = 0;
    for (final s in items) {
      if (!_ids.add(s.id)) continue;
      _sessions.add(s);
      n++;
    }
    if (n == 0) return 0;
    _sessions.sort((a, b) => a.startedAtUtc.compareTo(b.startedAtUtc));
    if (_sessions.length > maxSessions) {
      final drop = _sessions.length - maxSessions;
      for (final s in _sessions.take(drop)) {
        _ids.remove(s.id);
      }
      _sessions.removeRange(0, drop);
    }
    _changed();
    return n;
  }

  void addFeedback(Feedback f) {
    if (_feedback.containsKey(f.id)) return;
    _feedback[f.id] = f;
    _changed();
  }

  void setRetentionDays(int days) {
    _prefs.setInt(_kR, days < 0 ? 0 : days);
    applyRetention(DateTime.now());
  }

  void applyRetention(DateTime now) {
    final days = retentionDays;
    if (days <= 0) return;
    final cutoff = now.toUtc().subtract(Duration(days: days)).millisecondsSinceEpoch;
    final before = _sessions.length;
    _sessions.removeWhere((s) {
      final old = s.startedAtUtc < cutoff;
      if (old) _ids.remove(s.id);
      return old;
    });
    if (_sessions.length != before) _changed(destructive: true);
  }

  /// Deletes everything, including derived data (generation bump).
  void deleteAll() {
    _sessions.clear();
    _ids.clear();
    _feedback.clear();
    _changed(destructive: true);
  }

  /// Removes history for one track (e.g. user asks to forget it).
  void forgetTrack(String trackId) {
    _sessions.removeWhere((s) {
      final hit = s.trackId == trackId;
      if (hit) _ids.remove(s.id);
      return hit;
    });
    _feedback.removeWhere((_, f) => f.trackId == trackId);
    _changed(destructive: true);
  }

  /// Portable export (JSON) — contains stable ids and timings only.
  String export() => const JsonEncoder.withIndent(' ').convert({
        'format': 'retrowheel-history-1',
        'profile': profile,
        'sessions': _sessions.map((s) => s.toJson()).toList(),
        'feedback': _feedback.values.map((f) => f.toJson()).toList(),
      });
}
