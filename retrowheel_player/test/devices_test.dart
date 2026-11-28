import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as hash;
import 'package:flutter_test/flutter_test.dart';
import 'package:retrowheel/brain/credentials.dart';
import 'package:retrowheel/brain/executor.dart';
import 'package:retrowheel/brain/tools.dart';
import 'package:retrowheel/devices/device_service_io.dart';
import 'package:retrowheel/devices/hub_client.dart';
import 'package:retrowheel/devices/identity.dart';
import 'package:retrowheel/devices/subsonic.dart';
import 'package:retrowheel/insights/insights_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hub_test.dart' show Env, paired;
import 'support/harness.dart';

class World {
  late Env env;
  late Harness h;
  late DeviceService ds;
  late Directory app;

  Future<void> up() async {
    env = Env();
    await env.up();
    h = await makeHarness(tracks: sampleTracks());
    app = await Directory.systemTemp.createTemp('rwapp');
    ds = DeviceService(
      library: h.services.library,
      playback: h.services.playback,
      playlists: h.services.playlists,
      credentials: MemoryCredentialStore(),
      prefs: await SharedPreferences.getInstance(),
      appDir: app.path,
      deviceName: 'Phone',
      onWifi: () async => true,
    );
    await ds.init(startPolling: false);
  }

  Future<void> down() async {
    ds.dispose();
    await env.down();
    await app.delete(recursive: true);
  }

