import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _ch = MethodChannel('retrowheel/platform');
bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Asks the Android host whether this is a TV (Android TV / Google TV).
/// Other platforms: false. Never throws.
Future<bool> detectTelevision() async {
  if (!_android) return false;
  try {
    return await _ch.invokeMethod<bool>('isTelevision') ?? false;
  } catch (_) {
    return false;
  }
}

/// Free bytes at [path] (Android: StatFs). Null when unknown.
Future<int?> androidFreeBytes(String path) async {
  if (!_android) return null;
  try {
    return await _ch.invokeMethod<int>('freeBytes', {'path': path});
  } catch (_) {
    return null;
  }
}

/// Files shared to RetroWheel from other apps (Android). Already copied to
/// the app's cache by the host; still validated before import.
Future<List<String>> takeSharedFiles() async {
  if (!_android) return const [];
  try {
    return ((await _ch.invokeMethod<List<Object?>>('takeSharedFiles')) ?? const []).whereType<String>().toList();
  } catch (_) {
    return const [];
  }
}

final Map<String, VoidCallback> _events = {};

void _listen(String method, VoidCallback cb) {
  if (!_android) return;
  _events[method] = cb;
  _ch.setMethodCallHandler((call) async => _events[call.method]?.call());
}

/// Called when files are shared while the app is already open.
void onSharedFiles(VoidCallback cb) => _listen('shared', cb);

/// Called when the system assistant asks to play something by name while
/// the app is open (Android MEDIA_PLAY_FROM_SEARCH).
void onVoiceSearch(VoidCallback cb) => _listen('voiceSearch', cb);

/// The pending assistant request: recognised text and the optional
/// category hint (MediaStore focus). Null if none.
Future<({String query, String? focus})?> takeVoiceSearch() async {
  if (!_android) return null;
  try {
    final m = await _ch.invokeMethod<Map<Object?, Object?>>('takeVoiceSearch');
    if (m == null) return null;
    return (query: '${m['query'] ?? ''}', focus: m['focus'] as String?);
  } catch (_) {
    return null;
  }
}

/// Dim Music Screen: lowers only this window's brightness and keeps it on
/// while visible (Android window flags; released when the app leaves the
/// foreground). Returns false where unsupported.
Future<bool> setWindowDim(bool on) async {
  if (!_android) return false;
  try {
    return await _ch.invokeMethod<bool>('setWindowDim', {'on': on}) ?? false;
  } catch (_) {
    return false;
  }
}

/// Battery level (0–100) and charging, where the platform reports it.
Future<({int? percent, bool charging})?> batteryStatus() async {
  if (!_android) return null;
  try {
    final m = await _ch.invokeMapMethod<String, Object?>('battery');
    return (percent: m?['percent'] as int?, charging: m?['charging'] == true);
  } catch (_) {
    return null;
  }
}

/// Updates the optional home-screen widget (Android).
Future<void> updateHomeWidget({required String title, required String subtitle, required bool playing, required String destination}) async {
  if (!_android) return;
  try {
    await _ch.invokeMethod('updateWidget', {'title': title, 'subtitle': subtitle, 'playing': playing, 'destination': destination});
  } catch (_) {}
}
