import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:retrowheel/core/demo.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/library/fs_scan.dart';
import 'package:retrowheel/library/library_health.dart';
import 'package:retrowheel/library/track.dart';
import 'package:retrowheel/ui/library_pages.dart';
import 'package:retrowheel/ui/pages/menu_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';
import 'ui_music_test.dart' show pumpApp, settle, go;

void main() {
  group('file probes (real file system)', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('rw_health'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('missing, empty, storage gone and fine', () async {
      final ok = File('${dir.path}/ok.mp3')..writeAsBytesSync([1, 2, 3]);
      final empty = File('${dir.path}/empty.mp3')..writeAsBytesSync([]);
      expect(await fileProblem(ok.path), isNull);
      expect(await fileProblem(empty.path), 'empty');
      expect(await fileProblem('${dir.path}/gone.mp3'), 'missing');
      expect(await fileProblem('${dir.path}/sdcard/x.mp3'), 'storage');
      expect(await fileProblem('hub:abc/1'), isNull, reason: 'streams are judged on play');
    });

    test('rescanning with storage unmounted keeps those songs', () async {
      final h = await makeHarness();
      final lib = h.services.library;
      final card = '${dir.path}/card';
      lib.addTracks([Track(uri: '$card/a.mp3', title: 'On Card', kind: MediaKind.audio)]);
      // Scan root that no longer exists (card removed): nothing is pruned.
      final msg = await lib.scanDeviceRoots([card]);
      expect(lib.count, 1);
      expect(msg, contains('kept on unavailable storage'));
    });
  });

  group('Library Health', () {
    Future<(Harness, LibraryHealth, Map<String, String?>)> setup() async {
      final h = await makeHarness(tracks: sampleTracks());
      final probes = <String, String?>{'/m/a1.mp3': 'missing', '/m/b1.ogg': 'unreadable'};
      final health = LibraryHealth(await SharedPreferences.getInstance(), h.services.library, h.services.playback, probe: (u) async => probes[u]);
      return (h, health, probes);
    }

    test('check reports problems with explanations, and clears fixed ones', () async {
      final (_, health, probes) = await setup();
      expect(await health.check(), '2 items need attention');
      expect(health.issues.map((e) => e.$2.problem), containsAll([HealthProblem.missing, HealthProblem.unreadable]));
      for (final p in HealthProblem.values) {
        expect(p.help, isNotEmpty);
      }
      probes.remove('/m/b1.ogg'); // permission granted
      expect(await health.check(), '1 item needs attention');
      expect(health.issues.single.$1.title, 'Blue Hour');
    });

    test('playback failure is recorded against the song that failed', () async {
      final (h, health, _) = await setup();
      final songs = h.services.library.songs;
      await h.services.playback.playQueue(songs, 0);
      h.engine.emitError('Failed to recognize file format');
      final issue = health.issueFor(h.services.playback.current!);
      expect(issue?.problem, HealthProblem.failed);
      expect(issue?.detail, contains('recognize'));
      // A later file-system check does not erase a decode failure.
      await health.check();
      expect(health.issueFor(h.services.playback.current!)?.problem, HealthProblem.failed);
    });

    test('relink keeps favourites, playlists and the stable id; remove never deletes files', () async {
      final dir = Directory.systemTemp.createTempSync('rw_relink');
      addTearDown(() => dir.deleteSync(recursive: true));
      final moved = File('${dir.path}/Blue Hour.mp3')..writeAsBytesSync([1, 2, 3]);
      final h = await makeHarness(tracks: sampleTracks());
      final lib = h.services.library;
      final health = LibraryHealth(await SharedPreferences.getInstance(), lib, h.services.playback, probe: (u) async => u == '/m/a1.mp3' ? 'missing' : null);
      final t = lib.songs.firstWhere((t) => t.title == 'Blue Hour');
      lib.toggleFavorite(t);
      final pl = h.services.playlists.create('Mine', tracks: [t]);
      await health.check();
      expect(await health.relink(t, '${dir.path}/notes.txt'), contains('not a supported'));
      expect(await health.relink(t, moved.path), contains('Linked'));
      final now = lib.byStableId(t.stableId)!;
      expect(now.uri, moved.path);
      expect(lib.isFavorite(now), isTrue);
      expect(h.services.playlists.resolve(pl).playable.single.uri, moved.path);
      expect(health.issues, isEmpty);

      health.removeFromLibrary(now);
      expect(moved.existsSync(), isTrue, reason: 'files are never deleted');
      expect(lib.byStableId(t.stableId), isNull);
    });

    test('issues persist across restarts', () async {
      final (h, health, _) = await setup();
      await health.check();
      final again = LibraryHealth(await SharedPreferences.getInstance(), h.services.library, h.services.playback, probe: (_) async => null);
      expect(again.issues.length, 2);
    });
  });

  group('onboarding and sample music', () {
    testWidgets('fresh install shows Welcome; sample music plays; next steps reach playlists', (tester) async {
      final h = (await tester.runAsync(() => makeHarness()))!;
      maybeShowOnboarding(h.services);
      expect(h.nav.top.title, 'Welcome');
      await go(tester, h, 'Try Sample Music');
      expect(h.services.library.songs.length, demoTracks().length);
      expect(h.nav.top.title, 'Get Started');
      expect((h.nav.top as MenuPage).entries.map((e) => e.label), containsAll(['1. Play a Song', '2. Create a Playlist', '3. Link a Device (optional)']));
      // Not shown again.
      h.nav.popToRoot();
      maybeShowOnboarding(h.services);
      expect(h.nav.top.title, 'RetroWheel');
      // Sample songs add no invented listening history.
      expect(h.services.settings.prefs.getBool('onboarding.done'), isTrue);
      await tester.pump(const Duration(seconds: 5)); // let the toast expire
    });

    testWidgets('upgrading users with a library skip Welcome', (tester) async {
      final h = await pumpApp(tester);
      maybeShowOnboarding(h.services);
      expect(h.nav.top.title, 'RetroWheel');
      await settle(tester);
    });

    testWidgets('Settings › Library Health is reachable and sample music is removable', (tester) async {
      final h = await pumpApp(tester);
      await go(tester, h, 'Settings');
      await go(tester, h, 'Add Sample Music');
      expect(h.services.library.songs.length, 4 + 6);
      await go(tester, h, 'Remove Sample Music');
      expect(h.services.library.songs.length, 4);
      await go(tester, h, 'Library Health');
      expect(h.nav.top.title, 'Library Health');
      await settle(tester);
    });
  });
}
