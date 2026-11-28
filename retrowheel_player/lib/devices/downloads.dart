import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as hash;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

class OfflineItem {
  OfflineItem({required this.trackId, required this.path, required this.size, this.sha256 = '', this.pinned = false, this.complete = false, this.lastUsedUtc = 0});
  final String trackId;
  final String path;
  int size;
  String sha256;
  bool pinned;
  bool complete;
  int lastUsedUtc;

  Map<String, Object?> toJson() => {'t': trackId, 'p': path, 's': size, 'h': sha256, 'pin': pinned, 'ok': complete, 'u': lastUsedUtc};
  static OfflineItem? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    try {
      return OfflineItem(
          trackId: raw['t'] as String, path: raw['p'] as String, size: raw['s'] as int, sha256: (raw['h'] as String?) ?? '', pinned: raw['pin'] == true, complete: raw['ok'] == true, lastUsedUtc: (raw['u'] as int?) ?? 0);
    } catch (_) {
      return null;
    }
  }
}

class DownloadResult {
  DownloadResult(this.ok, this.message, {this.resumedFrom = 0});
  final bool ok;
  final String message;
  final int resumedFrom;
}

/// Offline copies: resumable (HTTP Range), integrity-checked (SHA-256),
/// quota-limited, Wi-Fi-only on request. Pinned items are never evicted.
class DownloadManager {
  DownloadManager(this.dir, {http.Client? client, this.quotaBytes = 4 * 1024 * 1024 * 1024, this.wifiOnly = true, Future<bool> Function()? onWifi})
      : _c = client ?? http.Client(),
        _onWifi = onWifi ?? (() async => true);

  final String dir;
  final http.Client _c;
  int quotaBytes;
  bool wifiOnly;
  final Future<bool> Function() _onWifi;
  final Map<String, OfflineItem> items = {};

  File get _index => File(p.join(dir, 'index.json'));

