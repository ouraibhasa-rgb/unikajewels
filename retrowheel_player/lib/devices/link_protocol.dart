import 'dart:collection';
import 'dart:math';

/// Link & Play: one device (usually a TV) plays; phones, tablets and
/// computers send it commands through the paired hub. The player owns
/// playback, so closing the controller never stops the music.
///
/// Protocol rules (pure Dart, shared by hub, player and controller):
/// * every command has a unique id chosen by the sender; duplicates are
///   answered with the first result and never applied twice;
/// * commands expire (default 10 s, max 30 s) so a late command cannot
///   surprise anyone;
/// * index-based queue edits carry the queue version the sender saw and
///   are refused as `stale` if the queue changed since;
/// * the player publishes a state version that increases on every change;
/// * guests may only play/pause/skip/adjust volume; owners may edit the
///   queue and replace what is playing.
class LinkCommands {
  static const guest = {'play', 'pause', 'toggle', 'next', 'previous', 'volume', 'volume_up', 'volume_down'};
  static const owner = {...guest, 'seek', 'shuffle', 'repeat', 'play_queue', 'enqueue', 'play_next', 'remove', 'move', 'sound_preset', 'sound_bypass'};
  static const indexBased = {'remove', 'move'};
  static const defaultTtlMs = 10000;
  static const maxTtlMs = 30000;
  static const maxTracks = 500;
}

class RemoteCommand {
  RemoteCommand({required this.id, required this.type, this.args = const {}, this.from = '', required this.issuedAt, required this.expiresAt, this.queueVersion});

  final String id;
  final String type;
  final Map<String, Object?> args;
  final String from;
  final int issuedAt;
  final int expiresAt;

  /// Queue version the sender saw (required for index-based edits).
  final int? queueVersion;

  static String newId() {
    final r = Random.secure();
    return List.generate(12, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  /// Validates shape and arguments; returns an error message or null.
  static String? validate(Map<String, Object?> j, {required bool isGuest}) {
    final id = j['id'], type = j['type'];
    if (id is! String || !RegExp(r'^[A-Za-z0-9_-]{8,64}$').hasMatch(id)) return 'Bad command id';
    if (type is! String || !LinkCommands.owner.contains(type)) return 'Unsupported command';
    if (isGuest && !LinkCommands.guest.contains(type)) return 'Guests can only play, pause, skip and change volume';
    final a = j['args'] is Map ? (j['args'] as Map).cast<String, Object?>() : const <String, Object?>{};
    bool intIn(String k, int lo, int hi) => a[k] is int && (a[k] as int) >= lo && (a[k] as int) <= hi;
    bool ids() => a['trackIds'] is List && (a['trackIds'] as List).isNotEmpty && (a['trackIds'] as List).length <= LinkCommands.maxTracks && (a['trackIds'] as List).every((e) => e is String && e.length <= 64);
    final ok = switch (type) {
      'seek' => intIn('positionMs', 0, 24 * 3600 * 1000),
      'volume' => intIn('level', 0, 100),
      'shuffle' => a['on'] is bool,
      'repeat' => const {'off', 'all', 'one'}.contains(a['mode']),
      'play_queue' => ids() && (a['start'] == null || intIn('start', 0, LinkCommands.maxTracks)),
      'enqueue' || 'play_next' => ids(),
      'remove' => intIn('index', 0, 100000),
      'move' => intIn('from', 0, 100000) && intIn('to', 0, 100000),
      'sound_preset' => a['id'] is String && RegExp(r'^[a-z0-9_]{1,40}$').hasMatch(a['id'] as String),
      'sound_bypass' => a['on'] is bool,
      _ => true,
    };
    if (!ok) return 'Bad arguments for $type';
    if (LinkCommands.indexBased.contains(type) && j['queueVersion'] is! int) return 'Queue edits need the queue version you saw';
    final ttl = j['ttlMs'];
    if (ttl != null && (ttl is! int || ttl <= 0 || ttl > LinkCommands.maxTtlMs)) return 'Bad expiry';
    return null;
  }

  Map<String, Object?> toJson() => {'id': id, 'type': type, 'args': args, 'from': from, 'issuedAt': issuedAt, 'expiresAt': expiresAt, if (queueVersion != null) 'queueVersion': queueVersion};

  static RemoteCommand? tryFromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], type = j['type'], at = j['issuedAt'], exp = j['expiresAt'];
    if (id is! String || type is! String || at is! int || exp is! int) return null;
    return RemoteCommand(
        id: id, type: type, args: j['args'] is Map ? (j['args'] as Map).cast<String, Object?>() : const {}, from: '${j['from'] ?? ''}', issuedAt: at, expiresAt: exp, queueVersion: j['queueVersion'] as int?);
  }
}

enum AckStatus { applied, rejected, expired, stale }

class CommandAck {
  CommandAck(this.id, this.status, {this.reason = '', this.stateVersion = 0, this.queueVersion = 0});
  final String id;
  final AckStatus status;
  final String reason;
  final int stateVersion;
  final int queueVersion;

  Map<String, Object?> toJson() => {'id': id, 'status': status.name, 'reason': reason, 'stateVersion': stateVersion, 'queueVersion': queueVersion};
  static CommandAck? tryFromJson(Object? j) {
    if (j is! Map || j['id'] is! String) return null;
    final st = AckStatus.values.where((s) => s.name == j['status']).firstOrNull;
    if (st == null) return null;
    return CommandAck(j['id'] as String, st, reason: '${j['reason'] ?? ''}', stateVersion: (j['stateVersion'] as int?) ?? 0, queueVersion: (j['queueVersion'] as int?) ?? 0);
  }
}

/// Sliding-window rate limiter keyed by device (or address).
class RateLimiter {
  RateLimiter(this.max, this.window, {int Function()? now}) : _now = now ?? (() => DateTime.now().millisecondsSinceEpoch);
  final int max;
  final Duration window;
  final int Function() _now;
  final Map<String, Queue<int>> _hits = {};

  bool allow(String key) {
    final t = _now();
    final q = _hits.putIfAbsent(key, Queue.new);
    while (q.isNotEmpty && t - q.first >= window.inMilliseconds) {
      q.removeFirst();
    }
    if (q.length >= max) return false;
    q.addLast(t);
    if (_hits.length > 5000) _hits.removeWhere((_, v) => v.isEmpty);
    return true;
  }
}

