import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:retrowheel/assistant/voice_commands.dart';
import 'package:retrowheel/assistant/voice_router.dart';
import 'package:retrowheel/audio/dsp.dart';
import 'package:retrowheel/audiobooks/book_store.dart';
import 'package:retrowheel/core/capabilities.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/devices/device_api.dart';
import 'package:retrowheel/devices/device_view.dart';
import 'package:retrowheel/library/track.dart';
import 'package:retrowheel/player/system_media.dart';
import 'package:retrowheel/ui/pages/menu_page.dart';

import 'support/harness.dart';
import 'ui_music_test.dart' show pumpApp, go, settle;

/// Minimal paired-device directory for routing tests.
class FakeDevices extends DeviceApi {
  FakeDevices({this.online = true});
  bool online;
  final sent = <String>[];
  @override
  List<DeviceRow> get rows => [
        DeviceRow(id: 'tv1', name: 'Living Room TV', type: 'tv', online: online, connection: 'hub', sources: ''),
      ];
  @override
  Future<String> sendCommand(String deviceId, String type, {Map<String, Object?> args = const {}, int? queueVersion}) async {
    sent.add('$deviceId:$type');
    return 'Done on Living Room TV';
  }

  @override
  Future<String> playOn(String deviceId, List<Track> tracks, int start) async {
    sent.add('$deviceId:play_queue:${tracks.length}');
    return 'Done on Living Room TV';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Track t(String title, {String artist = 'X', String album = 'Y', String genre = ''}) =>
    Track(uri: '/v/$title.mp3', title: title, artist: artist, album: album, genre: genre, kind: MediaKind.audio);

void main() {
  late Harness h;
  late VoiceResolver res;
  late VoiceRouter router;

  setUp(() async {
    h = await makeHarness(tracks: [
      ...sampleTracks(),
      t('Night', artist: 'Lone', album: 'Singles'),
      t('Café du Soir', artist: 'Élise', album: 'Paris'),
      t('夜の歌', artist: '歌手', album: 'アルバム'),
      t('أغنية', artist: 'فنان', album: 'ألبوم'),
      Track(uri: '/b/Road1.mp3', title: 'Part 1', artist: 'A. Author', album: 'The Long Road', genre: 'Audiobook', trackNo: 1, durationMs: 600000, kind: MediaKind.audio),
    ]);
    final lib = h.services.library;
    h.services.playlists.create('Evening Picks', tracks: lib.songs.take(2).toList());
    res = VoiceResolver(library: lib, playlists: h.services.playlists, books: h.services.get<BookStore>());
    router = h.services.get<VoiceRouter>();
  });

  group('resolver: tested phrases', () {
    test('albums, artists, playlists, audiobooks, songs', () {
      expect(res.resolve('play the album Night').kind, VoiceKind.album);
      expect(res.resolve('play the album Night').label, 'Night');
      final nova = res.resolve('play Nova on RetroWheel');
      expect((nova.kind, nova.label), (VoiceKind.artist, 'Nova'));
      expect(res.resolve('play my playlist evening picks').kind, VoiceKind.playlist);
      final book = res.resolve('play the audiobook the long road on retrowheel');
      expect((book.kind, book.label), (VoiceKind.audiobook, 'The Long Road'));
      expect(res.resolve('play coastline').kind, VoiceKind.song);
    });

    test('ambiguous names: album beats song, and the user is told', () {
      final r = res.resolve('play night');
      expect(r.kind, VoiceKind.album, reason: 'album "Night" and song "Night": album first');
      expect(r.note, contains('1 other match'));
      expect(r.message, contains('other match'));
      expect(res.resolve('play night', focus: 'title').kind, VoiceKind.song, reason: 'assistant focus hint wins');
      expect(res.resolve('night', focus: 'artist').kind, VoiceKind.notFound);
    });

    test('accents and other writing systems', () {
      expect(res.resolve('play cafe du soir').label, 'Café du Soir');
      expect(res.resolve('夜の歌').label, '夜の歌');
      expect(res.resolve('play أغنية').label, 'أغنية');
    });

    test('resume, shuffle and not found', () {
      expect(res.resolve('').kind, VoiceKind.resume);
      expect(res.resolve('play music').kind, VoiceKind.shuffleAll);
      final nf = res.resolve('play the album Nonexistent Thing');
      expect(nf.kind, VoiceKind.notFound);
      expect(nf.message, contains('Couldn\'t find'));
    });

    test('Android focus extras map to categories', () {
      expect(SystemMedia.focusOf({'android.intent.extra.focus': 'vnd.android.cursor.item/album'}), 'album');
      expect(SystemMedia.focusOf({'android.intent.extra.focus': 'vnd.android.cursor.item/artist'}), 'artist');
      expect(SystemMedia.focusOf({'android.intent.extra.focus': 'vnd.android.cursor.item/audio'}), 'title');
      expect(SystemMedia.focusOf(null), isNull);
    });
  });

  group('router (mocked system assistant)', () {
    test('same device: search plays through the normal queue; books resume', () async {
      final r = await router.search('play the album Night');
      expect(r.ok, isTrue);
      expect(h.services.playback.current!.album, 'Night');
      expect(h.engine.isPlaying, isTrue);
      await router.pause();
      expect(h.engine.isPlaying, isFalse);
      final b = await router.search('play audiobook the long road');
      expect(b.ok, isTrue);
      expect(h.services.playback.current!.album, 'The Long Road');
      expect(router.lastResult, contains('audiobook'));
    });

    test('unavailable title changes nothing and reports why', () async {
      await h.services.playback.playQueue(h.services.library.songs, 1);
      final before = h.services.playback.current;
      final r = await router.search('play zzzz unknown');
      expect(r.ok, isFalse);
      expect(h.services.playback.current, before);
    });

    test('paired receiver: commands go to it; offline receiver is not silently replaced', () async {
      final fake = FakeDevices();
      router.devices = fake;
      router.setDestination('tv1');
      expect(router.destinationName, 'Living Room TV');
      expect((await router.search('play the album Night')).ok, isTrue);
      expect(fake.sent.last, startsWith('tv1:play_queue:'));
      await router.pause();
      expect(fake.sent.last, 'tv1:pause');
      expect(h.services.playback.hasMedia, isFalse, reason: 'nothing played on this device');
      fake.online = false;
      final off = await router.next();
      expect(off.ok, isFalse);
      expect(off.message, contains('offline'));
      expect(fake.sent.last, 'tv1:pause', reason: 'no command sent to an offline receiver');
      router.setDestination(null);
    });

    testWidgets('voice and wheel at the same time keep one consistent state', (tester) async {
      final app = await pumpApp(tester);
      final v = app.services.get<VoiceRouter>();
      await app.services.playback.playQueue(app.services.library.songs, 0);
      final f1 = v.next();
      app.nav.rotate(1);
      app.nav.center();
      final f2 = v.next();
      await Future.wait([f1, f2]);
      await tester.pump();
      expect(app.services.playback.index, inInclusiveRange(0, app.services.playback.queue.length - 1));
      expect(app.services.playback.error, isNull);
      await settle(tester);
    });
  });

  test('no microphone: no permission, no usage text, no speech plugins', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, isNot(contains('RECORD_AUDIO')));
    expect(manifest, contains('android.media.action.MEDIA_PLAY_FROM_SEARCH'), reason: 'assistant can start playback when the app is not playing');
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, isNot(contains('NSMicrophoneUsageDescription')));
    expect(plist, isNot(contains('NSSpeechRecognitionUsageDescription')));
    final pub = File('pubspec.yaml').readAsStringSync();
    for (final p in ['speech_to_text', 'record:', 'flutter_sound', 'porcupine', 'vosk']) {
      expect(pub, isNot(contains(p)));
    }
  });

  group('capabilities', () {
    test('web hides unsupported features; desktop shows them; hub offline is temporary', () {
      final web = CapabilityModel(platform: 'web', dsp: DspCaps.forPlatform('web'))..commit();
      expect(web.has(Feature.musicPresets), isFalse);
      expect(web.has(Feature.transferReceive), isFalse);
      expect(web.has(Feature.linkPlay), isFalse);
      final lin = CapabilityModel(platform: 'linux', dsp: DspCaps.forPlatform('linux'))..commit();
      expect(lin.has(Feature.musicPresets), isTrue);
      expect(lin.has(Feature.assistantTransport), isFalse, reason: 'no assistant on desktop: hidden');
      lin.update(hubOffline: true);
      expect(lin.has(Feature.linkPlay), isTrue, reason: 'not committed yet: no change mid-interaction');
      lin.commit();
      final c = lin.of(Feature.linkPlay);
      expect(c.state, CapState.temporarilyUnavailable);
      expect(c.shown, isTrue, reason: 'temporary problems stay visible with a fix');
      expect(c.recovery, isNotNull);
      expect(CapabilityModel(platform: 'android', dsp: DspCaps.forPlatform('android')).compute()[Feature.spatialEffects]!.shown, isFalse);
    });

    testWidgets('menus keep focus when items appear; Device Capabilities page is reachable', (tester) async {
      final app = await pumpApp(tester);
      final root = app.nav.top as MenuPage;
      final i = root.entries.indexWhere((e) => e.label == 'Music Presets');
      app.nav.rotate(i - root.selected);
      await tester.pump();
      await app.services.playback.playQueue(app.services.library.songs, 0); // adds Now Playing + Up Next
      app.nav.popToRoot();
      await tester.pump();
      expect(root.entries[root.selected].label, 'Music Presets', reason: 'highlight stays on the same item');
      await go(tester, app, 'Settings');
      await go(tester, app, 'Device Capabilities');
      expect((app.nav.top as MenuPage).entries.map((e) => e.label), contains('Music Presets (EQ)'));
      await settle(tester);
    });
  });
}