  Future<void> load() async {
    await Directory(dir).create(recursive: true);
    if (!await _index.exists()) return;
    try {
      for (final it in (jsonDecode(await _index.readAsString()) as List).map(OfflineItem.tryFromJson).whereType<OfflineItem>()) {
        items[it.trackId] = it;
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    final tmp = File('${_index.path}.tmp');
    await tmp.writeAsString(jsonEncode(items.values.map((i) => i.toJson()).toList()));
    await tmp.rename(_index.path);
  }

  int get usedBytes => items.values.where((i) => i.complete).fold(0, (a, i) => a + i.size);

  String? localPath(String trackId) {
    final it = items[trackId];
    if (it == null || !it.complete) return null;
    if (!File(it.path).existsSync()) return null;
    it.lastUsedUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
    return it.path;
  }

  bool isAvailable(String trackId) => localPath(trackId) != null;

  Future<void> setPinned(String trackId, bool pinned) async {
    final it = items[trackId];
    if (it == null) return;
    it.pinned = pinned;
    await _save();
  }

  /// Frees space by removing least-recently-used *unpinned* copies.
  Future<int> evictFor(int needBytes) async {
    var freed = 0;
    final candidates = items.values.where((i) => i.complete && !i.pinned).toList()..sort((a, b) => a.lastUsedUtc.compareTo(b.lastUsedUtc));
    for (final it in candidates) {
      if (usedBytes + needBytes <= quotaBytes) break;
      try {
        await File(it.path).delete();
      } catch (_) {}
      items.remove(it.trackId);
      freed += it.size;
    }
    await _save();
    return freed;
  }

  Future<void> remove(String trackId) async {
    final it = items.remove(trackId);
    if (it != null) {
      for (final f in [it.path, '${it.path}.part']) {
        try {
          await File(f).delete();
        } catch (_) {}
      }
    }
    await _save();
  }

  /// Downloads (or resumes) one track. [expectedSha] comes from the hub.
  Future<DownloadResult> download(String trackId, String url, {required int size, required String ext, String expectedSha = '', bool pin = false}) async {
    if (wifiOnly && !await _onWifi()) return DownloadResult(false, 'Waiting for Wi-Fi (Wi-Fi-only downloads are on)');
    final existing = items[trackId];
    if (existing != null && existing.complete && File(existing.path).existsSync()) {
      if (pin && !existing.pinned) await setPinned(trackId, true);
      return DownloadResult(true, 'Already downloaded');
    }
    if (usedBytes + size > quotaBytes) {
      await evictFor(size);
      if (usedBytes + size > quotaBytes) return DownloadResult(false, 'Not enough offline storage (quota ${quotaBytes ~/ (1024 * 1024)} MB). Unpin or remove downloads.');
    }
    final safeExt = RegExp(r'^[a-z0-9]{1,5}$').hasMatch(ext) ? ext : 'bin';
    final path = p.join(dir, '$trackId.$safeExt');
    final part = File('$path.part');
    final have = await part.exists() ? await part.length() : 0;
    final req = http.Request('GET', Uri.parse(url));
    if (have > 0 && have < size) req.headers['range'] = 'bytes=$have-';
    http.StreamedResponse r;
    try {
      r = await _c.send(req).timeout(const Duration(seconds: 15));
    } catch (_) {
      return DownloadResult(false, 'Source unreachable — will resume later', resumedFrom: have);
    }
    if (r.statusCode == 416) {
      // Partial file is complete or invalid; restart cleanly.
      await part.delete();
      return DownloadResult(false, 'Restarting download');
    }
    if (r.statusCode != 200 && r.statusCode != 206) return DownloadResult(false, 'Source answered ${r.statusCode}');
    final append = r.statusCode == 206 && have > 0;
    final raf = await part.open(mode: append ? FileMode.append : FileMode.write);
    var interrupted = false;
    try {
      await for (final chunk in r.stream) {
        await raf.writeFrom(chunk);
      }
    } catch (_) {
      interrupted = true; // keep what arrived; the next attempt resumes from it
    } finally {
      await raf.flush();
      await raf.close();
    }
    if (interrupted) {
      items[trackId] = OfflineItem(trackId: trackId, path: path, size: size, pinned: pin);
      await _save();
      return DownloadResult(false, 'Interrupted — will resume', resumedFrom: append ? have : 0);
    }
    final got = await part.length();
    if (got < size) {
      items[trackId] = OfflineItem(trackId: trackId, path: path, size: size, pinned: pin);
      await _save();
      return DownloadResult(false, 'Interrupted at ${(100 * got / size).round()}% — will resume', resumedFrom: append ? have : 0);
    }
    final digest = (await hash.sha256.bind(part.openRead()).first).toString();
    if (expectedSha.isNotEmpty && digest != expectedSha) {
      await part.delete();
      items.remove(trackId);
      await _save();
      return DownloadResult(false, 'Integrity check failed — download discarded');
    }
    await part.rename(path);
    items[trackId] = OfflineItem(trackId: trackId, path: path, size: got, sha256: digest, pinned: pin, complete: true, lastUsedUtc: DateTime.now().toUtc().millisecondsSinceEpoch);
    await _save();
    return DownloadResult(true, 'Downloaded', resumedFrom: append ? have : 0);
  }

  /// Re-hashes every completed copy. Returns ids whose files are missing
  /// or corrupted (and marks them incomplete).
  Future<List<String>> verifyAll([Iterable<String>? only]) async {
    final bad = <String>[];
    for (final it in items.values.where((i) => only == null || only.contains(i.trackId)).toList()) {
      final f = File(it.path);
      if (!it.complete || !await f.exists()) {
        bad.add(it.trackId);
        it.complete = false;
        continue;
      }
      if (it.sha256.isNotEmpty) {
        final d = (await hash.sha256.bind(f.openRead()).first).toString();
        if (d != it.sha256) {
          bad.add(it.trackId);
          it.complete = false;
        }
      }
    }
    await _save();
    return bad;
  }
}
