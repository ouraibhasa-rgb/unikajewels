import '../core/media_formats.dart';
import '../insights/insights_service.dart';
import '../insights/listen_models.dart';
import '../library/track.dart';
import '../nav/nav.dart';

/// `--dart-define=RW_DEMO=true`: a clean demo with original, CC0 sample
/// audio and synthetic (non-personal) listening history, so mixes and the
/// listening profile have something to explain. Never used in normal builds.
const bool demoMode = bool.fromEnvironment('RW_DEMO');

List<Track> demoTracks() {
  Track t(String file, String title, String artist, String album, String genre, int no, int secs) => Track(
        uri: 'asset:///assets/demo/$file',
        title: title,
        artist: artist,
        album: album,
        genre: genre,
        trackNo: no,
        durationMs: secs * 1000,
        kind: MediaKind.audio,
        addedAt: DateTime.utc(2026, 1, 1).millisecondsSinceEpoch + no,
      );
  return [
    t('01-sunrise.mp3', 'Sunrise Steps', 'Demo Ensemble', 'Sample Sessions', 'Ambient', 1, 24),
    t('02-tidepool.mp3', 'Tidepool', 'Demo Ensemble', 'Sample Sessions', 'Ambient', 2, 22),
    t('03-city-lights.mp3', 'City Lights', 'Synth Club', 'Night Drive', 'Electronic', 1, 20),
    t('04-night-drive.mp3', 'Night Drive', 'Synth Club', 'Night Drive', 'Electronic', 2, 26),
    t('05-paper-boats.mp3', 'Paper Boats', 'Wheel and Strings', 'Small Things', 'Acoustic', 1, 18),
    t('06-slow-tea.mp3', 'Slow Tea', 'Wheel and Strings', 'Small Things', 'Acoustic', 2, 28),
  ];
}

/// Seeds the demo library once (idempotent).
void seedDemo(AppServices s) {
  final tracks = demoTracks();
  if (s.library.byStableId(tracks.first.stableId) != null) return;
  s.library.addTracks(tracks);
  s.playlists.create('Demo: Evening Picks', description: 'A sample playlist', tracks: [tracks[1], tracks[5], tracks[4]]);
  final ins = s.maybe<InsightsService>();
  if (ins == null) return;
  final now = DateTime.now().toUtc();
  var n = 0;
  final sessions = <ListenSession>[];
  for (var d = 40; d >= 1; d--) {
    for (final (i, hour) in [(0, 8), (5, 21), (1, 21), (3, 19)]) {
      if ((d + i) % 3 == 0) continue;
      final tr = tracks[i];
      sessions.add(ListenSession(
        id: 'demo_${n++}',
        trackId: tr.stableId,
        startedAtUtc: DateTime.utc(now.year, now.month, now.day - d, hour, n % 50).millisecondsSinceEpoch,
        tzOffsetMin: 0,
        listenedMs: tr.durationMs!,
        coveredMs: tr.durationMs!,
        durationMs: tr.durationMs!,
        endedBy: 'end',
        appSession: 'demo$d',
      ));
    }
  }
  ins.history.add(sessions);
}
