import 'dart:math';

import '../library/track.dart';
import 'profile.dart';

enum MixKind { onRepeat, morning, evening, forgotten, discoveries, mood, balanced }

extension MixKindInfo on MixKind {
  String get title => switch (this) {
        MixKind.onRepeat => 'On Repeat',
        MixKind.morning => 'Morning Mix',
        MixKind.evening => 'Evening Wind-down',
        MixKind.forgotten => 'Forgotten Favourites',
        MixKind.discoveries => 'Recent Discoveries',
        MixKind.mood => 'Mood or Activity Mix',
        MixKind.balanced => 'Your Balanced Mix',
      };
}

class RecOptions {
  const RecOptions({
    this.size = 25,
    this.familiarity = 0.7,
    this.maxPerArtist = 3,
    this.excludeTracks = const {},
    this.excludeArtists = const {},
    this.mood,
    this.targetMinutes,
    this.seed,
    this.freshness = 0.5,
    this.recentlyMixed = const {},
  });

  /// 0 = repeats are fine, 1 = strongly avoid songs this mix showed lately.
  final double freshness;

  /// stable id → how many of the last mix versions included it.
  final Map<String, int> recentlyMixed;

  final int size;

  /// 1.0 = only songs you know well, 0.0 = favour discovery.
  final double familiarity;
  final int maxPerArtist;
  final Set<String> excludeTracks; // stable ids
  final Set<String> excludeArtists; // lower-case names
  final String? mood;
  final int? targetMinutes;
  final int? seed;
}

class Rec {
  Rec(this.track, this.score, this.reason, {this.confidence = 'medium'});
  final Track track;
  final double score;

  /// Human explanation, phrased as an observation, not a fact about the person.
  final String reason;

  /// low | medium | high — how much history backs this pick.
  final String confidence;
}

class RecResult {
  RecResult(this.items, {this.note});
  final List<Rec> items;

  /// Shown when history is sparse or the request could not be fully met.
  final String? note;
}

/// Explainable, rule-based recommendations. No model, no network.
class Recommender {
  Recommender({required this.profile, required this.favorites});

  final ListeningProfile profile;
  final Set<String> favorites; // stable ids marked favourite in the library

  static const _day = 86400000;

