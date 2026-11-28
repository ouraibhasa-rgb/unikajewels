import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'app_services.dart';
import 'insights/insights_service.dart';
import 'player/playback_persistence.dart';
import 'player/system_media.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final services = buildServices(prefs);
  await SystemMedia.attach(services.playback);
  // Resume where the user left off (paused), then keep the state saved.
  final persistence = PlaybackPersistence(prefs, services.playback, services.library);
  await persistence.restore();
  persistence.start();
  services.get<InsightsService>().startScheduler();
  // Audio processing preferences: applied lazily once the engine exists.
  if (services.playback.hasMedia) await services.playback.applyAudio(services.settings.audio);
  runApp(RetroWheelApp(services: services));
}
