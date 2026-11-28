import 'package:shared_preferences/shared_preferences.dart';

import '../brain/credentials.dart';
import '../library/library_controller.dart';
import '../library/playlist_store.dart';
import '../library/track.dart';
import '../player/playback_controller.dart';
import 'device_api.dart';
import 'device_view.dart';
import 'link_play.dart' show SoundTarget;

const _web = 'My Devices, the Music Hub and downloads are available in the Android, iOS, macOS, Windows and Linux apps. Browsers cannot run a server, keep offline files reliably, or keep device keys safe.';

/// Web build: honest "use the app" behaviour; nothing pretends to connect.
class DeviceService extends DeviceApi {
  DeviceService({
    required LibraryController library,
    required PlaybackController playback,
    required PlaylistStore playlists,
    required CredentialStore credentials,
    required SharedPreferences prefs,
    required String appDir,
    String deviceType = 'phone',
  });

  Future<void> init({bool startPolling = true}) async {}

  set sound(SoundTarget? t) {}

  @override
  bool get supported => false;
  @override
  String get unsupportedReason => _web;
  @override
  String? get message => null;
  @override
  String get identityId => '';
  @override
  String get deviceName => 'This browser';
  @override
  List<DeviceRow> get rows => const [];
  @override
  Map<DeviceCapability, String> get capabilityStatus => {for (final c in DeviceCapability.values) c: 'Not available in the browser'};
  @override
  Future<String> pair(String a, String c) async => _web;
  @override
  Future<void> unpair(String hubId) async {}
  @override
  Future<void> addAddress(String hubId, String address) async {}
  @override
  Future<void> renameSelf(String name) async {}
  @override
  Future<void> syncNow() async {}
  @override
  Future<String> continueHere() async => _web;
  @override
  Future<String> sendRemote(String d, String c) async => _web;
  @override
  bool get secretsInKeyring => false;
  @override
  bool get linkPlayReceive => false;
  @override
  set linkPlayReceive(bool v) {}
  @override
  Future<String> sendCommand(String d, String t, {Map<String, Object?> args = const {}, int? queueVersion}) async => _web;
  @override
  Future<Map<String, Object?>?> remoteState(String d) async => null;
  @override
  Future<String> playOn(String d, List<Track> tracks, int start) async => _web;
  @override
  Future<String> addSubsonic(String u, String n, String p) async => _web;
  @override
  bool get syncHistory => false;
  @override
  set syncHistory(bool v) {}
  @override
  Future<void> startDiscovery() async {}
  @override
  List<({String name, String address, String baseUrl})> get discovered => const [];
  @override
  bool get canHost => false;
  @override
  HostedHubView? get hosted => null;
  @override
  Future<String> startHostedHub(List<String> musicDirs, {String name = ''}) async => _web;
  @override
  Future<void> stopHostedHub() async {}
  @override
  int get usedBytes => 0;
  @override
  int get quotaBytes => 0;
  @override
  set quotaBytes(int v) {}
  @override
  bool get wifiOnly => true;
  @override
  set wifiOnly(bool v) {}
  @override
  String get transcode => 'original';
  @override
  set transcode(String v) {}
  @override
  List<({String trackId, int size, bool pinned})> get offlineItems => const [];
  @override
  Future<void> setPinned(String t, bool p) async {}
  @override
  Future<void> removeDownload(String t) async {}
  @override
  Future<List<String>> verifyDownloads() async => const [];
  @override
  Future<String> download(List<Track> tracks, {bool pin = false}) async => _web;
  @override
  Future<({int ready, List<String> missing})> prepareForTravel(List<String> ids) async => (ready: 0, missing: const <String>[]);
  @override
  String sourceLabel(Track t) => 'This browser (session only)';
  @override
  bool availableOffline(Track t) => !t.uri.startsWith('hub:') && !t.uri.startsWith('subsonic:');
  @override
  List<Map<String, Object?>> describe() => const [];
  @override
  bool exists(String id) => false;
  @override
  Future<String> handoff(String deviceId) async => _web;
}
