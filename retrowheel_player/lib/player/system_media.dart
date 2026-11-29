import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';

import '../assistant/voice_router.dart';
import '../core/media_formats.dart';
import '../library/track.dart';
import 'playback_controller.dart';

/// Connects [PlaybackController] to the OS: lock-screen / notification
/// controls, headset buttons, Bluetooth, Android Auto-style media sessions,
/// and background playback (Android foreground service, iOS audio session).
class SystemMedia {
  /// Lock-screen/notification privacy: show only "RetroWheel" instead of
  /// song titles (Settings › Display & Screen-Off).
  static bool hideTitles = false;

  /// Skip lengths for spoken audio on the lock screen / headset.
  static int skipBackSec = 15, skipForwardSec = 30;

  /// Voice assistant commands (Google Assistant/Gemini media search on
  /// Android; Siri transport on Apple) go through this router.
  static VoiceRouter? voice;

  /// Maps the Android "focus" hint from an assistant to our categories.
  static String? focusOf(Map<String, dynamic>? extras) {
    final f = '${extras?['android.intent.extra.focus'] ?? ''}';
    if (f.endsWith('/album')) return 'album';
    if (f.endsWith('/artist')) return 'artist';
    if (f.endsWith('/playlist')) return 'playlist';
    if (f.endsWith('/genre')) return 'genre';
    if (f.endsWith('/audio')) return 'title';
    return null;
  }

  static Future<void> attach(PlaybackController playback) async {
    if (kIsWeb) return;
    final p = defaultTargetPlatform;
    final supported = p == TargetPlatform.android || p == TargetPlatform.iOS || p == TargetPlatform.macOS;
    if (!supported) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      // Pause when headphones are unplugged, like any well-behaved player.
      session.becomingNoisyEventStream.listen((_) => playback.pause());
      session.interruptionEventStream.listen((e) {
        if (e.begin) playback.pause();
      });
      final handler = await AudioService.init(
        builder: () => _Handler(playback),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.unika.retrowheel.playback',
          androidNotificationChannelName: 'Playback',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
          androidNotificationIcon: 'drawable/ic_stat_wheel',
        ),
      );
      playback.bridge = handler;
    } catch (e) {
      debugPrint('System media controls unavailable: $e');
    }
  }
}

final _none = Track(uri: '', title: '', kind: MediaKind.audio);

class _Handler extends BaseAudioHandler with QueueHandler, SeekHandler implements SystemMediaBridge {
  _Handler(this._playback);

  final PlaybackController _playback;

  static MediaItem _item(Track t) => MediaItem(
        id: t.uri,
        title: SystemMedia.hideTitles ? 'RetroWheel' : t.title,
        artist: t.isVideo || SystemMedia.hideTitles ? null : t.displayArtist,
        album: t.isVideo || SystemMedia.hideTitles ? null : t.displayAlbum,
        duration: t.durationMs != null ? Duration(milliseconds: t.durationMs!) : null,
      );

  @override
  void onTrackChanged(Track? track, int index, List<Track> q) {
    queue.add(q.map(_item).toList());
    mediaItem.add(track == null ? null : _item(track));
  }

  @override
  void onStateChanged({required bool playing, required Duration position, required Duration duration}) {
    final cur = mediaItem.value;
    if (cur != null && duration > Duration.zero && cur.duration != duration) {
      mediaItem.add(cur.copyWith(duration: duration));
    }
    playbackState.add(PlaybackState(
      // Audiobooks/podcasts get skip-back/forward instead of track skips.
      controls: _playback.spokenNow || (_playback.isSpoken?.call(_playback.current ?? _none) ?? false)
          ? [MediaControl.rewind, playing ? MediaControl.pause : MediaControl.play, MediaControl.fastForward]
          : [MediaControl.skipToPrevious, playing ? MediaControl.pause : MediaControl.play, MediaControl.skipToNext],
      // playFromSearch / playFromMediaId let the system assistant ask for
      // "play … on RetroWheel"; they arrive as text, never as audio.
      systemActions: const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward, MediaAction.playFromSearch, MediaAction.playFromMediaId},
      androidCompactActionIndices: const [0, 1, 2],
      processingState: _playback.hasMedia ? AudioProcessingState.ready : AudioProcessingState.idle,
      playing: playing,
      updatePosition: position,
      queueIndex: _playback.index < 0 ? null : _playback.index,
    ));
  }

  // Transport: this device, unless the phone is only acting as a remote
  // (nothing playing here) and the user chose a paired receiver for voice.
  bool get _toReceiver => SystemMedia.voice?.destination != null && !_playback.hasMedia;

  @override
  Future<void> play() => _toReceiver ? SystemMedia.voice!.play() : _playback.play();
  @override
  Future<void> pause() => _toReceiver ? SystemMedia.voice!.pause() : _playback.pause();

  @override
  Future<void> playFromSearch(String query, [Map<String, dynamic>? extras]) async {
    final v = SystemMedia.voice;
    if (v == null) return;
    final r = await v.search(query, focus: SystemMedia.focusOf(extras));
    if (!r.ok) {
      // Tell the assistant it failed (it reads the message to the user).
      playbackState.add(playbackState.value.copyWith(processingState: AudioProcessingState.error, errorMessage: r.message, errorCode: 7));
    }
  }

  @override
  Future<void> playFromMediaId(String mediaId, [Map<String, dynamic>? extras]) => playFromSearch(mediaId, extras);
  @override
  Future<void> stop() async {
    await _playback.pause();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => _playback.seek(position);
  @override
  Future<void> rewind() => _playback.seekBy(Duration(seconds: -SystemMedia.skipBackSec));
  @override
  Future<void> fastForward() => _playback.seekBy(Duration(seconds: SystemMedia.skipForwardSec));
  @override
  Future<void> skipToNext() => _toReceiver ? SystemMedia.voice!.next() : _playback.next();
  @override
  Future<void> skipToPrevious() => _toReceiver ? SystemMedia.voice!.previous() : _playback.previous();
  @override
  Future<void> skipToQueueItem(int index) => _playback.jumpTo(index);
}
