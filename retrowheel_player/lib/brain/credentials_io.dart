import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'credentials.dart';

/// On Linux, flutter_secure_storage needs a running Secret Service
/// (GNOME Keyring, KWallet…). Without one the plugin throws a native
/// exception that aborts the whole app, so it is only used when the
/// service is present; otherwise secrets go to a file only the user can
/// read (0600), and the app says so.
Future<CredentialStore> platformCredentialStore() async {
  if (!Platform.isLinux || await _secretServiceAvailable()) return SecureCredentialStore();
  final dir = await getApplicationSupportDirectory();
  return FileCredentialStore(p.join(dir.path, 'credentials.json'));
}

Future<bool> _secretServiceAvailable() async {
  if ((Platform.environment['DBUS_SESSION_BUS_ADDRESS'] ?? '').isEmpty) return false;
  try {
    for (final method in ['ListNames', 'ListActivatableNames']) {
      final r = await Process.run('dbus-send', [
        '--session', '--print-reply', '--dest=org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus.$method',
      ]).timeout(const Duration(seconds: 2));
      if (r.exitCode == 0 && '${r.stdout}'.contains('org.freedesktop.secrets')) return true;
    }
    return false;
  } catch (_) {
    // dbus-send missing: assume a normal desktop session.
    return true;
  }
}

/// File-backed store with owner-only permissions. Not encrypted at rest:
/// `secure` is false so the UI can say so.
class FileCredentialStore implements CredentialStore {
  FileCredentialStore(this.path);
  final String path;

  @override
  bool get secure => false;

  Future<Map<String, String>> _load() async {
    try {
      final f = File(path);
      if (!await f.exists()) return {};
      return (jsonDecode(await f.readAsString()) as Map).map((k, v) => MapEntry('$k', '$v'));
    } catch (_) {
      return {};
    }
  }

  Future<void> _save(Map<String, String> m) async {
    final f = File(path);
    await f.parent.create(recursive: true);
    final tmp = File('$path.tmp');
    await tmp.writeAsString(jsonEncode(m));
    if (!Platform.isWindows) await Process.run('chmod', ['600', tmp.path]);
    await tmp.rename(path);
  }

  @override
  Future<String?> read(String key) async => (await _load())[key];

  @override
  Future<void> write(String key, String value) async => _save({...await _load(), key: value});

  @override
  Future<void> delete(String key) async {
    final m = await _load();
    if (m.remove(key) != null) await _save(m);
  }
}
