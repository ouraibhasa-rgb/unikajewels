import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'audio/sound_presets.dart';
import 'assistant/voice_commands.dart';
import 'assistant/voice_router.dart';
import 'audiobooks/book_store.dart';
import 'core/capabilities.dart';
import 'core/personal_text.dart';
import 'ui/pages/now_playing_page.dart';
import 'core/settings.dart';
import 'devices/device_api.dart';
import 'brain/brain_service.dart';
import 'brain/credentials.dart';
import 'brain/executor.dart';
import 'insights/insights_service.dart';
import 'library/library_controller.dart';
import 'library/library_health.dart';
import 'library/lyrics_service.dart';
import 'library/playlist_store.dart';
import 'nav/nav.dart';
import 'player/media_engine.dart';
import 'player/playback_controller.dart';
import 'theme/skin_store.dart';
import 'theme/theme_controller.dart';
import 'transfer/transfer.dart';
import 'ui/backgrounds.dart';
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
AppServices buildServices(SharedPreferences prefs, {MediaEngine Function()? engineFactory, CredentialStore? credentials}) {
  final library = LibraryController(prefs);
  final services = AppServices(
    library: library,
    playback: PlaybackController(engineFactory: engineFactory),
    theme: ThemeController(prefs),
    settings: SettingsController(prefs),
    playlists: PlaylistStore(prefs, library, node: installNodeId(prefs)),
  );
  NavController(services, rootMenu());
  services.playback.primeAudio(services.settings.audio);
  services.register<SoundPresets>(SoundPresets(prefs, services.playback, outputName: () {
    if (!services.playback.hasEngine) return null;
    try {
      final dynamic native = services.playback.player.nativePlayer;
      return native?.state.audioDevice.name as String?;
    } catch (_) {
      return null;
    }
  }));
  services.register<InsightsService>(createInsights(services, prefs, currentListener(prefs)));
  final executor = ToolExecutor(
    library: library,
    playback: services.playback,
    playlists: services.playlists,
    insightsOf: () => services.maybe<InsightsService>(),
    availableOffline: (t) => services.maybe<DeviceApi>()?.availableOffline(t) ?? !(t.uri.startsWith('hub:') || t.uri.startsWith('subsonic:')),
  );
  services.register<ToolExecutor>(executor);
  services.register<LyricsService>(LyricsService(prefs));
  services.register<TransferApi>(createTransferService(library));
  final books = BookStore(prefs, library, services.playback);
  services.register<BookStore>(books);
  services.playback.isSpoken = library.isSpoken;
  services.register<VoiceRouter>(VoiceRouter(
      prefs: prefs, playback: services.playback, books: books,
      resolver: VoiceResolver(library: library, playlists: services.playlists, books: books)));
  services.register<BackgroundStore>(BackgroundStore(prefs));
  services.register<PersonalText>(PersonalText(prefs));
  final caps = CapabilityModel(platform: CapabilityModel.currentPlatform(), dsp: services.get<SoundPresets>().caps, isTv: services.settings.platformIsTv);
  services.register<CapabilityModel>(caps);
  services.nav.onBoundary = () {
    final ds = services.maybe<DeviceApi>();
    caps
      ..isTv = services.settings.platformIsTv
      ..update(
        transferSupported: services.get<TransferApi>().supported,
        devicesSupported: ds?.supported ?? false,
        hubOffline: ds != null && ds.rows.any((r) => r.type == 'hub') && !ds.rows.any((r) => r.type == 'hub' && r.online),
      );
    caps.commit();
    // Remembered so a reopened app can return to Now Playing.
    if (services.playback.hasMedia) prefs.setBool('ui.npOpen', services.nav.stack.any((p) => p is NowPlayingPage));
  };
  services.nav.onBoundary!();
  services.register<SkinStore>(SkinStore(prefs));
  services.register<LibraryHealth>(LibraryHealth(prefs, library, services.playback));
  services.register<BrainService>(BrainService(prefs: prefs, executor: executor, credentials: credentials));
  return services;
}

/// Listening profiles ("who's listening") — each has its own history and
/// mixes. Stored locally; never synced unless the user opts in.
List<String> listeners(SharedPreferences prefs) => prefs.getStringList('listeners') ?? const ['Me'];
String currentListener(SharedPreferences prefs) => prefs.getString('listeners.current') ?? 'Me';

InsightsService createInsights(AppServices s, SharedPreferences prefs, String listener) {
  final svc = InsightsService(
    prefs: prefs,
    library: s.library,
    playlists: s.playlists,
    settings: s.settings,
    device: installNodeId(prefs),
    profileName: listener.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_'),
  );
  svc.includeSpoken = () => s.maybe<BookStore>()?.includeInInsights ?? false;
  svc.attach(s.playback);
  return svc;
}

/// Switches listener: flushes the current listen into the old profile.
InsightsService switchListener(AppServices s, SharedPreferences prefs, String name) {
  final names = {...listeners(prefs), name}.toList();
  prefs.setStringList('listeners', names);
  prefs.setString('listeners.current', name);
  s.maybe<InsightsService>()?.detach();
  final svc = createInsights(s, prefs, name);
  s.register<InsightsService>(svc);
  svc.startScheduler();
  s.nav.refresh();
  return svc;
}
