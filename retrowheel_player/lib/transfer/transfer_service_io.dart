import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/platform_info.dart';
import '../library/fs_scan.dart' show describeFile;
import '../library/library_controller.dart';
import 'transfer_api.dart';
import 'transfer_client.dart';
import 'transfer_rules.dart';
import 'transfer_server.dart';

TransferApi createTransferService(LibraryController library, {String deviceName = 'RetroWheel', String? appDir}) =>
    TransferService(library, deviceName: deviceName, appDir: appDir);

class TransferService extends TransferApi {
  TransferService(this.library, {this.deviceName = 'RetroWheel', this.appDir, this.bindAddress, this.port = 47820});

  final LibraryController library;
  final String deviceName;
  final String? appDir; // tests pass a temp dir
  final InternetAddress? bindAddress;
  final int port;

  TransferServer? _server;
  StreamSubscription<void>? _sub;
  List<String> _urls = const [];
  TransferClient? _client;
  final List<OutgoingView> _out = [];
  bool _sending = false;

  @override
  bool get supported => true;
  @override
  String get unsupportedReason => '';

  /// Phones: the app's documents folder. Desktops: ~/Music/RetroWheel.
  /// Some systems have no documents folder configured, so fall back to the
  /// app's support folder instead of failing.
  Future<String> _root() async {
    if (appDir != null) return appDir!;
    final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    if ((Platform.isLinux || Platform.isMacOS || Platform.isWindows) && home != null) return p.join(home, 'Music', 'RetroWheel');
    try {
      return (await getApplicationDocumentsDirectory()).path;
    } catch (_) {
      return (await getApplicationSupportDirectory()).path;
    }
  }

  Future<String> _destDir() async => (Platform.isLinux || Platform.isMacOS || Platform.isWindows) && appDir == null ? await _root() : p.join(await _root(), 'Transfers');

  @override
  String get savedToLabel => Platform.isIOS
      ? 'On My iPhone › RetroWheel › Transfers (visible in the Files app)'
      : Platform.isAndroid
          ? 'RetroWheel\'s own storage (removed if you uninstall the app)'
          : 'Music › RetroWheel in your home folder';

  Future<int?> _free(String dir) async {
    final a = await androidFreeBytes(dir);
    if (a != null) return a;
    if (Platform.isLinux || Platform.isMacOS) {
      try {
        final r = await Process.run('df', ['-Pk', dir]);
        final cols = '${r.stdout}'.trim().split('\n').last.split(RegExp(r'\s+'));
        return int.parse(cols[3]) * 1024;
      } catch (_) {}
    }
    return null;
  }

  // ------------------------------------------------------------ receiving
  @override
  bool get receiving => _server?.running ?? false;
  @override
  List<String> get urls => _urls;
  @override
  String get approvalCode => _server?.approvalCode ?? '';
  @override
  bool get senderApproved => _server?.approved ?? false;
  @override
  bool get locked => _server?.locked ?? false;
  @override
  String? get endReason => _server?.endReason;
  @override
  List<IncomingView> get incoming => [
        for (final f in _server?.files.values ?? const <IncomingFile>[]) IncomingView(f.name, f.size, f.received, f.state, f.message),
      ];

  @override
  Future<String> startReceiving() async {
    try {
      return await _startReceiving();
    } catch (e) {
      _server = null;
      notifyListeners();
      return 'Could not start receiving: ${e is FileSystemException ? 'no folder to save into (${e.message})' : e}';
    }
  }

  Future<String> _startReceiving() async {
    await stopReceiving();
    final dest = await _destDir();
    final s = TransferServer(
      destDir: dest,
      partDir: p.join(await _root(), '.transfer-parts'),
      deviceName: deviceName,
      port: port,
      freeBytes: () => _free(dest),
      onReceived: (f) async {
        if (f.savedPath != null) library.addTracks([await describeFile(f.savedPath!)]);
      },
    );
    _server = s;
    try {
      _urls = await s.start(address: bindAddress);
    } on SocketException catch (e) {
      _server = null;
      return 'Could not start: ${e.message}';
    }
    _sub = s.changes.listen((_) => notifyListeners());
    notifyListeners();
    if (_urls.isEmpty) return 'Started, but this device has no Wi-Fi address. Connect to Wi-Fi and try again.';
    return 'Ready: open the address on your computer';
  }