  RecResult build(MixKind kind, List<Track> library, DateTime nowLocal, RecOptions o) {
    final nowUtc = nowLocal.toUtc().millisecondsSinceEpoch;
    final rng = Random(o.seed ?? nowLocal.millisecondsSinceEpoch ~/ _day);
    final candidates = library.where((t) {
      if (t.isVideo) return false;
      if (o.excludeTracks.contains(t.stableId)) return false;
      if (o.excludeArtists.contains(t.displayArtist.toLowerCase())) return false;
      final st = profile.tracks[t.stableId];
      if (st != null && st.disliked) return false; // explicit dislikes never appear
      return true;
    }).toList();
    if (candidates.isEmpty) return RecResult(const [], note: 'No songs available for this mix.');

    final sparse = profile.totalQualifying < 10;
    final scored = <Rec>[];
    for (final t in candidates) {
      final r = _score(kind, t, profile.tracks[t.stableId], nowLocal, nowUtc, o, rng);
      if (r == null) continue;
      // Keep mixes from cycling the same small set: songs shown in recent
      // versions lose score in proportion to the freshness setting.
      final seen = o.recentlyMixed[t.stableId] ?? 0;
      scored.add(seen == 0 ? r : Rec(r.track, r.score * (1 - o.freshness * 0.35 * seen.clamp(0, 2)), r.reason, confidence: r.confidence));
    }
    String? note;
    if (scored.length < min(o.size, candidates.length) ~/ 2 || sparse) {
      // Sparse history: fill transparently from favourites, then at random.
      final have = {for (final r in scored) r.track.stableId};
      final fill = candidates.where((t) => !have.contains(t.stableId)).toList()..shuffle(rng);
      fill.sort((a, b) => (favorites.contains(b.stableId) ? 1 : 0) - (favorites.contains(a.stableId) ? 1 : 0));
      for (final t in fill) {
        final fav = favorites.contains(t.stableId);
        scored.add(Rec(t, fav ? 0.5 : 0.1 + rng.nextDouble() * 0.1,
            fav ? 'One of your favourites' : 'Little listening history yet — picked at random',
            confidence: 'low'));
      }
      note = sparse
          ? 'Not much listening history yet (${profile.totalQualifying} plays). This mix leans on favourites and random picks and will improve as you listen.'
          : 'Few songs match this mix yet, so it was topped up with favourites and random picks.';
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return RecResult(_diversify(scored, o), note: note);
  }

  Rec? _score(MixKind kind, Track t, TrackStats? st, DateTime nowLocal, int nowUtc, RecOptions o, Random rng) {
    final fav = favorites.contains(t.stableId) || (st?.liked ?? false);
    final plays = st?.plays ?? 0;
    final days = st == null || st.lastPlayed == 0 ? 9999 : (nowUtc - st.lastPlayed) / _day;
    final skipRate = st == null ? 0.0 : st.earlySkips / max(1, plays + st.earlySkips);
    final lessFactor = (st?.less ?? false) ? 0.3 : 1.0;
    final affinity = log(1 + plays) + 0.35 * (st?.sessionDays.length ?? 0).clamp(0, 10) + (fav ? 1.5 : 0) - 2.5 * skipRate;
    final jitter = rng.nextDouble() * 0.15;
    int recent(int windowDays) => st == null ? 0 : st.playTimes.where((p) => nowUtc - p <= windowDays * _day).length;
    String conf(int n) => n >= 5 ? 'high' : n >= 2 ? 'medium' : 'low';

    switch (kind) {
      case MixKind.onRepeat:
        final r = recent(30);
        if (r < 2) return null;
        return Rec(t, (r + affinity * 0.3 + jitter) * lessFactor, 'Played $r times in the last 30 days', confidence: conf(r));
      case MixKind.morning:
      case MixKind.evening:
        if (st == null || plays < 2) return null;
        final range = kind == MixKind.morning ? [5, 6, 7, 8, 9, 10, 11] : [18, 19, 20, 21, 22, 23];
        final inRange = range.fold<int>(0, (a, h) => a + st.hours[h]);
        final share = inRange / max(1, plays);
        if (share < 0.4) return null;
        final when = kind == MixKind.morning ? 'mornings' : 'evenings';
        return Rec(t, (share * 3 + affinity * 0.5 + jitter) * lessFactor, 'You often play this in the $when ($inRange of $plays plays)', confidence: conf(inRange));
      case MixKind.forgotten:
        if (!(fav || plays >= 3) || days < 60 || days == 9999) return null;
        final ago = days >= 365 ? '${(days / 365).floor()} year(s)' : days >= 60 ? '${(days / 30).floor()} months' : '${days.floor()} days';
        return Rec(t, (affinity + min(days, 720) / 240 + jitter) * lessFactor,
            'Bringing back something you enjoyed — last played $ago ago', confidence: conf(plays));
      case MixKind.discoveries:
        if (st == null || st.firstPlayed == 0) return null;
        if ((nowUtc - st.firstPlayed) / _day > 30 || plays < 2 || skipRate > 0.5) return null;
        return Rec(t, (plays + jitter) * lessFactor, 'New to you this month — played $plays times since you found it', confidence: conf(plays));
      case MixKind.mood:
        final m = o.mood;
        if (m == null || st == null) return null;
        final n = st.moods[m] ?? 0;
        if (n == 0) return null;
        return Rec(t, (n + affinity * 0.3 + jitter) * lessFactor, 'You chose "$m" while listening to this $n time${n == 1 ? '' : 's'}', confidence: conf(n));
      case MixKind.balanced:
        final familiar = affinity;
        final discovery = plays == 0 ? 1.2 : (plays < 3 ? 0.6 : 0.0);
        final hour = nowLocal.hour;
        final hourShare = st == null || plays == 0 ? 0.0 : st.hours[hour] / plays;
        final score = (o.familiarity * familiar + (1 - o.familiarity) * discovery * 2 + hourShare + jitter) * lessFactor;
        final reason = fav
            ? 'One of your favourites'
            : plays == 0
                ? 'Something you have not played yet'
                : (st!.sessionDays.length >= 3
                    ? 'You returned to this on ${st.sessionDays.length} different days'
                    : 'Played $plays time${plays == 1 ? '' : 's'}');
        return Rec(t, score, reason, confidence: conf(plays));
    }
  }

  /// Greedy selection honouring artist limits and avoiding back-to-back
  /// artists; respects an optional target length.
  List<Rec> _diversify(List<Rec> ranked, RecOptions o) {
    final out = <Rec>[];
    final perArtist = <String, int>{};
    var ms = 0;
    final targetMs = o.targetMinutes == null ? null : o.targetMinutes! * 60000;
    final pool = List.of(ranked);
    while (pool.isNotEmpty) {
      if (targetMs == null && out.length >= o.size) break;
      if (targetMs != null && ms >= targetMs) break;
      final lastArtist = out.isEmpty ? null : out.last.track.displayArtist;
      var idx = pool.indexWhere((r) {
        final a = r.track.displayArtist;
        return (perArtist[a] ?? 0) < o.maxPerArtist && a != lastArtist;
      });
      if (idx < 0) idx = pool.indexWhere((r) => (perArtist[r.track.displayArtist] ?? 0) < o.maxPerArtist);
      if (idx < 0) break;
      final r = pool.removeAt(idx);
      final len = r.track.durationMs ?? 210000;
      if (targetMs != null && ms + len > targetMs + 120000 && out.isNotEmpty) continue; // don't overshoot by >2 min
      out.add(r);
      ms += len;
      perArtist[r.track.displayArtist] = (perArtist[r.track.displayArtist] ?? 0) + 1;
    }
    return out;
  }
}
