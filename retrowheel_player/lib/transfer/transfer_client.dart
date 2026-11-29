import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart' as hash;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'transfer_rules.dart';

class SendProgress {
  SendProgress(this.name, this.sent, this.size, this.state, [this.message = '']);
  final String name;
  final int sent, size;
  final String state; // sending | done | duplicate | failed | cancelled
  final String message;
}

/// Sends files from this device to another RetroWheel's Transfer screen
/// (same protocol as the browser page). Resumes interrupted files.
class TransferClient {
  TransferClient(String url, {http.Client? client})
      : base = Uri.parse(url.endsWith('/') ? url : '$url/'),
        _http = client ?? http.Client();
  final Uri base;
  final http.Client _http;
  String? _key;
  int chunk = 4 * 1024 * 1024;
  bool cancelled = false;

  static void _validateUrl(Uri u) {
    if (u.scheme != 'http' || u.pathSegments.length < 2 || u.pathSegments[0] != 't') {
      throw TransferError('That is not a RetroWheel transfer address');
    }
  }

  Future<Map<String, Object?>> _call(String method, String path, {Map<String, String>? q, List<int>? body}) async {
    final u = base.resolve(path).replace(queryParameters: q);
    final req = http.Request(method, u);
    if (_key != null) req.headers['x-rw-key'] = _key!;
    if (body != null) req.bodyBytes = body;
    final res = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 60)));
    Map<String, Object?> j;
    try {
      j = (jsonDecode(res.body) as Map).cast<String, Object?>();
    } catch (_) {
      j = {};
    }
    if (res.statusCode >= 400) throw TransferError('${j['error'] ?? 'HTTP ${res.statusCode}'}', status: res.statusCode);
    return j;
  }

  Future<String> approve(String code) async {
    _validateUrl(base);
    final j = await _call('POST', 'approve', body: utf8.encode(jsonEncode({'code': code})));
    _key = '${j['key']}';
    chunk = min(TransferRules.maxChunkBytes, (j['chunkBytes'] as int?) ?? chunk);
    return '${j['device'] ?? 'the other device'}';
  }

  Stream<SendProgress> send(File file) async* {
    final name = TransferRules.safeName(p.basename(file.path));
    final size = await file.length();
    final q = {'name': name, 'size': '$size'};
    final st = await _call('GET', 'status', q: q);
    var off = (st['offset'] as int?) ?? 0;
    // Re-hash what was already sent, then hash while sending the rest.
    final sink = _ChunkedSha();
    if (off > 0) {
      await for (final c in file.openRead(0, off)) {
        sink.add(c);
      }
    }
    final raf = await file.open();
    try {
      while (off < size) {
        if (cancelled) {
          await _call('POST', 'cancel', q: q).catchError((_) => <String, Object?>{});
          yield SendProgress(name, off, size, 'cancelled');
          return;
        }
        await raf.setPosition(off);
        final data = await raf.read(min(chunk, size - off));
        sink.add(data);
        var tries = 0;
        while (true) {
          try {
            off = ((await _call('PUT', 'upload', q: {...q, 'offset': '$off'}, body: data))['offset'] as int?) ?? off + data.length;
            break;
          } on TransferError catch (e) {
            if (e.status == 409 || ++tries > 3) rethrow;
          } on SocketException {
            if (++tries > 3) rethrow;
          }
          await Future<void>.delayed(Duration(milliseconds: 800 * tries));
        }
        yield SendProgress(name, off, size, 'sending');
      }
    } finally {
      await raf.close();
    }
    final j = await _call('POST', 'finish', q: {...q, 'sha256': sink.hex()});
    yield SendProgress(name, size, size, j['state'] == 'duplicate' ? 'duplicate' : 'done', '${j['savedAs'] ?? ''}');
  }

  void close() => _http.close();
}

class _ChunkedSha {
  final _out = _Capture();
  late final ByteConversionSink _in = hash.sha256.startChunkedConversion(_out);
  void add(List<int> b) => _in.add(b);
  String hex() {
    _in.close();
    return _out.value.toString();
  }
}

class _Capture implements Sink<hash.Digest> {
  late hash.Digest value;
  @override
  void add(hash.Digest d) => value = d;
  @override
  void close() {}
}
