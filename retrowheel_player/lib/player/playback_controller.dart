import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../library/track.dart';
import 'media_engine.dart';

enum LoopMode { off, all, one }

/// Hook so OS media controls (lock screen, notification, headset, car) can
/// mirror and drive playback without the controller knowing the plugin.
abstract class SystemMediaBridge {
  void onTrackChanged(Track? track, int index, List<Track> queue);
  void onStateChanged({required bool playing, required Duration position, required Duration duration});
}

/// Single source of truth for playback, backed by libmpv via media_kit,
/// which decodes essentially every audio/video format (FFmpeg inside).
class PlaybackController extends ChangeNotifier {
  PlaybackController({MediaEngine Function()? engineFactory}) : _factory = engineFactory ?? MpvEngine.new;

  final MediaEngine Function() _factory;
  MediaEngine? _player;
  VideoController? _video;
  final List<StreamSubscription<dynamic>> _subs = [];
  SystemMediaBridge? bridge;

  List<Track> _queue = const [];
  int _index = -1;
  bool _playing = false;
  bool _buffering = false;
  Duration _duration = Duration.zero;
  double _volume = 100;
  bool _shuffle = false;
  LoopMode _repeat = LoopMode.off;
  String? _error;
  Duration _errorAt = Duration.zero;

  /// High-frequency position updates live in their own notifier so the
  /// whole UI does not rebuild ~10x per second.
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);

  List<Track> get queue => _queue;
  int get index => _index;
  Track? get current => (_index >= 0 && _index < _queue.length) ? _queue[_index] : null;
  bool get hasMedia => current != null;
  bool get playing => _playing;
  bool get buffering => _buffering;
  Duration get duration => _duration;
  double get volume => _volume;
  bool get shuffle => _shuffle;
  LoopMode get repeat => _repeat;
  String? get error => _error;

  MediaEngine get player => _player ??= _create();

  /// Lazily created video surface (only when a video is shown).
  VideoController get videoController => _video ??= VideoController(player.nativePlayer!);

  /// False under test fakes, where no video surface exists.
  bool get canRenderVideo => player.nativePlayer != null;

  MediaEngine _create() {
    final p = _factory();
    _subs.addAll([
      p.playing.listen((v) {
        _playing = v;
        _emitState();
        notifyListeners();
      }),
      p.buffering.listen((v) {
        _buffering = v;
        notifyListeners();
      }),
      p.position.listen((v) {
        position.value = v;
        // libmpv reports some recoverable problems (e.g. a hardware decoder
        // probe failing before software fallback) as errors. If playback
        // keeps advancing, the file is fine: clear the warning.
        if (_error != null && v - _errorAt > const Duration(seconds: 1)) {
          _error = null;
          notifyListeners();
        }
        _emitState();
      }),
      p.duration.listen((v) {
        _duration = v;
        _emitState();
        notifyListeners();
      }),
      p.volume.listen((v) {
        _volume = v;
        notifyListeners();
      }),
      p.playlist.listen(_onPlaylist),
      p.error.listen((e) {
        // Output-device hiccups (e.g. Bluetooth headset disconnecting) are
        // not decode failures; don't flag the file as unplayable for them.
        if (isDeviceError(e)) return;
        _error = e;
        _errorAt = position.value;
        notifyListeners();
      }),
    ]);
    return p;
  }

  /// The engine owns queue order (it reorders on shuffle), so mirror it.
  void _onPlaylist(EnginePlaylist pl) {
    if (pl.ids.isEmpty) return;
    final byId = {for (final t in _queue) t.uri: t};
    final mapped = <Track>[];
    for (final id in pl.ids) {
      final t = byId[id];
      if (t == null) return; // Not our playlist (stale event).
      mapped.add(t);
    }
    final changedOrder = !listEquals(mapped, _queue);
    final changedIndex = pl.index != _index;
    if (!changedOrder && !changedIndex) return;
    _queue = List.unmodifiable(mapped);
    _index = pl.index.clamp(0, _queue.length - 1);
    if (changedIndex) _error = null;
    bridge?.onTrackChanged(current, _index, _queue);
    notifyListeners();
  }

  @visibleForTesting
  static bool isDeviceError(String e) {
    final l = e.toLowerCase();
    return l.contains('audio device') || l.contains('audio output') || l.contains('ao:');
  }

  DateTime _lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
  void _emitState({bool force = false}) {
    final now = DateTime.now();
    if (!force && now.difference(_lastEmit) < const Duration(milliseconds: 900)) return;
    _lastEmit = now;
    bridge?.onStateChanged(playing: _playing, position: position.value, duration: _duration);
  }

  /// Replaces the queue and starts at [start].
  Future<void> playQueue(List<Track> tracks, int start, {bool shuffle = false}) async {
    if (tracks.isEmpty) return;
    var list = List<Track>.of(tracks);
    var i = start.clamp(0, list.length - 1);
    if (shuffle) {
      list.shuffle(Random());
      i = 0;
    }
    _queue = List.unmodifiable(list);
    _index = i;
    _error = null;
    _shuffle = false;
    bridge?.onTrackChanged(current, _index, _queue);
    notifyListeners();
    final p = player;
    // Attach the video surface *before* opening, so the very first video
    // renders frames instead of starting audio-only.
    if (_queue.any((t) => t.isVideo) && p.nativePlayer != null) {
      try {
        await videoController.platform.future.timeout(const Duration(seconds: 3));
      } catch (_) {
        // Surface not ready in time; playback still proceeds.
      }
    }
    await p.setShuffle(false);
    await p.open([for (final t in _queue) t.uri], i);
    await _applyRepeat();
  }

  Future<void> playPause() async {
    if (!hasMedia) return;
    await player.playOrPause();
  }

  Future<void> play() async {
    if (hasMedia) await player.play();
  }

  Future<void> pause() async {
    if (_player != null) await player.pause();
  }

  Future<void> stop() async {
    if (_player == null) return;
    await player.stop();
    _queue = const [];
    _index = -1;
    bridge?.onTrackChanged(null, -1, _queue);
    notifyListeners();
  }

  Future<void> next() async {
    if (!hasMedia) return;
    if (_index >= _queue.length - 1 && _repeat == LoopMode.off) return;
    await player.next();
  }

  /// Classic behaviour: restart the track unless we are near its start.
  Future<void> previous() async {
    if (!hasMedia) return;
    if (position.value > const Duration(seconds: 3) || _index == 0) {
      await player.seek(Duration.zero);
    } else {
      await player.previous();
    }
  }

  Future<void> jumpTo(int i) async {
    if (i < 0 || i >= _queue.length) return;
    await player.jump(i);
  }

  Future<void> seek(Duration to) async {
    if (!hasMedia) return;
    final max = _duration > Duration.zero ? _duration : to;
    final clamped = to < Duration.zero ? Duration.zero : (to > max ? max : to);
    position.value = clamped;
    await player.seek(clamped);
  }

  Future<void> seekBy(Duration d) => seek(position.value + d);

  Future<void> setVolume(double v) async {
    _volume = v.clamp(0, 100).toDouble();
    notifyListeners();
    await player.setVolume(_volume);
  }

  Future<void> toggleShuffle() async {
    _shuffle = !_shuffle;
    notifyListeners();
    if (_player != null) await player.setShuffle(_shuffle);
  }

  Future<void> cycleRepeat() async {
    _repeat = LoopMode.values[(_repeat.index + 1) % LoopMode.values.length];
    notifyListeners();
    await _applyRepeat();
  }

  Future<void> _applyRepeat() async {
    if (_player == null) return;
    await player.setLoop(switch (_repeat) {
      LoopMode.off => EngineLoop.none,
      LoopMode.all => EngineLoop.all,
      LoopMode.one => EngineLoop.one,
    });
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player?.dispose();
    position.dispose();
    super.dispose();
  }
}
