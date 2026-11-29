import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../library/library_controller.dart';
import '../library/track.dart';
import '../player/playback_controller.dart';

class Bookmark {
  Bookmark(this.name, this.trackId, this.positionMs, this.createdAt);
  final String name;
  final String trackId;
  final int positionMs;
  final int createdAt;
  Map<String, Object> toJson() => {'n': name, 't': trackId, 'p': positionMs, 'c': createdAt};
  static Bookmark? tryFrom(Object? j) {
    if (j is! Map || j['t'] is! String || j['p'] is! int) return null;
    return Bookmark('${j['n'] ?? 'Bookmark'}', j['t'] as String, j['p'] as int, (j['c'] as int?) ?? 0);
  }
}

class BookProgress {
  String? trackId; // stable id of the file in progress
  int positionMs = 0;
  int updatedAt = 0;
  bool finished = false;
  double speed = 1.0;
  final List<Bookmark> bookmarks = [];

  Map<String, Object?> toJson() => {
        't': trackId,
        'p': positionMs,
        'u': updatedAt,
        'f': finished,
        's': speed,
        'b': [for (final b in bookmarks) b.toJson()],
      };

  static BookProgress from(Object? j) {
    final p = BookProgress();
    if (j is! Map) return p;
    p.trackId = j['t'] as String?;
    p.positionMs = (j['p'] as int?) ?? 0;
    p.updatedAt = (j['u'] as int?) ?? 0;
    p.finished = j['f'] == true;
    p.speed = ((j['s'] as num?) ?? 1).toDouble().clamp(0.5, 3.0);
    p.bookmarks.addAll(((j['b'] as List?) ?? const []).map(Bookmark.tryFrom).whereType<Bookmark>());
    return p;
  }
}

typedef Book = ({String key, String title, String author, List<Track> tracks});

/// Audiobooks (and local podcast shows): reliable per-book resume,
/// bookmarks, speed, skips, chapter sleep and finished state.
///
/// Progress is saved every few seconds while playing, on pause, on track
/// change and when leaving a book, so at most a few seconds are lost if
/// the app is killed.
class BookStore extends ChangeNotifier {
  BookStore(this._prefs, this.library, this.playback, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    _load();
    playback.addListener(_onPlayback);
    playback.position.addListener(_onPosition);
  }

  static const _k = 'books.v1';
  final SharedPreferences _prefs;
  final LibraryController library;
  final PlaybackController playback;
  final DateTime Function() _clock;
  final Map<String, BookProgress> _progress = {};

  // Settings
  int skipBackSec = 15;
  int skipForwardSec = 30;
  int rewindOnResumeSec = 10;
  bool includeInInsights = false;

  /// Apply Music Presets and normalization to spoken audio too (off).
  bool processSpoken = false;

  String? _activeKey; // book that is playing now
  int _lastSave = 0;
  bool _wasPlaying = false;
  int _pausedAt = 0;
  bool sleepAtChapterEnd = false;
  List<({String title, Duration start})> chapters = const [];
  String? _chaptersFor;

  int get _now => _clock().millisecondsSinceEpoch;

  void _load() {
    try {
      final j = jsonDecode(_prefs.getString(_k) ?? '{}') as Map;
      (j['progress'] as Map? ?? const {}).forEach((k, v) => _progress['$k'] = BookProgress.from(v));
      final s = j['settings'] as Map? ?? const {};
      skipBackSec = (s['back'] as int?) ?? 15;
      skipForwardSec = (s['fwd'] as int?) ?? 30;
      rewindOnResumeSec = (s['rewind'] as int?) ?? 10;
      includeInInsights = s['insights'] == true;
      processSpoken = s['dsp'] == true;
    } catch (_) {}
    playback.processSpoken = processSpoken;
  }

  void save() {
    _prefs.setString(_k, jsonEncode({
      'progress': {for (final e in _progress.entries) e.key: e.value.toJson()},
      'settings': {'back': skipBackSec, 'fwd': skipForwardSec, 'rewind': rewindOnResumeSec, 'insights': includeInInsights, 'dsp': processSpoken},
    }));
    notifyListeners();
  }

