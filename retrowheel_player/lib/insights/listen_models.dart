/// One continuous listen of one track (from start until it ended, was
/// skipped, stopped or replaced). Privacy-minimal: stable track id, times,
/// amounts listened — no file paths, no titles.
class ListenSession {
  ListenSession({
    required this.id,
    required this.trackId,
    required this.startedAtUtc,
    required this.tzOffsetMin,
    required this.listenedMs,
    required this.coveredMs,
    required this.durationMs,
    required this.endedBy,
    required this.appSession,
    this.seeks = 0,
    this.repeatOne = false,
    this.mood,
    this.device = '',
  });

  /// Globally unique (device + random) so synced copies deduplicate.
  final String id;
  final String trackId;
  final int startedAtUtc;
  final int tzOffsetMin;

  /// Wall-clock time actually playing (pauses and buffering excluded).
  final int listenedMs;

  /// Distinct parts of the track heard (seeking past audio does not count).
  final int coveredMs;
  final int durationMs;
  final String endedBy; // end | skip | stop | switch
  final String appSession;
  final int seeks;
  final bool repeatOne;

  /// Mood/activity the user explicitly chose (never inferred).
  final String? mood;
  final String device;

  double get completion => durationMs <= 0 ? 0 : (coveredMs / durationMs).clamp(0.0, 1.0);

  /// Local wall-clock time of the start (for time-of-day patterns).
  DateTime get localStart => DateTime.fromMillisecondsSinceEpoch(startedAtUtc, isUtc: true).add(Duration(minutes: tzOffsetMin));

  Map<String, Object?> toJson() => {
        'id': id,
        't': trackId,
        's': startedAtUtc,
        'tz': tzOffsetMin,
        'l': listenedMs,
        'c': coveredMs,
        'd': durationMs,
        'e': endedBy,
        'as': appSession,
        if (seeks > 0) 'sk': seeks,
        if (repeatOne) 'r1': true,
        if (mood != null) 'm': mood,
        if (device.isNotEmpty) 'dv': device,
      };

  static ListenSession? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    try {
      final id = raw['id'] as String, t = raw['t'] as String;
      final ended = raw['e'] as String? ?? 'stop';
      if (!const {'end', 'skip', 'stop', 'switch'}.contains(ended)) return null;
      return ListenSession(
        id: id,
        trackId: t,
        startedAtUtc: raw['s'] as int,
        tzOffsetMin: (raw['tz'] as int?) ?? 0,
        listenedMs: (raw['l'] as int).clamp(0, 1 << 40),
        coveredMs: (raw['c'] as int?)?.clamp(0, 1 << 40) ?? 0,
        durationMs: (raw['d'] as int?) ?? 0,
        endedBy: ended,
        appSession: (raw['as'] as String?) ?? '',
        seeks: (raw['sk'] as int?) ?? 0,
        repeatOne: raw['r1'] == true,
        mood: raw['m'] as String?,
        device: (raw['dv'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}

/// Explicit user feedback (always stronger than inferred signals).
class Feedback {
  Feedback({required this.id, required this.trackId, required this.kind, required this.atUtc});
  final String id;
  final String trackId;
  final String kind; // like | unlike | dislike | undislike | less | unless
  final int atUtc;

  Map<String, Object?> toJson() => {'id': id, 't': trackId, 'k': kind, 'at': atUtc};
  static Feedback? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final k = raw['k'];
    if (k is! String || !const {'like', 'unlike', 'dislike', 'undislike', 'less', 'unless'}.contains(k)) return null;
    final id = raw['id'], t = raw['t'], at = raw['at'];
    if (id is! String || t is! String || at is! int) return null;
    return Feedback(id: id, trackId: t, kind: k, atUtc: at);
  }
}

/// Configurable "counts as a play" rules (defaults follow common scrobbling
/// practice, adjusted so short tracks are treated fairly).
class QualifyingRules {
  const QualifyingRules({
    this.minFraction = 0.5,
    this.maxRequiredMs = 4 * 60 * 1000,
    this.minRequiredMs = 30 * 1000,
    this.shortTrackMs = 30 * 1000,
    this.shortTrackFraction = 0.8,
    this.restartWindowMs = 10 * 60 * 1000,
    this.earlySkipFraction = 0.3,
  });

  /// Fraction of the track that must actually be heard…
  final double minFraction;

  /// …but never more than this (long tracks / DJ mixes)…
  final int maxRequiredMs;

  /// …and at least this much (unless the track is shorter).
  final int minRequiredMs;

  /// Tracks shorter than this need [shortTrackFraction] coverage instead.
  final int shortTrackMs;
  final double shortTrackFraction;

  /// A second qualifying listen of the same track within this window in the
  /// same app session is a replay, not a new independent play.
  final int restartWindowMs;

  /// A skip before this coverage is an "early skip" (negative signal).
  final double earlySkipFraction;

  bool qualifies(ListenSession s) {
    if (s.durationMs <= 0) return s.listenedMs >= minRequiredMs;
    if (s.durationMs < shortTrackMs) return s.coveredMs >= s.durationMs * shortTrackFraction;
    final need = (s.durationMs * minFraction).clamp(minRequiredMs.toDouble(), maxRequiredMs.toDouble());
    // Both: enough real time listened AND enough distinct audio covered.
    return s.listenedMs >= need * 0.9 && s.coveredMs >= need;
  }

  bool earlySkip(ListenSession s) => s.endedBy == 'skip' && s.completion < earlySkipFraction && s.listenedMs < 30000;
}
