import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/media_formats.dart';
import '../player/playback_controller.dart';
import 'fs_scan.dart';
import 'library_controller.dart';
import 'track.dart';

/// What is wrong with a library item. Each has a plain explanation and a
/// recovery path; nothing here ever deletes the user's files.
enum HealthProblem {
  missing('File missing', 'The file was moved, renamed or deleted. Locate it, or remove it from the library.'),
  storage('Storage unavailable', 'The SD card, USB drive or folder holding this file is not available. Reconnect it and check again.'),
  unreadable('No permission', 'RetroWheel is not allowed to read this file. Allow Music & Videos access in system settings, then check again.'),
  empty('Empty or damaged', 'The file is empty (0 bytes). It may not have finished copying.'),
  failed('Could not play', 'The file exists but could not be decoded. It may be damaged or use an unsupported codec.'),
  unsupported('Unsupported type', 'This file type is not a supported audio or video format.');

  const HealthProblem(this.label, this.help);
  final String label;
  final String help;
}

class HealthIssue {
  HealthIssue(this.uri, this.problem, {this.detail = '', int? at}) : at = at ?? DateTime.now().millisecondsSinceEpoch;
  final String uri;
  final HealthProblem problem;
  final String detail;
  final int at;

  Map<String, Object> toJson() => {'u': uri, 'p': problem.name, 'd': detail, 'a': at};
  static HealthIssue? tryFromJson(Object? j) {
    if (j is! Map) return null;
    final p = HealthProblem.values.where((v) => v.name == j['p']).firstOrNull;
    if (p == null || j['u'] is! String) return null;
    return HealthIssue(j['u'] as String, p, detail: '${j['d'] ?? ''}', at: j['a'] is int ? j['a'] as int : null);
  }
}

/// Library Health: finds files that cannot play and offers recovery
/// (check again, locate, remove from library). Playback failures are
/// recorded as they happen so the user learns which file was the problem.
class LibraryHealth extends ChangeNotifier {
  LibraryHealth(this._prefs, this.library, this.playback, {Future<String?> Function(String uri)? probe})
      : _probe = probe ?? fileProblem {
    for (final i in (jsonDecode(_prefs.getString(_k) ?? '[]') as List).map(HealthIssue.tryFromJson).whereType<HealthIssue>()) {
      _issues[i.uri] = i;
    }
    playback.addListener(_onPlayback);
  }

  static const _k = 'library.health.v1';
  final SharedPreferences _prefs;
  final LibraryController library;
  final PlaybackController playback;
  final Future<String?> Function(String uri) _probe;
  final Map<String, HealthIssue> _issues = {};
  bool _checking = false;
  int? lastCheckedAt;

  bool get checking => _checking;

  /// Issues for tracks still in the library, oldest first.
  List<(Track, HealthIssue)> get issues {
    final byUri = {for (final t in library.all) t.uri: t};
    return [
      for (final i in _issues.values)
        if (byUri[i.uri] != null) (byUri[i.uri]!, i),
    ]..sort((a, b) => a.$2.at.compareTo(b.$2.at));
  }

  HealthIssue? issueFor(Track t) => _issues[t.uri];

  void _save() => _prefs.setString(_k, jsonEncode([for (final i in _issues.values) i.toJson()]));

  void _set(HealthIssue i) {
    _issues[i.uri] = i;
    _save();
    notifyListeners();
  }

  String? _lastErrorKey;
  void _onPlayback() {
    final e = playback.error;
    final t = playback.current;
    if (e == null || t == null) {
      _lastErrorKey = null;
      return;
    }
    final key = '${t.uri}|$e';
    if (key == _lastErrorKey) return;
    _lastErrorKey = key;
    recordFailure(t, e);
  }

  /// Records that [t] failed to play with engine message [error].
  void recordFailure(Track t, String error) {
    final problem = MediaFormats.kindOf(t.uri) == null && isLocalPath(t.uri) ? HealthProblem.unsupported : HealthProblem.failed;
    _set(HealthIssue(t.uri, problem, detail: _short(error)));
  }

  static String _short(String e) => e.length > 160 ? '${e.substring(0, 157)}…' : e;

  /// Checks every local file. Returns a one-line summary for the user.
  Future<String> check() async {
    if (_checking) return 'Already checking…';
    _checking = true;
    notifyListeners();
    var bad = 0;
    try {
      for (final t in library.all.toList()) {
        final r = await _probe(t.uri);
        final problem = switch (r) {
          'missing' => HealthProblem.missing,
          'storage' => HealthProblem.storage,
          'unreadable' => HealthProblem.unreadable,
          'empty' => HealthProblem.empty,
          _ => null,
        };
        if (problem != null) {
          _issues[t.uri] = HealthIssue(t.uri, problem);
          bad++;
        } else if (_issues[t.uri]?.problem != HealthProblem.failed) {
          // File-system problem fixed. Decode failures stay until retried.
          _issues.remove(t.uri);
        }
      }
      _issues.removeWhere((u, _) => !library.all.any((t) => t.uri == u));
      lastCheckedAt = DateTime.now().millisecondsSinceEpoch;
      _save();
    } finally {
      _checking = false;
      notifyListeners();
    }
    return bad == 0 ? 'All ${library.count} items look fine' : bad == 1 ? '1 item needs attention' : '$bad items need attention';
  }

  /// Clears the issue so the next play attempt is judged afresh.
  void dismiss(Track t) {
    if (_issues.remove(t.uri) != null) {
      _save();
      notifyListeners();
    }
  }

  /// The user found the file somewhere else.
  Future<String> relink(Track t, String newUri) async {
    final r = await _probe(newUri);
    if (r != null) return 'That file cannot be opened either ($r)';
    if (MediaFormats.kindOf(newUri) == null) return 'That is not a supported audio or video file';
    _issues.remove(t.uri);
    library.relink(t, newUri);
    _save();
    notifyListeners();
    return 'Linked "${t.title}" to the new file';
  }

  /// Removes from the library only. The file itself is never touched.
  void removeFromLibrary(Track t) {
    _issues.remove(t.uri);
    library.remove(t);
    _save();
    notifyListeners();
  }

  int removeAllMissing() {
    final gone = issues.where((e) => e.$2.problem == HealthProblem.missing).map((e) => e.$1).toList();
    for (final t in gone) {
      _issues.remove(t.uri);
      library.remove(t);
    }
    _save();
    notifyListeners();
    return gone.length;
  }

  @override
  void dispose() {
    playback.removeListener(_onPlayback);
    super.dispose();
  }
}
