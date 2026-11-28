import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hash;
import 'package:path/path.dart' as p;

import '../insights/listen_models.dart';
import '../library/scanner_core.dart';
import '../library/track.dart';
import '../sync/playlist_crdt.dart';
import 'hub_models.dart';
import 'identity.dart';
import 'link_protocol.dart';

/// Personal Music Hub: a narrowly scoped, authenticated music service.
///
/// * Serves only files under the configured music folders.
/// * Devices pair with a short-lived, single-use code bound to their key.
/// * Every API request is signed by the device key; streams use short-lived
///   tokens that are re-checked against the registry (revocation is
///   immediate).
/// * JSON responses are signed by the hub key so clients can detect a
///   spoofed hub. LAN traffic is not encrypted — use an existing private
///   network (e.g. Tailscale/WireGuard) for remote access.
/// * Runs headless (bin/hub.dart) or inside the desktop app.
class HubServer {
  HubServer({
    required this.dataDir,
    required this.musicDirs,
    this.name = 'Music Hub',
    this.port = 47810,
    this.requireApproval = false,
    this.codeTtl = const Duration(minutes: 5),
    this.log = _noLog,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final String dataDir;
  final List<String> musicDirs;
  final String name;
  final int port;
  final bool requireApproval;
  final Duration codeTtl;
  final void Function(String) log;
  final DateTime Function() _clock;
  static void _noLog(String _) {}

  late DeviceIdentity identity;
  late List<int> _secret;
  HttpServer? _server;
  final Map<String, PairedDevice> devices = {};
  final Map<String, PairedDevice> pendingApproval = {};
  final Map<String, PairingCode> _codes = {};
  final Map<String, ({String pk, String code, String name, String type})> _pairNonces = {};
  final Map<String, int> _seenNonces = {};
  final Map<String, Track> _tracks = {}; // stableId → track (uri = local path)
  final Map<String, String> _hashes = {};
  late PlaylistCrdt playlists;
  final Map<String, ListenSession> _history = {};
  String _libraryEtag = '';

  // Playback ownership (handoff) state.
  int epoch = 0;
  String? owner;
  Map<String, Object?>? lastSnapshot;
  int lastStateAt = 0;
  final Map<int, Map<String, Object?>> _handoffs = {};
  final Map<String, List<RemoteCommand>> _remote = {}; // target → undelivered
  final Map<String, ({String from, CommandAck? ack, int at})> _commands = {}; // id → result
  final Map<String, Map<String, Object?>> _remoteState = {}; // player → last state
  late final RateLimiter _apiLimit = RateLimiter(240, const Duration(minutes: 1), now: () => _now);
  late final RateLimiter _cmdLimit = RateLimiter(30, const Duration(seconds: 10), now: () => _now);
  late final RateLimiter _pairLimit = RateLimiter(20, const Duration(minutes: 1), now: () => _now);

  int get boundPort => _server?.port ?? port;
  int get _now => _clock().toUtc().millisecondsSinceEpoch;

  // ---------------------------------------------------------- lifecycle
  Future<void> start({InternetAddress? address}) async {
    await Directory(dataDir).create(recursive: true);
    await _loadState();
    await rescan();
    _server = await HttpServer.bind(address ?? InternetAddress.anyIPv4, port);
    _server!.autoCompress = false;
    _server!.listen(_handle, onError: (_) {});
    log('Hub "$name" listening on port $boundPort · id ${DeviceIdentity.display(identity.id)}');
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  File get _stateFile => File(p.join(dataDir, 'hub.json'));

  Future<void> _loadState() async {
    Map<String, Object?> j = {};
    if (await _stateFile.exists()) {
      try {
        j = jsonDecode(await _stateFile.readAsString()) as Map<String, Object?>;
      } catch (_) {}
    }
    final seed = j['seed'] as String?;
    identity = seed != null ? await DeviceIdentity.fromSeed(base64Url.decode(seed)) : await DeviceIdentity.generate();
    _secret = j['secret'] is String ? base64Url.decode(j['secret'] as String) : List.generate(32, (_) => Random.secure().nextInt(256));
    devices.clear();
    for (final d in (j['devices'] as List? ?? const []).map(PairedDevice.tryFromJson).whereType<PairedDevice>()) {
      devices[d.id] = d;
    }
    playlists = PlaylistCrdt('hub_${identity.id.substring(4, 12)}');
    for (final o in (j['playlistOps'] as List? ?? const []).map(PlaylistOp.tryFromJson).whereType<PlaylistOp>()) {
      playlists.apply(o);
    }
    for (final s in (j['history'] as List? ?? const []).map(ListenSession.tryFromJson).whereType<ListenSession>()) {
      _history[s.id] = s;
    }
    await _saveState();
  }

  Future<void> _saveState() async {
    final tmp = File('${_stateFile.path}.tmp');
    await tmp.writeAsString(jsonEncode({
      'seed': base64Url.encode(await identity.seed()),
      'secret': base64Url.encode(_secret),
      'devices': devices.values.map((d) => d.toJson()).toList(),
      'playlistOps': playlists.log.map((o) => o.toJson()).toList(),
      'history': _history.values.map((s) => s.toJson()).toList(),
    }));
    await tmp.rename(_stateFile.path); // atomic replace
  }

  Future<int> rescan() async {
    final found = await scanRoots(musicDirs);
    _tracks.clear();
    for (final t in found) {
      // Same song in several formats: serve the largest (usually lossless).
      final prev = _tracks[t.stableId];
      if (prev == null || File(t.uri).lengthSync() > File(prev.uri).lengthSync()) _tracks[t.stableId] = t;
    }
    _libraryEtag = hash.sha1.convert(utf8.encode(_tracks.keys.toList().join(','))).toString().substring(0, 16);
    log('Indexed ${_tracks.length} files');
    return _tracks.length;
  }

  // ------------------------------------------------------------ pairing
  /// Creates a single-use code (shown on the hub's own screen/console).
  PairingCode newPairingCode({String role = 'owner'}) {
    const alphabet = '23456789ABCDEFGHJKMNPQRSTVWXYZ';
    final r = Random.secure();
    final code = List.generate(8, (_) => alphabet[r.nextInt(alphabet.length)]).join();
    final pc = PairingCode(code, _now + codeTtl.inMilliseconds, role: role == 'guest' ? 'guest' : 'owner');
    _codes[code] = pc;
    return pc;
  }

  /// Payload for a QR code: everything needed to connect, plus the hub
  /// fingerprint the client must see.
  String pairingUri(PairingCode c, String host) => 'rwpair://$host:$boundPort?code=${c.code}&hub=${identity.id}';

  Future<void> approve(String deviceId) async {
    final d = pendingApproval.remove(deviceId);
    if (d == null) return;
    devices[d.id] = d;
    await _saveState();
    log('Approved ${d.name} (${DeviceIdentity.display(d.id)})');
  }

  Future<bool> revoke(String deviceId) async {
    final removed = devices.remove(deviceId) != null;
    pendingApproval.remove(deviceId);
    if (removed) {
      if (owner == deviceId) owner = null;
      await _saveState();
      log('Revoked $deviceId');
    }
    return removed;
  }

  Future<void> rename(String deviceId, String newName) async {
    final d = devices[deviceId];
    if (d == null) return;
    d.name = newName.trim().isEmpty ? d.name : newName.trim().substring(0, min(60, newName.trim().length));
    await _saveState();
  }

  // ------------------------------------------------------------- tokens
  String issueStreamToken(String deviceId, {Duration ttl = const Duration(hours: 6)}) {
    final payload = base64Url.encode(utf8.encode(jsonEncode({'d': deviceId, 'e': _now + ttl.inMilliseconds})));
    final mac = hash.Hmac(hash.sha256, _secret).convert(utf8.encode(payload)).toString();
    return '$payload.$mac';
  }

  String? _checkStreamToken(String? token) {
    if (token == null) return null;
    final parts = token.split('.');
    if (parts.length != 2) return null;
    final mac = hash.Hmac(hash.sha256, _secret).convert(utf8.encode(parts[0])).toString();
    if (!_constEq(mac, parts[1])) return null;
    try {
      final j = jsonDecode(utf8.decode(base64Url.decode(parts[0]))) as Map;
      if ((j['e'] as int) < _now) return null;
      final d = j['d'] as String;
      return devices.containsKey(d) ? d : null; // revoked devices fail immediately
    } catch (_) {
      return null;
    }
  }

  static bool _constEq(String a, String b) {
    if (a.length != b.length) return false;
    var r = 0;
    for (var i = 0; i < a.length; i++) {
      r |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return r == 0;
  }

  // ------------------------------------------------------------ routing
  Future<void> _handle(HttpRequest req) async {
    try {
      final path = req.uri.path;
      if (path.startsWith('/stream/') || path.startsWith('/hash/')) return await _stream(req);
      final body = await _readBody(req);
      if (req.method == 'GET' && path == '/info') {
        return await _json(req, {'hub': true, 'id': identity.id, 'name': name, 'version': 1, 'hubKey': identity.publicKeyB64, 'approval': requireApproval, 'time': _now});
      }
      if (path.startsWith('/pair/') && !_pairLimit.allow(req.connectionInfo?.remoteAddress.address ?? '?')) {
        return await _err(req, 429, 'Too many pairing attempts — wait a minute');
      }
      if (req.method == 'POST' && path == '/pair/start') return await _pairStart(req, body);
      if (req.method == 'POST' && path == '/pair/finish') return await _pairFinish(req, body);
      final device = await _authenticate(req, body);
      if (device == null) return;
      if (!_apiLimit.allow(device.id)) return await _err(req, 429, 'Too many requests — slow down');
      device.lastSeenUtc = _now;
      device.address = req.connectionInfo?.remoteAddress.address ?? '';
      final j = body.isEmpty ? <String, Object?>{} : (jsonDecode(utf8.decode(body)) as Map).cast<String, Object?>();
      switch ('${req.method} $path') {
        case 'GET /library':
          return await _json(req, {
            'etag': _libraryEtag,
            'tracks': [
              for (final t in _tracks.values)
                {
                  'id': t.stableId,
                  'title': t.title,
                  'artist': t.artist,
                  'album': t.album,
                  if (t.albumArtist.isNotEmpty) 'albumArtist': t.albumArtist,
                  if (t.genre.isNotEmpty) 'genre': t.genre,
                  if (t.discNo != null) 'disc': t.discNo,
                  if (t.trackNo != null) 'track': t.trackNo,
                  if (t.year != null) 'year': t.year,
                  if (t.durationMs != null) 'durationMs': t.durationMs,
                  'kind': t.kind.name,
                  'ext': p.extension(t.uri).replaceFirst('.', ''),
                  'size': File(t.uri).existsSync() ? File(t.uri).lengthSync() : 0,
                },
            ],
          });
        case 'POST /stream-token':
          final tok = issueStreamToken(device.id);
          return await _json(req, {'token': tok, 'expiresInMs': const Duration(hours: 6).inMilliseconds});
        case 'GET /devices':
          return await _json(req, {
            'hub': {'id': identity.id, 'name': name},
            'owner': owner,
            'devices': [
              for (final d in devices.values) {...d.toJson()..remove('pk'), 'online': _now - d.lastSeenUtc < 90000},
            ],
          });
        case 'POST /devices/rename':
          final id = j['id'] as String? ?? device.id;
          if (id != device.id) return await _err(req, 403, 'Devices can rename only themselves; rename others on the hub.');
          await rename(id, '${j['name'] ?? ''}');
          return await _json(req, {'ok': true});
        case 'POST /devices/unpair':
          await revoke(device.id);
          return await _json(req, {'ok': true});
        case 'POST /sync/playlists':
          var applied = 0;
          for (final o in (j['ops'] as List? ?? const []).map(PlaylistOp.tryFromJson).whereType<PlaylistOp>()) {
            if (playlists.apply(o)) applied++;
          }
          if (applied > 0) await _saveState();
          final have = ((j['have'] as List?) ?? const []).whereType<String>().toSet();
          return await _json(req, {'applied': applied, 'ops': playlists.missingFor(have).map((o) => o.toJson()).toList()});
        case 'POST /sync/history':
          var added = 0;
          for (final s in (j['sessions'] as List? ?? const []).map(ListenSession.tryFromJson).whereType<ListenSession>()) {
            if (_history.putIfAbsent(s.id, () => s) == s) added++;
          }
          if (added > 0) await _saveState();
          final have = ((j['have'] as List?) ?? const []).whereType<String>().toSet();
          return await _json(req, {'added': added, 'sessions': [for (final s in _history.values) if (!have.contains(s.id)) s.toJson()]});
        case 'POST /playback/state':
          // Only the current owner (or anyone when nobody owns playback) may publish.
          if (owner != null && owner != device.id) return await _json(req, {'owner': owner, 'epoch': epoch, 'accepted': false});
          owner = device.id;
          lastSnapshot = (j['snapshot'] as Map?)?.cast<String, Object?>();
          lastStateAt = _now;
          return await _json(req, {'owner': owner, 'epoch': epoch, 'accepted': true});
        case 'GET /playback/state':
          return await _json(req, {'owner': owner, 'epoch': epoch, 'snapshot': lastSnapshot, 'updatedAt': lastStateAt});
        case 'POST /handoff':
          final target = j['target'] as String?;
          if (target == null || !devices.containsKey(target)) return await _err(req, 404, 'Unknown target device');
          final e = ++epoch;
          _handoffs[e] = {'epoch': e, 'from': device.id, 'target': target, 'snapshot': j['snapshot'], 'state': 'pending', 'at': _now};
          return await _json(req, {'epoch': e});
        case 'GET /handoff/pending':
          final mine = _handoffs.values.where((h) => h['target'] == device.id && h['state'] == 'pending' && _now - (h['at'] as int) < 60000).toList();
          return await _json(req, {'handoff': mine.isEmpty ? null : mine.last});
        case 'POST /handoff/ack':
          final h = _handoffs[j['epoch']];
          if (h == null || h['target'] != device.id) return await _err(req, 404, 'No such handoff');
          if (h['state'] != 'pending') return await _err(req, 409, 'Handoff already ${h['state']}');
          h['state'] = 'accepted';
          owner = device.id;
          return await _json(req, {'owner': owner, 'epoch': h['epoch']});
        case 'POST /handoff/fail':
          final h = _handoffs[j['epoch']];
          if (h == null || h['target'] != device.id) return await _err(req, 404, 'No such handoff');
          h['state'] = 'failed';
          h['reason'] = '${j['reason'] ?? 'unknown'}'.substring(0, min(200, '${j['reason'] ?? 'unknown'}'.length));
          return await _json(req, {'ok': true});
        case 'GET /handoff/status':
          final h = _handoffs[int.tryParse(req.uri.queryParameters['epoch'] ?? '')];
          if (h == null || h['from'] != device.id) return await _err(req, 404, 'No such handoff');
          return await _json(req, {'state': h['state'], 'reason': h['reason'], 'owner': owner});
        case 'POST /devices/role':
          if (device.isGuest) return await _err(req, 403, 'Only owners can change roles');
          final d = devices[j['id']];
          if (d == null) return await _err(req, 404, 'Unknown device');
          d.role = j['role'] == 'guest' ? 'guest' : 'owner';
          await _saveState();
          return await _json(req, {'ok': true, 'role': d.role});
        case 'POST /remote':
          final target = j['target'] as String?;
          if (target == null || !devices.containsKey(target)) return await _err(req, 404, 'Unknown device');
          if (!_cmdLimit.allow(device.id)) return await _err(req, 429, 'Too many commands — slow down');
          // v1 clients send {command}; map them to the v2 shape.
          final cmd = j['type'] != null ? j : {'id': RemoteCommand.newId(), 'type': j['command']};
          if (j['type'] == null && !const {'play', 'pause', 'next', 'previous', 'volume_up', 'volume_down'}.contains(j['command'])) {
            return await _err(req, 400, 'Unsupported command');
          }
          final problem = RemoteCommand.validate(cmd, isGuest: device.isGuest);
          if (problem != null) return await _err(req, device.isGuest && problem.startsWith('Guests') ? 403 : 400, problem);
          final id = cmd['id'] as String;
          final seen = _commands[id];
          if (seen != null) {
            if (seen.from != device.id) return await _err(req, 409, 'Command id already used');
            return await _json(req, {'queued': true, 'id': id, 'duplicate': true, 'ack': seen.ack?.toJson()});
          }
          final ttl = (cmd['ttlMs'] as int?) ?? LinkCommands.defaultTtlMs;
          final rc = RemoteCommand(
              id: id, type: cmd['type'] as String, args: cmd['args'] is Map ? (cmd['args'] as Map).cast<String, Object?>() : const {},
              from: device.id, issuedAt: _now, expiresAt: _now + ttl, queueVersion: cmd['queueVersion'] as int?);
          (_remote[target] ??= []).add(rc);
          _commands[id] = (from: device.id, ack: null, at: _now);
          if (_commands.length > 2000) _commands.remove(_commands.keys.first);
          return await _json(req, {'queued': true, 'id': id});
        case 'GET /remote/pending':
          final list = _remote.remove(device.id) ?? const <RemoteCommand>[];
          final live = <Map<String, Object?>>[];
          for (final c in list) {
            if (_now > c.expiresAt) {
              final prev = _commands[c.id];
              if (prev != null) _commands[c.id] = (from: prev.from, ack: CommandAck(c.id, AckStatus.expired, reason: 'The device did not pick it up in time'), at: _now);
            } else {
              live.add({...c.toJson(), 'command': c.type}); // 'command' for v1 players
            }
          }
          return await _json(req, {'commands': live});
        case 'POST /remote/ack':
          final ack = CommandAck.tryFromJson(j);
          final prev = ack == null ? null : _commands[ack.id];
          if (ack == null || prev == null) return await _err(req, 404, 'Unknown command');
          _commands[ack.id] = (from: prev.from, ack: ack, at: _now);
          return await _json(req, {'ok': true});
        case 'GET /remote/status':
          final c = _commands[req.uri.queryParameters['id']];
          if (c == null || c.from != device.id) return await _err(req, 404, 'Unknown command');
          return await _json(req, {'ack': c.ack?.toJson(), 'pending': c.ack == null});
        case 'POST /remote/state':
          final st = (j['state'] as Map?)?.cast<String, Object?>();
          if (st == null) return await _err(req, 400, 'Missing state');
          final prev = _remoteState[device.id];
          // Ignore out-of-order publishes.
          if (prev != null && (prev['stateVersion'] as int? ?? 0) > (st['stateVersion'] as int? ?? 0) && prev['boot'] == st['boot']) {
            return await _json(req, {'ok': false, 'reason': 'older state'});
          }
          _remoteState[device.id] = {...st, 'receivedAt': _now};
          return await _json(req, {'ok': true});
        case 'GET /remote/state':
          final st = _remoteState[req.uri.queryParameters['device']];
          if (st == null) return await _err(req, 404, 'That device has not shared its playback yet');
          return await _json(req, {'state': st, 'online': _now - (st['receivedAt'] as int) < 30000});
      }
      return await _err(req, 404, 'Not found');
    } catch (e) {
      try {
        await _err(req, 500, 'Server error');
      } catch (_) {}
    }
  }

  Future<List<int>> _readBody(HttpRequest req) async {
    final b = BytesBuilder();
    await for (final chunk in req) {
      b.add(chunk);
      if (b.length > 8 * 1024 * 1024) throw const HttpException('Body too large');
    }
    return b.takeBytes();
  }

  Future<PairedDevice?> _authenticate(HttpRequest req, List<int> body) async {
    final id = req.headers.value('x-rw-device');
    final time = int.tryParse(req.headers.value('x-rw-time') ?? '');
    final nonce = req.headers.value('x-rw-nonce');
    final sig = req.headers.value('x-rw-sig');
    final d = id == null ? null : devices[id];
    if (d == null || time == null || nonce == null || sig == null) {
      final pending = id != null && pendingApproval.containsKey(id);
      await _err(req, 401, pending ? 'Waiting for approval on the hub' : 'Not paired (or revoked)');
      return null;
    }
    // Clock differences: report server time so the client can correct.
    if ((time - _now).abs() > 300000) {
      await _err(req, 401, 'Clock skew', extra: {'serverTime': _now});
      return null;
    }
    _seenNonces.removeWhere((_, t) => _now - t > 600000);
    if (_seenNonces.containsKey('$id:$nonce')) {
      await _err(req, 401, 'Replayed request');
      return null;
    }
    final ok = await DeviceIdentity.verify(requestSigningBytes(req.method, req.uri.toString(), time, nonce, body), sig, base64Url.decode(d.publicKeyB64));
    if (!ok) {
      await _err(req, 401, 'Bad signature');
      return null;
    }
    _seenNonces['$id:$nonce'] = _now;
    return d;
  }

  Future<void> _pairStart(HttpRequest req, List<int> body) async {
    final j = (jsonDecode(utf8.decode(body)) as Map).cast<String, Object?>();
    final code = normalizeCode('${j['code'] ?? ''}');
    final pk = j['publicKey'] as String?;
    final pc = _codes[code];
    if (pc == null || pk == null) return await _err(req, 403, 'Invalid pairing code');
    if (pc.used) return await _err(req, 403, 'This code was already used');
    if (_now > pc.expiresAtUtc) return await _err(req, 403, 'This code has expired');
    if (++pc.attempts > 5) {
      pc.used = true;
      return await _err(req, 429, 'Too many attempts — create a new code');
    }
    final nonce = base64Url.encode(List.generate(18, (_) => Random.secure().nextInt(256)));
    _pairNonces[nonce] = (pk: pk, code: code, name: '${j['name'] ?? 'Device'}', type: '${j['type'] ?? 'phone'}');
    return await _json(req, {'nonce': nonce, 'hubId': identity.id, 'hubName': name});
  }

  Future<void> _pairFinish(HttpRequest req, List<int> body) async {
    final j = (jsonDecode(utf8.decode(body)) as Map).cast<String, Object?>();
    final pend = _pairNonces.remove(j['nonce']);
    if (pend == null) return await _err(req, 403, 'Unknown or used pairing session');
    final pc = _codes[pend.code];
    if (pc == null || pc.used || _now > pc.expiresAtUtc) return await _err(req, 403, 'This code has expired or was already used');
    // Proof that the caller holds the private key it is registering.
    final msg = utf8.encode('RW-PAIR\n${j['nonce']}\n${pend.code}\n${identity.id}');
    final pkBytes = base64Url.decode(pend.pk);
    if (!await DeviceIdentity.verify(msg, '${j['signature']}', pkBytes)) return await _err(req, 403, 'Key proof failed');
    pc.used = true; // single use, even if approval is still pending
    final id = DeviceIdentity.fingerprint(pkBytes);
    final dev = PairedDevice(
      id: id,
      name: pend.name.substring(0, min(60, pend.name.length)),
      type: deviceTypes.contains(pend.type) ? pend.type : 'phone',
      publicKeyB64: pend.pk,
      pairedAtUtc: _now,
      role: pc.role,
    );
    if (requireApproval) {
      pendingApproval[id] = dev;
      log('Pairing request from "${dev.name}" — fingerprint ${DeviceIdentity.display(id)}. Approve with: approve $id');
      return await _json(req, {'status': 'pending', 'deviceId': id, 'hubId': identity.id, 'hubName': name, 'hubKey': identity.publicKeyB64});
    }
    devices[id] = dev;
    await _saveState();
    log('Paired "${dev.name}" — fingerprint ${DeviceIdentity.display(id)}');
    return await _json(req, {'status': 'paired', 'deviceId': id, 'hubId': identity.id, 'hubName': name, 'hubKey': identity.publicKeyB64});
  }

  // ------------------------------------------------------------ streaming
  Future<void> _stream(HttpRequest req) async {
    final res = req.response;
    final dev = _checkStreamToken(req.uri.queryParameters['t']);
    if (dev == null) return await _err(req, 401, 'Stream token invalid, expired or revoked');
    final id = req.uri.pathSegments.length > 1 ? req.uri.pathSegments[1] : '';
    final t = _tracks[id];
    if (t == null) return await _err(req, 404, 'Unknown track');
    final file = File(t.uri);
    // Only files we indexed under the configured roots are ever served.
    if (!musicDirs.any((d) => p.isWithin(p.canonicalize(d), p.canonicalize(file.path)))) return await _err(req, 403, 'Forbidden');
    if (!await file.exists()) return await _err(req, 410, 'File no longer exists on the hub');
    if (req.uri.pathSegments.first == 'hash') {
      final h = _hashes[id] ??= (await hash.sha256.bind(file.openRead()).first).toString();
      return await _json(req, {'sha256': h, 'size': await file.length(), 'ext': p.extension(file.path).replaceFirst('.', '').toLowerCase()});
    }
    final format = req.uri.queryParameters['format'];
    if (format != null && format != 'original') return await _transcode(req, file, format);
    final len = await file.length();
    res.headers.set('accept-ranges', 'bytes');
    res.headers.set('x-rw-source', 'original');
    res.headers.contentType = ContentType.parse(_mime(file.path));
    var start = 0, end = len - 1;
    final range = req.headers.value('range');
    if (range != null) {
      final m = RegExp(r'bytes=(\d*)-(\d*)').firstMatch(range);
      if (m != null) {
        if (m.group(1)!.isEmpty && m.group(2)!.isNotEmpty) {
          start = max(0, len - int.parse(m.group(2)!));
        } else {
          start = int.tryParse(m.group(1)!) ?? 0;
          if (m.group(2)!.isNotEmpty) end = min(len - 1, int.parse(m.group(2)!));
        }
        if (start >= len || start > end) {
          res.statusCode = 416;
          res.headers.set('content-range', 'bytes */$len');
          await res.close();
          return;
        }
        res.statusCode = 206;
        res.headers.set('content-range', 'bytes $start-$end/$len');
      }
    }
    res.contentLength = end - start + 1;
    if (req.method == 'HEAD') {
      await res.close();
      return;
    }
    await res.addStream(file.openRead(start, end + 1));
    await res.close();
  }

  /// Optional server-side transcoding (needs `ffmpeg` on the hub's PATH).
  /// Transcoded streams are not seekable by byte range and are labelled.
  Future<void> _transcode(HttpRequest req, File file, String format) async {
    const formats = {'opus128': ['-c:a', 'libopus', '-b:a', '128k', '-f', 'ogg'], 'mp3_192': ['-c:a', 'libmp3lame', '-b:a', '192k', '-f', 'mp3']};
    final args = formats[format];
    if (args == null) return await _err(req, 400, 'Unsupported format');
    Process proc;
    try {
      proc = await Process.start('ffmpeg', ['-v', 'error', '-i', file.path, '-vn', ...args, 'pipe:1']);
    } catch (_) {
      return await _err(req, 501, 'Transcoding unavailable: ffmpeg not installed on the hub');
    }
    final res = req.response;
    res.headers.set('x-rw-source', 'transcoded:$format');
    res.headers.contentType = ContentType.parse(format.startsWith('opus') ? 'audio/ogg' : 'audio/mpeg');
    await res.addStream(proc.stdout);
    await res.close();
  }

  static String _mime(String path) => switch (p.extension(path).toLowerCase()) {
        '.mp3' => 'audio/mpeg',
        '.flac' => 'audio/flac',
        '.m4a' || '.aac' => 'audio/mp4',
        '.ogg' || '.oga' || '.opus' => 'audio/ogg',
        '.wav' => 'audio/wav',
        '.mp4' || '.m4v' => 'video/mp4',
        '.mkv' => 'video/x-matroska',
        '.webm' => 'video/webm',
        _ => 'application/octet-stream',
      };

  // ----------------------------------------------------------- responses
  Future<void> _json(HttpRequest req, Object body, {int status = 200}) async {
    final bytes = utf8.encode(jsonEncode(body));
    final res = req.response;
    res.statusCode = status;
    res.headers.contentType = ContentType.json;
    // Bind the signature to the request nonce so responses can't be replayed.
    final nonce = req.headers.value('x-rw-nonce') ?? '';
    res.headers.set('x-rw-hub-sig', await identity.sign([...utf8.encode('RW-RESP\n$nonce\n'), ...bytes]));
    res.add(bytes);
    await res.close();
  }

  Future<void> _err(HttpRequest req, int status, String message, {Map<String, Object?> extra = const {}}) =>
      _json(req, {'error': message, ...extra}, status: status);
}
