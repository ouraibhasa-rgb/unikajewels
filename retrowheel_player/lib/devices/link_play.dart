import 'dart:collection';

import '../library/track.dart';
import '../player/playback_controller.dart';
import 'link_protocol.dart';

export 'link_protocol.dart';

/// The playing device's Music Presets, as seen by Link & Play. The preset
/// always runs on the device that produces the sound.
class SoundTarget {
  const SoundTarget({required this.describe, required this.select, required this.setBypass});
  final Map<String, Object?> Function() describe;

  /// Returns an error message, or null when applied.
  final String? Function(String id) select;
  final void Function(bool on) setBypass;
}

/// Runs remote commands on the playing device. Authoritative for
/// staleness, duplicates and expiry (the hub checks too, but the player
/// has the real queue).
class LinkPlayExecutor {
  LinkPlayExecutor(this.playback, this.lookup, {int Function()? now}) : _now = now ?? (() => DateTime.now().toUtc().millisecondsSinceEpoch) {
    playback.addListener(_observe);
    _observe();
  }

  final PlaybackController playback;
  final Track? Function(String stableId) lookup;
  final int Function() _now;

  /// Whether this device accepts Link & Play commands (opt-in).
  bool enabled = false;

  /// This device's Music Presets (null where there is no audio processing).
  SoundTarget? sound;
  String deviceName = 'this device';

  int stateVersion = 0;
  int queueVersion = 0;
  List<Track> _lastQueue = const [];
  String _lastSig = '';
  final LinkedHashMap<String, CommandAck> _done = LinkedHashMap();

  void _observe() {
    if (!identical(playback.queue, _lastQueue)) {
      _lastQueue = playback.queue;
      queueVersion++;
    }
    final sig = '${playback.current?.stableId}|${playback.index}|${playback.playing}|${playback.volume.round()}|${playback.shuffle}|${playback.repeat}|$queueVersion';
    if (sig != _lastSig) {
      _lastSig = sig;
      stateVersion++;
    }
  }

  /// State published to controllers (no file paths).
  Map<String, Object?> state() {
    _observe();
    final c = playback.current;
    return {
      'stateVersion': stateVersion,
      'queueVersion': queueVersion,
      'playing': playback.playing,
      'title': c?.title,
      'artist': c?.displayArtist,
      'trackId': c?.stableId,
      'index': playback.index,
      'queue': [for (final t in playback.queue.take(200)) {'id': t.stableId, 'title': t.title}],
      'positionMs': playback.position.value.inMilliseconds,
      'durationMs': playback.duration.inMilliseconds,
      'volume': playback.volume.round(),
      'shuffle': playback.shuffle,
      'repeat': playback.repeat.name,
      'sound': sound?.describe(),
      'at': _now(),
    };
  }

  CommandAck _ack(String id, AckStatus s, [String reason = '']) {
    _observe();
    final a = CommandAck(id, s, reason: reason, stateVersion: stateVersion, queueVersion: queueVersion);
    _done[id] = a;
    while (_done.length > 500) {
      _done.remove(_done.keys.first);
    }
    return a;
  }

  Future<CommandAck> run(RemoteCommand c) async {
    final prev = _done[c.id];
    if (prev != null) return prev; // duplicate delivery: same answer, no re-apply
    if (!enabled) return _ack(c.id, AckStatus.rejected, 'Link & Play is turned off on $deviceName');
    if (_now() > c.expiresAt) return _ack(c.id, AckStatus.expired, 'Arrived too late and was ignored');
    _observe();
    if (LinkCommands.indexBased.contains(c.type) && c.queueVersion != queueVersion) {
      return _ack(c.id, AckStatus.stale, 'Up Next changed — refresh and try again');
    }
    final a = c.args;
    List<Track> tracks() => [for (final id in (a['trackIds'] as List).cast<String>()) ?lookup(id)];
    switch (c.type) {
      case 'play':
        await playback.play();
      case 'pause':
        await playback.pause();
      case 'toggle':
        await (playback.playing ? playback.pause() : playback.play());
      case 'next':
        await playback.next();
      case 'previous':
        await playback.previous();
      case 'volume':
        await playback.setVolume((a['level'] as int).toDouble());
      case 'volume_up':
        await playback.setVolume(playback.volume + 10);
      case 'volume_down':
        await playback.setVolume(playback.volume - 10);
      case 'seek':
        await playback.seek(Duration(milliseconds: a['positionMs'] as int));
      case 'shuffle':
        if (playback.shuffle != a['on']) await playback.toggleShuffle();
      case 'repeat':
        for (var i = 0; i < 3 && playback.repeat.name != a['mode']; i++) {
          await playback.cycleRepeat();
        }
      case 'play_queue' || 'enqueue' || 'play_next':
        final list = tracks();
        final wanted = (a['trackIds'] as List).length;
        if (list.isEmpty) return _ack(c.id, AckStatus.rejected, 'None of these songs are available to $deviceName. Songs stored only on your phone must be on the hub first.');
        if (c.type == 'play_queue') {
          await playback.playQueue(list, ((a['start'] as int?) ?? 0).clamp(0, list.length - 1));
          await playback.play();
        } else if (c.type == 'enqueue') {
          await playback.addToQueue(list);
        } else {
          await playback.playNext(list);
        }
        if (list.length < wanted) return _ack(c.id, AckStatus.applied, '${wanted - list.length} songs are not available to $deviceName and were skipped');
      case 'remove':
        final i = a['index'] as int;
        if (i == playback.index) return _ack(c.id, AckStatus.rejected, 'Cannot remove the song that is playing');
        if (i >= playback.queue.length) return _ack(c.id, AckStatus.stale, 'Up Next changed — refresh and try again');
        await playback.removeFromQueue(i);
      case 'move':
        final n = playback.queue.length;
        if ((a['from'] as int) >= n || (a['to'] as int) >= n) return _ack(c.id, AckStatus.stale, 'Up Next changed — refresh and try again');
        await playback.moveInQueue(a['from'] as int, a['to'] as int);
      case 'sound_preset':
        final t = sound;
        if (t == null) return _ack(c.id, AckStatus.rejected, '$deviceName cannot change its sound');
        final why = t.select(a['id'] as String);
        if (why != null) return _ack(c.id, AckStatus.rejected, why);
      case 'sound_bypass':
        final t = sound;
        if (t == null) return _ack(c.id, AckStatus.rejected, '$deviceName cannot change its sound');
        t.setBypass(a['on'] as bool);
      default:
        return _ack(c.id, AckStatus.rejected, 'Unsupported command');
    }
    return _ack(c.id, AckStatus.applied);
  }

  void dispose() => playback.removeListener(_observe);
}
