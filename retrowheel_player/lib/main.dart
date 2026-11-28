import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'library/library_controller.dart';
import 'nav/nav.dart';
import 'player/playback_controller.dart';
import 'player/system_media.dart';
import 'theme/theme_controller.dart';
import 'ui/menus.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final services = AppServices(
    library: LibraryController(prefs),
    playback: PlaybackController(),
    theme: ThemeController(prefs),
  );
  NavController(services, rootMenu());
  await SystemMedia.attach(services.playback);
  runApp(RetroWheelApp(services: services));
}
