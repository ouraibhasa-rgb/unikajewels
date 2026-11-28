import 'package:flutter/foundation.dart';

import '../brain/executor.dart';
import '../library/track.dart';
import 'device_view.dart';

/// UI-facing device API, free of dart:io types so the web build compiles.
abstract class DeviceApi extends ChangeNotifier implements DeviceDirectory {
  bool get supported;
  String get unsupportedReason;
  String? get message;
  String get identityId;
  String get deviceName;
  List<DeviceRow> get rows;
  Map<DeviceCapability, String> get capabilityStatus;

  Future<String> pair(String addressOrQr, String code);
  Future<void> unpair(String hubId);
  Future<void> addAddress(String hubId, String address);
  Future<void> renameSelf(String name);
  Future<void> syncNow();
  Future<String> continueHere();
  Future<String> sendRemote(String deviceId, String command);

  /// Link & Play (opt-in on the playing device).
  bool get linkPlayReceive;
  set linkPlayReceive(bool v);
  Future<String> sendCommand(String deviceId, String type, {Map<String, Object?> args, int? queueVersion});
  Future<Map<String, Object?>?> remoteState(String deviceId);
  Future<String> playOn(String deviceId, List<Track> tracks, int start);
  Future<String> addSubsonic(String url, String user, String password);

  /// False when secrets are kept in an owner-only file instead of the
  /// system keyring (e.g. Linux without a Secret Service).
  bool get secretsInKeyring;

  bool get syncHistory;
  set syncHistory(bool v);

  // Discovery
  Future<void> startDiscovery();
  List<({String name, String address, String baseUrl})> get discovered;

  // Hosting
  bool get canHost;
  HostedHubView? get hosted;
  Future<String> startHostedHub(List<String> musicDirs, {String name});
  Future<void> stopHostedHub();

  // Offline
  int get usedBytes;
  int get quotaBytes;
  set quotaBytes(int v);
  bool get wifiOnly;
  set wifiOnly(bool v);
  String get transcode;
  set transcode(String v);
  List<({String trackId, int size, bool pinned})> get offlineItems;
  Future<void> setPinned(String trackId, bool pinned);
  Future<void> removeDownload(String trackId);
  Future<List<String>> verifyDownloads();
  Future<String> download(List<Track> tracks, {bool pin});
  Future<({int ready, List<String> missing})> prepareForTravel(List<String> playlistIds);

  String sourceLabel(Track t);
  bool availableOffline(Track t);
}

abstract class HostedHubView {
  String get identityId;
  int get port;
  ({String code, String uri}) newCode(String host);
  List<({String id, String name})> get devices;
  List<({String id, String name})> get pending;
  Future<bool> revoke(String id);
  Future<void> approve(String id);
}