  List<Book> books(ContentType type) => library.spokenGroups(type);
  Book? bookByKey(String key) => [...books(ContentType.audiobook), ...books(ContentType.podcast)].where((b) => b.key == key).firstOrNull;
  void setProcessSpoken(bool on) {
    processSpoken = on;
    playback.processSpoken = on;
    if (playback.hasMedia) playback.applyAudio(playback.audio);
    save();
  }

  BookProgress progressOf(String key) => _progress.putIfAbsent(key, BookProgress.new);
  String? get activeKey => _activeKey;

  Book? _bookOf(Track t) {
    if (!library.isSpoken(t)) return null;
    return bookByKey(LibraryController.albumKey(t));
  }

  // --------------------------------------------------------------- state
  /// Total and remaining time (at the book's speed), when durations are known.
  ({Duration total, Duration remaining, double fraction, bool exact}) timeOf(Book b) {
    final pr = progressOf(b.key);
    var total = 0, before = 0;
    var exact = true;
    var passed = pr.trackId == null;
    for (final t in b.tracks) {
      final d = t.durationMs ?? 0;
      if (d == 0) exact = false;
      if (!passed && t.stableId == pr.trackId) {
        before += pr.positionMs;
        passed = true;
      } else if (!passed) {
        before += d;
      }
      total += d;
    }
    if (pr.finished) before = total;
    final remaining = Duration(milliseconds: ((total - before).clamp(0, total) / pr.speed).round());
    return (total: Duration(milliseconds: total), remaining: remaining, fraction: total == 0 ? 0 : before / total, exact: exact);
  }

  String statusOf(Book b) {
    final pr = progressOf(b.key);
    if (pr.finished) return 'finished';
    if (pr.trackId == null) return 'new';
    final t = timeOf(b);
    return '${(t.fraction * 100).round()}% · ${_hm(t.remaining)} left${t.exact ? '' : ' (about)'}';
  }

  static String _hm(Duration d) => d.inHours > 0 ? '${d.inHours} h ${d.inMinutes % 60} min' : '${d.inMinutes} min';

  // -------------------------------------------------------------- actions
  /// Starts or resumes a book where it was left (optionally a little
  /// earlier), at the book's speed.
  Future<String> resume(Book b, {bool rewind = true}) async {
    final pr = progressOf(b.key);
    if (pr.finished) {
      pr
        ..finished = false
        ..trackId = null
        ..positionMs = 0;
    }
    var idx = b.tracks.indexWhere((t) => t.stableId == pr.trackId);
    if (idx < 0) idx = 0;
    final back = rewind && pr.trackId != null ? rewindOnResumeSec * 1000 : 0;
    final pos = Duration(milliseconds: (pr.positionMs - back).clamp(0, 1 << 40));
    await _startAt(b, idx, pos);
    return back > 0 ? 'Resumed ${rewindOnResumeSec}s earlier' : 'Playing ${b.title}';
  }

  Future<void> _startAt(Book b, int idx, Duration pos) async {
    _activeKey = b.key;
    final pr = progressOf(b.key);
    await playback.restore(
      PlaybackSnapshot(trackIds: [for (final t in b.tracks) t.stableId], index: idx, position: pos, shuffle: false, repeat: LoopMode.off, volume: playback.volume),
      (id) => b.tracks.where((t) => t.stableId == id).firstOrNull,
      play: true,
    );
    await playback.setSpeed(pr.speed);
    await refreshChapters();
    notifyListeners();
  }

  Future<void> refreshChapters() async {
    chapters = await playback.chapters();
    notifyListeners();
  }

  /// Chapters: embedded ones for a single long file, otherwise each file.
  int currentChapter() {
    final pos = playback.position.value;
    var c = 0;
    for (var i = 0; i < chapters.length; i++) {
      if (chapters[i].start <= pos) c = i;
    }
    return c;
  }

  Future<void> goToChapter(int i) async {
    if (i < 0 || i >= chapters.length) return;
    await playback.seek(chapters[i].start);
  }

  Future<void> skip(int seconds) => playback.seekBy(Duration(seconds: seconds));

