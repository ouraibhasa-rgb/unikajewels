import 'dart:math';

import '../library/track.dart';
import '../player/playback_controller.dart';
import 'listen_models.dart';

/// Turns playback events into [ListenSession]s with accurate listening time.
///
/// * Listening time is wall-clock time while playing and not buffering.
/// * Coverage is the union of position ranges actually played; a seek jumps
///   the cursor without crediting the skipped audio.
/// * A segment's coverage is capped by the wall time it lasted, so position
///   glitches cannot inflate it.
class ListeningTracker implements PlaybackObserver {
  ListeningTracker({
    required this.onSession,
    required this.device,
    DateTime Function()? clock,
    this.enabled,
    this.mood,
  }) : _clock = clock ?? DateTime.now;

  final void Function(ListenSession) onSession;
  final String device;
  final DateTime Function() _clock;

  /// Returns false during a private session.
  final bool Function()? enabled;

  /// Mood/activity explicitly selected by the user, if any.
  final String? Function()? mood;

  final String appSession = _rid();
  static final _rng = Random.secure();
  static String _rid() => List.generate(8, (_) => _rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join();

  Track? _track;
  int _startedAtUtc = 0;
  int _tz = 0;
  bool _playing = false;
  bool _buffering = false;
  int? _runSince; // wall ms when the current playing stretch began
  int _listened = 0;
  int? _segStartPos; // position ms where current segment began
  final List<(int, int)> _covered = [];
  int _seeks = 0;
  bool _repeatOne = false;

  int get _now => _clock().millisecondsSinceEpoch;
  bool get _active => _playing && !_buffering;

  void _startRun(int pos) {
    if (_runSince != null) return;
    _runSince = _now;
    _segStartPos = pos;
  }

  void _stopRun(int pos) {
    if (_runSince == null) return;
    final wall = _now - _runSince!;
    _listened += wall;
    final start = _segStartPos ?? pos;
    // Cap by wall time (+10% tolerance for rate jitter).
    final end = min(pos, start + (wall * 1.1).round());
    if (end > start) _covered.add((start, end));
    _runSince = null;
    _segStartPos = null;
  }

  int _coveredMs() {
    if (_covered.isEmpty) return 0;
    final list = List.of(_covered)..sort((a, b) => a.$1.compareTo(b.$1));
    var total = 0;
    var (s, e) = list.first;
    for (final (a, b) in list.skip(1)) {
      if (a <= e) {
        e = max(e, b);
      } else {
        total += e - s;
        s = a;
        e = b;
      }
    }
    return total + (e - s);
  }

  void _finish(String endedBy, int pos) {
    final t = _track;
    if (t == null) return;
    _stopRun(pos);
    final dur = t.durationMs ?? 0;
    final covered = dur > 0 ? min(_coveredMs(), dur) : _coveredMs();
    if ((enabled?.call() ?? true) && (_listened > 0 || covered > 0)) {
      onSession(ListenSession(
        id: '${device}_${_rid()}',
        trackId: t.stableId,
        startedAtUtc: _startedAtUtc,
        tzOffsetMin: _tz,
        listenedMs: _listened,
        coveredMs: covered,
        durationMs: dur,
        endedBy: endedBy,
        appSession: appSession,
        seeks: _seeks,
        repeatOne: _repeatOne,
        mood: mood?.call(),
        device: device,
      ));
    }
    _track = null;
    _listened = 0;
    _covered.clear();
    _seeks = 0;
  }

  void _begin(Track t, int pos, bool repeatOne) {
    final now = _clock();
    _track = t;
    _startedAtUtc = now.toUtc().millisecondsSinceEpoch;
    _tz = now.timeZoneOffset.inMinutes;
    _repeatOne = repeatOne;
    if (_active) _startRun(pos);
  }

  @override
  void onPlaybackEvent(PlaybackEvent e) {
    final pos = e.position.inMilliseconds;
    switch (e.type) {
      case PlaybackEventType.trackStart:
        if (_track != null) _finish('switch', pos);
        if (e.track != null) _begin(e.track!, 0, e.repeatOne);
      case PlaybackEventType.play:
        _playing = true;
        if (_active && _track != null) _startRun(pos);
      case PlaybackEventType.pause:
        _stopRun(pos);
        _playing = false;
      case PlaybackEventType.buffering:
        _stopRun(pos);
        _buffering = true;
      case PlaybackEventType.resumed:
        _buffering = false;
        if (_active && _track != null) _startRun(pos);
      case PlaybackEventType.seek:
        _seeks++;
        final wasRunning = _runSince != null;
        _stopRun(e.from?.inMilliseconds ?? pos);
        if (wasRunning) _startRun(pos);
      case PlaybackEventType.ended:
        _finish('end', e.track?.durationMs ?? pos);
      case PlaybackEventType.skip:
        _finish('skip', pos);
      case PlaybackEventType.stop:
        _finish('stop', pos);
        _playing = false;
    }
  }

  /// Flush on app pause/termination so listening is not lost.
  void flush(Duration position) => _finish('stop', position.inMilliseconds);
}
