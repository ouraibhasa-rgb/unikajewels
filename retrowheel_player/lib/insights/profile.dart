import 'dart:math';

import 'listen_models.dart';

/// Aggregates per track, derived from history. Rebuilt incrementally:
/// only sessions after the last processed index are folded in, unless the
/// history generation changed (deletion), which forces a clean rebuild.
class TrackStats {
  int plays = 0; // qualifying, de-duplicated plays
  int replays = 0; // extra qualifying listens within a restart window / repeat-one run
  int earlySkips = 0;
  int completions = 0;
  int listenedMs = 0;
  int firstPlayed = 0;
  int lastPlayed = 0;
  final Set<String> sessionDays = {}; // distinct local days with a qualifying play
  final List<int> hours = List.filled(24, 0);
  final List<int> weekdays = List.filled(7, 0);
  final Map<String, int> moods = {};

  /// Recent qualifying play times (utc ms), capped, for windowed counts.
  final List<int> playTimes = [];
  bool liked = false;
  bool disliked = false;
  bool less = false;
}

class ListeningProfile {
  ListeningProfile({this.rules = const QualifyingRules()});

  final QualifyingRules rules;
  final Map<String, TrackStats> tracks = {};
  int _processed = 0;
  int _generation = -1;
  int totalQualifying = 0;
  final Map<String, int> _lastQualifyingAt = {}; // trackId -> utc ms
  final Map<String, String> _lastAppSession = {};

  /// Folds new sessions into the aggregates. [sessions] must be
  /// chronologically sorted. Returns the number of sessions processed.
  int update(List<ListenSession> sessions, Iterable<Feedback> feedback, {required int generation}) {
    if (generation != _generation || sessions.length < _processed) {
      tracks.clear();
      _lastQualifyingAt.clear();
      _lastAppSession.clear();
      _processed = 0;
      totalQualifying = 0;
      _generation = generation;
    }
    var n = 0;
    for (var i = _processed; i < sessions.length; i++) {
      _fold(sessions[i]);
      n++;
    }
    _processed = sessions.length;
    _applyFeedback(feedback);
    return n;
  }

  void _fold(ListenSession s) {
    final st = tracks.putIfAbsent(s.trackId, TrackStats.new);
    st.listenedMs += s.listenedMs;
    if (rules.earlySkip(s)) st.earlySkips++;
    if (s.completion >= 0.9) st.completions++;
    if (!rules.qualifies(s)) return;
    final prev = _lastQualifyingAt[s.trackId];
    final sameRun = prev != null &&
        _lastAppSession[s.trackId] == s.appSession &&
        (s.repeatOne || s.startedAtUtc - prev < rules.restartWindowMs);
    _lastQualifyingAt[s.trackId] = s.startedAtUtc;
    _lastAppSession[s.trackId] = s.appSession;
    if (sameRun) {
      st.replays++; // counted, but cannot dominate recommendations
      return;
    }
    st.plays++;
    totalQualifying++;
    final local = s.localStart;
    st.hours[local.hour]++;
    st.weekdays[local.weekday - 1]++;
    st.sessionDays.add('${local.year}-${local.month}-${local.day}');
    if (st.firstPlayed == 0) st.firstPlayed = s.startedAtUtc;
    st.lastPlayed = max(st.lastPlayed, s.startedAtUtc);
    st.playTimes.add(s.startedAtUtc);
    if (st.playTimes.length > 64) st.playTimes.removeAt(0);
    if (s.mood != null) st.moods[s.mood!] = (st.moods[s.mood!] ?? 0) + 1;
  }

  void _applyFeedback(Iterable<Feedback> fb) {
    for (final st in tracks.values) {
      st.liked = st.disliked = st.less = false;
    }
    final ordered = fb.toList()..sort((a, b) => a.atUtc.compareTo(b.atUtc));
    for (final f in ordered) {
      final st = tracks.putIfAbsent(f.trackId, TrackStats.new);
      switch (f.kind) {
        case 'like':
          st.liked = true;
          st.disliked = false;
        case 'unlike':
          st.liked = false;
        case 'dislike':
          st.disliked = true;
          st.liked = false;
        case 'undislike':
          st.disliked = false;
        case 'less':
          st.less = true;
        case 'unless':
          st.less = false;
      }
    }
  }

  /// Hours (local) with most qualifying listening overall.
  List<int> get hourTotals {
    final out = List.filled(24, 0);
    for (final st in tracks.values) {
      for (var h = 0; h < 24; h++) {
        out[h] += st.hours[h];
      }
    }
    return out;
  }
}
