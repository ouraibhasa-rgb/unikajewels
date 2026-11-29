import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../audio/dsp.dart';
import '../library/track.dart';
import 'media_engine.dart';

enum LoopMode { off, all, one }

/// Hook so OS media controls (lock screen, notification, headset, car) can
/// mirror and drive playback without the controller knowing the plugin.
abstract class SystemMediaBridge {
  void onTrackChanged(Track? track, int index, List<Track> queue);
  void onStateChanged({required bool playing, required Duration position, required Duration duration});
}

/// Receives fine-grained playback events (listening history, sync).
abstract class PlaybackObserver {
  void onPlaybackEvent(PlaybackEvent e);
}

enum PlaybackEventType { trackStart, play, pause, buffering, resumed, seek, ended, skip, stop }

class PlaybackEvent {
  const PlaybackEvent(this.type, this.track, this.position, {this.from, this.repeatOne = false});
  final PlaybackEventType type;
  final Track? track;
  final Duration position;

  /// For seeks: where the seek started.
  final Duration? from;
  final bool repeatOne;
}

/// Sleep timer: a fixed duration or "after the current track".
class SleepTimerState {
  const SleepTimerState({this.endsAt, this.endOfTrack = false});
  final DateTime? endsAt;
  final bool endOfTrack;
  bool get active => endsAt != null || endOfTrack;
}

/// Audio processing options applied through libmpv properties. Each is
/// only offered on engines that accept it (see [PlaybackController.applyAudio]).
class AudioSettings {
  const AudioSettings({this.gapless = true, this.replayGain = 'off', this.normalize = false, this.eq = 'flat'});
  final bool gapless;
  final String replayGain; // off | track | album
  final bool normalize;
  /// Legacy (≤1.1) EQ name; only read to migrate to Music Presets.
  final String eq;

  /// Builds the libmpv `af` value: Music Presets processing ([dsp]), then
  /// normalization, then the limiter. [normalizeAvailable] is false on
  /// Android, whose FFmpeg build lacks `dynaudnorm`.
  String filterChainFor({required bool normalizeAvailable, DspGraph? dsp}) {
    final parts = <String>[
      ...?dsp?.filters().where((f) => !f.startsWith('alimiter')),
      if (normalize && normalizeAvailable) 'dynaudnorm=f=250:g=15',
      if (dsp != null && dsp.limiter) ...dsp.filters().where((f) => f.startsWith('alimiter')),
    ];
    return parts.isEmpty ? '' : '@${DspGraph.label}:lavfi=[${parts.join(',')}]';
  }

  AudioSettings copyWith({bool? gapless, String? replayGain, bool? normalize, String? eq}) => AudioSettings(
        gapless: gapless ?? this.gapless,
        replayGain: replayGain ?? this.replayGain,
        normalize: normalize ?? this.normalize,
        eq: eq ?? this.eq,
      );

  Map<String, Object?> toJson() => {'g': gapless, 'rg': replayGain, 'n': normalize, 'eq': eq};

  static AudioSettings fromJson(Object? raw) {
    if (raw is! Map) return const AudioSettings();
    final rg = raw['rg'];
    final eq = raw['eq'];
    return AudioSettings(
      gapless: raw['g'] != false,
      replayGain: const {'off', 'track', 'album'}.contains(rg) ? rg as String : 'off',
      normalize: raw['n'] == true,
      eq: eq is String && migrateLegacyEq(eq) != null ? eq : 'flat',
    );
  }
}

/// Serializable snapshot to resume playback after a restart (and for
/// handoff). Uses stable track ids — never file paths.
class PlaybackSnapshot {
  const PlaybackSnapshot({
    required this.trackIds,
    required this.index,
    required this.position,
    required this.shuffle,
    required this.repeat,
    required this.volume,
    this.savedAt,
  });

  final List<String> trackIds;
  final int index;
  final Duration position;
  final bool shuffle;
  final LoopMode repeat;
  final double volume;
  final DateTime? savedAt;

