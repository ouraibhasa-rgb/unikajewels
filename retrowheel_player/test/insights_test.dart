import 'package:flutter_test/flutter_test.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/insights/backtest.dart';
import 'package:retrowheel/insights/insights_service.dart';
import 'package:retrowheel/insights/listen_models.dart';
import 'package:retrowheel/insights/listening_tracker.dart';
import 'package:retrowheel/insights/profile.dart';
import 'package:retrowheel/insights/recommender.dart';
import 'package:retrowheel/insights/schedule.dart';
import 'package:retrowheel/library/track.dart';
import 'package:retrowheel/player/playback_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';

/// Drives a tracker with a controllable clock.
class Sim {
  Sim() {
    tracker = ListeningTracker(onSession: out.add, device: 'dev', clock: () => now);
  }
  DateTime now = DateTime.utc(2026, 3, 1, 20);
  final out = <ListenSession>[];
  late ListeningTracker tracker;
  void ev(PlaybackEventType t, Track? tr, int posMs, {int? from, bool r1 = false}) => tracker.onPlaybackEvent(
      PlaybackEvent(t, tr, Duration(milliseconds: posMs), from: from == null ? null : Duration(milliseconds: from), repeatOne: r1));
  void wait(int ms) => now = now.add(Duration(milliseconds: ms));
}

Track song(String id, {int dur = 200000, String artist = 'A'}) =>
    Track(uri: '/$id.mp3', title: id, artist: artist, album: 'Al', kind: MediaKind.audio, durationMs: dur);

ListeningProfile _profile(List<ListenSession> s) => ListeningProfile()..update(s, const [], generation: 0);

