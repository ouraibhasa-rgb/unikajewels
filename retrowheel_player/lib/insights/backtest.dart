import 'dart:math';

import '../core/media_formats.dart';
import '../library/track.dart';
import 'listen_models.dart';
import 'profile.dart';
import 'recommender.dart';

class BacktestMetrics {
  BacktestMetrics(this.name, this.hitRate, this.completedRate, this.skipRate, this.repetition, this.artistVariety, this.n);
  final String name;

  /// Share of recommended tracks the listener actually played later.
  final double hitRate;

  /// Of later plays of recommended tracks, share that were completed.
  final double completedRate;

  /// Of later plays of recommended tracks, share that were early skips.
  final double skipRate;

  /// Share of recommendations already played in the last 7 training days.
  final double repetition;

  /// Distinct artists / list length.
  final double artistVariety;
  final int n;

  @override
  String toString() =>
      '${name.padRight(14)} hit ${(hitRate * 100).toStringAsFixed(1).padLeft(5)}%  complete ${(completedRate * 100).toStringAsFixed(1).padLeft(5)}%  '
      'early-skip ${(skipRate * 100).toStringAsFixed(1).padLeft(5)}%  repeat ${(repetition * 100).toStringAsFixed(1).padLeft(5)}%  variety ${artistVariety.toStringAsFixed(2)}  (n=$n)';
}

/// Time-split evaluation: build recommendations from history strictly
/// before [splitUtc], score them against what happened after. The
/// recommender never sees post-split sessions (no future leakage).
class Backtest {
  Backtest(this.library, this.sessions, this.splitUtc, {this.k = 25, this.seed = 7});

  final List<Track> library;
  final List<ListenSession> sessions; // chronological
  final int splitUtc;
  final int k;
  final int seed;
  final rules = const QualifyingRules();

  List<ListenSession> get train => sessions.where((s) => s.startedAtUtc < splitUtc).toList();
  List<ListenSession> get test => sessions.where((s) => s.startedAtUtc >= splitUtc).toList();

  ListeningProfile trainProfile() => ListeningProfile()..update(train, const [], generation: 0);

  BacktestMetrics evaluate(String name, List<Track> recs) {
    final ids = {for (final t in recs) t.stableId};
    final later = test.where((s) => ids.contains(s.trackId)).toList();
    final hit = ids.where((id) => later.any((s) => s.trackId == id && rules.qualifies(s))).length;
    final completed = later.where((s) => s.completion >= 0.9).length;
    final skips = later.where(rules.earlySkip).length;
    final weekBefore = splitUtc - 7 * 86400000;
    final recent = {for (final s in train.where((s) => s.startedAtUtc >= weekBefore)) s.trackId};
    final rep = ids.where(recent.contains).length;
    final artists = recs.map((t) => t.displayArtist).toSet().length;
    return BacktestMetrics(
      name,
      ids.isEmpty ? 0 : hit / ids.length,
      later.isEmpty ? 0 : completed / later.length,
      later.isEmpty ? 0 : skips / later.length,
      ids.isEmpty ? 0 : rep / ids.length,
      recs.isEmpty ? 0 : artists / recs.length,
      recs.length,
    );
  }

  List<BacktestMetrics> run({Set<String> favorites = const {}}) {
    final profile = trainProfile();
    final rng = Random(seed);
    final audio = library.where((t) => !t.isVideo).toList();
    final shuffle = (List.of(audio)..shuffle(rng)).take(k).toList();
    final mostPlayed = List.of(audio)
      ..sort((a, b) => (profile.tracks[b.stableId]?.plays ?? 0).compareTo(profile.tracks[a.stableId]?.plays ?? 0));
    final recentlyPlayed = List.of(audio)
      ..sort((a, b) => (profile.tracks[b.stableId]?.lastPlayed ?? 0).compareTo(profile.tracks[a.stableId]?.lastPlayed ?? 0));
    final nowLocal = DateTime.fromMillisecondsSinceEpoch(splitUtc, isUtc: true);
    final rec = Recommender(profile: profile, favorites: favorites)
        .build(MixKind.balanced, audio, nowLocal, RecOptions(size: k, seed: seed))
        .items
        .map((r) => r.track)
        .toList();
    return [
      evaluate('shuffle', shuffle),
      evaluate('most-played', mostPlayed.take(k).toList()),
      evaluate('recent', recentlyPlayed.take(k).toList()),
      evaluate('balanced-mix', rec),
    ];
  }
}

/// Synthetic listener for repeatable backtests (no personal data).
/// Taste drifts halfway: some loved artists fade, a new one appears.
({List<Track> library, List<ListenSession> sessions}) syntheticHistory({int seed = 1, int days = 120, int artists = 30, int perArtist = 12}) {
  final rng = Random(seed);
  final lib = <Track>[];
  for (var a = 0; a < artists; a++) {
    for (var i = 0; i < perArtist; i++) {
      lib.add(Track(
        uri: '/synthetic/a$a/t$i.mp3',
        title: 'Song $a-$i',
        artist: 'Artist $a',
        album: 'Album $a',
        trackNo: i + 1,
        durationMs: 150000 + rng.nextInt(150000),
        kind: MediaKind.audio,
      ));
    }
  }
  final loved = {0, 1, 2, 3, 4};
  final later = {2, 3, 4, 5, 6}; // taste change: 0,1 fade, 5,6 appear
  final start = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch;
  final sessions = <ListenSession>[];
  var n = 0;
  for (var d = 0; d < days; d++) {
    final fav = d < days * 0.6 ? loved : later;
    final count = 8 + rng.nextInt(10);
    for (var i = 0; i < count; i++) {
      final pickFav = rng.nextDouble() < 0.75;
      final a = pickFav ? fav.elementAt(rng.nextInt(fav.length)) : rng.nextInt(artists);
      // Within loved artists, a few songs are true favourites.
      final ti = pickFav && rng.nextDouble() < 0.6 ? rng.nextInt(4) : rng.nextInt(perArtist);
      final t = lib[a * perArtist + ti];
      final likes = fav.contains(a);
      final skip = !likes && rng.nextDouble() < 0.55;
      final dur = t.durationMs!;
      final covered = skip ? rng.nextInt(25000) : (dur * (0.85 + rng.nextDouble() * 0.15)).round();
      final hour = likes ? 19 + rng.nextInt(4) : 8 + rng.nextInt(10);
      sessions.add(ListenSession(
        id: 'syn${n++}',
        trackId: t.stableId,
        startedAtUtc: start + d * 86400000 + hour * 3600000 + i * 240000,
        tzOffsetMin: 0,
        listenedMs: covered,
        coveredMs: covered,
        durationMs: dur,
        endedBy: skip ? 'skip' : 'end',
        appSession: 'day$d',
      ));
    }
  }
  return (library: lib, sessions: sessions);
}
