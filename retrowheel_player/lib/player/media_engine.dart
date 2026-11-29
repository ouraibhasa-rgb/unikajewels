import 'package:media_kit/media_kit.dart' hide Track;

/// One entry of the engine's playlist: the item id we gave it, plus order.
class EnginePlaylist {
  const EnginePlaylist(this.ids, this.index);
  final List<String> ids;
  final int index;
}

enum EngineLoop { none, all, one }

/// The decoding/playback backend. Production uses libmpv (media_kit);
/// tests substitute an in-memory fake.
abstract class MediaEngine {
  Stream<bool> get playing;
  Stream<bool> get buffering;
  Stream<Duration> get position;
  Stream<Duration> get duration;
  Stream<double> get volume;
  Stream<EnginePlaylist> get playlist;
  Stream<String> get error;

  /// Sample rate of the audio being decoded (Hz), when known.
  Stream<int> get sampleRate;

  /// Opens [uris] at [index]. [start] seeks the first item (resume).
  /// [ids] (default: the uris) identify items in playlist events, so a
  /// resolved stream URL still maps back to the library track.
  Future<void> open(List<String> uris, int index, {bool play = true, Duration? start, List<String>? ids});

  /// Queue editing. [move] uses *final index* semantics.
  Future<void> add(String uri, {String? id});
  Future<void> remove(int index);
  Future<void> move(int from, int to);

  /// Raw engine option (libmpv property). Returns false if unsupported.
  Future<bool> setOption(String name, String value);

  /// Raw engine command (e.g. libmpv `af-command`). False if unsupported.
  Future<bool> command(List<String> args);

  /// Raw engine property (libmpv), or null when unavailable.
  Future<String?> getProperty(String name);
  Future<void> playOrPause();
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> next();
  Future<void> previous();
  Future<void> jump(int index);
  Future<void> seek(Duration to);
  Future<void> setVolume(double v);
  Future<void> setShuffle(bool on);
  Future<void> setLoop(EngineLoop mode);
  Future<void> dispose();

  /// The underlying libmpv player (for video surfaces); null in fakes.
  Player? get nativePlayer;
}

/// libmpv + FFmpeg via media_kit: decodes a wide range of audio and video
/// codec/container on Android, iOS, macOS, Windows, Linux (HTML5 on web).
class MpvEngine implements MediaEngine {
  MpvEngine() : _p = Player(configuration: const PlayerConfiguration(title: 'RetroWheel'));

  final Player _p;

  @override
  Player get nativePlayer => _p;

  @override
  Stream<bool> get playing => _p.stream.playing;
  @override
  Stream<bool> get buffering => _p.stream.buffering;
  @override
  Stream<Duration> get position => _p.stream.position;
  @override
  Stream<Duration> get duration => _p.stream.duration;
  @override
  Stream<double> get volume => _p.stream.volume;
  @override
  Stream<String> get error => _p.stream.error;
  @override
  Stream<int> get sampleRate => _p.stream.audioParams.map((a) => a.sampleRate ?? 0).where((r) => r > 0).distinct();
  @override
  Stream<EnginePlaylist> get playlist => _p.stream.playlist.map((pl) => EnginePlaylist(
        [for (final m in pl.medias) (m.extras?['id'] as String?) ?? m.uri],
        pl.index,
      ));

  @override
  Future<void> open(List<String> uris, int index, {bool play = true, Duration? start, List<String>? ids}) => _p.open(
      Playlist([
        for (var i = 0; i < uris.length; i++)
          Media(uris[i], extras: {'id': ids?[i] ?? uris[i]}, start: i == index ? start : null),
      ], index: index),
      play: play);
  @override
  Future<void> add(String uri, {String? id}) => _p.add(Media(uri, extras: {'id': id ?? uri}));
  @override
  Future<void> remove(int index) => _p.remove(index);
  @override
  Future<void> move(int from, int to) => _p.move(from, to > from ? to + 1 : to); // mpv inserts *before* target
  @override
  Future<bool> setOption(String name, String value) async {
    // NativePlayer (libmpv) exposes setProperty; the web player does not.
    // Called dynamically so the web build never links native code.
    try {
      final dynamic platform = _p.platform;
      await platform.setProperty(name, value);
      return true;
    } catch (_) {
      return false;
    }
  }
  @override
  Future<String?> getProperty(String name) async {
    try {
      final dynamic platform = _p.platform;
      final v = await platform.getProperty(name);
      return v == null ? null : '$v';
    } catch (_) {
      return null;
    }
  }
  @override
  Future<bool> command(List<String> args) async {
    try {
      final dynamic platform = _p.platform;
      await platform.command(args);
      return true;
    } catch (_) {
      return false;
    }
  }
  @override
  Future<void> playOrPause() => _p.playOrPause();
  @override
  Future<void> play() => _p.play();
  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> stop() => _p.stop();
  @override
  Future<void> next() => _p.next();
  @override
  Future<void> previous() => _p.previous();
  @override
  Future<void> jump(int index) => _p.jump(index);
  @override
  Future<void> seek(Duration to) => _p.seek(to);
  @override
  Future<void> setVolume(double v) => _p.setVolume(v);
  @override
  Future<void> setShuffle(bool on) => _p.setShuffle(on);
  @override
  Future<void> setLoop(EngineLoop mode) => _p.setPlaylistMode(switch (mode) {
        EngineLoop.none => PlaylistMode.none,
        EngineLoop.all => PlaylistMode.loop,
        EngineLoop.one => PlaylistMode.single,
      });
  @override
  Future<void> dispose() => _p.dispose();
}
