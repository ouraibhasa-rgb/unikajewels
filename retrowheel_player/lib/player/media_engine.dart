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

  Future<void> open(List<String> uris, int index);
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

/// libmpv + FFmpeg via media_kit: decodes virtually every audio and video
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
  Stream<EnginePlaylist> get playlist => _p.stream.playlist.map((pl) => EnginePlaylist(
        [for (final m in pl.medias) (m.extras?['id'] as String?) ?? m.uri],
        pl.index,
      ));

  @override
  Future<void> open(List<String> uris, int index) =>
      _p.open(Playlist([for (final u in uris) Media(u, extras: {'id': u})], index: index), play: true);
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
