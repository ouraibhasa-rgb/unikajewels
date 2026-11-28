import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Asks the Android host whether this is a TV (Android TV / Google TV).
/// Other platforms: false. Never throws.
Future<bool> detectTelevision() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    return await const MethodChannel('retrowheel/platform').invokeMethod<bool>('isTelevision') ?? false;
  } catch (_) {
    return false;
  }
}