ListenSession ls(Object track, int startDay, {int listened = 180000, int covered = 180000, int dur = 200000, String ended = 'end', int hour = 20, String app = 'a', bool r1 = false, String? mood, int minuteOffset = 0}) =>
    ListenSession(
      id: '${track is Track ? track.title : track}-$startDay-$hour-$minuteOffset-$app',
      trackId: track is Track ? track.stableId : song(track as String, dur: dur).stableId,
      startedAtUtc: DateTime.utc(2026, 1, 1).add(Duration(days: startDay, hours: hour, minutes: minuteOffset)).millisecondsSinceEpoch,
      tzOffsetMin: 0,
      listenedMs: listened,
      coveredMs: covered,
      durationMs: dur,
      endedBy: ended,
      appSession: app,
      repeatOne: r1,
      mood: mood,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('listening tracker accuracy', () {
    test('pauses and buffering are excluded from listening time', () {
      final s = Sim();
      final t = song('x');
      s.ev(PlaybackEventType.trackStart, t, 0);
      s.ev(PlaybackEventType.play, t, 0);
      s.wait(60000);
      s.ev(PlaybackEventType.pause, t, 60000);
      s.wait(600000); // paused 10 minutes: not listening
      s.ev(PlaybackEventType.play, t, 60000);
      s.wait(20000);
      s.ev(PlaybackEventType.buffering, t, 80000);
      s.wait(30000); // buffering stall
      s.ev(PlaybackEventType.resumed, t, 80000);
      s.wait(40000);
      s.ev(PlaybackEventType.skip, t, 120000);
      final x = s.out.single;
      expect(x.listenedMs, 120000);
      expect(x.coveredMs, 120000);
      expect(x.endedBy, 'skip');
    });

    test('seeking near the end does not credit the skipped audio', () {
      final s = Sim();
      final t = song('x', dur: 300000);
      s.ev(PlaybackEventType.trackStart, t, 0);
      s.ev(PlaybackEventType.play, t, 0);
      s.wait(20000);
      s.ev(PlaybackEventType.seek, t, 290000, from: 20000);
      s.wait(10000);
      s.ev(PlaybackEventType.ended, t, 300000);
      final x = s.out.single;
      expect(x.coveredMs, 30000);
      expect(x.listenedMs, 30000);
      expect(const QualifyingRules().qualifies(x), isFalse, reason: '30 s of a 5 min track');
    });

    test('position glitches cannot inflate coverage beyond wall time', () {
      final s = Sim();
      final t = song('x');
      s.ev(PlaybackEventType.trackStart, t, 0);
      s.ev(PlaybackEventType.play, t, 0);
      s.wait(5000);
      s.ev(PlaybackEventType.pause, t, 190000); // bogus position
      s.ev(PlaybackEventType.stop, t, 190000);
      expect(s.out.single.coveredMs, lessThanOrEqualTo(5500));
    });

    test('re-listening the same part counts once for coverage', () {
      final s = Sim();
      final t = song('x', dur: 100000);
      s.ev(PlaybackEventType.trackStart, t, 0);
      s.ev(PlaybackEventType.play, t, 0);
      s.wait(40000);
      s.ev(PlaybackEventType.seek, t, 10000, from: 40000);
      s.wait(30000);
      s.ev(PlaybackEventType.stop, t, 40000);
      expect(s.out.single.listenedMs, 70000);
      expect(s.out.single.coveredMs, 40000);
    });

    test('private session records nothing', () {
      var private = true;
      final out = <ListenSession>[];
      final tr = ListeningTracker(onSession: out.add, device: 'd', enabled: () => !private);
      final t = song('x');
      tr.onPlaybackEvent(PlaybackEvent(PlaybackEventType.trackStart, t, Duration.zero));
      tr.onPlaybackEvent(PlaybackEvent(PlaybackEventType.play, t, Duration.zero));
      tr.onPlaybackEvent(PlaybackEvent(PlaybackEventType.stop, t, const Duration(seconds: 50)));
      expect(out, isEmpty);
      private = false;
    });

    test('real controller events produce sessions with skip vs end', () async {
      final h = await makeHarness(tracks: sampleTracks());
      var now = DateTime.utc(2026, 1, 1, 9);
      final out = <ListenSession>[];
      h.services.playback.observers.add(ListeningTracker(onSession: out.add, device: 'd', clock: () => now));
      final songs = h.services.library.songs;
      await h.services.playback.playQueue(songs, 0);
      h.engine.emitDuration(const Duration(minutes: 3));
      now = now.add(const Duration(seconds: 20));
      h.engine.emitPosition(const Duration(seconds: 20));
      await h.services.playback.next(); // user skip
      expect(out.single.endedBy, 'skip');
      expect(out.single.listenedMs, 20000);
    });
  });

  group('qualifying plays', () {
    const r = QualifyingRules();
    test('length-aware thresholds', () {
      expect(r.qualifies(ls('a', 0, listened: 100000, covered: 100000, dur: 200000)), isTrue);
      expect(r.qualifies(ls('a', 0, listened: 60000, covered: 60000, dur: 200000)), isFalse);
      // 20-minute track: 4 minutes is enough.
      expect(r.qualifies(ls('a', 0, listened: 245000, covered: 245000, dur: 1200000)), isTrue);
      // 20-second track: needs 80% coverage, not 30 s.
      expect(r.qualifies(ls('a', 0, listened: 17000, covered: 17000, dur: 20000)), isTrue);
      expect(r.qualifies(ls('a', 0, listened: 10000, covered: 10000, dur: 20000)), isFalse);
      // Leaving it open (listened time) without covering audio does not count.
      expect(r.qualifies(ls('a', 0, listened: 200000, covered: 20000, dur: 200000)), isFalse);
    });

    test('rapid restarts and repeat-one runs do not inflate play counts', () {
      final p = ListeningProfile();
      p.update([
        ls('a', 0, minuteOffset: 0),
        ls('a', 0, minuteOffset: 4), // restart within 10 min
        ls('a', 0, minuteOffset: 8),
        ls('b', 0, minuteOffset: 20, r1: true),
        ls('b', 0, minuteOffset: 24, r1: true),
        ls('b', 0, minuteOffset: 28, r1: true),
        ls('a', 1), // next day: a new independent play
      ], const [], generation: 0);
      expect(p.tracks[song('a').stableId]!.plays, 2);
      expect(p.tracks[song('a').stableId]!.replays, 2);
      expect(p.tracks[song('b').stableId]!.plays, 1);
      expect(p.tracks[song('b').stableId]!.replays, 2);
    });

    test('profile updates incrementally and rebuilds after deletion', () {
      final p = ListeningProfile();
      final sessions = [ls('a', 0), ls('a', 1)];
      expect(p.update(sessions, const [], generation: 0), 2);
      sessions.add(ls('a', 2));
      expect(p.update(sessions, const [], generation: 0), 1, reason: 'only the new session is processed');
      expect(p.tracks[song('a').stableId]!.plays, 3);
      expect(p.update([ls('a', 0)], const [], generation: 1), 1, reason: 'deletion → clean rebuild');
      expect(p.tracks[song('a').stableId]!.plays, 1);
    });

    test('duplicated device events are deduplicated by id', () async {
      final h = await makeHarness();
      final svc = InsightsService(prefs: await SharedPreferences.getInstance(), library: h.services.library, playlists: h.services.playlists, settings: h.services.settings, device: 'd');
      expect(svc.history.add([ls('a', 0), ls('a', 0), ls('a', 1)]), 2);
      expect(svc.history.add([ls('a', 1)]), 0);
    });
  });

  group('recommender', () {
    final lib = [for (var a = 0; a < 6; a++) for (var i = 0; i < 6; i++) song('a$a-$i', artist: 'Artist $a')];
    Track byName(String name) => lib.firstWhere((t) => t.title == name);
    ListeningProfile profileOf(List<ListenSession> s) => ListeningProfile()..update(s, const [], generation: 0);

    test('sparse history is explained and falls back to favourites', () {
      final r = Recommender(profile: ListeningProfile(), favorites: {lib[3].stableId})
          .build(MixKind.balanced, lib, DateTime(2026, 3, 1), const RecOptions(size: 10, seed: 1));
      expect(r.note, contains('Not much listening history'));
      expect(r.items.first.track, lib[3]);
      expect(r.items.first.reason, 'One of your favourites');
      expect(r.items.length, 10);
    });

    test('artist limit, no back-to-back artist, dislikes and exclusions respected', () {
      final sessions = [for (var d = 0; d < 20; d++) for (var i = 0; i < 6; i++) ls('a0-$i', d, minuteOffset: i * 15, app: 'd$d')];
      final p = profileOf(sessions);
      p.update(sessions, [Feedback(id: 'f', trackId: lib[1].stableId, kind: 'dislike', atUtc: 1)], generation: 0);
      final res = Recommender(profile: p, favorites: const {}).build(MixKind.balanced, lib, DateTime(2026, 3, 1),
          RecOptions(size: 12, maxPerArtist: 2, excludeTracks: {lib[2].stableId}, excludeArtists: const {'artist 5'}, seed: 2));
      final artists = res.items.map((r) => r.track.displayArtist).toList();
      for (final a in artists.toSet()) {
        expect(artists.where((x) => x == a).length, lessThanOrEqualTo(2));
      }
      for (var i = 1; i < artists.length; i++) {
        expect(artists[i] != artists[i - 1] || artists.toSet().length == 1, isTrue);
      }
      final ids = res.items.map((r) => r.track.stableId).toSet();
      expect(ids.contains(lib[1].stableId), isFalse, reason: 'disliked');
      expect(ids.contains(lib[2].stableId), isFalse, reason: 'excluded');
      expect(artists.contains('Artist 5'), isFalse);
      expect(ids.length, res.items.length, reason: 'no repeated track');
    });

    test('forgotten favourites: loved before, absent for months; explanation says so', () {
      final s = [for (var d = 0; d < 6; d++) ls(byName('a1-0'), d, app: 'x$d')];
      final p = profileOf(s);
      final res = Recommender(profile: p, favorites: const {})
          .build(MixKind.forgotten, lib, DateTime.utc(2026, 7, 1), const RecOptions(size: 5, seed: 1));
      expect(res.items.first.track, lib[6]);
      expect(res.items.first.reason, contains('last played'));
    });

    test('changing tastes: on-repeat follows the last 30 days', () {
      final s = [
        for (var d = 0; d < 30; d++) ls(byName('a0-0'), d, app: 'o$d'),
        for (var d = 60; d < 70; d++) ls(byName('a2-0'), d, app: 'n$d'),
      ];
      final res = Recommender(profile: profileOf(s), favorites: const {})
          .build(MixKind.onRepeat, lib, DateTime.utc(2026, 3, 15), const RecOptions(size: 5, seed: 1));
      expect(res.items.first.track, lib[12]);
      expect(res.items.map((r) => r.track).contains(lib[0]), isFalse);
    });

    test('time-of-day mixes use local start hours and show counts', () {
      final s = [for (var d = 0; d < 8; d++) ls(byName('a3-0'), d, hour: 7, app: 'm$d')];
      final res = Recommender(profile: profileOf(s), favorites: const {})
          .build(MixKind.morning, lib, DateTime(2026, 2, 1, 7), const RecOptions(size: 5, seed: 1));
      expect(res.items.first.track, lib[18]);
      expect(res.items.first.reason, contains('mornings'));
      expect(res.items.first.confidence, 'high');
    });

    test('mood mix only uses explicit user-selected moods', () {
      final s = [ls(byName('a4-0'), 0, mood: 'Workout'), ls(byName('a4-1'), 1)];
      final res = Recommender(profile: profileOf(s), favorites: const {})
          .build(MixKind.mood, lib, DateTime(2026, 2, 1), const RecOptions(size: 5, mood: 'Workout', seed: 1));
      expect(res.items.first.track, lib[24]);
      expect(res.items.first.reason, contains('You chose "Workout"'));
    });

    test('target length in minutes is respected', () {
      final res = Recommender(profile: ListeningProfile(), favorites: const {})
          .build(MixKind.balanced, lib, DateTime(2026, 2, 1), const RecOptions(targetMinutes: 45, seed: 3));
      final ms = res.items.fold<int>(0, (a, r) => a + r.track.durationMs!);
      expect(ms, greaterThanOrEqualTo(45 * 60000 - 200000));
      expect(ms, lessThanOrEqualTo(45 * 60000 + 120000));
    });
  });

  group('schedules: time zones, DST, missed runs', () {
    // Europe-like DST: +1h, +2h from 2026-03-29 01:00 UTC to 2026-10-25 01:00 UTC.
    Duration cet(DateTime u) =>
        (u.isAfter(DateTime.utc(2026, 3, 29, 1)) || u == DateTime.utc(2026, 3, 29, 1)) && u.isBefore(DateTime.utc(2026, 10, 25, 1))
            ? const Duration(hours: 2)
            : const Duration(hours: 1);

    test('daily at local 07:30 across the spring DST change', () {
      const s = RefreshSchedule.daily(hour: 7, minute: 30);
      final before = s.nextAfter(DateTime.utc(2026, 3, 28, 8), cet)!; // 09:00 local Mar 28
      expect(before, DateTime.utc(2026, 3, 29, 5, 30), reason: '07:30 CEST = 05:30 UTC');
      final winter = s.nextAfter(DateTime.utc(2026, 3, 27, 0), cet)!;
      expect(winter, DateTime.utc(2026, 3, 27, 6, 30), reason: '07:30 CET = 06:30 UTC');
    });

    test('a time inside the DST gap runs right after the gap; overlap runs once', () {
      const gap = RefreshSchedule.daily(hour: 2, minute: 30); // 02:30 does not exist on Mar 29
      final g = gap.nextAfter(DateTime.utc(2026, 3, 28, 23), cet)!;
      expect(g.isAfter(DateTime.utc(2026, 3, 29, 1)), isTrue);
      expect(g.isBefore(DateTime.utc(2026, 3, 29, 2)), isTrue);
      const overlap = RefreshSchedule.daily(hour: 2, minute: 30); // happens twice on Oct 25
      final o = overlap.nextAfter(DateTime.utc(2026, 10, 24, 22), cet)!;
      expect(o, DateTime.utc(2026, 10, 25, 0, 30), reason: 'first occurrence (CEST)');
    });

    test('time-zone change: local time is kept, not the UTC instant', () {
      const s = RefreshSchedule.daily(hour: 8);
      Duration tokyo(DateTime _) => const Duration(hours: 9);
      Duration ny(DateTime _) => const Duration(hours: -5);
      final from = DateTime.utc(2026, 5, 1, 0);
      expect(s.nextAfter(from, tokyo), DateTime.utc(2026, 5, 1, 23));
      expect(s.nextAfter(from, ny), DateTime.utc(2026, 5, 1, 13));
    });

    test('weekly and interval schedules; json is validated', () {
      const w = RefreshSchedule.weekly(weekday: 7, hour: 9);
      final n = w.nextAfter(DateTime.utc(2026, 5, 4, 12), (_) => Duration.zero)!; // Mon
      expect(n.weekday, DateTime.sunday);
      expect(const RefreshSchedule.interval(6).nextAfter(DateTime.utc(2026), (_) => Duration.zero), DateTime.utc(2026, 1, 1, 6));
      expect(RefreshSchedule.fromJson({'k': 'daily', 'h': 99}).hour, 6);
      expect(RefreshSchedule.fromJson('junk').kind, 'manual');
    });

    test('missed runs collapse into one refresh; refresh never touches the queue', () async {
      final h = await makeHarness(tracks: sampleTracks());
      var now = DateTime.utc(2026, 3, 1, 9);
      final svc = InsightsService(
          prefs: await SharedPreferences.getInstance(),
          library: h.services.library,
          playlists: h.services.playlists,
          settings: h.services.settings,
          device: 'd',
          clock: () => now,
          offsetAt: (_) => Duration.zero);
      await h.services.playback.playQueue(h.services.library.songs, 1);
      final queue = List.of(h.services.playback.queue);
      final opens = h.engine.calls.where((c) => c == 'open').length;
      svc.mixes.setSchedule(MixKind.balanced, const RefreshSchedule.daily(hour: 6), now);
      // App suspended for 3 days.
      now = now.add(const Duration(days: 3));
      final ran = svc.runDue();
      expect(ran.where((k) => k == MixKind.balanced).length, 1);
      expect(svc.runDue().contains(MixKind.balanced), isFalse, reason: 'no repeated catch-up runs');
      expect(svc.mixes[MixKind.balanced].current, isNotNull);
      expect(h.services.playback.queue, queue);
      expect(h.engine.calls.where((c) => c == 'open').length, opens);
      final next = DateTime.fromMillisecondsSinceEpoch(svc.mixes[MixKind.balanced].nextRunUtc!, isUtc: true);
      expect(next, DateTime.utc(2026, 3, 5, 6));
    });

    test('auto-apply off keeps a pending version; undo restores previous', () async {
      final h = await makeHarness(tracks: sampleTracks());
      final svc = InsightsService(prefs: await SharedPreferences.getInstance(), library: h.services.library, playlists: h.services.playlists, settings: h.services.settings, device: 'd');
      final v1 = svc.refresh(MixKind.balanced);
      svc.mixes[MixKind.balanced].autoApply = false;
      svc.refresh(MixKind.balanced);
      expect(svc.mixes[MixKind.balanced].current, same(v1));
      expect(svc.mixes[MixKind.balanced].pending, isNotNull);
      svc.mixes.applyPending(MixKind.balanced);
      expect(svc.mixes.undo(MixKind.balanced), isTrue);
      expect(svc.mixes[MixKind.balanced].current, same(v1));
    });

    test('deleting history clears derived profile and generated mixes', () async {
      final h = await makeHarness(tracks: sampleTracks());
      final svc = InsightsService(prefs: await SharedPreferences.getInstance(), library: h.services.library, playlists: h.services.playlists, settings: h.services.settings, device: 'd');
      final t = h.services.library.songs.first;
      svc.history.add([ListenSession(id: 'x', trackId: t.stableId, startedAtUtc: 1, tzOffsetMin: 0, listenedMs: 200000, coveredMs: 200000, durationMs: 200000, endedBy: 'end', appSession: 'a')]);
      svc.refresh(MixKind.balanced);
      expect(svc.profile.totalQualifying, 1);
      svc.history.deleteAll();
      expect(svc.profile.totalQualifying, 0);
      expect(svc.mixes[MixKind.balanced].current, isNull);
      expect(svc.history.export(), isNot(contains('"x"')));
    });
  });

  group('backtest', () {
    test('no future leakage and baselines are computed', () {
      final data = syntheticHistory(seed: 4, days: 40);
      final split = data.sessions[(data.sessions.length * 0.75).floor()].startedAtUtc;
      final bt = Backtest(data.library, data.sessions, split);
      final p = bt.trainProfile();
      final latest = p.tracks.values.map((s) => s.lastPlayed).reduce((a, b) => a > b ? a : b);
      expect(latest, lessThan(split), reason: 'profile only sees pre-split history');
      final res = bt.run();
      expect(res.map((m) => m.name).take(4), ['shuffle', 'most-played', 'recent', 'balanced-mix']);
      final mix = res[3], shuffle = res.first;
      expect(mix.hitRate, greaterThan(shuffle.hitRate));
      expect(mix.artistVariety, greaterThan(res[1].artistVariety), reason: 'more varied than most-played');
    });

    test('freshness: the next refresh overlaps less with the last one; rediscovery is measured', () {
      final data = syntheticHistory(seed: 4, days: 80);
      final split = data.sessions[(data.sessions.length * 0.75).floor()].startedAtUtc;
      final res = {for (final m in Backtest(data.library, data.sessions, split).run()) m.name: m};
      expect(res.keys, containsAll(['balanced-next', 'forgotten-favs']));
      expect(res['balanced-next']!.overlapWithPrevious, lessThan(0.8), reason: 'not the same small set again');
      for (final m in res.values) {
        expect(m.rediscovery, inInclusiveRange(0, 1));
      }
      // Print for the verification report (synthetic, not user satisfaction).
      // ignore: avoid_print
      for (final m in res.values) {
        print(m); // ignore: avoid_print
      }
    });

    test('freshness setting reduces repeats without dropping explanations', () {
      final lib = [for (var i = 0; i < 40; i++) song('f$i', artist: 'Ar${i % 10}')];
      final s = [for (var d = 0; d < 20; d++) for (var i = 0; i < 40; i += 3) ls(lib[i], d, app: 'x$d', minuteOffset: i)];
      final p = _profile(s);
      List<String> build(double fresh, Map<String, int> recent) => Recommender(profile: p, favorites: const {})
          .build(MixKind.balanced, lib, DateTime(2026, 2, 1, 20), RecOptions(size: 10, seed: 3, freshness: fresh, recentlyMixed: recent))
          .items
          .map((r) => r.track.stableId)
          .toList();
      final first = build(0.5, const {});
      final recent = {for (final id in first) id: 2};
      int overlap(List<String> l) => l.where(first.contains).length;
      expect(overlap(build(1.0, recent)), lessThan(overlap(build(0.0, recent))));
      expect(overlap(build(0.0, recent)), first.length, reason: 'freshness off = same picks');
    });

    test('time zones: plays are bucketed by the local hour they happened', () {
      final t = song('tz');
      // 01:30 UTC with +05:30 = 07:00 local.
      final s = [
        for (var d = 0; d < 6; d++)
          ListenSession(
            id: 'tz$d', trackId: t.stableId,
            startedAtUtc: DateTime.utc(2026, 1, 1 + d, 1, 30).millisecondsSinceEpoch,
            tzOffsetMin: 330, listenedMs: 190000, coveredMs: 190000, durationMs: 200000, endedBy: 'end', appSession: 'tz$d'),
      ];
      final st = _profile(s).tracks[t.stableId]!;
      expect(st.hours[7], 6);
      expect(st.hours[1], 0);
    });
  });
}