  Map<String, Object?> toJson() => {
        'q': trackIds,
        'i': index,
        'p': position.inMilliseconds,
        's': shuffle,
        'r': repeat.name,
        'v': volume,
        'at': (savedAt ?? DateTime.now()).toUtc().toIso8601String(),
      };

  static PlaybackSnapshot? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final q = raw['q'], i = raw['i'], p = raw['p'];
    if (q is! List || i is! int || p is! int) return null;
    final ids = q.whereType<String>().toList();
    if (ids.isEmpty) return null;
    return PlaybackSnapshot(
      trackIds: ids,
      index: i.clamp(0, ids.length - 1),
      position: Duration(milliseconds: p < 0 ? 0 : p),
      shuffle: raw['s'] == true,
      repeat: LoopMode.values.firstWhere((m) => m.name == raw['r'], orElse: () => LoopMode.off),
      volume: raw['v'] is num ? (raw['v'] as num).toDouble().clamp(0, 100).toDouble() : 100,
      savedAt: raw['at'] is String ? DateTime.tryParse(raw['at'] as String) : null,
    );
  }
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
  final List<PlaybackObserver> observers = [];

  void _emit(PlaybackEventType type, {Duration? pos, Duration? from, Track? track}) {
    if (observers.isEmpty) return;
    final e = PlaybackEvent(type, track ?? current, pos ?? position.value, from: from, repeatOne: _repeat == LoopMode.one);
    for (final o in List.of(observers)) {
      try {
        o.onPlaybackEvent(e);
      } catch (_) {
        // An observer must never break playback.
      }
    }
  }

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

  /// Where a track actually plays from (local file, offline copy, hub or
  /// Subsonic stream). Returns null when it cannot play on this device now.
  String? Function(Track t)? resolveUri;

  /// Songs skipped by the last queue operation because no source was
  /// available (shown to the user, never silently dropped).
  int lastUnavailable = 0;

  String? _uriFor(Track t) => resolveUri == null ? t.uri : resolveUri!(t);

  /// Lazily created video surface (only when a video is shown).
  VideoController get videoController => _video ??= VideoController(player.nativePlayer!);

  /// False under test fakes, where no video surface exists.
  bool get canRenderVideo => player.nativePlayer != null;

  MediaEngine _create() {
    final p = _factory();
    // Saved audio settings and Music Presets apply from the first song
    // (previously they waited until the Audio menu was changed).
    scheduleMicrotask(() => applyAudio(_audio));
    _subs.addAll([
      p.playing.listen((v) {
        if (v != _playing && hasMedia) _emit(v ? PlaybackEventType.play : PlaybackEventType.pause);
        _playing = v;
        _emitState();
        notifyListeners();
      }),
      p.buffering.listen((v) {
        if (v != _buffering && hasMedia) _emit(v ? PlaybackEventType.buffering : PlaybackEventType.resumed);
        _buffering = v;
        notifyListeners();
      }),
      p.position.listen((v) {
        final prev = position.value;
        if (!_seeking && _repeat == LoopMode.one && hasMedia && prev > const Duration(seconds: 2) &&
            v < const Duration(milliseconds: 800) && _duration > Duration.zero) {
          // Repeat-one wrapped around: the previous run ended naturally.
          _emit(PlaybackEventType.ended, pos: _duration);
          _emit(PlaybackEventType.trackStart, pos: Duration.zero);
        }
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
      p.sampleRate.listen((sr) {
        if (sr == _sampleRate) return;
        _sampleRate = sr;
        // Bands depend on the sample rate; rebuild only if that changes them.
        if (_dsp != null && _dsp!.forSampleRate(sr).topology != _appliedTopology) {
          dspRebuilds++;
          applyAudio(_audio);
        }
      }),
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

  bool _userSkip = false;
  bool _seeking = false;
  final Map<String, Track> _pending = {}; // tracks added but not yet mirrored

  /// The engine owns queue order (it reorders on shuffle), so mirror it.
  void _onPlaylist(EnginePlaylist pl) {
    if (pl.ids.isEmpty) return;
    final byId = {for (final t in _queue) t.uri: t, ..._pending};
    final mapped = <Track>[];
    for (final id in pl.ids) {
      final t = byId[id];
      if (t == null) return; // Not our playlist (stale event).
      mapped.add(t);
    }
    final changedOrder = !listEquals(mapped, _queue);
    final changedIndex = pl.index != _index;
    if (!changedOrder && !changedIndex) return;
    final before = current;
    _queue = List.unmodifiable(mapped);
    _index = pl.index.clamp(0, _queue.length - 1);
    if (current != before) {
      _spokenCheck();
      if (before != null) {
        // Natural end if we were within 2 s of the end; otherwise a skip.
        final nearEnd = _duration > Duration.zero && _duration - position.value < const Duration(seconds: 2);
        _emit(_userSkip || !nearEnd ? PlaybackEventType.skip : PlaybackEventType.ended, track: before);
      }
      _userSkip = false;
      _emit(PlaybackEventType.trackStart, pos: Duration.zero);
      if (_sleep.endOfTrack && before != null) {
        _sleep = const SleepTimerState();
        pause();
      }
    }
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
    // Drop songs with no reachable source, keeping the chosen start song if
    // it can play (else the next playable one).
    final chosen = tracks[start.clamp(0, tracks.length - 1)];
    final playable = tracks.where((t) => _uriFor(t) != null).toList();
    lastUnavailable = tracks.length - playable.length;
    if (playable.isEmpty) {
      _error = 'None of these songs are available right now';
      notifyListeners();
      return;
    }
    final startIdx = playable.contains(chosen) ? playable.indexOf(chosen) : playable.indexWhere((t) => tracks.indexOf(t) > start).clamp(0, playable.length - 1);
    tracks = playable;
    start = startIdx;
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
    // (Creation is synchronous; the native texture attaches in the background.)
    if (_queue.any((t) => t.isVideo) && p.nativePlayer != null) videoController;
    await p.setShuffle(false);
    _emit(PlaybackEventType.trackStart, pos: Duration.zero);
    await p.open([for (final t in _queue) _uriFor(t)!], i, ids: [for (final t in _queue) t.uri]);
    await _applyRepeat();
    await _spokenCheck();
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
    if (hasMedia) _emit(PlaybackEventType.stop);
    await player.stop();
    _queue = const [];
    _index = -1;
    bridge?.onTrackChanged(null, -1, _queue);
    notifyListeners();
  }

  Future<void> next() async {
    if (!hasMedia) return;
    if (_index >= _queue.length - 1 && _repeat == LoopMode.off) return;
    _userSkip = true;
    await player.next();
  }

  /// Classic behaviour: restart the track unless we are near its start.
  Future<void> previous() async {
    if (!hasMedia) return;
    if (position.value > const Duration(seconds: 3) || _index == 0) {
      await player.seek(Duration.zero);
    } else {
      _userSkip = true;
      await player.previous();
    }
  }

  Future<void> jumpTo(int i) async {
    if (i < 0 || i >= _queue.length) return;
    if (i != _index) _userSkip = true;
    await player.jump(i);
  }

  Future<void> seek(Duration to) async {
    if (!hasMedia) return;
    final max = _duration > Duration.zero ? _duration : to;
    final clamped = to < Duration.zero ? Duration.zero : (to > max ? max : to);
    final from = position.value;
    _seeking = true;
    position.value = clamped;
    _emit(PlaybackEventType.seek, pos: clamped, from: from);
    try {
      await player.seek(clamped);
    } finally {
      _seeking = false;
    }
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

  // ------------------------------------------------------------ queue edits
  /// Inserts [tracks] right after the current item.
  Future<void> playNext(List<Track> tracks) async {
    if (tracks.isEmpty) return;
    if (!hasMedia) return playQueue(tracks, 0);
    tracks = tracks.where((t) => _uriFor(t) != null).toList();
    if (tracks.isEmpty) return;
    for (final t in tracks) {
      _pending[t.uri] = t;
    }
    // Capture positions up front: the mirrored queue may update mid-loop.
    final base = _queue.length;
    final insertAt = _index + 1;
    for (var k = 0; k < tracks.length; k++) {
      await player.add(_uriFor(tracks[k])!, id: tracks[k].uri);
      await player.move(base + k, insertAt + k);
    }
    _pending.clear();
  }

  /// Appends [tracks] to the end of the queue.
  Future<void> addToQueue(List<Track> tracks) async {
    if (tracks.isEmpty) return;
    if (!hasMedia) return playQueue(tracks, 0);
    for (final t in tracks.where((t) => _uriFor(t) != null)) {
      _pending[t.uri] = t;
      await player.add(_uriFor(t)!, id: t.uri);
    }
    _pending.clear();
  }

  Future<void> removeFromQueue(int i) async {
    if (i < 0 || i >= _queue.length || i == _index) return; // never yank the playing item
    await player.remove(i);
  }

  Future<void> moveInQueue(int from, int to) async {
    if (from < 0 || from >= _queue.length || to < 0 || to >= _queue.length || from == to) return;
    await player.move(from, to);
  }

  // ------------------------------------------------------------ sleep timer
  SleepTimerState _sleep = const SleepTimerState();
  Timer? _sleepTimer;
  SleepTimerState get sleepTimer => _sleep;

  void setSleepTimer(Duration? d, {bool endOfTrack = false, DateTime Function()? clock}) {
    _sleepTimer?.cancel();
    final now = (clock ?? DateTime.now)();
    if (endOfTrack) {
      _sleep = const SleepTimerState(endOfTrack: true);
    } else if (d == null || d <= Duration.zero) {
      _sleep = const SleepTimerState();
    } else {
      _sleep = SleepTimerState(endsAt: now.add(d));
      _sleepTimer = Timer(d, () {
        _sleep = const SleepTimerState();
        pause();
        notifyListeners();
      });
    }
    notifyListeners();
  }

  // ------------------------------------------------------- audio settings
  AudioSettings _audio = const AudioSettings();

  /// Overridable for tests.
  bool isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  AudioSettings get audio => _audio;

  /// Which options the engine accepted on the last apply (verified, not assumed).
  final Map<String, bool> audioSupport = {};

  Future<void> applyAudio(AudioSettings a) async {
    _audio = a;
    final p = player;
    audioSupport['gapless'] = await p.setOption('gapless-audio', a.gapless ? 'yes' : 'no');
    audioSupport['replayGain'] = await p.setOption('replaygain', a.replayGain == 'off' ? 'no' : a.replayGain);
    _spokenNow = _computeSpoken();
    final g = _spokenNow ? null : _dsp?.forSampleRate(_sampleRate);
    final eff = _spokenNow ? a.copyWith(normalize: false) : a;
    audioSupport['filters'] = await p.setOption('af', eff.filterChainFor(normalizeAvailable: !isAndroid, dsp: g));
    if (_speed != 1.0) await p.setOption('speed', _speed.toStringAsFixed(2));
    _appliedTopology = g?.topology;
    notifyListeners();
  }

  /// Sets the saved audio settings without creating the engine; they are
  /// applied when the engine starts.
  void primeAudio(AudioSettings a) => _audio = a;

  bool get hasEngine => _player != null;

  // ----------------------------------------------------- spoken audio
  /// True for audiobooks/podcasts. Music Presets and normalization are not
  /// applied to them unless [processSpoken] is on.
  bool Function(Track t)? isSpoken;
  bool processSpoken = false;
  bool _spokenNow = false;
  bool get spokenNow => _spokenNow;

  bool _computeSpoken() => current != null && (isSpoken?.call(current!) ?? false) && !processSpoken;

  Future<void> _spokenCheck() async {
    final s = _computeSpoken();
    if (s == _spokenNow) return;
    _spokenNow = s;
    if (_player != null) {
      dspRebuilds++;
      await applyAudio(_audio);
    }
  }

  // ------------------------------------------------------------ speed
  double _speed = 1.0;
  double get speed => _speed;

  /// Playback speed with pitch preserved (libmpv scaletempo).
  Future<bool> setSpeed(double s) async {
    _speed = s.clamp(0.5, 3.0);
    notifyListeners();
    if (_player == null) return true;
    final ok = await player.setOption('audio-pitch-correction', 'yes');
    return await player.setOption('speed', _speed.toStringAsFixed(2)) && ok;
  }

  // ---------------------------------------------------------- chapters
  /// Chapters embedded in the current file (e.g. M4B), from the engine.
  Future<List<({String title, Duration start})>> chapters() async {
    if (_player == null || !hasMedia) return const [];
    final n = int.tryParse(await player.getProperty('chapter-list/count') ?? '') ?? 0;
    final out = <({String title, Duration start})>[];
    for (var i = 0; i < n && i < 2000; i++) {
      final t = double.tryParse(await player.getProperty('chapter-list/$i/time') ?? '');
      if (t == null) continue;
      final title = await player.getProperty('chapter-list/$i/title');
      out.add((title: (title == null || title.isEmpty) ? 'Chapter ${i + 1}' : title, start: Duration(milliseconds: (t * 1000).round())));
    }
    return out;
  }

  // -------------------------------------------------------- Music Presets
  DspGraph? _dsp;
  String? _appliedTopology;
  int _sampleRate = 48000;
  int get sampleRate => _sampleRate;
  DspGraph? get dsp => _dsp;

  /// Rebuilds of the filter chain (topology changes) — exposed for tests.
  int dspRebuilds = 0;

  /// Applies Music Presets processing. Gain-only changes are sent as
  /// live filter commands, so music keeps playing without a rebuild; a
  /// change of topology (spatial on/off, limiter) rebuilds the chain.
  Future<void> setDsp(DspGraph? graph) async {
    _dsp = graph;
    if (_player == null) return; // applied when the engine is created
    if (_spokenNow) return; // spoken audio stays unprocessed (applied on the next music track)
    final g = graph?.forSampleRate(_sampleRate);
    if (g != null && _appliedTopology != null && g.topology == _appliedTopology && g.enabled) {
      var ok = true;
      for (final c in g.gainCommands()) {
        ok = await player.command(c) && ok;
      }
      if (ok) return;
    }
    dspRebuilds++;
    await applyAudio(_audio);
  }

  // ------------------------------------------------------- resume / handoff
  PlaybackSnapshot? snapshot() {
    if (!hasMedia) return null;
    return PlaybackSnapshot(
      trackIds: [for (final t in _queue) t.stableId],
      index: _index,
      position: position.value,
      shuffle: _shuffle,
      repeat: _repeat,
      volume: _volume,
      savedAt: DateTime.now(),
    );
  }

  /// Restores a snapshot without starting playback (unless [play]).
  /// Tracks that no longer resolve are dropped and reported.
  Future<List<String>> restore(PlaybackSnapshot s, Track? Function(String id) resolve, {bool play = false}) async {
    final tracks = <Track>[];
    final missing = <String>[];
    var idx = 0;
    for (var i = 0; i < s.trackIds.length; i++) {
      final t = resolve(s.trackIds[i]);
      if (t == null || _uriFor(t) == null) {
        missing.add(s.trackIds[i]);
        continue;
      }
      if (i == s.index) idx = tracks.length;
      tracks.add(t);
    }
    if (tracks.isEmpty) return missing;
    final currentMissing = missing.contains(s.trackIds[s.index]);
    _queue = List.unmodifiable(tracks);
    _index = idx.clamp(0, tracks.length - 1);
    _repeat = s.repeat;
    _volume = s.volume;
    final start = currentMissing ? Duration.zero : s.position;
    position.value = start;
    bridge?.onTrackChanged(current, _index, _queue);
    notifyListeners();
    final p = player;
    await p.open([for (final t in tracks) _uriFor(t)!], _index, play: play, start: start > Duration.zero ? start : null, ids: [for (final t in tracks) t.uri]);
    await p.setVolume(_volume);
    await _applyRepeat();
    if (s.shuffle) {
      _shuffle = true;
      await p.setShuffle(true);
    }
    await _spokenCheck();
    return missing;
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _player?.dispose();
    position.dispose();
    super.dispose();
  }
}
