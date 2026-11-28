import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../library/track.dart';
import 'profile.dart';
import 'recommender.dart';
import 'schedule.dart';

class MixVersion {
  MixVersion({required this.createdAtUtc, required this.trackIds, required this.reasons, this.note});
  final int createdAtUtc;
  final List<String> trackIds;
  final Map<String, String> reasons; // trackId -> explanation
  final String? note;

  Map<String, Object?> toJson() => {'at': createdAtUtc, 'ids': trackIds, 'why': reasons, if (note != null) 'note': note};
  static MixVersion? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final ids = raw['ids'];
    if (ids is! List || raw['at'] is! int) return null;
    final why = raw['why'];
    return MixVersion(
      createdAtUtc: raw['at'] as int,
      trackIds: ids.whereType<String>().toList(),
      reasons: why is Map ? why.map((k, v) => MapEntry('$k', '$v')) : const {},
      note: raw['note'] as String?,
    );
  }
}

class MixState {
  MixState(this.kind);
  final MixKind kind;
  MixVersion? current;
  MixVersion? previous;

  /// Computed in the background but not applied yet (auto-apply off).
  MixVersion? pending;
  RefreshSchedule schedule = const RefreshSchedule.daily();
  bool autoApply = true;
  bool backgroundCompute = true;
  bool enabled = true;
  int? lastRefreshedUtc;
  int? nextRunUtc;

  Map<String, Object?> toJson() => {
        'cur': current?.toJson(),
        'prev': previous?.toJson(),
        'pend': pending?.toJson(),
        'sch': schedule.toJson(),
        'auto': autoApply,
        'bg': backgroundCompute,
        'on': enabled,
        'last': lastRefreshedUtc,
        'next': nextRunUtc,
      };

  void load(Map raw) {
    current = MixVersion.tryFromJson(raw['cur']);
    previous = MixVersion.tryFromJson(raw['prev']);
    pending = MixVersion.tryFromJson(raw['pend']);
    schedule = RefreshSchedule.fromJson(raw['sch']);
    autoApply = raw['auto'] != false;
    backgroundCompute = raw['bg'] != false;
    enabled = raw['on'] != false;
    lastRefreshedUtc = raw['last'] is int ? raw['last'] as int : null;
    nextRunUtc = raw['next'] is int ? raw['next'] as int : null;
  }
}

/// Generated mixes with versions, schedules, undo and exclusions.
/// Never touches the playback queue.
class MixStore extends ChangeNotifier {
  MixStore(this._prefs, {this.profileName = 'me', Duration Function(DateTime)? offsetAt})
      : offsetAt = offsetAt ?? systemOffsetAt {
    for (final k in MixKind.values) {
      _mixes[k] = MixState(k);
    }
    _load();
  }

  final SharedPreferences _prefs;
  final String profileName;
  final Duration Function(DateTime) offsetAt;
  final Map<MixKind, MixState> _mixes = {};

  bool paused = false; // pause personalization
  double familiarity = 0.7;
  double freshness = 0.5; // 0 low, 0.5 medium, 1 high
  int maxPerArtist = 3;
  String? mood; // selected mood for the Mood mix
  final Set<String> excludeTracks = {};
  final Set<String> excludeArtists = {};
  final Set<String> excludePlaylists = {};

  String get _k => 'mixes.$profileName.v1';
  MixState operator [](MixKind k) => _mixes[k]!;
  Iterable<MixState> get all => _mixes.values;

  void _load() {
    try {
      final raw = jsonDecode(_prefs.getString(_k) ?? '{}') as Map;
      final ms = raw['mixes'];
      if (ms is Map) {
        for (final k in MixKind.values) {
          final m = ms[k.name];
          if (m is Map) _mixes[k]!.load(m);
        }
      }
      paused = raw['paused'] == true;
      familiarity = (raw['fam'] is num) ? (raw['fam'] as num).toDouble().clamp(0, 1).toDouble() : 0.7;
      freshness = (raw['fresh'] is num) ? (raw['fresh'] as num).toDouble().clamp(0, 1).toDouble() : 0.5;
      maxPerArtist = raw['mpa'] is int ? (raw['mpa'] as int).clamp(1, 50) : 3;
      mood = raw['mood'] as String?;
      excludeTracks.addAll(((raw['xt'] as List?) ?? const []).whereType<String>());
      excludeArtists.addAll(((raw['xa'] as List?) ?? const []).whereType<String>());
      excludePlaylists.addAll(((raw['xp'] as List?) ?? const []).whereType<String>());
    } catch (_) {}
  }

