import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import 'identity.dart';

class HubError implements Exception {
  HubError(this.message, {this.status = 0, this.offline = false});
  final String message;
  final int status;
  final bool offline;
  @override
  String toString() => message;
}

/// A paired hub as this device remembers it. The hub key is pinned at
/// pairing time; every response must be signed by it.
class HubLink {
  HubLink({
    required this.hubId,
    required this.hubName,
    required this.hubKeyB64,
    required this.addresses,
    required this.deviceId,
    this.method = 'Same network',
    this.lastSyncUtc = 0,
    this.pendingApproval = false,
  });

  final String hubId;
  String hubName;
  final String hubKeyB64;

  /// Base URLs tried in order: LAN, manual, private-network (e.g. Tailscale).
  final List<String> addresses;
  final String deviceId;
  String method;
  int lastSyncUtc;
  bool pendingApproval;

  Map<String, Object?> toJson() => {
        'id': hubId,
        'name': hubName,
        'key': hubKeyB64,
        'addr': addresses,
        'dev': deviceId,
        'm': method,
        'sync': lastSyncUtc,
        if (pendingApproval) 'pend': true,
      };

  static HubLink? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    try {
      return HubLink(
        hubId: raw['id'] as String,
        hubName: raw['name'] as String,
        hubKeyB64: raw['key'] as String,
        addresses: (raw['addr'] as List).whereType<String>().toList(),
        deviceId: raw['dev'] as String,
        method: (raw['m'] as String?) ?? 'Same network',
        lastSyncUtc: (raw['sync'] as int?) ?? 0,
        pendingApproval: raw['pend'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Parsed `rwpair://host:port?code=…&hub=…` QR payload.
class PairingTarget {
  PairingTarget(this.baseUrl, this.code, {this.expectedHubId});
  final String baseUrl;
  final String code;
  final String? expectedHubId;

  static PairingTarget? parse(String s) {
    final u = Uri.tryParse(s.trim());
    if (u == null || u.scheme != 'rwpair' || u.host.isEmpty) return null;
    final code = u.queryParameters['code'];
    if (code == null) return null;
    return PairingTarget('http://${u.host}:${u.hasPort ? u.port : 47810}', code, expectedHubId: u.queryParameters['hub']);
  }
}

class HubClient {
  HubClient(this.identity, {http.Client? client, Duration? timeout})
      : _c = client ?? http.Client(),
        _timeout = timeout ?? const Duration(seconds: 8);

  final DeviceIdentity identity;
  final http.Client _c;
  final Duration _timeout;
  int clockOffsetMs = 0; // server - local, learned from skew errors

  static String normalizeBase(String s) {
    var b = s.trim();
    if (!b.startsWith('http://') && !b.startsWith('https://')) b = 'http://$b';
    if (!RegExp(r':\d+').hasMatch(Uri.parse(b).authority)) b = '$b:47810';
    return b.replaceAll(RegExp(r'/+$'), '');
  }

  Future<Map<String, Object?>> _verified(http.Response r, String hubKeyB64, String nonce) async {
    final sig = r.headers['x-rw-hub-sig'];
    if (sig == null || !await DeviceIdentity.verify([...utf8.encode('RW-RESP\n$nonce\n'), ...r.bodyBytes], sig, base64Url.decode(hubKeyB64))) {
      throw HubError('Response was not signed by the paired hub — refusing to trust it.', status: r.statusCode);
    }
    final j = (jsonDecode(utf8.decode(r.bodyBytes)) as Map).cast<String, Object?>();
    if (r.statusCode >= 400) throw HubError('${j['error'] ?? 'Hub error'}', status: r.statusCode);
    return j;
  }

  /// Pair using a code shown on the hub. Verifies the hub's identity
  /// (signature and, when scanned from a QR code, the expected hub id).
  Future<HubLink> pair(String baseUrl, String code, {required String name, required String type, String? expectedHubId}) async {
    final base = normalizeBase(baseUrl);
    http.Response info;
    try {
      info = await _c.get(Uri.parse('$base/info')).timeout(_timeout);
    } catch (e) {
      throw HubError('Could not reach $base. Check the address, that both devices are on the same network (guest Wi-Fi often blocks this), or use a private network address.', offline: true);
    }
    final hubKey = (jsonDecode(info.body) as Map)['hubKey'] as String;
    final infoJ = await _verified(info, hubKey, '');
    final hubId = infoJ['id'] as String;
    if (DeviceIdentity.fingerprint(base64Url.decode(hubKey)) != hubId) throw HubError('Hub identity does not match its key.');
    if (expectedHubId != null && expectedHubId != hubId) throw HubError('This is not the hub from the QR code (identity mismatch).');
    final start = await _c.post(Uri.parse('$base/pair/start'),
        body: jsonEncode({'code': code, 'publicKey': identity.publicKeyB64, 'name': name, 'type': type})).timeout(_timeout);
    final sj = await _verified(start, hubKey, '');
    final nonce = sj['nonce'] as String;
    final sig = await identity.sign(utf8.encode('RW-PAIR\n$nonce\n${code.toUpperCase().replaceAll(RegExp(r'[^0-9A-Z]'), '').replaceAll('O', '0').replaceAll('I', '1').replaceAll('L', '1')}\n$hubId'));
    final fin = await _c.post(Uri.parse('$base/pair/finish'), body: jsonEncode({'nonce': nonce, 'signature': sig})).timeout(_timeout);
    final fj = await _verified(fin, hubKey, '');
    return HubLink(
      hubId: hubId,
      hubName: '${fj['hubName']}',
      hubKeyB64: hubKey,
      addresses: [base],
      deviceId: identity.id,
      method: _methodFor(base),
      pendingApproval: fj['status'] == 'pending',
    );
  }

  static String _methodFor(String base) {
    final host = Uri.parse(base).host;
    if (host.endsWith('.ts.net') || host.startsWith('100.')) return 'Private network (Tailscale)';
    if (host.startsWith('192.168.') || host.startsWith('10.') || RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(host) || host.endsWith('.local') || host == '127.0.0.1' || host == 'localhost') {
      return 'Same network';
    }
    return 'Manual address';
  }

  String _nonce() => base64Url.encode(List.generate(12, (_) => Random.secure().nextInt(256)));

  /// Signed request, trying each known address. Retries once after a
  /// clock-skew answer using the hub's time.
  Future<Map<String, Object?>> call(HubLink link, String method, String path, [Object? body]) async {
    HubError? last;
    for (final base in link.addresses) {
      for (var attempt = 0; attempt < 2; attempt++) {
        final bytes = body == null ? <int>[] : utf8.encode(jsonEncode(body));
        final nonce = _nonce();
        final time = DateTime.now().toUtc().millisecondsSinceEpoch + clockOffsetMs;
        final sig = await identity.sign(requestSigningBytes(method, path, time, nonce, bytes));
        final headers = {'x-rw-device': identity.id, 'x-rw-time': '$time', 'x-rw-nonce': nonce, 'x-rw-sig': sig, 'content-type': 'application/json'};
        http.Response r;
        try {
          final uri = Uri.parse('$base$path');
          r = method == 'GET' ? await _c.get(uri, headers: headers).timeout(_timeout) : await _c.post(uri, headers: headers, body: bytes).timeout(_timeout);
        } catch (e) {
          last = HubError('${link.hubName} is offline or unreachable', offline: true);
          break;
        }
        try {
          return await _verified(r, link.hubKeyB64, nonce);
        } on HubError catch (e) {
          if (e.status == 401 && e.message == 'Clock skew' && attempt == 0) {
            final st = (jsonDecode(r.body) as Map)['serverTime'];
            if (st is int) clockOffsetMs = st - DateTime.now().toUtc().millisecondsSinceEpoch;
            continue;
          }
          rethrow;
        }
      }
    }
    throw last ?? HubError('No address for ${link.hubName}', offline: true);
  }

  Future<String> streamToken(HubLink link) async => (await call(link, 'POST', '/stream-token'))['token'] as String;

  static String streamUrl(String base, String trackId, String token, {String? format}) =>
      '$base/stream/$trackId?t=${Uri.encodeQueryComponent(token)}${format == null ? '' : '&format=$format'}';
}
