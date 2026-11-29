import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/settings.dart';
import '../library/library_controller.dart';
import '../library/playlist_store.dart';
import '../player/playback_controller.dart';
import 'history_store.dart';
import 'listen_models.dart';
import 'listening_tracker.dart';
import 'mixes.dart';
import 'profile.dart';
import 'recommender.dart';

/// On-device listening intelligence. Works with no account or network.
class InsightsService extends ChangeNotifier {
  InsightsService({
    required SharedPreferences prefs,
    required this.library,
    required this.playlists,
    required this.settings,
    required this.device,
    String profileName = 'me',
    DateTime Function()? clock,
    Duration Function(DateTime)? offsetAt,
  })  : _clock = clock ?? DateTime.now,
        history = HistoryStore(prefs, profile: profileName),
        mixes = MixStore(prefs, profileName: profileName, offsetAt: offsetAt) {
    tracker = ListeningTracker(
      onSession: (s) {
        // Audiobooks/podcasts stay out of music insights unless chosen.
        final t = library.byStableId(s.trackId);
        if (t != null && library.isSpoken(t) && !(includeSpoken?.call() ?? false)) return;
        history.add([s]);
      },
      device: device,
      clock: _clock,
      enabled: () => !settings.privateSession,
      mood: () => currentMood,
    );
    history.addListener(_onHistory);
    mixes.addListener(notifyListeners);
  }

  final LibraryController library;

  /// When true, audiobook/podcast listening is recorded too (off by default).
  bool Function()? includeSpoken;
  final PlaylistStore playlists;
  final SettingsController settings;
  final String device;
  final DateTime Function() _clock;
  final HistoryStore history;
  final MixStore mixes;
  late final ListeningTracker tracker;
  final ListeningProfile profile = ListeningProfile();
  Timer? _ticker;

  /// Explicit mood/activity for the current listening session (user-set).
  String? currentMood;

  static const moods = ['Calm', 'Focus', 'Workout', 'Commute', 'Party', 'Sleep', 'Happy', 'Sad'];

  int _lastGen = -1;
  void _onHistory() {
    if (history.generation != _lastGen) {
      _lastGen = history.generation;
      mixes.clearGenerated(); // deletion invalidates every derived mix
    }
    profile.update(history.sessions, history.feedback, generation: history.generation);
    notifyListeners();
  }

  PlaybackController? _pb;

  /// Starts recording listening events from [pb].
  void attach(PlaybackController pb) {
    _pb = pb;
    pb.observers.add(tracker);
    profile.update(history.sessions, history.feedback, generation: history.generation);
    _lastGen = history.generation;
  }

  /// Stops recording (listener switch). Flushes the current listen first.
  void detach() {
    final pb = _pb;
    if (pb == null) return;
    tracker.flush(pb.position.value);
    pb.observers.remove(tracker);
    _ticker?.cancel();
    _pb = null;
  }

  /// Runs due refreshes now and then once a minute while the app is open.
  /// Platforms may suspend the app; missed runs happen at next launch.
  void startScheduler() {
    runDue();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) => runDue());
  }

  Set<String> get favoriteIds => {for (final t in library.favorites) t.stableId};

  Set<String> _excludedPlaylistTracks() => {
        for (final pid in mixes.excludePlaylists) ...?playlists.byId(pid)?.trackIds,
      };

  MixVersion refresh(MixKind kind, {bool? apply}) {
    profile.update(history.sessions, history.feedback, generation: history.generation);
    return mixes.refresh(kind,
        library: library.songs,
        profile: profile,
        favorites: favoriteIds,
        nowLocal: _clock(),
        playlistTrackIds: _excludedPlaylistTracks(),
        apply: apply);
  }

  /// Refreshes mixes whose schedule is due. Missed runs (app closed or
  /// suspended) collapse into one refresh at the next opportunity.
  List<MixKind> runDue() {
    final due = mixes.due(_clock().toUtc());
    for (final k in due) {
      refresh(k);
    }
    return due;
  }

  List<String> resolveMix(MixKind k) => mixes[k].current?.trackIds ?? const [];

  void feedback(String trackId, String kind) {
    history.addFeedback(Feedback(
      id: '${device}_${Random.secure().nextInt(1 << 32)}_${_clock().microsecondsSinceEpoch}',
      trackId: trackId,
      kind: kind,
      atUtc: _clock().toUtc().millisecondsSinceEpoch,
    ));
  }

  /// Human-readable observations for the Listening Profile screen. Phrased
  /// as observations about listening, never claims about feelings.
  List<String> observations() {
    profile.update(history.sessions, history.feedback, generation: history.generation);
    final out = <String>[];
    if (profile.totalQualifying < 5) {
      out.add('Not enough listening yet to notice patterns (${profile.totalQualifying} counted plays).');
      return out;
    }
    final hours = profile.hourTotals;
    final total = hours.fold<int>(0, (a, b) => a + b);
    String band(int h) => h < 5 ? 'late night' : h < 12 ? 'morning' : h < 17 ? 'afternoon' : h < 22 ? 'evening' : 'late night';
    final bands = <String, int>{};
    for (var h = 0; h < 24; h++) {
      bands[band(h)] = (bands[band(h)] ?? 0) + hours[h];
    }
    final top = bands.entries.reduce((a, b) => a.value >= b.value ? a : b);
    out.add('Most of your counted listening happens in the ${top.key} (${(100 * top.value / max(1, total)).round()}%).');
    final albums = <String, int>{};
    for (final e in profile.tracks.entries.where((e) => e.value.completions > 0)) {
      final t = library.byStableId(e.key);
      if (t != null && t.album.isNotEmpty) albums[t.album] = (albums[t.album] ?? 0) + e.value.completions;
    }
    if (albums.isNotEmpty) {
      final a = albums.entries.reduce((x, y) => x.value >= y.value ? x : y);
      out.add('You often finish songs from "${a.key}" (${a.value} complete listens).');
    }
    final replayed = profile.tracks.entries.where((e) => e.value.sessionDays.length >= 3).toList()
      ..sort((a, b) => b.value.sessionDays.length.compareTo(a.value.sessionDays.length));
    for (final e in replayed.take(3)) {
      final t = library.byStableId(e.key);
      if (t != null) out.add('You came back to "${t.title}" on ${e.value.sessionDays.length} different days.');
    }
    final skipped = profile.tracks.entries.where((e) => e.value.earlySkips >= 3).length;
    if (skipped > 0) out.add('$skipped song${skipped == 1 ? ' is' : 's are'} often skipped early; mixes play them less.');
    out.add('These are patterns in what you played, not conclusions about how you feel.');
    return out;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
