import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:retrowheel/audio/dsp.dart';
import 'package:retrowheel/brain/credentials_io.dart';
import 'package:retrowheel/core/licenses.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/library/lyrics_service.dart';
import 'package:retrowheel/library/track.dart';
import 'package:retrowheel/nav/nav.dart';
import 'package:retrowheel/player/playback_controller.dart';
import 'package:retrowheel/ui/widgets/click_wheel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_engine.dart';
import 'ui_music_test.dart' show pumpApp, settle;

final song = Track(uri: '/m/q.mp3', title: 'Bohemian Rhapsody', artist: 'Queen', album: 'A Night at the Opera', durationMs: 354000, kind: MediaKind.audio);

void main() {
  group('click wheel taps with pointer jitter (mouse / trackpad)', () {
    testWidgets('center and MENU still work when the pointer moves a few pixels', (tester) async {
      final h = await pumpApp(tester);
      final r = tester.getRect(find.byType(ClickWheel));
      Future<void> jitterTap(Offset at) async {
        final g = await tester.startGesture(at, kind: PointerDeviceKind.mouse);
        await g.moveBy(const Offset(3, 2));
        await g.moveBy(const Offset(3, 2));
        await g.up();
        await tester.pump(const Duration(milliseconds: 300));
      }

      await jitterTap(r.center); // center → Music
      expect(h.nav.top.title, 'Music');
      await jitterTap(Offset(r.center.dx, r.top + 12)); // MENU → back
      expect(h.nav.top.title, 'RetroWheel');
      // A real circular drag still scrolls and does NOT also fire a tap.
      final g = await tester.startGesture(Offset(r.center.dx, r.top + 20));
      for (var i = 1; i <= 15; i++) {
        final a = -1.5708 + i * 0.1;
        await g.moveTo(r.center + Offset(r.width * 0.4 * _cos(a), r.width * 0.4 * _sin(a)));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await g.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(h.nav.top.title, 'RetroWheel', reason: 'drag is not a press');
      await settle(tester);
    });
  });

  group('lyrics', () {
    late LyricsService ls;
    late List<http.Request> calls;
    setUp(() async {
      SharedPreferences.setMockInitialValues({'lyrics.legacy': 'x'});
      calls = [];
      ls = LyricsService(await SharedPreferences.getInstance(), client: MockClient((req) async {
        calls.add(req);
        if (req.url.path == '/api/get') {
          return http.Response(jsonEncode({'trackName': 'Bohemian Rhapsody', 'duration': 355.0, 'instrumental': false, 'syncedLyrics': '[00:00.05] Is this the real life?', 'plainLyrics': 'Is this the real life?'}), 200);
        }
        return http.Response('[]', 200);
      }));
    });

    test('pasted lyrics are linked to the song and override sidecar/embedded', () async {
      expect(await ls.save(song, '[00:01.00] Hello\n[00:02.00] World', source: 'pasted'), contains('timed'));
      final l = (await ls.load(song))!;
      expect(l.timed, isTrue);
      expect(l.source, 'pasted');
      final moved = Track(uri: '/elsewhere/q.flac', title: 'Bohemian Rhapsody', artist: 'Queen', album: 'A Night at the Opera', durationMs: 354900, kind: MediaKind.audio);
      expect((await ls.load(moved))!.lines.first.text, 'Hello', reason: 'linked by stable id, not file path');
      await ls.remove(song);
      expect(ls.hasSaved(song), isFalse);
      expect(await ls.save(song, '   ', source: 'pasted'), 'No lyrics text');
      expect(await ls.save(song, 'x' * 300000, source: 'pasted'), contains('too long'));
    });

    test('online lookup is off by default and sends nothing', () async {
      expect(await ls.fetchOnline(song), contains('off'));
      expect(calls, isEmpty);
    });

    test('online lookup (LRCLIB, mocked) saves synced lyrics with metadata only', () async {
      ls.onlineEnabled = true;
      final m = await ls.fetchOnline(song);
      expect(m, contains('timed'));
      expect(calls.single.url.host, 'lrclib.net');
      expect(calls.single.url.queryParameters, {'track_name': 'Bohemian Rhapsody', 'artist_name': 'Queen', 'album_name': 'A Night at the Opera', 'duration': '354'});
      expect(calls.single.url.toString(), isNot(contains('/m/q.mp3')), reason: 'never sends file paths');
      expect((await ls.load(song))!.source, contains('LRCLIB'));
    });

    test('network failure is reported, not thrown', () async {
      final bad = LyricsService(await SharedPreferences.getInstance(), client: MockClient((_) async => throw Exception('offline')));
      bad.onlineEnabled = true;
      expect(await bad.fetchOnline(song), contains('Could not reach'));
    });
  });

  testWidgets('native component licences (LGPL texts + source offer) are registered', (tester) async {
    registerNativeLicenses();
    final entries = await tester.runAsync(() => LicenseRegistry.licenses.toList());
    final pkgs = entries!.expand((e) => e.packages).toSet();
    expect(pkgs, containsAll(['mpv', 'FFmpeg (Android)', 'FFmpeg (iOS/macOS)', 'RetroWheel demo audio']));
    final text = entries.expand((e) => e.paragraphs).map((p) => p.text).join('\n');
    expect(text, contains('GNU LESSER GENERAL PUBLIC LICENSE'));
    expect(text, contains('Written offer'));
  });

  test('Linux without a keyring: secrets go to an owner-only file instead of crashing', () async {
    final dir = Directory.systemTemp.createTempSync('rw_cred');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = FileCredentialStore('${dir.path}/credentials.json');
    expect(store.secure, isFalse, reason: 'the UI must not call this a keyring');
    await store.write('device.seed', 'abc');
    await store.write('anthropic.apiKey', 'sk-old');
    expect(await store.read('device.seed'), 'abc');
    final mode = (await Process.run('stat', ['-c', '%a', '${dir.path}/credentials.json'])).stdout.toString().trim();
    expect(mode, '600');
    await store.delete('anthropic.apiKey');
    expect(await FileCredentialStore('${dir.path}/credentials.json').read('anthropic.apiKey'), isNull);
    File('${dir.path}/credentials.json').writeAsStringSync('{corrupt');
    expect(await store.read('device.seed'), isNull, reason: 'corrupt file is not fatal');
  }, skip: !Platform.isLinux);

  test('error toasts are plain language (no socket paths or stack traces)', () {
    expect(AppServices.friendlyError(const SocketException('Connection failed', osError: OSError('No such file or directory', 2), address: null)),
        isNot(contains('OS Error')));
    expect(AppServices.friendlyError(Exception('SocketException: Connection failed, address = /run/user/0/bus')), contains('file chooser'));
    expect(AppServices.friendlyError(const FileSystemException('No space left on device')), contains('storage'));
    expect(AppServices.friendlyError(Exception('x' * 400)).length, lessThan(160));
  });

  test('Android filter chain never requests the missing dynaudnorm filter', () async {
    final e = FakeEngine();
    final pb = PlaybackController(engineFactory: () => e)..isAndroid = true;
    await pb.setDsp(DspGraph(bandGains: factoryById('bass_boost')!.bands, preampDb: -7, spatial: null, limiter: false, enabled: true));
    await pb.applyAudio(const AudioSettings(normalize: true));
    expect(e.options['af'], contains('equalizer'));
    expect(e.options['af'], isNot(contains('dynaudnorm')));
    pb.isAndroid = false;
    await pb.applyAudio(const AudioSettings(normalize: true));
    expect(e.options['af'], contains('dynaudnorm'));
  });
}

double _cos(double a) => _series(a, true);
double _sin(double a) => _series(a, false);
double _series(double a, bool cos) {
  var term = cos ? 1.0 : a, sum = term;
  for (var n = 1; n < 12; n++) {
    term *= -a * a / ((2 * n - (cos ? 1 : 0)) * (2 * n + (cos ? 0 : 1)));
    sum += term;
  }
  return sum;
}
