import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'app.dart';
import 'app_services.dart';
import 'assistant/voice_router.dart';
import 'audio/sound_presets.dart';
import 'audiobooks/book_store.dart';
import 'core/demo.dart';
import 'devices/link_play.dart' show SoundTarget;
import 'core/licenses.dart';
import 'core/platform_info.dart';
import 'transfer/transfer.dart';
import 'brain/credentials_platform.dart';
import 'brain/executor.dart';
import 'devices/device_api.dart';
import 'devices/devices.dart';
import 'insights/insights_service.dart';
import 'library/fs_scan.dart' show appSupportDir;
import 'player/playback_persistence.dart';
import 'player/system_media.dart';
import 'ui/album_accent.dart';
import 'ui/library_pages.dart' show maybeShowOnboarding;
import 'ui/menus.dart' show openNowPlaying;
import 'core/personal_text.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerNativeLicenses();
  MediaKit.ensureInitialized();
  SharedPreferences prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {
    // Sandboxed embeds / private windows may block storage: run in memory.
    SharedPreferencesStorePlatform.instance = InMemorySharedPreferencesStore.empty();
    prefs = await SharedPreferences.getInstance();
  }
  // One credential store for the whole app: device keys, Subsonic
  // passwords, and the upgrade step that deletes old AI provider keys.
  final credentials = await platformCredentialStore();
  final wasOnNowPlaying = prefs.getBool('ui.npOpen') ?? false;
  final services = buildServices(prefs, credentials: credentials);
  await SystemMedia.attach(services.playback);
  // Resume where the user left off (paused), then keep the state saved.
  final persistence = PlaybackPersistence(prefs, services.playback, services.library);
  await persistence.restore();
  persistence.start();
  services.get<InsightsService>().startScheduler();
  // Devices, hub, downloads (native only; the web build gets a stub).
  services.settings.platformIsTv = await detectTelevision();
  final devices = DeviceService(
    library: services.library,
    playback: services.playback,
    playlists: services.playlists,
    credentials: credentials,
    prefs: prefs,
    appDir: await appSupportDir(),
    deviceType: services.settings.platformIsTv ? 'tv' : 'phone',
  );
  try {
    await devices.init();
    final presets = services.get<SoundPresets>();
    devices.sound = SoundTarget(describe: presets.describe, select: presets.select, setBypass: presets.setBypass);
    services.register<DeviceApi>(devices);
    services.get<ToolExecutor>().devices = devices;
  } catch (e) {
    debugPrint('Devices unavailable: $e');
  }
  // Audio processing preferences: applied lazily once the engine exists.
  if (services.playback.hasMedia) await services.playback.applyAudio(services.settings.audio);
  if (demoMode) {
    seedDemo(services);
    services.settings.prefs.setBool('onboarding.done', true);
  }
  maybeShowOnboarding(services);
  // Reopened during an active session: back to Now Playing (paused).
  if (wasOnNowPlaying && services.playback.hasMedia && services.nav.stack.length == 1) openNowPlaying(services);
  AlbumAccentController(playback: services.playback, library: services.library, theme: services.theme, settings: services.settings);
  // Files shared to RetroWheel (Android "Share" / "Open with").
  Future<void> importShared() async {
    final paths = await takeSharedFiles();
    if (paths.isEmpty) return;
    final msg = await services.get<TransferApi>().importPaths(paths, deleteSource: true);
    services.nav.toast(msg);
  }
  onSharedFiles(importShared);
  // "Play <name> on RetroWheel" arriving as an app intent (not via the
  // media session): same resolver and playback actions as everything else.
  Future<void> voiceIntent() async {
    final v = await takeVoiceSearch();
    if (v == null) return;
    final r = await services.get<VoiceRouter>().search(v.query, focus: SystemMedia.focusOf({'android.intent.extra.focus': v.focus}));
    services.nav.toast(r.message);
    if (r.ok && services.playback.hasMedia) openNowPlaying(services);
  }
  onVoiceSearch(voiceIntent);
  // Lock-screen privacy, spoken-audio skip lengths, home-screen widget.
  SystemMedia.hideTitles = services.settings.hideTitles;
  SystemMedia.voice = services.get<VoiceRouter>()..devices = services.maybe<DeviceApi>();
  final books = services.get<BookStore>();
  void syncSystem() {
    SystemMedia.skipBackSec = books.skipBackSec;
    SystemMedia.skipForwardSec = books.skipForwardSec;
  }
  books.addListener(syncSystem);
  syncSystem();
  String lastWidget = '';
  void syncWidget() {
    final pb = services.playback;
    final t = pb.current;
    final hide = services.settings.hideTitles;
    final title = t == null ? '' : (hide ? 'RetroWheel' : t.title);
    final sub = t == null ? 'Not playing' : (hide ? (pb.playing ? 'Playing' : 'Paused') : t.displayArtist);
    final key = '$title|$sub|${pb.playing}';
    if (key == lastWidget) return;
    lastWidget = key;
    updateHomeWidget(title: title, subtitle: sub, playing: pb.playing, destination: t == null ? '' : 'Plays on this device');
  }
  services.playback.addListener(syncWidget);
  services.settings.addListener(syncWidget);
  runApp(RetroWheelApp(services: services));
  voiceIntent();
  final hello = services.get<PersonalText>().welcomeLine;
  if (hello != null) services.nav.toast(hello);
  importShared();
}
