import 'dart:convert';
import 'package:material_ui/material_ui.dart' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/library/library_controller.dart';
import 'package:retrowheel/library/track.dart';
import 'package:retrowheel/player/media_engine.dart';
import 'package:retrowheel/player/playback_controller.dart';
import 'package:retrowheel/theme/theme_controller.dart';
import 'package:retrowheel/theme/wheel_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_engine.dart';
import 'support/harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LibraryController', () {
    test('derives sorted views', () async {
      final h = await makeHarness(tracks: sampleTracks());
      final lib = h.services.library;
      expect(lib.songs.map((t) => t.title), ['Amber', 'Blue Hour', 'Coastline', 'Drift']);
      expect(lib.videos.map((t) => t.title), ['Concert', 'Road Trip']);
      expect(lib.artists.keys, ['Kite', 'Nova', 'Unknown Artist']);
      expect(lib.albums['Night']!.map((t) => t.title), ['Amber', 'Blue Hour'], reason: 'sorted by track number');
    });

    test('persists tracks and favorites across restarts', () async {
      final h = await makeHarness(tracks: sampleTracks());
      h.services.library.toggleFavorite(h.services.library.songs.first);
      await Future<void>.delayed(Duration.zero);
      final prefs = await SharedPreferences.getInstance();
      final again = LibraryController(prefs);
      expect(again.count, 6);
      expect(again.favorites.single.title, 'Amber');
    });

    test('survives a corrupt store', () async {
      SharedPreferences.setMockInitialValues({'library.tracks.v1': '{not json'});
      final lib = LibraryController(await SharedPreferences.getInstance());
      expect(lib.count, 0);
    });

    test('re-adding keeps original added date and dedupes', () async {
      final h = await makeHarness(tracks: sampleTracks());
      final lib = h.services.library;
      final before = lib.songs.first.addedAt;
      lib.addTracks([Track(uri: lib.songs.first.uri, title: 'Amber (Remaster)', kind: MediaKind.audio, addedAt: 1)]);
      expect(lib.count, 6);
      expect(lib.songs.first.addedAt, before);
      expect(lib.songs.first.title, 'Amber (Remaster)');
    });

    test('blob tracks are not written to disk', () async {
      final h = await makeHarness();
      h.services.library.addTracks([Track(uri: 'blob:1', title: 'x', kind: MediaKind.audio)]);
      await Future<void>.delayed(Duration.zero);
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('library.tracks.v1')!), isEmpty);
    });

    test('clear empties everything', () async {
      final h = await makeHarness(tracks: sampleTracks());
      h.services.library.clear();
      expect(h.services.library.count, 0);
      expect(h.services.library.artists, isEmpty);
    });
  });

  group('PlaybackController', () {
    late FakeEngine e;
    late PlaybackController pb;
    final songs = sampleTracks().where((t) => !t.isVideo).toList();

    setUp(() {
      e = FakeEngine();
      pb = PlaybackController(engineFactory: () => e);
    });

    test('plays a queue from an index', () async {
      await pb.playQueue(songs, 2);
      expect(pb.current!.title, songs[2].title);
      expect(pb.playing, isTrue);
      expect(e.ids, songs.map((t) => t.uri).toList());
    });

    test('next/previous follow engine and stop at ends without repeat', () async {
      await pb.playQueue(songs, 0);
      await pb.next();
      expect(pb.index, 1);
      await pb.previous();
      expect(pb.index, 0);
      await pb.previous(); // at start -> restart track
      expect(e.calls.last, 'seek');
      await pb.jumpTo(songs.length - 1);
      final n = e.calls.where((c) => c == 'next').length;
      await pb.next();
      expect(e.calls.where((c) => c == 'next').length, n, reason: 'no wrap when repeat off');
    });

    test('previous restarts when past 3 seconds', () async {
      await pb.playQueue(songs, 1);
      e.emitPosition(const Duration(seconds: 10));
      await pb.previous();
      expect(pb.index, 1);
      expect(e.lastSeek, Duration.zero);
    });

    test('repeat cycles off → all → one and maps to engine', () async {
      await pb.playQueue(songs, 0);
      await pb.cycleRepeat();
      expect(pb.repeat, LoopMode.all);
      expect(e.loop, EngineLoop.all);
      await pb.cycleRepeat();
      expect(e.loop, EngineLoop.one);
      await pb.cycleRepeat();
      expect(e.loop, EngineLoop.none);
    });

    test('mirrors engine reordering on shuffle', () async {
      await pb.playQueue(songs, 2);
      final cur = pb.current;
      await pb.toggleShuffle();
      expect(pb.shuffle, isTrue);
      expect(pb.current, cur, reason: 'current track unchanged by shuffle');
      expect(pb.queue.toSet(), songs.toSet());
    });

    test('shuffle play randomises but keeps all tracks', () async {
      await pb.playQueue(songs, 0, shuffle: true);
      expect(pb.queue.toSet(), songs.toSet());
      expect(pb.index, 0);
    });

    test('seek clamps to [0, duration]', () async {
      await pb.playQueue(songs, 0);
      e.emitDuration(const Duration(minutes: 3));
      await pb.seek(const Duration(minutes: 9));
      expect(e.lastSeek, const Duration(minutes: 3));
      await pb.seek(const Duration(seconds: -5));
      expect(e.lastSeek, Duration.zero);
    });

    test('volume clamps', () async {
      await pb.playQueue(songs, 0);
      await pb.setVolume(140);
      expect(pb.volume, 100);
      await pb.setVolume(-3);
      expect(pb.volume, 0);
    });

    test('errors surface and clear on track change', () async {
      await pb.playQueue(songs, 0);
      e.emitError('decode failed');
      expect(pb.error, isNotNull);
      await pb.next();
      expect(pb.error, isNull);
    });

    test('audio-device errors do not mark a file unplayable', () async {
      await pb.playQueue(songs, 0);
      e.emitError('Could not open/initialize audio device -> no sound.');
      expect(pb.error, isNull);
    });

    test('recoverable engine errors clear once playback advances', () async {
      await pb.playQueue(songs, 0);
      e.emitError('Could not open codec.');
      expect(pb.error, isNotNull);
      e.emitPosition(const Duration(milliseconds: 600));
      expect(pb.error, isNotNull);
      e.emitPosition(const Duration(milliseconds: 1500));
      expect(pb.error, isNull);
    });

    test('stop clears the queue', () async {
      await pb.playQueue(songs, 0);
      await pb.stop();
      expect(pb.hasMedia, isFalse);
    });

    test('controls are no-ops with nothing loaded', () async {
      await pb.playPause();
      await pb.next();
      await pb.previous();
      await pb.seek(const Duration(seconds: 1));
      await pb.playQueue(const [], 0);
      expect(e.calls, isEmpty);
    });
  });

  group('ThemeController', () {
    test('persists theme and prefs', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ThemeController(prefs);
      c.apply(WheelPresets.byId('neon'));
      c.setColor(ThemeSlot.wheel, const Color(0xFF00FF00));
      c.setClicker(false);
      final again = ThemeController(prefs);
      expect(again.theme.id, 'custom');
      expect(again.theme.wheel, const Color(0xFF00FF00));
      expect(again.theme.body, WheelPresets.byId('neon').body);
      expect(again.clicker, isFalse);
    });
  });
}
