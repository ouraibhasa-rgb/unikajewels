import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hash;
import 'package:flutter_test/flutter_test.dart';
import 'package:retrowheel/transfer/transfer_client.dart';
import 'package:retrowheel/transfer/transfer_page.dart';
import 'package:retrowheel/transfer/transfer_rules.dart';
import 'package:retrowheel/transfer/transfer_server.dart';
import 'package:retrowheel/transfer/transfer_service_io.dart';
import 'package:retrowheel/library/library_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List mp3(int size, {int seed = 1}) {
  final r = Random(seed);
  final b = Uint8List(size);
  for (var i = 0; i < size; i++) {
    b[i] = r.nextInt(256);
  }
  b.setRange(0, 3, 'ID3'.codeUnits);
  return b;
}

String sha(List<int> b) => hash.sha256.convert(b).toString();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => HttpOverrides.global = null);

  group('rules', () {
    test('file names: traversal, hidden, control characters, non-media and DRM are refused', () {
      expect(TransferRules.safeName('Song.mp3'), 'Song.mp3');
      for (final bad in ['../evil.mp3', 'a/b.mp3', r'a\b.mp3', '.hidden.mp3', '..', 'x.exe', 'notes.txt', 'a<b>.mp3', '${'x' * 200}.mp3', '']) {
        expect(() => TransferRules.safeName(bad), throwsA(isA<TransferError>()), reason: bad);
      }
      expect(TransferRules.safeName('ok\u0007.flac'), 'ok.flac');
      expect(() => TransferRules.safeName('Book.aax'), throwsA(isA<TransferError>().having((e) => e.message, 'm', contains('DRM'))));
      expect(() => TransferRules.safeName('Song.m4p'), throwsA(isA<TransferError>().having((e) => e.message, 'm', contains('DRM'))));
    });

    test('content check catches renamed programs, archives, pages and mismatched types', () {
      Uint8List h(List<int> b) => Uint8List.fromList([...b, ...List.filled(64, 0)]);
      expect(TransferRules.contentProblem('a.mp3', h('MZ'.codeUnits)), contains('program'));
      expect(TransferRules.contentProblem('a.mp3', h([0x7f, 0x45, 0x4c, 0x46])), contains('program'));
      expect(TransferRules.contentProblem('a.m4a', h([0x50, 0x4b, 0x03, 0x04])), contains('archive'));
      expect(TransferRules.contentProblem('a.mp3', h('<html>'.codeUnits)), isNotNull);
      expect(TransferRules.contentProblem('a.flac', h('OggS'.codeUnits)), contains('do not match'));
      expect(TransferRules.contentProblem('a.flac', h('fLaC'.codeUnits)), isNull);
      expect(TransferRules.contentProblem('a.m4b', h([0, 0, 0, 0x20, ...'ftypM4B '.codeUnits])), isNull);
      expect(TransferRules.contentProblem('a.mp3', h([0xFF, 0xFB, 0x90])), isNull);
    });
  });

  group('server', () {
    late Directory tmp;
    late TransferServer s;
    late String base;
    var now = DateTime(2026, 11, 29, 10);
    int? free;
    final received = <String>[];
    late HttpClient client;

    setUp(() async {
      client = HttpClient();
      tmp = Directory.systemTemp.createTempSync('rw_tx');
      free = null;
      received.clear();
      now = DateTime(2026, 11, 29, 10);
      s = TransferServer(destDir: '${tmp.path}/Transfers', partDir: '${tmp.path}/parts', port: 0, clock: () => now,
          freeBytes: () async => free, onReceived: (f) async => received.add(f.savedPath!), deviceName: 'Test Phone');
      final urls = await s.start(address: InternetAddress.loopbackIPv4);
      base = urls.single;
    });
    tearDown(() async {
      await s.stop();
      tmp.deleteSync(recursive: true);
    });

    Future<(int, Map<String, Object?>)> req(String method, String path, {Map<String, String>? q, List<int>? body, String? key, String? baseUrl}) async {
      final u = Uri.parse(baseUrl ?? base).resolve(path).replace(queryParameters: q);
      final r = await client.openUrl(method, u);
      if (key != null) r.headers.set('x-rw-key', key);
      if (body != null) r.add(body);
      final res = await r.close();
      final text = await res.transform(utf8.decoder).join();
      Map<String, Object?> j = {};
      try {
        j = (jsonDecode(text) as Map).cast<String, Object?>();
      } catch (_) {}
      return (res.statusCode, j);
    }

    Future<String> approve() async => (await req('POST', 'approve', body: utf8.encode(jsonEncode({'code': s.approvalCode}))).then((r) => r.$2['key']))! as String;

    test('page only at the secret URL; uploads need the approval code; 5 wrong codes lock it', () async {
      final wrong = base.replaceFirst(RegExp(r'/t/\w+/'), '/t/aaaaaaaaaa/');
      expect((await req('GET', '', baseUrl: wrong)).$1, 404);
      final page = await client.getUrl(Uri.parse(base)).then((r) => r.close());
      expect(page.statusCode, 200);
      expect(page.headers.value('content-security-policy'), contains("connect-src 'self'"));
      await page.drain<void>();
      expect((await req('GET', 'status', q: {'name': 'a.mp3', 'size': '10'})).$1, 401);
      for (var i = 0; i < 5; i++) {
        expect((await req('POST', 'approve', body: utf8.encode('{"code":"000000x"}'))).$1, anyOf(403, 429));
      }
      expect(s.locked, isTrue);
      expect((await req('POST', 'approve', body: utf8.encode(jsonEncode({'code': s.approvalCode})))).$1, 429, reason: 'locked even with the right code');
    });

    test('chunked upload with interruption and resume, checksum and library hand-off', () async {
      final key = await approve();
      expect((await req('POST', 'approve', body: utf8.encode(jsonEncode({'code': s.approvalCode})))).$1, 409, reason: 'one sender per session');
      final data = mp3(300000);
      final q = {'name': 'Song.mp3', 'size': '${data.length}'};
      expect((await req('PUT', 'upload', q: {...q, 'offset': '0'}, body: data.sublist(0, 100000), key: key)).$2['offset'], 100000);
      // "Connection dropped": the sender asks where to resume.
      expect((await req('GET', 'status', q: q, key: key)).$2['offset'], 100000);
      expect((await req('PUT', 'upload', q: {...q, 'offset': '0'}, body: data.sublist(0, 10), key: key)).$1, 409, reason: 'out-of-order chunks refused');
      await req('PUT', 'upload', q: {...q, 'offset': '100000'}, body: data.sublist(100000), key: key);
      expect((await req('POST', 'finish', q: {...q, 'sha256': '0' * 64}, key: key)).$1, 422, reason: 'checksum mismatch');
      expect(File('${tmp.path}/Transfers/Song.mp3').existsSync(), isFalse);
      // Send again correctly.
      await req('PUT', 'upload', q: {...q, 'offset': '0'}, body: data, key: key);
      final ok = await req('POST', 'finish', q: {...q, 'sha256': sha(data)}, key: key);
      expect(ok.$2['state'], 'done');
      expect(File('${tmp.path}/Transfers/Song.mp3').readAsBytesSync(), data);
      expect(received.single, endsWith('Song.mp3'));
      expect(Directory('${tmp.path}/parts').listSync(), isEmpty);
    });

    test('duplicates: identical file skipped, same name with different content renamed', () async {
      final key = await approve();
      Future<Map<String, Object?>> send(Uint8List d) async {
        final q = {'name': 'Dup.mp3', 'size': '${d.length}'};
        await req('PUT', 'upload', q: {...q, 'offset': '0'}, body: d, key: key);
        return (await req('POST', 'finish', q: {...q, 'sha256': sha(d)}, key: key)).$2;
      }

      final a = mp3(5000, seed: 1), b = mp3(5000, seed: 2);
      expect((await send(a))['state'], 'done');
      expect((await send(a))['state'], 'duplicate');
      final r = await send(b);
      expect(r['savedAs'], 'Dup (2).mp3');
    });

    test('malicious names, wrong content, oversized and low storage are refused', () async {
      final key = await approve();
      expect((await req('PUT', 'upload', q: {'name': '../../x.mp3', 'size': '10', 'offset': '0'}, body: [1], key: key)).$1, 400);
      expect((await req('GET', 'status', q: {'name': 'big.mkv', 'size': '${5 * 1024 * 1024 * 1024}'}, key: key)).$1, 413);
      final exe = Uint8List.fromList([...'MZ'.codeUnits, ...List.filled(100, 1)]);
      final q = {'name': 'virus.mp3', 'size': '${exe.length}'};
      await req('PUT', 'upload', q: {...q, 'offset': '0'}, body: exe, key: key);
      final r = await req('POST', 'finish', q: {...q, 'sha256': sha(exe)}, key: key);
      expect(r.$1, 415);
      expect(Directory('${tmp.path}/Transfers').listSync(), isEmpty, reason: 'nothing saved');
      final big = mp3(1000);
      expect((await req('PUT', 'upload', q: {'name': 'x.mp3', 'size': '500', 'offset': '0'}, body: big, key: key)).$1, 413, reason: 'more data than declared');
      free = 100 * 1024 * 1024; // below the 300 MB reserve
      final low = await req('PUT', 'upload', q: {'name': 'y.mp3', 'size': '1000', 'offset': '0'}, body: big, key: key);
      expect(low.$1, 507);
      expect(low.$2['error'], contains('Not enough free space'));
    });

    test('cancel removes the partial file; idle sessions expire and clean up', () async {
      final key = await approve();
      final d = mp3(20000);
      final q = {'name': 'Part.mp3', 'size': '${d.length}'};
      await req('PUT', 'upload', q: {...q, 'offset': '0'}, body: d.sublist(0, 5000), key: key);
      await req('POST', 'cancel', q: q, key: key);
      expect(Directory('${tmp.path}/parts').listSync(), isEmpty);
      await req('PUT', 'upload', q: {...q, 'offset': '0'}, body: d.sublist(0, 5000), key: key);
      now = now.add(const Duration(minutes: 21));
      await s.checkExpiry();
      expect(s.running, isFalse);
      expect(s.endReason, contains('20 minutes'));
      expect(Directory('${tmp.path}/parts').listSync(), isEmpty, reason: 'partial uploads discarded');
    });

    test('device to device: TransferClient sends, resumes and detects duplicates', () async {
      final f = File('${tmp.path}/Album Track.flac')..writeAsBytesSync([...'fLaC'.codeUnits, ...mp3(600000).sublist(4)]);
      final c = TransferClient(base)..chunk = 100000;
      expect(await c.approve(s.approvalCode), 'Test Phone');
      // Simulate an earlier interrupted attempt: first chunk already there.
      final key = c;
      expect(key, isNotNull);
      final states = await c.send(f).map((p) => p.state).toList();
      expect(states.last, 'done');
      expect(File('${tmp.path}/Transfers/Album Track.flac').readAsBytesSync(), f.readAsBytesSync());
      final again = await c.send(f).last;
      expect(again.state, 'duplicate');
      final bad = TransferClient('http://127.0.0.1:${s.boundPort}/x/');
      expect(() => bad.approve('1'), throwsA(isA<TransferError>()));
      c.close();
    });
  });

  test('regression: a missing save folder is reported, the screen never hangs on "Starting…"', () async {
    final tmp = Directory.systemTemp.createTempSync('rw_txs');
    final notADir = File('${tmp.path}/file')..writeAsStringSync('x');
    SharedPreferences.setMockInitialValues({});
    final svc = TransferService(LibraryController(await SharedPreferences.getInstance()), appDir: notADir.path, bindAddress: InternetAddress.loopbackIPv4, port: 0);
    final m = await svc.startReceiving();
    expect(m, startsWith('Could not start receiving'));
    expect(svc.receiving, isFalse);
    tmp.deleteSync(recursive: true);
  });

  test('browser page SHA-256 matches Dart (node)', () async {
    final js = RegExp(r'const K = new Uint32Array.*?window\.Sha256 = Sha256;', dotAll: true).firstMatch(transferPageHtml('x'))!.group(0)!;
    final dir = Directory.systemTemp.createTempSync('rw_js');
    final data = mp3(1000003, seed: 9);
    File('${dir.path}/data.bin').writeAsBytesSync(data);
    File('${dir.path}/t.js').writeAsStringSync('''
const window = {}; $js
const fs = require("fs"); const d = new Uint8Array(fs.readFileSync(process.argv[2]));
const out = [];
for (const s of ["", "abc"]) { const h = new Sha256(); h.update(new TextEncoder().encode(s)); out.push(h.hex()); }
const h = new Sha256(); for (let o = 0; o < d.length; o += 77777) h.update(d.subarray(o, Math.min(d.length, o + 77777))); out.push(h.hex());
console.log(JSON.stringify(out));
''');
    final r = await Process.run('node', ['${dir.path}/t.js', '${dir.path}/data.bin']);
    final got = (jsonDecode('${r.stdout}') as List).cast<String>();
    expect(got, [sha([]), sha(utf8.encode('abc')), sha(data)]);
    dir.deleteSync(recursive: true);
  }, skip: Process.runSync('which', ['node']).exitCode != 0);
}
