import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hash;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:retrowheel/devices/downloads.dart';
import 'package:retrowheel/devices/hub_client.dart';
import 'package:retrowheel/devices/hub_server.dart';
import 'package:retrowheel/devices/identity.dart';
import 'package:retrowheel/sync/playlist_crdt.dart';

/// Real hub on localhost with generated WAV files (no personal data).
class Env {
  late Directory tmp;
  late HubServer hub;
  late String base;
  DateTime now = DateTime.now();

  Future<void> up({bool approval = false}) async {
    tmp = await Directory.systemTemp.createTemp('rwhub');
    final music = Directory('${tmp.path}/music')..createSync();
    for (var i = 0; i < 3; i++) {
      File('${music.path}/Artist $i - Song $i.wav').writeAsBytesSync(_wav(200000 + i * 1000));
    }
    hub = HubServer(dataDir: '${tmp.path}/data', musicDirs: [music.path], port: 0, name: 'Test Hub', requireApproval: approval, clock: () => now);
    await hub.start(address: InternetAddress.loopbackIPv4);
    base = 'http://127.0.0.1:${hub.boundPort}';
  }

  Future<void> down() async {
    await hub.stop();
    await tmp.delete(recursive: true);
  }

  static List<int> _wav(int bytes) {
    final data = List<int>.generate(bytes, (i) => (i * 7) & 0xff);
    final h = BytesBuilder()
      ..add(ascii.encode('RIFF'))
      ..add(_u32(36 + data.length))
      ..add(ascii.encode('WAVEfmt '))
      ..add(_u32(16))
      ..add([1, 0, 1, 0])
      ..add(_u32(8000))
      ..add(_u32(8000))
      ..add([1, 0, 8, 0])
      ..add(ascii.encode('data'))
      ..add(_u32(data.length))
      ..add(data);
    return h.takeBytes();
  }

  static List<int> _u32(int v) => [v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff];
}

Future<(HubClient, HubLink)> paired(Env e, {String name = 'Phone'}) async {
  final client = HubClient(await DeviceIdentity.generate());
  final code = e.hub.newPairingCode();
  final link = await client.pair(e.base, code.code, name: name, type: 'phone');
  return (client, link);
}

