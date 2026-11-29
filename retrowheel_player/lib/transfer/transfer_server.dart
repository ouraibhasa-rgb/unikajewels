import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hash;
import 'package:path/path.dart' as p;

import '../devices/link_protocol.dart' show RateLimiter;
import 'transfer_page.dart';
import 'transfer_rules.dart';

/// One file being received.
class IncomingFile {
  IncomingFile(this.name, this.size);
  final String name;
  final int size;
  int received = 0;
  String state = 'receiving'; // receiving | done | duplicate | failed | cancelled
  String message = '';
  String? savedPath;
}

/// Wi-Fi transfer receiver. Runs only while the Transfer screen is open.
///
/// Security design (LAN, plain HTTP — **not encrypted**):
/// * The page URL contains a random session token (50 bits); other URLs 404.
/// * Uploading needs a per-session key obtained by typing the 6-digit
///   approval code shown on this device (5 tries, then the session locks).
/// * Every name, size and file header is validated; files are only written
///   inside [destDir]; partial uploads live in a private folder.
/// * No port forwarding or UPnP: reachable on the local network only.
/// * The session ends when the screen closes, after 20 minutes idle, or
///   after 2 hours.
/// Anyone on the same Wi-Fi could read the transfer in transit.
class TransferServer {
  TransferServer({
    required this.destDir,
    required this.partDir,
    this.onReceived,
    this.freeBytes,
    this.deviceName = 'RetroWheel',
    DateTime Function()? clock,
    this.port = 47820,
  }) : _clock = clock ?? DateTime.now;

  final String destDir;
  final String partDir;
  final Future<void> Function(IncomingFile f)? onReceived;

  /// Free space at [destDir] in bytes, or null if unknown.
  final Future<int?> Function()? freeBytes;
  final String deviceName;
  final int port;
  final DateTime Function() _clock;

  HttpServer? _server;
  late String token;
  late String approvalCode;
  String? _key;
  int _attempts = 0;
  late DateTime _started;
  late DateTime _lastActivity;
  final Map<String, IncomingFile> files = {};
  final _changes = StreamController<void>.broadcast();
  final RateLimiter _ipLimit = RateLimiter(120, const Duration(minutes: 1));
  int _active = 0;
  Timer? _expiry;
  String? endReason;

  Stream<void> get changes => _changes.stream;
  bool get running => _server != null;
  bool get locked => _attempts >= TransferRules.approvalAttempts && _key == null;
  bool get approved => _key != null;
  int get boundPort => _server?.port ?? 0;

  static String _random(int n, Random r) => List.generate(n, (_) => tokenAlphabet[r.nextInt(tokenAlphabet.length)]).join();

  /// Starts a new session. Returns the addresses to show (QR + text).
  Future<List<String>> start({InternetAddress? address}) async {
    final r = Random.secure();
    token = _random(10, r);
    approvalCode = List.generate(6, (_) => r.nextInt(10)).join();
    _key = null;
    _attempts = 0;
    endReason = null;
    files.clear();
    _started = _lastActivity = _clock();
    await Directory(destDir).create(recursive: true);
    await Directory(partDir).create(recursive: true);
    try {
      _server = await HttpServer.bind(address ?? InternetAddress.anyIPv4, port);
    } on SocketException {
      _server = await HttpServer.bind(address ?? InternetAddress.anyIPv4, 0); // port taken: any free one
    }
    _server!.autoCompress = false;
    _server!.listen(_handle, onError: (_) {});
    _expiry = Timer.periodic(const Duration(seconds: 15), (_) => checkExpiry());
    _changes.add(null);
    return urls(address: address);
  }

  Future<List<String>> urls({InternetAddress? address}) async {
    if (address != null) return ['http://${address.address}:$boundPort/t/$token/'];
    final out = <String>[];
    try {
      for (final ni in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
        for (final a in ni.addresses) {
          if (!a.isLoopback && !a.isLinkLocal) out.add('http://${a.address}:$boundPort/t/$token/');
        }
      }
    } catch (_) {}
    return out;
  }

  Future<void> checkExpiry() async {
    final now = _clock();
    if (now.difference(_lastActivity) > TransferRules.idleTimeout) {
      await stop(reason: 'Stopped after 20 minutes without activity');
    } else if (now.difference(_started) > TransferRules.maxSession) {
      await stop(reason: 'Stopped after 2 hours');
    }
  }

  Future<void> stop({String reason = 'Stopped'}) async {
    _expiry?.cancel();
    final s = _server;
    _server = null;
    endReason = reason;
    await s?.close(force: true);
    // Unfinished uploads are discarded (nothing half-written is kept).
    try {
      for (final f in Directory(partDir).listSync().whereType<File>()) {
        f.deleteSync();
      }
    } catch (_) {}
    for (final f in files.values.where((f) => f.state == 'receiving')) {
      f.state = 'cancelled';
    }
    if (!_changes.isClosed) _changes.add(null);
  }

