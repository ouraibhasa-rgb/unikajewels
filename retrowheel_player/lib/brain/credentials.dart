import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where provider secrets live. Never synced to other devices, never logged.
abstract class CredentialStore {
  bool get secure;
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Keychain (iOS/macOS), Keystore-backed storage (Android), libsecret
/// (Linux), DPAPI (Windows). Not used on the web: browser storage is not a
/// safe place for API keys, so the web build requires a backend instead.
class SecureCredentialStore implements CredentialStore {
  SecureCredentialStore() : _s = const FlutterSecureStorage();
  final FlutterSecureStorage _s;

  @override
  bool get secure => !kIsWeb;

  @override
  Future<String?> read(String key) async {
    if (kIsWeb) return null;
    try {
      return await _s.read(key: 'rw.$key');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    if (kIsWeb) throw UnsupportedError('API keys cannot be stored safely in a browser. Use the desktop/mobile app or an app backend.');
    await _s.write(key: 'rw.$key', value: value);
  }

  @override
  Future<void> delete(String key) async {
    if (kIsWeb) return;
    try {
      await _s.delete(key: 'rw.$key');
    } catch (_) {}
  }
}

/// In-memory store for tests.
class MemoryCredentialStore implements CredentialStore {
  final Map<String, String> values = {};
  @override
  bool get secure => true;
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}