  @override
  Future<void> stopReceiving() async {
    final s = _server;
    if (s == null) return;
    await s.stop(reason: 'Stopped');
    await _sub?.cancel();
    _urls = const [];
    notifyListeners();
  }

  // -------------------------------------------------------------- sending
  @override
  List<OutgoingView> get outgoing => List.unmodifiable(_out);
  @override
  bool get sending => _sending;

  @override
  Future<String> connect(String url, String code) async {
    _client?.close();
    final c = TransferClient(url.trim());
    try {
      final name = await c.approve(code.trim());
      _client = c;
      notifyListeners();
      return 'Connected to $name';
    } on TransferError catch (e) {
      return e.message;
    } on Object catch (_) {
      return 'Could not reach that address. Both devices must be on the same Wi-Fi, and guest Wi-Fi often blocks devices from seeing each other.';
    }
  }

  @override
  Future<String> sendFiles(List<String> paths) async {
    final c = _client;
    if (c == null) return 'Connect to the other device first';
    _sending = true;
    c.cancelled = false;
    _out.clear();
    var ok = 0, dup = 0, failed = 0;
    for (final path in paths) {
      final name = p.basename(path);
      _out.add(OutgoingView(name, 0, 0, 'waiting', ''));
      final i = _out.length - 1;
      try {
        await for (final pr in c.send(File(path))) {
          _out[i] = OutgoingView(pr.name, pr.sent, pr.size, pr.state, pr.message);
          notifyListeners();
          if (pr.state == 'done') ok++;
          if (pr.state == 'duplicate') dup++;
        }
      } on TransferError catch (e) {
        failed++;
        _out[i] = OutgoingView(name, 0, 0, 'failed', e.message);
      } on Object catch (_) {
        failed++;
        _out[i] = OutgoingView(name, 0, 0, 'failed', 'Connection lost; send again to resume');
      }
      notifyListeners();
      if (c.cancelled) break;
    }
    _sending = false;
    notifyListeners();
    return 'Sent $ok${dup > 0 ? ', $dup already there' : ''}${failed > 0 ? ', $failed failed' : ''}';
  }

  @override
  void cancelSend() => _client?.cancelled = true;

  // --------------------------------------------------------------- import
  @override
  Future<String> importPaths(List<String> paths, {bool deleteSource = false}) async {
    final dest = Directory(await _destDir());
    await dest.create(recursive: true);
    var ok = 0, drm = 0, bad = 0;
    for (final src in paths) {
      final f = File(src);
      try {
        final name = TransferRules.safeName(p.basename(src));
        final r = await f.open();
        final head = await r.read(64);
        await r.close();
        final problem = TransferRules.contentProblem(name, head);
        if (problem != null) throw TransferError(problem);
        var target = File(p.join(dest.path, name));
        for (var i = 2; await target.exists(); i++) {
          target = File(p.join(dest.path, '${p.basenameWithoutExtension(name)} ($i)${p.extension(name)}'));
        }
        await f.copy(target.path);
        library.addTracks([await describeFile(target.path)]);
        ok++;
      } on TransferError catch (e) {
        e.message.contains('DRM') ? drm++ : bad++;
      } on FileSystemException {
        bad++;
      } finally {
        if (deleteSource) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
    }
    if (kDebugMode) debugPrint('import: $ok ok, $drm drm, $bad bad');
    return 'Imported $ok${drm > 0 ? ', $drm copy-protected (DRM) not supported' : ''}${bad > 0 ? ', $bad skipped (not media)' : ''}';
  }

  @override
  void dispose() {
    _server?.stop();
    _client?.close();
    super.dispose();
  }
}