  Future<void> setSpeed(Book b, double s) async {
    progressOf(b.key).speed = s;
    save();
    if (_activeKey == b.key) await playback.setSpeed(s);
  }

  Bookmark addBookmark(Book b, String name) {
    final t = playback.current;
    final bm = Bookmark(name.trim().isEmpty ? 'Bookmark' : name.trim(), t?.stableId ?? b.tracks.first.stableId, playback.position.value.inMilliseconds, _now);
    progressOf(b.key).bookmarks.add(bm);
    save();
    return bm;
  }

  void deleteBookmark(Book b, Bookmark bm) {
    progressOf(b.key).bookmarks.remove(bm);
    save();
  }

  Future<void> openBookmark(Book b, Bookmark bm) async {
    final idx = b.tracks.indexWhere((t) => t.stableId == bm.trackId);
    await _startAt(b, idx < 0 ? 0 : idx, Duration(milliseconds: bm.positionMs));
  }

  void setFinished(Book b, bool finished) {
    final pr = progressOf(b.key)..finished = finished;
    if (!finished) {
      pr
        ..trackId = null
        ..positionMs = 0;
    }
    save();
  }

  // --------------------------------------------------------- auto-saving
  void _onPlayback() {
    final t = playback.current;
    final b = t == null ? null : _bookOf(t);
    if (b == null) {
      if (_activeKey != null) {
        _activeKey = null;
        _chaptersFor = null;
        chapters = const [];
        if (playback.speed != 1.0) playback.setSpeed(1.0); // music always at normal speed
      }
      return;
    }
    if (_activeKey != b.key) {
      _activeKey = b.key;
      playback.setSpeed(progressOf(b.key).speed);
    }
    // Chapters can only be read once the file has loaded (its length is
    // known); read them once per file.
    if (_chaptersFor != t!.uri && playback.duration > Duration.zero) {
      _chaptersFor = t.uri;
      refreshChapters();
    }
    // Resume after a long pause → step back a little.
    if (playback.playing && !_wasPlaying && _pausedAt > 0 && _now - _pausedAt > 60000 && rewindOnResumeSec > 0) {
      playback.seekBy(Duration(seconds: -rewindOnResumeSec));
    }
    if (!playback.playing && _wasPlaying) {
      _pausedAt = _now;
      _record(force: true);
    }
    _wasPlaying = playback.playing;
    if (t.stableId != progressOf(b.key).trackId) _record(force: true);
  }

  void _onPosition() {
    final t = playback.current;
    if (t == null || _activeKey == null) return;
    // Sleep at the end of the chapter (embedded chapters).
    if (sleepAtChapterEnd && chapters.length > 1) {
      final c = currentChapter();
      final end = c + 1 < chapters.length ? chapters[c + 1].start : playback.duration;
      if (end > Duration.zero && playback.position.value >= end - const Duration(milliseconds: 400)) {
        sleepAtChapterEnd = false;
        playback.pause();
        notifyListeners();
      }
    }
    _record();
  }

  void _record({bool force = false}) {
    final t = playback.current;
    if (t == null || _activeKey == null) return;
    if (!force && _now - _lastSave < 5000) return;
    _lastSave = _now;
    final b = bookByKey(_activeKey!);
    if (b == null) return;
    final pr = progressOf(b.key)
      ..trackId = t.stableId
      ..positionMs = playback.position.value.inMilliseconds
      ..updatedAt = _now;
    final last = b.tracks.last.stableId == t.stableId;
    final d = playback.duration.inMilliseconds;
    if (last && d > 0 && pr.positionMs >= d * 0.98) pr.finished = true;
    save();
  }

  /// Sleep options for books: at the end of the current chapter. For
  /// multi-file books "end of chapter" is the end of the current file.
  void sleepEndOfChapter() {
    if (chapters.length > 1) {
      sleepAtChapterEnd = true;
    } else {
      playback.setSleepTimer(null, endOfTrack: true);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    playback.removeListener(_onPlayback);
    playback.position.removeListener(_onPosition);
    super.dispose();
  }
}