  Future<void> pairPhone() async {
    final code = env.hub.newPairingCode();
    final m = await ds.pair(env.base, code.code);
    expect(m, startsWith('Paired'));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The test binding mocks HttpClient (always 400); these tests use a real
  // hub on 127.0.0.1, so restore real sockets.
  setUpAll(() => HttpOverrides.global = null);
  late World w;
  setUp(() async {
    w = World();
    await w.up();
  });
  tearDown(() => w.down());

  test('pairing merges the hub library; streams resolve to authorized URLs labelled original', () async {
    await w.pairPhone();
    final remote = w.h.services.library.all.where((t) => t.uri.startsWith('hub:')).toList();
    expect(remote.length, 3);
    final t = remote.first;
    final url = w.ds.resolve(t)!;
    expect(url, contains('/stream/'));
    expect(url, isNot(contains(w.env.tmp.path)), reason: 'no absolute paths in URLs');
    expect(w.ds.sourceLabel(t), contains('original file'));
    await w.h.services.playback.playQueue(remote, 0);
    expect(w.h.engine.openedUris.first, url);
    final r = await HttpClient().getUrl(Uri.parse(url)).then((q) => q.close());
    expect(r.statusCode, 200);
    await r.drain<void>();
    expect(w.ds.rows.map((r) => r.name), contains('Test Hub'));
  });

  test('source offline: undownloaded songs are skipped and counted; downloads keep playing', () async {
    await w.pairPhone();
    final remote = w.h.services.library.all.where((t) => t.uri.startsWith('hub:')).toList();
    expect(await w.ds.download([remote.first], pin: true), startsWith('Downloaded 1'));
    await w.env.hub.stop(); // hub goes to sleep
    await w.ds.syncNow();
    expect(w.ds.message, contains('offline'));
    expect(w.ds.resolve(remote[1]), isNull);
    expect(w.ds.resolve(remote.first), startsWith(w.app.path), reason: 'offline copy');
    expect(w.ds.sourceLabel(remote.first), startsWith('Offline copy'));
    await w.h.services.playback.playQueue(remote, 0);
    expect(w.h.services.playback.queue.length, 1);
    expect(w.h.services.playback.lastUnavailable, 2);
    await w.env.hub.start(address: InternetAddress.loopbackIPv4);
  });

  test('prepare for travel downloads, pins and verifies', () async {
    await w.pairPhone();
    final remote = w.h.services.library.all.where((t) => t.uri.startsWith('hub:')).toList();
    final local = w.h.services.library.songs.where((t) => !t.uri.startsWith('hub:')).toList();
    final id = w.h.services.playlists.create('Trip', tracks: [...remote.take(2)]);
    final r = await w.ds.prepareForTravel([id]);
    expect(r.ready, 2);
    expect(r.missing, isEmpty);
    expect(w.ds.downloads.items.values.every((i) => i.pinned), isTrue);
    expect(local, isNotEmpty);
  });

  test('handoff to another device: source pauses only after the destination accepts', () async {
    await w.pairPhone();
    final (tablet, tl) = await paired(w.env, name: 'Tablet');
    await w.ds.syncNow();
    final songs = w.h.services.library.songs.where((t) => !t.uri.startsWith('hub:')).toList();
    await w.h.services.playback.playQueue(songs, 1);
    expect(w.ds.describe().map((d) => d['name']), contains('Tablet'));
    // Tablet accepts in the background.
    final accept = () async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        final h = (await tablet.call(tl, 'GET', '/handoff/pending'))['handoff'] as Map?;
        if (h != null) {
          expect(((h['snapshot'] as Map)['q'] as List).length, songs.length, reason: 'queue travels with stable ids');
          await tablet.call(tl, 'POST', '/handoff/ack', {'epoch': h['epoch']});
          return;
        }
      }
    }();
    final m = await w.ds.handoff(tablet.identity.id);
    await accept;
    expect(m, contains('Now playing on Tablet'));
    expect(w.h.engine.isPlaying, isFalse, reason: 'no double playback');
  });

  test('handoff failure keeps playing here with a clear reason', () async {
    await w.pairPhone();
    final (tablet, tl) = await paired(w.env, name: 'Tablet');
    await w.ds.syncNow();
    await w.h.services.playback.playQueue(w.h.services.library.songs, 0);
    final fail = () async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        final h = (await tablet.call(tl, 'GET', '/handoff/pending'))['handoff'] as Map?;
        if (h != null) {
          await tablet.call(tl, 'POST', '/handoff/fail', {'epoch': h['epoch'], 'reason': 'songs not available'});
          return;
        }
      }
    }();
    final m = await w.ds.handoff(tablet.identity.id);
    await fail;
    expect(m, contains('couldn\'t start'));
    expect(w.h.engine.isPlaying, isTrue);
    final silent = await w.ds.handoff(tablet.identity.id, timeout: const Duration(seconds: 1));
    expect(silent, contains('didn\'t respond'));
    expect(w.h.engine.isPlaying, isTrue);
  });

  test('incoming handoff and ownership: this device starts, the other pauses', () async {
    await w.pairPhone();
    final (tablet, tl) = await paired(w.env, name: 'Tablet');
    await w.ds.syncNow();
    final songs = w.h.services.library.songs.where((t) => !t.uri.startsWith('hub:')).toList();
    final snap = {'q': [for (final s in songs) s.stableId], 'i': 2, 'p': 30000, 's': false, 'r': 'off', 'v': 80};
    await tablet.call(tl, 'POST', '/handoff', {'target': w.ds.identity.id, 'snapshot': snap});
    await w.ds.tick();
    expect(w.h.services.playback.current, songs[2]);
    expect(w.h.engine.isPlaying, isTrue);
    expect(w.h.engine.openedAt, const Duration(seconds: 30));
    // Tablet takes over: next tick, the phone sees it lost ownership and pauses.
    final h = await tablet.call(tl, 'POST', '/handoff', {'target': tablet.identity.id, 'snapshot': snap});
    await tablet.call(tl, 'POST', '/handoff/ack', {'epoch': h['epoch']});
    await w.ds.tick();
    expect(w.h.engine.isPlaying, isFalse);
  });

  test('remote control commands run on the target device', () async {
    await w.pairPhone();
    final (tv, tl) = await paired(w.env, name: 'TV');
    await w.h.services.playback.playQueue(w.h.services.library.songs, 0);
    // Off by default (opt-in): the command is refused, playback continues.
    final off = await tv.call(tl, 'POST', '/remote', {'target': w.ds.identity.id, 'command': 'pause'});
    await w.ds.tick();
    expect(w.h.engine.isPlaying, isTrue);
    final st = await tv.call(tl, 'GET', '/remote/status?id=${off['id']}');
    expect((st['ack'] as Map)['status'], 'rejected');
    w.ds.linkPlayReceive = true;
    await tv.call(tl, 'POST', '/remote', {'target': w.ds.identity.id, 'command': 'pause'});
    await w.ds.tick();
    expect(w.h.engine.isPlaying, isFalse);
  });

  test('revocation is reported and stops streaming', () async {
    await w.pairPhone();
    final t = w.h.services.library.all.firstWhere((t) => t.uri.startsWith('hub:'));
    final url = w.ds.resolve(t)!;
    await w.env.hub.revoke(w.ds.identity.id);
    await w.ds.syncNow();
    expect(w.ds.message, contains('revoked'));
    final r = await HttpClient().getUrl(Uri.parse(url)).then((q) => q.close());
    expect(r.statusCode, 401);
    await r.drain<void>();
  });

  test('playlists sync through the hub; offline edits merge after reconnection', () async {
    await w.pairPhone();
    final songs = w.h.services.library.songs.where((t) => !t.uri.startsWith('hub:')).toList();
    final id = w.h.services.playlists.create('Shared', tracks: songs.take(2).toList());
    await w.ds.syncNow();
    expect(w.env.hub.playlists[id]!.trackIds.length, 2);
    await w.env.hub.stop();
    w.h.services.playlists.addTracks(id, [songs[3]]); // offline edit
    await w.ds.syncNow();
    await w.env.hub.start(address: InternetAddress.loopbackIPv4);
    w.env.base = 'http://127.0.0.1:${w.env.hub.boundPort}';
    w.ds.links.single.addresses
      ..clear()
      ..add(w.env.base);
    await w.ds.syncNow();
    expect(w.env.hub.playlists[id]!.trackIds.length, 3);
  });

  test('Music Brain sees real paired devices and can hand off', () async {
    await w.pairPhone();
    await paired(w.env, name: 'Tablet');
    await w.ds.syncNow();
    final ex = ToolExecutor(library: w.h.services.library, playback: w.h.services.playback, playlists: w.h.services.playlists, insights: w.h.services.get<InsightsService>(), devices: w.ds);
    final list = jsonDecode(await ex.run(ToolCall(id: '1', name: 'list_devices', args: {}))) as Map;
    expect((list['devices'] as List).single['name'], 'Tablet');
    expect(() => ex.validator.validate(ToolCall(id: '2', name: 'continue_on_device', args: {'device_id': 'dev_fake'})), throwsA(isA<ValidationError>()));
  });

  test('OpenSubsonic: salted-token auth, paging, stream URLs', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final q = req.uri.queryParameters;
      final ok = q['u'] == 'me' && q['t'] == hash.md5.convert(utf8.encode('pw${q['s']}')).toString();
      final body = !ok
          ? {'subsonic-response': {'status': 'failed', 'error': {'message': 'Wrong username or password'}}}
          : req.uri.path.endsWith('search3.view')
              ? {'subsonic-response': {'status': 'ok', 'searchResult3': {'song': [{'id': 's1', 'title': 'Remote Song', 'artist': 'R', 'album': 'RA', 'duration': 200, 'suffix': 'flac'}]}}}
              : {'subsonic-response': {'status': 'ok'}};
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(body));
      await req.response.close();
    });
    final base = 'http://127.0.0.1:${server.port}';
    await expectLater(SubsonicClient(base, 'me', 'wrong').ping(), throwsA(predicate((e) => '$e'.contains('Wrong username'))));
    final m = await w.ds.addSubsonic(base, 'me', 'pw');
    expect(m, 'Added 1 songs from the Subsonic server');
    final t = w.h.services.library.all.firstWhere((t) => t.uri.startsWith('subsonic:'));
    final url = w.ds.resolve(t)!;
    expect(url, contains('stream.view'));
    expect(url, contains('format=raw'));
    expect(url, isNot(contains('pw')), reason: 'password never in URL');
    await server.close(force: true);
  });

  test('device identity persists across restarts', () async {
    final id = w.ds.identity.id;
    expect(DeviceIdentity.display(id), matches(RegExp(r'^[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}$')));
    final creds = MemoryCredentialStore()..values['device.seed'] = base64Url.encode(await w.ds.identity.seed());
    final again = DeviceService(library: w.h.services.library, playback: w.h.services.playback, playlists: w.h.services.playlists, credentials: creds, prefs: await SharedPreferences.getInstance(), appDir: w.app.path);
    await again.init(startPolling: false);
    expect(again.identity.id, id);
    again.dispose();
  });

  test('QR payload parsing', () {
    final t = PairingTarget.parse('rwpair://192.168.1.4:47810?code=ABCD2345&hub=dev_x')!;
    expect(t.baseUrl, 'http://192.168.1.4:47810');
    expect(t.expectedHubId, 'dev_x');
    expect(PairingTarget.parse('https://evil'), isNull);
  });
}
