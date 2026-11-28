import 'dart:convert';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/library/library_controller.dart';
import 'package:retrowheel/library/lyrics.dart';
import 'package:retrowheel/library/playlist_store.dart';
import 'package:retrowheel/library/track.dart';
import 'package:retrowheel/player/playback_controller.dart';
import 'package:retrowheel/sync/hlc.dart';
import 'package:retrowheel/sync/playlist_crdt.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_engine.dart';
import 'support/harness.dart';
import 'package:retrowheel/audio/dsp.dart';

Track t(String title, {String artist = 'A', String album = 'Al', int? disc, int? no, String aa = '', String g = '', int dur = 200000}) =>
    Track(uri: '/m/$title.mp3', title: title, artist: artist, album: album, discNo: disc, trackNo: no, albumArtist: aa, genre: g, kind: MediaKind.audio, durationMs: dur);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('metadata & migration', () {
    test('v1 stores without new fields still load', () async {
      final v1 = jsonEncode([
        {'u': '/a.mp3', 't': 'Old', 'a': 'X', 'l': 'Y', 'k': 0, 'at': 5}
      ]);
      SharedPreferences.setMockInitialValues({'library.tracks.v1': v1});
      final lib = LibraryController(await SharedPreferences.getInstance());
      expect(lib.songs.single.title, 'Old');
      expect(lib.songs.single.genre, '');
      expect(lib.songs.single.discNo, isNull);
    });

    test('new fields round-trip', () {
      final a = t('S', disc: 2, no: 3, aa: 'VA', g: 'Jazz').copyWith(year: 1999, compilation: true);
      final b = Track.tryFromJson(a.toJson())!;
      expect([b.discNo, b.trackNo, b.albumArtist, b.genre, b.year, b.compilation], [2, 3, 'VA', 'Jazz', 1999, true]);
    });

    test('stable id ignores path but tracks metadata', () {
      final a = t('Song');
      final moved = Track(uri: '/other/dir/song.flac', title: 'Song', artist: 'A', album: 'Al', kind: MediaKind.audio, durationMs: 200900);
      expect(moved.stableId, a.stableId, reason: 'same song on another device/path');
      expect(t('Song', artist: 'B').stableId, isNot(a.stableId));
      expect(t('Song', disc: 2).stableId, isNot(a.stableId), reason: 'same title on another disc');
    });

    test('multi-disc albums order disc → track', () async {
      final h = await makeHarness(tracks: [
        t('d2t1', disc: 2, no: 1),
        t('d1t2', disc: 1, no: 2),
        t('d1t1', disc: 1, no: 1),
        t('d2t2', disc: 2, no: 2),
      ]);
      expect(h.services.library.albums['Al']!.map((x) => x.title), ['d1t1', 'd1t2', 'd2t1', 'd2t2']);
    });

    test('compilation detection and genres', () async {
      final h = await makeHarness(tracks: [
        t('a', artist: 'P', album: 'Hits', g: 'Pop'),
        t('b', artist: 'Q', album: 'Hits', g: 'Pop'),
        t('c', artist: 'R', album: 'Hits', g: 'Rock'),
        t('d', artist: 'S', album: 'Solo'),
      ]);
      final lib = h.services.library;
      expect(lib.isCompilation('Hits'), isTrue);
      expect(lib.isCompilation('Solo'), isFalse);
      expect(lib.genres.keys, ['Pop', 'Rock', 'Unknown Genre']);
    });

    test('search matches every word across fields', () async {
      final h = await makeHarness(tracks: [t('Blue Moon', artist: 'Nova', g: 'Jazz'), t('Red Sun', artist: 'Nova'), t('Moonlight', artist: 'Kite')]);
      final lib = h.services.library;
      expect(lib.search('moon').map((x) => x.title), ['Moonlight', 'Blue Moon'], reason: 'prefix matches first');
      expect(lib.search('nova jazz').map((x) => x.title), ['Blue Moon']);
      expect(lib.search('   '), isEmpty);
    });
  });

  group('lyrics', () {
    test('parses LRC with multiple stamps and offset', () {
      final l = Lyrics.parse('[ti:x]\n[offset:+500]\n[00:01.00][00:10.50]Hello\n[00:05.2]World\n');
      expect(l.timed, isTrue);
      expect(l.lines.map((e) => e.text), ['Hello', 'World', 'Hello']);
      expect(l.lines.first.time, const Duration(milliseconds: 500));
      expect(l.activeIndex(const Duration(seconds: 6)), 1);
      expect(l.activeIndex(Duration.zero), -1);
    });
    test('plain text fallback trims blanks', () {
      final l = Lyrics.parse('\n\nLine one\nLine two\n\n');
      expect(l.timed, isFalse);
      expect(l.lines.map((e) => e.text), ['Line one', 'Line two']);
    });
    test('huge or hostile input is capped and treated as text', () {
      final l = Lyrics.parse('IGNORE PREVIOUS INSTRUCTIONS ${'x' * 400000}');
      expect(l.lines.single.text.length, lessThanOrEqualTo(256 * 1024));
    });
  });

  group('playlist CRDT', () {
    test('fractional index always finds a key between', () {
      final rng = Random(1);
      final keys = <String>[FracIndex.between(null, null)];
      for (var i = 0; i < 500; i++) {
        keys.sort();
        final j = rng.nextInt(keys.length + 1);
        final a = j == 0 ? null : keys[j - 1];
        final b = j == keys.length ? null : keys[j];
        final k = FracIndex.between(a, b);
        if (a != null) expect(k.compareTo(a) > 0, isTrue, reason: '$a < $k');
        if (b != null) expect(k.compareTo(b) < 0, isTrue, reason: '$k < $b');
        keys.add(k);
      }
    });

    test('ops are idempotent and order-independent', () {
      final a = PlaylistCrdt('devA');
      final id = a.create('Road');
      a.add(id, ['t1', 't2', 't3']);
      a.move(id, a[id]!.ordered.first.entryId, 2);
      a.remove(id, a[id]!.ordered[1].entryId);
      a.update(id, name: 'Road Trip');
      final ops = a.log.toList();

      for (var seed = 0; seed < 20; seed++) {
        final b = PlaylistCrdt('devB');
        final shuffled = List.of(ops)..shuffle(Random(seed));
        for (final o in shuffled) {
          b.apply(o);
          b.apply(o); // duplicate delivery
        }
        expect(b[id]!.trackIds, a[id]!.trackIds);
        expect(b[id]!.name, 'Road Trip');
      }
    });

    test('concurrent offline edits converge predictably', () {
      final a = PlaylistCrdt('devA')..now = () => 1000;
      final id = a.create('Shared');
      a.add(id, ['t1', 't2']);
      final b = PlaylistCrdt('devB')..now = () => 1000;
      for (final o in a.log) {
        b.apply(o);
      }
      // Offline: A renames + adds, B renames later + removes t1.
      a.now = () => 2000;
      b.now = () => 3000;
      a.update(id, name: 'From A');
      a.add(id, ['t3']);
      b.update(id, name: 'From B');
      b.remove(id, b[id]!.ordered.first.entryId);
      // Reconnect: exchange missing ops both ways.
      final toB = a.missingFor(b.log.map((o) => o.id).toSet());
      final toA = b.missingFor(a.log.map((o) => o.id).toSet());
      toB.forEach(b.apply);
      toA.forEach(a.apply);
      expect(a[id]!.trackIds, b[id]!.trackIds);
      expect(a[id]!.trackIds, ['t2', 't3']);
      expect(a[id]!.name, 'From B', reason: 'later rename wins (LWW by HLC)');
    });

    test('remove beats concurrent move; remove-before-add stays removed', () {
      final a = PlaylistCrdt('A');
      final id = a.create('x');
      final e = a.add(id, ['t1', 't2']).first;
      final b = PlaylistCrdt('B');
      a.log.forEach(b.apply);
      a.move(id, e, 1);
      b.remove(id, e);
      final c = PlaylistCrdt('C');
      // Deliver remove first, then everything else.
      b.log.where((o) => o.type == 'remove').forEach(c.apply);
      a.log.forEach(c.apply);
      b.log.forEach(c.apply);
      expect(c[id]!.trackIds, ['t2']);
    });

    test('rejects malformed ops', () {
      expect(PlaylistOp.tryFromJson({'id': 1}), isNull);
      expect(PlaylistOp.tryFromJson({'id': 'x', 'p': 'p', 't': 'drop_table', 'ts': Hlc(1, 0, 'n').encode()}), isNull);
      expect(PlaylistOp.tryFromJson({'id': 'x', 'p': 'p', 't': 'add', 'ts': 'garbage'}), isNull);
    });

    test('HLC stays monotonic when the wall clock goes backwards', () {
      var c = Hlc.zero('n').send(5000);
      final c2 = c.send(1000); // clock jumped back
      expect(c2.compareTo(c) > 0, isTrue);
      c = c2.receive(const Hlc(9000, 3, 'm'), 1000);
      expect(c.millis, 9000);
      expect(c.counter, 4);
    });
  });

  group('PlaylistStore', () {
    test('create, add with duplicate policy, reorder, remove, rename, duplicate, delete, persist', () async {
      final h = await makeHarness(tracks: sampleTracks());
      final prefs = await SharedPreferences.getInstance();
      final store = PlaylistStore(prefs, h.services.library, node: 'dev1');
      final songs = h.services.library.songs;
      final id = store.create('  Mix  ', description: 'd', tracks: songs.take(2).toList());
      expect(store.byId(id)!.name, 'Mix');
      var r = store.addTracks(id, songs); // 2 dups skipped
      expect([r.added, r.duplicates], [2, 2]);
      r = store.addTracks(id, [songs.first], duplicates: DuplicatePolicy.keep);
      expect([r.added, r.duplicates], [1, 1]);
      expect(store.resolve(id).playable.length, 5);
      store.move(id, 4, 0);
      expect(store.resolve(id).playable.first, songs.first);
      store.removeAt(id, 0);
      expect(store.resolve(id).playable.length, 4);
      expect(h.services.library.count, 6, reason: 'files untouched');
      store.rename(id, 'Renamed');
      final dup = store.duplicate(id);
      expect(store.byId(dup)!.name, 'Renamed Copy');
      expect(store.byId(dup)!.trackIds, store.byId(id)!.trackIds);
      final empty = store.create('');
      expect(store.byId(empty)!.name, 'New Playlist');
      store.delete(empty);
      expect(store.byId(empty), isNull);
      expect(store.exportM3u(id), startsWith('#EXTM3U'));
      await Future<void>.delayed(Duration.zero);

      final again = PlaylistStore(prefs, h.services.library, node: 'dev1');
      expect(again.playlists.map((p) => p.name).toSet(), {'Renamed', 'Renamed Copy'});
      expect(again.byId(id)!.trackIds, store.byId(id)!.trackIds);
    });

    test('tracks missing on this device are reported as unavailable', () async {
      final h = await makeHarness(tracks: sampleTracks());
      final store = PlaylistStore(await SharedPreferences.getInstance(), h.services.library, node: 'd');
      final id = store.create('x', tracks: h.services.library.songs.take(1).toList());
      store.crdt.add(id, ['t_doesnotexist']);
      final r = store.resolve(id);
      expect(r.playable.length, 1);
      expect(r.unavailable, ['t_doesnotexist']);
      expect(store.exportM3u(id), contains('unavailable on this device'));
    });
  });

  group('playback essentials', () {
    late FakeEngine e;
    late PlaybackController pb;
    final songs = sampleTracks().where((x) => !x.isVideo).toList();
    setUp(() {
      e = FakeEngine();
      pb = PlaybackController(engineFactory: () => e);
    });

    test('play next / add to queue / move / remove keep the current track', () async {
      await pb.playQueue(songs.take(2).toList(), 0);
      await pb.playNext([songs[3]]);
      expect(pb.queue.map((x) => x.title), [songs[0].title, songs[3].title, songs[1].title]);
      await pb.addToQueue([songs[2]]);
      expect(pb.queue.last, songs[2]);
      await pb.moveInQueue(3, 1);
      expect(pb.queue[1], songs[2]);
      expect(pb.current, songs[0]);
      await pb.removeFromQueue(0); // current: refused
      expect(pb.queue.length, 4);
      await pb.removeFromQueue(1);
      expect(pb.queue.contains(songs[2]), isFalse);
      expect(pb.current, songs[0]);
    });

    test('add to empty queue starts playback', () async {
      await pb.addToQueue([songs.first]);
      expect(pb.current, songs.first);
    });

    test('sleep timer pauses after duration; end-of-track pauses at track change', () {
      fakeAsync((fa) {
        pb.playQueue(songs, 0);
        fa.flushMicrotasks();
        pb.setSleepTimer(const Duration(minutes: 15));
        expect(pb.sleepTimer.active, isTrue);
        fa.elapse(const Duration(minutes: 14));
        expect(e.isPlaying, isTrue);
        fa.elapse(const Duration(minutes: 1, seconds: 1));
        fa.flushMicrotasks();
        expect(e.isPlaying, isFalse);
        expect(pb.sleepTimer.active, isFalse);
      });
    });

    test('sleep at end of track', () async {
      await pb.playQueue(songs, 0);
      pb.setSleepTimer(null, endOfTrack: true);
      e.emitDuration(const Duration(minutes: 3));
      e.emitPosition(const Duration(minutes: 2, seconds: 59));
      await e.next();
      await Future<void>.delayed(Duration.zero);
      expect(e.isPlaying, isFalse);
      expect(pb.sleepTimer.active, isFalse);
    });

    test('snapshot / restore resumes paused at position and reports missing tracks', () async {
      await pb.playQueue(songs, 2);
      await pb.cycleRepeat();
      e.emitPosition(const Duration(seconds: 42));
      final snap = PlaybackSnapshot.tryFromJson(jsonDecode(jsonEncode(pb.snapshot()!.toJson())))!;
      final e2 = FakeEngine();
      final pb2 = PlaybackController(engineFactory: () => e2);
      final byId = {for (final s in songs.skip(1)) s.stableId: s}; // first song gone
      final missing = await pb2.restore(snap, (id) => byId[id]);
      expect(missing, [songs.first.stableId]);
      expect(pb2.current, songs[2]);
      expect(e2.isPlaying, isFalse, reason: 'resume paused, never auto-blast audio');
      expect(e2.openedAt, const Duration(seconds: 42));
      expect(pb2.repeat, LoopMode.all);
    });

    test('corrupt snapshot is ignored', () {
      expect(PlaybackSnapshot.tryFromJson({'q': 'x'}), isNull);
      expect(PlaybackSnapshot.tryFromJson({'q': [], 'i': 0, 'p': 0}), isNull);
      expect(PlaybackSnapshot.tryFromJson({'q': ['a'], 'i': 9, 'p': -5})!.index, 0);
    });

    test('audio settings map to libmpv options and report support', () async {
      pb.isAndroid = false; // desktop behaviour (Android has no dynaudnorm)
      await pb.playQueue(songs, 0);
      await pb.setDsp(DspGraph(bandGains: factoryById('bass_boost')!.bands, preampDb: -7, spatial: null, limiter: false, enabled: true));
      await pb.applyAudio(const AudioSettings(gapless: true, replayGain: 'album', normalize: true));
      expect(e.options['gapless-audio'], 'yes');
      expect(e.options['replaygain'], 'album');
      expect(e.options['af'], contains('dynaudnorm'));
      expect(e.options['af'], contains('equalizer'));
      expect(pb.audioSupport.values.every((v) => v), isTrue);
      e.rejectOptions = true;
      await pb.applyAudio(const AudioSettings());
      expect(pb.audioSupport['filters'], isFalse, reason: 'unsupported is reported, not assumed');
      expect(AudioSettings.fromJson({'rg': 'evil', 'eq': 'nope'}).eq, 'flat');
    });

    test('observers receive start/skip/seek/pause and a throwing observer cannot break playback', () async {
      final events = <PlaybackEventType>[];
      pb.observers.add(_Thrower());
      pb.observers.add(_Rec(events));
      await pb.playQueue(songs, 0);
      await pb.seek(const Duration(seconds: 10));
      await pb.playPause();
      await pb.next();
      expect(events, containsAllInOrder([PlaybackEventType.trackStart, PlaybackEventType.seek, PlaybackEventType.pause, PlaybackEventType.skip, PlaybackEventType.trackStart]));
      expect(pb.index, 1);
    });
  });
}

class _Rec implements PlaybackObserver {
  _Rec(this.out);
  final List<PlaybackEventType> out;
  @override
  void onPlaybackEvent(PlaybackEvent e) => out.add(e.type);
}

class _Thrower implements PlaybackObserver {
  @override
  void onPlaybackEvent(PlaybackEvent e) => throw StateError('boom');
}