void main() {
  late Env e;
  setUp(() async {
    e = Env();
    await e.up();
  });
  tearDown(() => e.down());

  group('pairing', () {
    test('pairs with a valid code and binds the device key', () async {
      final (client, link) = await paired(e);
      expect(link.hubName, 'Test Hub');
      expect(e.hub.devices.containsKey(client.identity.id), isTrue);
      expect(link.deviceId, DeviceIdentity.fingerprint(client.identity.publicKey));
      final lib = await client.call(link, 'GET', '/library');
      expect((lib['tracks'] as List).length, 3);
      expect(jsonEncode(lib), isNot(contains(e.tmp.path)), reason: 'no absolute paths leave the hub');
    });

    test('reused, expired and wrong codes are rejected; brute force locks the code', () async {
      final code = e.hub.newPairingCode();
      final a = HubClient(await DeviceIdentity.generate());
      await a.pair(e.base, code.code, name: 'A', type: 'phone');
      final b = HubClient(await DeviceIdentity.generate());
      await expectLater(b.pair(e.base, code.code, name: 'B', type: 'phone'), throwsA(predicate((x) => '$x'.contains('already used'))));
      final c2 = e.hub.newPairingCode();
      e.now = e.now.add(const Duration(minutes: 6));
      await expectLater(b.pair(e.base, c2.code, name: 'B', type: 'phone'), throwsA(predicate((x) => '$x'.contains('expired'))));
      e.now = DateTime.now();
      await expectLater(b.pair(e.base, 'WRONG123', name: 'B', type: 'phone'), throwsA(isA<HubError>()));
      final c3 = e.hub.newPairingCode();
      for (var i = 0; i < 5; i++) {
        await http.post(Uri.parse('${e.base}/pair/start'), body: jsonEncode({'code': c3.code, 'publicKey': 'x'}));
      }
      await expectLater(b.pair(e.base, c3.code, name: 'B', type: 'phone'), throwsA(predicate((x) => '$x'.contains('Too many attempts'))));
      expect(e.hub.devices.length, 1);
    });

    test('key proof: a client that cannot sign for its key is refused', () async {
      final code = e.hub.newPairingCode();
      final victim = await DeviceIdentity.generate();
      final start = await http.post(Uri.parse('${e.base}/pair/start'), body: jsonEncode({'code': code.code, 'publicKey': victim.publicKeyB64, 'name': 'X'}));
      final nonce = (jsonDecode(start.body) as Map)['nonce'];
      final attacker = await DeviceIdentity.generate();
      final sig = await attacker.sign(utf8.encode('RW-PAIR\n$nonce\n${code.code}\n${e.hub.identity.id}'));
      final fin = await http.post(Uri.parse('${e.base}/pair/finish'), body: jsonEncode({'nonce': nonce, 'signature': sig}));
      expect(fin.statusCode, 403);
      expect(e.hub.devices, isEmpty);
    });

    test('QR pinning detects the wrong hub', () async {
      final code = e.hub.newPairingCode();
      final c = HubClient(await DeviceIdentity.generate());
      final target = PairingTarget.parse('rwpair://127.0.0.1:${e.hub.boundPort}?code=${code.code}&hub=dev_notthishub000000000')!;
      await expectLater(c.pair(target.baseUrl, target.code, name: 'P', type: 'phone', expectedHubId: target.expectedHubId), throwsA(predicate((x) => '$x'.contains('not the hub'))));
    });

    test('approval mode: device waits until approved, fingerprint is the key id', () async {
      await e.down();
      e = Env();
      await e.up(approval: true);
      final (client, link) = await paired(e);
      expect(link.pendingApproval, isTrue);
      await expectLater(client.call(link, 'GET', '/library'), throwsA(predicate((x) => '$x'.contains('Waiting for approval'))));
      expect(e.hub.pendingApproval.keys.single, client.identity.id);
      await e.hub.approve(client.identity.id);
      expect(((await client.call(link, 'GET', '/library'))['tracks'] as List).length, 3);
    });
  });

  group('request authentication', () {
    test('revoked devices lose API and stream access immediately', () async {
      final (client, link) = await paired(e);
      final tok = await client.streamToken(link);
      final id = ((await client.call(link, 'GET', '/library'))['tracks'] as List).first['id'];
      expect((await http.get(Uri.parse(HubClient.streamUrl(e.base, id, tok)))).statusCode, 200);
      await e.hub.revoke(client.identity.id);
      await expectLater(client.call(link, 'GET', '/library'), throwsA(predicate((x) => (x as HubError).status == 401)));
      expect((await http.get(Uri.parse(HubClient.streamUrl(e.base, id, tok)))).statusCode, 401, reason: 'existing token stops working');
    });

    test('replayed and tampered requests are rejected; spoofed responses detected', () async {
      final (client, link) = await paired(e);
      final time = DateTime.now().toUtc().millisecondsSinceEpoch;
      final sig = await client.identity.sign(requestSigningBytes('GET', '/library', time, 'n1', const []));
      final h = {'x-rw-device': client.identity.id, 'x-rw-time': '$time', 'x-rw-nonce': 'n1', 'x-rw-sig': sig};
      expect((await http.get(Uri.parse('${e.base}/library'), headers: h)).statusCode, 200);
      expect((await http.get(Uri.parse('${e.base}/library'), headers: h)).statusCode, 401, reason: 'replay');
      expect((await http.get(Uri.parse('${e.base}/devices'), headers: {...h, 'x-rw-nonce': 'n2'})).statusCode, 401, reason: 'signature covers path & nonce');
      // A fake hub with a different key: responses fail verification.
      final fake = HubLink(hubId: link.hubId, hubName: 'x', hubKeyB64: (await DeviceIdentity.generate()).publicKeyB64, addresses: link.addresses, deviceId: link.deviceId);
      await expectLater(client.call(fake, 'GET', '/library'), throwsA(predicate((x) => '$x'.contains('not signed by the paired hub'))));
    });

    test('clock differences are corrected automatically', () async {
      final (client, link) = await paired(e);
      e.now = DateTime.now().add(const Duration(hours: 3)); // hub clock far ahead
      final lib = await client.call(link, 'GET', '/library');
      expect(lib['tracks'], isNotEmpty);
      expect(client.clockOffsetMs, greaterThan(const Duration(hours: 2).inMilliseconds));
    });

    test('unreachable hub reports offline clearly', () async {
      final (client, link) = await paired(e);
      await e.hub.stop();
      await expectLater(client.call(link, 'GET', '/library'), throwsA(predicate((x) => (x as HubError).offline)));
      await e.hub.start(address: InternetAddress.loopbackIPv4); // for tearDown
    });
  });

  group('streaming and downloads', () {
    test('Range requests support seeking; original source is labelled', () async {
      final (client, link) = await paired(e);
      final tok = await client.streamToken(link);
      final id = ((await client.call(link, 'GET', '/library'))['tracks'] as List).first['id'];
      final r = await http.get(Uri.parse(HubClient.streamUrl(e.base, id, tok)), headers: {'range': 'bytes=100-199'});
      expect(r.statusCode, 206);
      expect(r.bodyBytes.length, 100);
      expect(r.headers['content-range'], startsWith('bytes 100-199/'));
      expect(r.headers['x-rw-source'], 'original');
      final bad = await http.get(Uri.parse(HubClient.streamUrl(e.base, id, tok)), headers: {'range': 'bytes=99999999-'});
      expect(bad.statusCode, 416);
    });

    test('interrupted download resumes with Range and is integrity-checked', () async {
      final (client, link) = await paired(e);
      final tok = await client.streamToken(link);
      final t = ((await client.call(link, 'GET', '/library'))['tracks'] as List).first as Map;
      final url = HubClient.streamUrl(e.base, t['id'] as String, tok);
      final hj = jsonDecode((await http.get(Uri.parse(url.replaceFirst('/stream/', '/hash/')))).body) as Map;
      final dir = '${e.tmp.path}/offline';
      // Simulate a dropped connection after 50 KB.
      final cutting = _CuttingClient(50000);
      final dm = DownloadManager(dir, client: cutting, wifiOnly: false);
      await dm.load();
      final first = await dm.download(t['id'] as String, url, size: t['size'] as int, ext: 'wav', expectedSha: hj['sha256'] as String);
      expect(first.ok, isFalse);
      expect(first.message, contains('resume'));
      final dm2 = DownloadManager(dir, wifiOnly: false);
      await dm2.load();
      final second = await dm2.download(t['id'] as String, url, size: t['size'] as int, ext: 'wav', expectedSha: hj['sha256'] as String);
      expect(second.ok, isTrue);
      expect(second.resumedFrom, 50000);
      expect(dm2.isAvailable(t['id'] as String), isTrue);
      // Corrupt the file → verifyAll catches it.
      final f = File(dm2.items[t['id']]!.path);
      final bytes = f.readAsBytesSync()..[500] ^= 0xff;
      f.writeAsBytesSync(bytes);
      expect(await dm2.verifyAll(), [t['id']]);
      expect(dm2.isAvailable(t['id'] as String), isFalse);
    });

    test('wrong checksum is discarded; quota evicts LRU but never pinned', () async {
      final (client, link) = await paired(e);
      final tok = await client.streamToken(link);
      final tracks = ((await client.call(link, 'GET', '/library'))['tracks'] as List).cast<Map>();
      final dm = DownloadManager('${e.tmp.path}/off2', wifiOnly: false, quotaBytes: 450000);
      await dm.load();
      final bad = await dm.download(tracks[0]['id'] as String, HubClient.streamUrl(e.base, tracks[0]['id'] as String, tok), size: tracks[0]['size'] as int, ext: 'wav', expectedSha: 'deadbeef');
      expect(bad.message, contains('Integrity'));
      final a = tracks[0], b = tracks[1], c = tracks[2];
      await dm.download(a['id'] as String, HubClient.streamUrl(e.base, a['id'] as String, tok), size: a['size'] as int, ext: 'wav', pin: true);
      await dm.download(b['id'] as String, HubClient.streamUrl(e.base, b['id'] as String, tok), size: b['size'] as int, ext: 'wav');
      final r = await dm.download(c['id'] as String, HubClient.streamUrl(e.base, c['id'] as String, tok), size: c['size'] as int, ext: 'wav');
      expect(r.ok, isTrue);
      expect(dm.isAvailable(a['id'] as String), isTrue, reason: 'pinned never evicted');
      expect(dm.isAvailable(b['id'] as String), isFalse, reason: 'LRU unpinned evicted');
      final noWifi = DownloadManager('${e.tmp.path}/off3', onWifi: () async => false);
      await noWifi.load();
      expect((await noWifi.download('x', 'http://x', size: 1, ext: 'mp3')).message, contains('Wi-Fi'));
    });
  });

  group('handoff, remote control and sync', () {
    test('handoff transfers ownership; failure is reported to the source', () async {
      final (phone, pl) = await paired(e, name: 'Phone');
      final (tablet, tl) = await paired(e, name: 'Tablet');
      await phone.call(pl, 'POST', '/playback/state', {'snapshot': {'q': ['t1'], 'i': 0, 'p': 1000}});
      final h = await phone.call(pl, 'POST', '/handoff', {'target': tablet.identity.id, 'snapshot': {'q': ['t1'], 'i': 0, 'p': 4200}});
      final pending = (await tablet.call(tl, 'GET', '/handoff/pending'))['handoff'] as Map;
      expect((pending['snapshot'] as Map)['p'], 4200);
      await tablet.call(tl, 'POST', '/handoff/ack', {'epoch': h['epoch']});
      final st = await phone.call(pl, 'GET', '/handoff/status?epoch=${h['epoch']}');
      expect(st['state'], 'accepted');
      expect(st['owner'], tablet.identity.id, reason: 'phone sees it no longer owns playback → pauses');
      // The old owner can no longer publish state (no double playback).
      final pub = await phone.call(pl, 'POST', '/playback/state', {'snapshot': {}});
      expect(pub['accepted'], isFalse);
      // A second ack of the same handoff is refused (idempotency).
      await expectLater(tablet.call(tl, 'POST', '/handoff/ack', {'epoch': h['epoch']}), throwsA(predicate((x) => (x as HubError).status == 409)));
      // Failure path.
      final h2 = await tablet.call(tl, 'POST', '/handoff', {'target': phone.identity.id, 'snapshot': {}});
      await phone.call(pl, 'POST', '/handoff/fail', {'epoch': h2['epoch'], 'reason': '2 songs are not on this device'});
      final st2 = await tablet.call(tl, 'GET', '/handoff/status?epoch=${h2['epoch']}');
      expect(st2['state'], 'failed');
      expect(st2['reason'], contains('not on this device'));
    });

    test('remote control queues only known commands for paired devices', () async {
      final (phone, pl) = await paired(e, name: 'Phone');
      final (tv, tl) = await paired(e, name: 'TV');
      await phone.call(pl, 'POST', '/remote', {'target': tv.identity.id, 'command': 'pause'});
      await expectLater(phone.call(pl, 'POST', '/remote', {'target': tv.identity.id, 'command': 'rm -rf'}), throwsA(isA<HubError>()));
      final cmds = (await tv.call(tl, 'GET', '/remote/pending'))['commands'] as List;
      expect(cmds.single['command'], 'pause');
      expect(((await tv.call(tl, 'GET', '/remote/pending'))['commands'] as List), isEmpty);
    });

    test('offline playlist edits on two devices converge through the hub', () async {
      final (a, al) = await paired(e, name: 'A');
      final (b, bl) = await paired(e, name: 'B');
      final ca = PlaylistCrdt('A'), cb = PlaylistCrdt('B');
      final id = ca.create('Shared');
      ca.add(id, ['t1', 't2']);
      Future<void> sync(HubClient c, HubLink l, PlaylistCrdt crdt) async {
        final r = await c.call(l, 'POST', '/sync/playlists', {'have': crdt.log.map((o) => o.id).toList(), 'ops': crdt.log.map((o) => o.toJson()).toList()});
        for (final o in (r['ops'] as List).map(PlaylistOp.tryFromJson).whereType<PlaylistOp>()) {
          crdt.apply(o);
        }
      }

      await sync(a, al, ca);
      await sync(b, bl, cb);
      // Both offline: edit independently.
      ca.add(id, ['t3']);
      cb.remove(id, cb[id]!.ordered.first.entryId);
      await sync(a, al, ca);
      await sync(b, bl, cb);
      await sync(a, al, ca);
      await sync(a, al, ca); // repeated sync is idempotent
      expect(ca[id]!.trackIds, cb[id]!.trackIds);
      expect(ca[id]!.trackIds, ['t2', 't3']);
      expect(e.hub.playlists[id]!.trackIds, ['t2', 't3']);
    });

    test('history sync deduplicates by event id', () async {
      final (a, al) = await paired(e);
      final s = {'id': 'ev1', 't': 't_x', 's': 1, 'tz': 0, 'l': 1000, 'c': 1000, 'd': 2000, 'e': 'end', 'as': 'x'};
      final r1 = await a.call(al, 'POST', '/sync/history', {'have': [], 'sessions': [s, s]});
      final r2 = await a.call(al, 'POST', '/sync/history', {'have': ['ev1'], 'sessions': [s]});
      expect(r1['added'], 1);
      expect(r2['added'], 0);
    });
  });

  test('hub state survives restart (devices, keys)', () async {
    final (client, link) = await paired(e);
    final hubId = e.hub.identity.id;
    await e.hub.stop();
    final again = HubServer(dataDir: '${e.tmp.path}/data', musicDirs: e.hub.musicDirs, port: 0);
    await again.start(address: InternetAddress.loopbackIPv4);
    expect(again.identity.id, hubId);
    final relink = HubLink(hubId: link.hubId, hubName: link.hubName, hubKeyB64: link.hubKeyB64, addresses: ['http://127.0.0.1:${again.boundPort}'], deviceId: link.deviceId);
    expect(((await client.call(relink, 'GET', '/library'))['tracks'] as List).length, 3);
    await again.stop();
    await e.hub.start(address: InternetAddress.loopbackIPv4);
  });

  test('sha256 helper sanity', () {
    expect(hash.sha256.convert([1, 2, 3]).toString().length, 64);
  });
}

/// HTTP client that drops the response stream after [limit] bytes.
class _CuttingClient extends http.BaseClient {
  _CuttingClient(this.limit);
  final int limit;
  final _inner = http.Client();
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final r = await _inner.send(request);
    var sent = 0;
    final cut = r.stream.transform<List<int>>(StreamTransformer.fromHandlers(handleData: (data, sink) {
      if (sent >= limit) return;
      final take = (limit - sent).clamp(0, data.length);
      sink.add(data.sublist(0, take));
      sent += take;
      if (sent >= limit) sink.addError(const SocketException('connection reset'));
    }));
    return http.StreamedResponse(cut, r.statusCode, headers: r.headers, contentLength: r.contentLength);
  }
}
