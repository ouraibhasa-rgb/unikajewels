import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/library/library_controller.dart';
import 'package:retrowheel/library/track.dart';
import 'package:retrowheel/nav/nav.dart';
import 'package:retrowheel/player/playback_controller.dart';
import 'package:retrowheel/theme/theme_controller.dart';
import 'package:retrowheel/ui/menus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_engine.dart';

class Harness {
  Harness(this.services, this.engine);
  final AppServices services;
  final FakeEngine engine;
  NavController get nav => services.nav;
}

Future<Harness> makeHarness({Map<String, Object> prefs = const {}, List<Track> tracks = const []}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final engine = FakeEngine();
  final services = AppServices(
    library: LibraryController(p),
    playback: PlaybackController(engineFactory: () => engine),
    theme: ThemeController(p),
  );
  NavController(services, rootMenu());
  if (tracks.isNotEmpty) services.library.addTracks(tracks);
  return Harness(services, engine);
}

List<Track> sampleTracks() => [
      Track(uri: '/m/a1.mp3', title: 'Blue Hour', artist: 'Nova', album: 'Night', kind: MediaKind.audio, trackNo: 2),
      Track(uri: '/m/a2.flac', title: 'Amber', artist: 'Nova', album: 'Night', kind: MediaKind.audio, trackNo: 1),
      Track(uri: '/m/b1.ogg', title: 'Coastline', artist: 'Kite', album: 'Shore', kind: MediaKind.audio),
      Track(uri: '/m/c1.opus', title: 'Drift', kind: MediaKind.audio),
      Track(uri: '/v/clip.mkv', title: 'Concert', kind: MediaKind.video),
      Track(uri: '/v/trip.mp4', title: 'Road Trip', kind: MediaKind.video),
    ];
