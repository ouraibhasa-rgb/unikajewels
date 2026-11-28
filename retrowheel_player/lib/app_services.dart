import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'core/settings.dart';
import 'library/library_controller.dart';
import 'library/playlist_store.dart';
import 'nav/nav.dart';
import 'player/media_engine.dart';
import 'player/playback_controller.dart';
import 'theme/theme_controller.dart';
import 'ui/menus.dart';

/// Stable per-install node id (used for op ids and HLC; not a secret).
String installNodeId(SharedPreferences prefs) {
  var id = prefs.getString('device.node');
  if (id == null) {
    final r = Random.secure();
    id = List.generate(8, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    prefs.setString('device.node', id);
  }
  return id;
}

/// Builds the service graph shared by the app and tests.
AppServices buildServices(SharedPreferences prefs, {MediaEngine Function()? engineFactory}) {
  final library = LibraryController(prefs);
  final services = AppServices(
    library: library,
    playback: PlaybackController(engineFactory: engineFactory),
    theme: ThemeController(prefs),
    settings: SettingsController(prefs),
    playlists: PlaylistStore(prefs, library, node: installNodeId(prefs)),
  );
  NavController(services, rootMenu());
  return services;
}
