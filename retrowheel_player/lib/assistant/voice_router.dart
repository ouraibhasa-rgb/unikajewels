import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audiobooks/book_store.dart';
import '../devices/device_api.dart';
import '../player/playback_controller.dart';
import 'voice_commands.dart';

class VoiceResult {
  const VoiceResult(this.ok, this.message);
  final bool ok;
  final String message;
}

/// Receives commands from the operating system's assistant (via the media
/// session) and runs them through the same playback actions the wheel
/// uses. The destination is explicit: this device, or one paired receiver
/// chosen by the user. Nothing here listens to the microphone.
class VoiceRouter extends ChangeNotifier {
  VoiceRouter({required this.prefs, required this.playback, required this.books, required this.resolver, this.devices});

  final SharedPreferences prefs;
  final PlaybackController playback;
  final BookStore books;
  final VoiceResolver resolver;
  DeviceApi? devices;

  /// null = this device; otherwise a paired receiver's device id.
  String? get destination => prefs.getString('voice.destination');
  String get destinationName {
    final d = destination;
    if (d == null) return 'This device';
    return devices?.rows.where((r) => r.id == d).firstOrNull?.name ?? 'a paired device';
  }

  void setDestination(String? deviceId) {
    deviceId == null ? prefs.remove('voice.destination') : prefs.setString('voice.destination', deviceId);
    notifyListeners();
  }

  /// Last command and result, for the UI and troubleshooting.
  String lastCommand = '';
  String lastResult = '';

  VoiceResult _done(String cmd, VoiceResult r) {
    lastCommand = cmd;
    lastResult = r.message;
    notifyListeners();
    return r;
  }

  bool get _remote => destination != null;

  Future<VoiceResult> _remoteCmd(String cmd, String type, [Map<String, Object?> args = const {}]) async {
    final ds = devices;
    final id = destination!;
    final row = ds?.rows.where((r) => r.id == id).firstOrNull;
    if (ds == null || row == null) return _done(cmd, VoiceResult(false, 'The voice destination is no longer paired. Choose a destination again.'));
    if (!row.online) return _done(cmd, VoiceResult(false, '${row.name} is offline, so nothing was changed.'));
    final m = await ds.sendCommand(id, type, args: args);
    final ok = m.startsWith('Done') || m.startsWith('Sent');
    return _done(cmd, VoiceResult(ok, m));
  }

  Future<VoiceResult> play() async {
    if (_remote) return _remoteCmd('play', 'play');
    if (!playback.hasMedia) return search('');
    await playback.play();
    return _done('play', const VoiceResult(true, 'Playing'));
  }

  Future<VoiceResult> pause() async {
    if (_remote) return _remoteCmd('pause', 'pause');
    await playback.pause();
    return _done('pause', const VoiceResult(true, 'Paused'));
  }

  Future<VoiceResult> next() async {
    if (_remote) return _remoteCmd('next', 'next');
    await playback.next();
    return _done('next', const VoiceResult(true, 'Next'));
  }

  Future<VoiceResult> previous() async {
    if (_remote) return _remoteCmd('previous', 'previous');
    await playback.previous();
    return _done('previous', const VoiceResult(true, 'Previous'));
  }

  /// "Play `something` on RetroWheel" (Android media search).
  Future<VoiceResult> search(String query, {String? focus}) async {
    final r = resolver.resolve(query, focus: focus);
    final cmd = 'search: "$query"${focus == null ? '' : ' ($focus)'}';
    switch (r.kind) {
      case VoiceKind.notFound:
        return _done(cmd, VoiceResult(false, r.message));
      case VoiceKind.resume:
        if (_remote) return _remoteCmd(cmd, 'play');
        if (playback.hasMedia) {
          await playback.play();
          return _done(cmd, const VoiceResult(true, 'Resuming'));
        }
        if (r.tracks.isEmpty) return _done(cmd, const VoiceResult(false, 'Your library is empty'));
        await playback.playQueue(r.tracks, 0, shuffle: true);
        return _done(cmd, const VoiceResult(true, 'Nothing to resume, so shuffling all songs'));
      case VoiceKind.audiobook when !_remote:
        final b = books.bookByKey(r.bookKey!);
        if (b == null) return _done(cmd, VoiceResult(false, r.message));
        await books.resume(b);
        return _done(cmd, VoiceResult(true, r.message));
      default:
        if (_remote) {
          final ds = devices!;
          final m = await ds.playOn(destination!, r.tracks, 0);
          return _done(cmd, VoiceResult(!m.contains('not'), '${r.message} on $destinationName: $m'));
        }
        await playback.playQueue(r.tracks, 0, shuffle: r.kind == VoiceKind.shuffleAll || r.kind == VoiceKind.artist || r.kind == VoiceKind.genre);
        return _done(cmd, VoiceResult(true, r.message));
    }
  }
}