  // ---------------------------------------------------------------- http
  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    res.headers.set('cache-control', 'no-store');
    res.headers.set('x-content-type-options', 'nosniff');
    res.headers.set('referrer-policy', 'no-referrer');
    try {
      final ip = req.connectionInfo?.remoteAddress.address ?? '?';
      if (!_ipLimit.allow(ip)) throw TransferError('Too many requests', status: 429);
      final seg = req.uri.pathSegments;
      if (seg.length < 2 || seg[0] != 't' || !_constEq(seg[1], token)) {
        throw TransferError('Not found', status: 404);
      }
      _lastActivity = _clock();
      final action = seg.length > 2 ? seg[2] : '';
      if (req.method == 'GET' && action == '') {
        res.headers.contentType = ContentType.html;
        res.headers.set('content-security-policy', "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; img-src data:");
        res.write(transferPageHtml(deviceName));
        await res.close();
        return;
      }
      if (req.method == 'POST' && action == 'approve') return await _approve(req);
      if (_key == null || !_constEq(req.headers.value('x-rw-key') ?? '', _key!)) {
        throw TransferError('Enter the approval code shown on $deviceName first', status: 401);
      }
      switch ('${req.method} $action') {
        case 'GET status':
          return await _status(req);
        case 'PUT upload':
          return await _upload(req);
        case 'POST finish':
          return await _finish(req);
        case 'POST cancel':
          return await _cancel(req);
      }
      throw TransferError('Not found', status: 404);
    } on TransferError catch (e) {
      await _drain(req);
      res.statusCode = e.status;
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode({'error': e.message}));
      await res.close();
    } catch (e) {
      try {
        await _drain(req);
        res.statusCode = 500;
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode({'error': 'Could not save the file (${e is FileSystemException ? 'storage problem' : 'server error'})'}));
        await res.close();
      } catch (_) {}
    }
  }

  static Future<void> _drain(HttpRequest req) async {
    try {
      await req.drain<void>();
    } catch (_) {}
  }

  static bool _constEq(String a, String b) {
    if (a.length != b.length) return false;
    var r = 0;
    for (var i = 0; i < a.length; i++) {
      r |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return r == 0;
  }

  Future<Map<String, Object?>> _json(HttpRequest req) async {
    final b = BytesBuilder();
    await for (final c in req) {
      b.add(c);
      if (b.length > 4096) throw TransferError('Request too large');
    }
    try {
      return (jsonDecode(utf8.decode(b.takeBytes())) as Map).cast<String, Object?>();
    } catch (_) {
      throw TransferError('Bad request');
    }
  }

  Future<void> _send(HttpRequest req, Map<String, Object?> body) async {
    req.response.headers.contentType = ContentType.json;
    req.response.write(jsonEncode(body));
    await req.response.close();
  }

  Future<void> _approve(HttpRequest req) async {
    final j = await _json(req);
    if (_key != null) {
      // Already approved for one sender; a second browser must not join.
      throw TransferError('This session is already in use. Start a new one on $deviceName.', status: 409);
    }
    if (locked) throw TransferError('Too many wrong codes. Start a new session on $deviceName.', status: 429);
    if (!_constEq('${j['code'] ?? ''}'.replaceAll(RegExp(r'\s'), ''), approvalCode)) {
      _attempts++;
      _changes.add(null);
      throw TransferError(locked ? 'Too many wrong codes. Start a new session.' : 'Wrong code (${TransferRules.approvalAttempts - _attempts} tries left)', status: 403);
    }
    final r = Random.secure();
    _key = base64Url.encode(List.generate(24, (_) => r.nextInt(256)));
    _changes.add(null);
    await _send(req, {'key': _key, 'device': deviceName, 'maxFileBytes': TransferRules.maxFileBytes, 'chunkBytes': 4 * 1024 * 1024});
  }

  ({String name, int size}) _params(HttpRequest req) {
    final q = req.uri.queryParameters;
    final name = TransferRules.safeName(q['name'] ?? '');
    final size = int.tryParse(q['size'] ?? '');
    if (size == null || size <= 0) throw TransferError('Missing file size');
    if (size > TransferRules.maxFileBytes) throw TransferError('File is larger than 4 GB', status: 413);
    return (name: name, size: size);
  }

  File _part(String name, int size) => File(p.join(partDir, '${hash.sha1.convert(utf8.encode('$name|$size')).toString()}.part'));

  Future<void> _status(HttpRequest req) async {
    final (:name, :size) = _params(req);
    final existing = File(p.join(destDir, name));
    if (await existing.exists() && await existing.length() == size) {
      // Same name and size: the finish step compares contents.
      final part = _part(name, size);
      await _send(req, {'offset': await part.exists() ? await part.length() : 0, 'maybeDuplicate': true});
      return;
    }
    final part = _part(name, size);
    await _send(req, {'offset': await part.exists() ? await part.length() : 0});
  }

  Future<void> _checkSpace(int needed) async {
    final free = await freeBytes?.call();
    if (free != null && free - needed < TransferRules.reserveBytes) {
      throw TransferError('Not enough free space on $deviceName (needs ${_mb(needed)}, ${_mb(max(0, free - TransferRules.reserveBytes))} available)', status: 507);
    }
  }

  static String _mb(int b) => '${(b / 1048576).toStringAsFixed(b < 10485760 ? 1 : 0)} MB';

  Future<void> _upload(HttpRequest req) async {
    final (:name, :size) = _params(req);
    final offset = int.tryParse(req.uri.queryParameters['offset'] ?? '');
    final part = _part(name, size);
    final have = await part.exists() ? await part.length() : 0;
    if (offset == null || offset != have) {
      throw TransferError('Out of order; resume from $have', status: 409);
    }
    if (offset == 0) await _checkSpace(size);
    if (_active >= TransferRules.maxConcurrent) throw TransferError('Too many uploads at once', status: 429);
    final f = files.putIfAbsent(name, () => IncomingFile(name, size));
    if (f.state != 'receiving') {
      f.state = 'receiving';
      f.message = '';
    }
    _active++;
    var written = 0;
    final sink = part.openWrite(mode: FileMode.append);
    try {
      await for (final chunk in req) {
        written += chunk.length;
        if (written > TransferRules.maxChunkBytes || have + written > size) throw TransferError('Chunk too large', status: 413);
        sink.add(chunk);
      }
      await sink.flush();
    } finally {
      await sink.close();
      _active--;
    }
    f.received = have + written;
    _lastActivity = _clock();
    _changes.add(null);
    await _send(req, {'offset': f.received});
  }

  Future<void> _finish(HttpRequest req) async {
    final (:name, :size) = _params(req);
    final want = (req.uri.queryParameters['sha256'] ?? '').toLowerCase();
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(want)) throw TransferError('Missing checksum');
    final part = _part(name, size);
    final f = files.putIfAbsent(name, () => IncomingFile(name, size));
    if (!await part.exists() || await part.length() != size) throw TransferError('File is incomplete', status: 409);
    final got = (await hash.sha256.bind(part.openRead()).first).toString();
    if (got != want) {
      await part.delete();
      f
        ..state = 'failed'
        ..message = 'Damaged in transfer (checksum mismatch); send it again';
      _changes.add(null);
      throw TransferError(f.message, status: 422);
    }
    final head = await _head(part);
    final problem = TransferRules.contentProblem(name, head);
    if (problem != null) {
      await part.delete();
      f
        ..state = 'failed'
        ..message = problem;
      _changes.add(null);
      throw TransferError(problem, status: 415);
    }
    // Duplicate handling: identical file → skip; same name, different file → new name.
    var target = File(p.join(destDir, name));
    if (await target.exists()) {
      if (await target.length() == size && (await hash.sha256.bind(target.openRead()).first).toString() == got) {
        await part.delete();
        f
          ..state = 'duplicate'
          ..received = size
          ..savedPath = target.path
          ..message = 'Already on this device — skipped';
        _changes.add(null);
        await _send(req, {'state': 'duplicate'});
        return;
      }
      final base = p.basenameWithoutExtension(name), ext = p.extension(name);
      for (var i = 2;; i++) {
        target = File(p.join(destDir, '$base ($i)$ext'));
        if (!await target.exists()) break;
      }
    }
    // Final containment check before moving into place.
    if (!p.isWithin(p.canonicalize(destDir), p.canonicalize(target.path))) throw TransferError('Invalid path');
    await part.rename(target.path);
    f
      ..state = 'done'
      ..received = size
      ..savedPath = target.path
      ..message = target.path.endsWith(name) ? 'Saved' : 'Saved as ${p.basename(target.path)}';
    _changes.add(null);
    try {
      await onReceived?.call(f);
    } catch (_) {}
    await _send(req, {'state': 'done', 'savedAs': p.basename(target.path)});
  }

  static Future<Uint8List> _head(File f) async {
    final r = await f.open();
    try {
      return await r.read(64);
    } finally {
      await r.close();
    }
  }

  Future<void> _cancel(HttpRequest req) async {
    final (:name, :size) = _params(req);
    final part = _part(name, size);
    if (await part.exists()) await part.delete();
    final f = files[name];
    if (f != null && f.state == 'receiving') f.state = 'cancelled';
    _changes.add(null);
    await _send(req, {'ok': true});
  }
}