  void save() {
    _prefs.setString(
        _k,
        jsonEncode({
          'mixes': {for (final e in _mixes.entries) e.key.name: e.value.toJson()},
          'paused': paused,
          'fam': familiarity,
          'fresh': freshness,
          'mpa': maxPerArtist,
          'mood': mood,
          'xt': excludeTracks.toList(),
          'xa': excludeArtists.toList(),
          'xp': excludePlaylists.toList(),
        }));
    notifyListeners();
  }

  /// Computes a new version. With [apply] false (auto-apply off) the result
  /// is held as [MixState.pending] until the user applies it.
  MixVersion refresh(
    MixKind kind, {
    required List<Track> library,
    required ListeningProfile profile,
    required Set<String> favorites,
    required DateTime nowLocal,
    Set<String> playlistTrackIds = const {},
    bool? apply,
  }) {
    final st = this[kind];
    final rec = Recommender(profile: paused ? ListeningProfile() : profile, favorites: favorites);
    final res = rec.build(
      kind,
      library,
      nowLocal,
      RecOptions(
        familiarity: familiarity,
        maxPerArtist: maxPerArtist,
        excludeTracks: {...excludeTracks, ...playlistTrackIds},
        excludeArtists: excludeArtists,
        mood: mood,
        freshness: freshness,
        recentlyMixed: {
          for (final id in {...?st.current?.trackIds, ...?st.previous?.trackIds})
            id: (st.current?.trackIds.contains(id) ?? false ? 1 : 0) + (st.previous?.trackIds.contains(id) ?? false ? 1 : 0),
        },
      ),
    );
    final v = MixVersion(
      createdAtUtc: nowLocal.toUtc().millisecondsSinceEpoch,
      trackIds: [for (final r in res.items) r.track.stableId],
      reasons: {for (final r in res.items) r.track.stableId: '${r.reason} · ${r.confidence} confidence'},
      note: paused ? 'Personalization is paused — based on favourites and random picks.' : res.note,
    );
    if (apply ?? st.autoApply) {
      st.previous = st.current;
      st.current = v;
      st.pending = null;
    } else {
      st.pending = v;
    }
    st.lastRefreshedUtc = v.createdAtUtc;
    st.nextRunUtc = st.schedule.nextAfter(nowLocal.toUtc(), offsetAt)?.millisecondsSinceEpoch;
    save();
    return v;
  }

  void applyPending(MixKind kind) {
    final st = this[kind];
    if (st.pending == null) return;
    st.previous = st.current;
    st.current = st.pending;
    st.pending = null;
    save();
  }

  /// Restores the previous version (one level of undo).
  bool undo(MixKind kind) {
    final st = this[kind];
    if (st.previous == null) return false;
    final c = st.current;
    st.current = st.previous;
    st.previous = c;
    save();
    return true;
  }

  void setSchedule(MixKind kind, RefreshSchedule s, DateTime nowUtc) {
    final st = this[kind];
    st.schedule = s;
    st.nextRunUtc = s.nextAfter(nowUtc, offsetAt)?.millisecondsSinceEpoch;
    save();
  }

  /// Mixes due now (missed runs collapse into a single refresh).
  List<MixKind> due(DateTime nowUtc) => [
        for (final st in _mixes.values)
          if (st.enabled && st.backgroundCompute && !paused && st.schedule.kind != 'manual' &&
              (st.nextRunUtc == null || nowUtc.millisecondsSinceEpoch >= st.nextRunUtc!))
            st.kind,
      ];

  /// History deletion must also clear derived recommendations.
  void clearGenerated() {
    for (final st in _mixes.values) {
      st.current = st.previous = st.pending = null;
      st.lastRefreshedUtc = null;
    }
    save();
  }
}
