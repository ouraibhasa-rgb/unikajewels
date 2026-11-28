import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../brain/credentials.dart';
import '../core/media_formats.dart';
import '../library/library_controller.dart';
import '../library/playlist_store.dart';
import '../library/track.dart';
import '../player/playback_controller.dart';
import '../sync/playlist_crdt.dart';
import 'device_api.dart';
import 'device_view.dart';
import 'discovery.dart';
import 'downloads.dart';
import 'hub_client.dart';
import 'hub_server.dart';
import 'identity.dart';
import 'link_play.dart';
import 'subsonic.dart';

/// Everything about other devices: pairing, remote libraries, streaming,
/// downloads, handoff, remote control and playlist sync.
class DeviceService extends DeviceApi {
  DeviceService({
    required this.library,
    required this.playback,
    required this.playlists,
    required this.credentials,
    required SharedPreferences prefs,
    required this.appDir,
    this.deviceName = '',
    this.deviceType = 'phone',
    Future<bool> Function()? onWifi,
    this.pollEvery = const Duration(seconds: 4),
  })  : _prefs = prefs,
        _onWifi = onWifi;

  final LibraryController library;
  final PlaybackController playback;
  final PlaylistStore playlists;
  final CredentialStore credentials;
  final SharedPreferences _prefs;
  final String appDir;
  @override
  String deviceName;
  String deviceType;
  final Duration pollEvery;
  final Future<bool> Function()? _onWifi;

  @override
  bool get supported => true;
  @override
  String get unsupportedReason => '';
  @override
  String get identityId => identity.id;

  late DeviceIdentity identity;
  late HubClient client;
  late DownloadManager downloads;
  final List<HubLink> links = [];
  final Map<String, bool> _online = {};
  final Map<String, String> _tokens = {};
  final Map<String, List<Map<String, Object?>>> _remoteDevices = {};
  final Map<String, String?> _owners = {};
  final Map<String, SubsonicClient> _subsonic = {};
  HubDiscovery? discovery;
  HubServer? hostedHub;
  HubBeacon? _beacon;
  Timer? _poll;
  @override
  String? message; // last user-visible status line
  String _transcode = 'original'; // original | opus128 | mp3_192
  @override
  String get transcode => _transcode;
  @override
  set transcode(String v) {
    _transcode = v;
    _prefs.setString('devices.transcode', v);
    notifyListeners();
  }

  // ------------------------------------------------------- Link & Play
  late final LinkPlayExecutor linkPlay = LinkPlayExecutor(playback, library.byStableId)
    ..enabled = _prefs.getBool('linkplay.receive') ?? false
    ..deviceName = deviceName;
  final String _boot = RemoteCommand.newId();

  /// Music Presets of this device, reported to and controlled by Link & Play.
  set sound(SoundTarget? t) => linkPlay.sound = t;

  @override
  bool get linkPlayReceive => linkPlay.enabled;
  @override
  set linkPlayReceive(bool v) {
    linkPlay.enabled = v;
    _prefs.setBool('linkplay.receive', v);
    notifyListeners();
  }

  /// How long a controller waits for the player's answer (bounded).
  Duration ackWait = const Duration(milliseconds: 500);
  int ackTries = 12;

  @override
  Future<String> sendCommand(String deviceId, String type, {Map<String, Object?> args = const {}, int? queueVersion}) async {
    final link = _linkForDevice(deviceId);
    if (link == null) return 'That device is not reachable through a paired hub.';
    final id = RemoteCommand.newId();
    try {
      await client.call(link, 'POST', '/remote', {'target': deviceId, 'id': id, 'type': type, 'args': args, 'queueVersion': ?queueVersion});
      for (var i = 0; i < ackTries; i++) {
        await Future<void>.delayed(ackWait);
        final st = await client.call(link, 'GET', '/remote/status?id=$id');
        final ack = CommandAck.tryFromJson(st['ack']);
        if (ack == null) continue;
        return switch (ack.status) {
          AckStatus.applied => ack.reason.isEmpty ? 'Done on ${_nameOf(deviceId)}' : ack.reason,
          _ => ack.reason.isEmpty ? 'Not done (${ack.status.name})' : ack.reason,
        };
      }
      return 'Sent — ${_nameOf(deviceId)} has not answered yet (is the app open there?)';
    } on HubError catch (e) {
      return e.message;
    }
  }

  @override
  Future<Map<String, Object?>?> remoteState(String deviceId) async {
    final link = _linkForDevice(deviceId);
    if (link == null) return null;
    try {
      final r = await client.call(link, 'GET', '/remote/state?device=${Uri.encodeQueryComponent(deviceId)}');
      return {...(r['state'] as Map).cast<String, Object?>(), 'online': r['online']};
    } on HubError {
      return null;
    }
  }

  @override
  Future<String> playOn(String deviceId, List<Track> tracks, int start) async {
    if (tracks.isEmpty) return 'Nothing to play';
    final hubIds = tracks.where((t) => !isLocalPath(t.uri) || _onHub(t)).toList();
    final skipped = tracks.length - hubIds.length;
    if (hubIds.isEmpty) {
      return 'These songs are only on this device. Link & Play plays from your hub, so add them to the hub\'s music folder first.';
    }
    final r = await sendCommand(deviceId, 'play_queue', args: {'trackIds': [for (final t in hubIds.take(LinkCommands.maxTracks)) t.stableId], 'start': start.clamp(0, hubIds.length - 1)});
    return skipped == 0 ? r : '$r ($skipped songs only on this device were left out)';
  }

  bool _onHub(Track t) => library.all.any((o) => o.stableId == t.stableId && o.uri.startsWith('hub:'));

  @override
  bool get secretsInKeyring => credentials.secure;

  @override
  bool get syncHistory => _prefs.getBool('devices.syncHistory') ?? false;
  @override
  set syncHistory(bool v) {
    _prefs.setBool('devices.syncHistory', v);
    notifyListeners();
  }

  // ------------------------------------------------------------ startup
  Future<void> init({bool startPolling = true}) async {
    final seed = await credentials.read('device.seed');
    if (seed != null) {
      identity = await DeviceIdentity.fromSeed(base64Url.decode(seed));
    } else {
      identity = await DeviceIdentity.generate();
      try {
        await credentials.write('device.seed', base64Url.encode(await identity.seed()));
      } catch (_) {}
    }
    client = HubClient(identity);
    if (deviceName.isEmpty) deviceName = _prefs.getString('devices.name') ?? _defaultName();
    _transcode = _prefs.getString('devices.transcode') ?? 'original';
    for (final l in (jsonDecode(_prefs.getString('devices.links.v1') ?? '[]') as List).map(HubLink.tryFromJson).whereType<HubLink>()) {
      links.add(l);
    }
    for (final s in (jsonDecode(_prefs.getString('devices.subsonic.v1') ?? '[]') as List).cast<Map>()) {
      final pw = await credentials.read('subsonic.${s['key']}');
      if (pw != null) _subsonic['${s['key']}'] = SubsonicClient('${s['url']}', '${s['user']}', pw);
    }
    downloads = DownloadManager(p.join(appDir, 'offline'), wifiOnly: _prefs.getBool('downloads.wifiOnly') ?? true, onWifi: _onWifi ?? _wifi,
        quotaBytes: (_prefs.getInt('downloads.quotaMb') ?? 4096) * 1024 * 1024);
    await downloads.load();
    playback.resolveUri = resolve;
    if (startPolling) _poll = Timer.periodic(pollEvery, (_) => tick());
    notifyListeners();
  }

  static Future<bool> _wifi() async {
    try {
      final r = await Connectivity().checkConnectivity();
      return r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet);
    } catch (_) {
      return true; // unknown → don't block (desktop without the plugin)
    }
  }

  String _defaultName() => switch (defaultTargetPlatform) {
        TargetPlatform.android => 'Android device',
        TargetPlatform.iOS => 'iPhone or iPad',
        TargetPlatform.macOS => 'Mac',
        TargetPlatform.windows => 'Windows PC',
        TargetPlatform.linux => 'Linux computer',
        _ => 'This device',
      };

  void _saveLinks() => _prefs.setString('devices.links.v1', jsonEncode(links.map((l) => l.toJson()).toList()));

  void _say(String m) {
    message = m;
    notifyListeners();
  }

  // ------------------------------------------------------------ sources
  static String hubPrefix(String hubId) => 'hub:$hubId/';

  /// Where a track plays from now, or null if it cannot play here.
  String? resolve(Track t) {
    final u = t.uri;
    if (u.startsWith('hub:') || u.startsWith('subsonic:')) {
      final local = downloads.localPath(t.stableId);
      if (local != null) return local; // completed offline copy wins
      if (u.startsWith('subsonic:')) {
        final key = u.substring(9, u.indexOf('/'));
        final c = _subsonic[key];
        return c?.streamUrl(u.substring(u.indexOf('/') + 1));
      }
      final hubId = u.substring(4, u.indexOf('/'));
      final link = links.where((l) => l.hubId == hubId).firstOrNull;
      final tok = _tokens[hubId];
      if (link == null || tok == null || _online[hubId] != true) return null;
      return HubClient.streamUrl(link.addresses.first, u.substring(u.indexOf('/') + 1), tok, format: transcode == 'original' ? null : transcode);
    }
    return u;
  }

  @override
  String sourceLabel(Track t) {
    if (!t.uri.startsWith('hub:') && !t.uri.startsWith('subsonic:')) return 'This device';
    if (downloads.isAvailable(t.stableId)) return 'Offline copy (original file)';
    if (t.uri.startsWith('subsonic:')) return 'Subsonic server (original file)';
    final hub = links.where((l) => t.uri.startsWith(hubPrefix(l.hubId))).firstOrNull;
    final name = hub?.hubName ?? 'Hub';
    return transcode == 'original' ? 'Streaming from $name (original file)' : 'Streaming from $name (transcoded $transcode)';
  }

  @override
  bool availableOffline(Track t) => (!t.uri.startsWith('hub:') && !t.uri.startsWith('subsonic:')) || downloads.isAvailable(t.stableId);

  // ------------------------------------------------------------ pairing
  @override
  Future<String> pair(String addressOrQr, String code) async {
    final qr = PairingTarget.parse(addressOrQr);
    try {
      final link = await client.pair(qr?.baseUrl ?? addressOrQr, qr?.code ?? code, name: deviceName, type: deviceType, expectedHubId: qr?.expectedHubId);
      links.removeWhere((l) => l.hubId == link.hubId);
      links.add(link);
      _saveLinks();
      if (link.pendingApproval) {
        _say('Waiting for approval on ${link.hubName}. Check that it shows ${DeviceIdentity.display(identity.id)}.');
      } else {
        _say('Paired with ${link.hubName}');
        await syncNow();
      }
      return message!;
    } on HubError catch (e) {
      _say(e.message);
      return e.message;
    }
  }

  @override
  Future<void> addAddress(String hubId, String address) async {
    final l = links.firstWhere((l) => l.hubId == hubId);
    final base = HubClient.normalizeBase(address);
    if (!l.addresses.contains(base)) l.addresses.add(base);
    _saveLinks();
    notifyListeners();
  }

  /// Leaves a hub: tells it (if reachable) and removes its songs, keeping
  /// local files and downloaded copies the user pinned.
  @override
  Future<void> unpair(String hubId) async {
    final l = links.where((x) => x.hubId == hubId).firstOrNull;
    if (l == null) return;
    try {
      await client.call(l, 'POST', '/devices/unpair');
    } catch (_) {}
    links.remove(l);
    _saveLinks();
    library.replaceSource(hubPrefix(hubId), const []);
    _say('Unpaired from ${l.hubName}');
  }

  @override
  Future<void> renameSelf(String name) async {
    deviceName = name.trim().isEmpty ? deviceName : name.trim();
    await _prefs.setString('devices.name', deviceName);
    for (final l in links) {
      try {
        await client.call(l, 'POST', '/devices/rename', {'name': deviceName});
      } catch (_) {}
    }
    notifyListeners();
  }

  // --------------------------------------------------------------- sync
  @override
  Future<void> syncNow() async {
    for (final l in links) {
      try {
        final lib = await client.call(l, 'GET', '/library');
        l.pendingApproval = false;
        _online[l.hubId] = true;
        _tokens[l.hubId] = await client.streamToken(l);
        library.replaceSource(hubPrefix(l.hubId), [
          for (final t in (lib['tracks'] as List).cast<Map>())
            Track(
              uri: '${hubPrefix(l.hubId)}${t['id']}',
              title: '${t['title']}',
              artist: '${t['artist'] ?? ''}',
              album: '${t['album'] ?? ''}',
              albumArtist: '${t['albumArtist'] ?? ''}',
              genre: '${t['genre'] ?? ''}',
              discNo: t['disc'] as int?,
              trackNo: t['track'] as int?,
              year: t['year'] as int?,
              durationMs: t['durationMs'] as int?,
              kind: t['kind'] == 'video' ? MediaKind.video : MediaKind.audio,
            ),
        ]);
        // Playlists: exchange ops both ways (idempotent).
        final r = await client.call(l, 'POST', '/sync/playlists', {
          'have': playlists.crdt.log.map((o) => o.id).toList(),
          'ops': playlists.crdt.log.map((o) => o.toJson()).toList(),
        });
        playlists.mergeRemote((r['ops'] as List).map(PlaylistOp.tryFromJson).whereType<PlaylistOp>());
        final dv = await client.call(l, 'GET', '/devices');
        _remoteDevices[l.hubId] = (dv['devices'] as List).cast<Map>().map((m) => m.cast<String, Object?>()).toList();
        _owners[l.hubId] = dv['owner'] as String?;
        l.lastSyncUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
      } on HubError catch (e) {
        _online[l.hubId] = false;
        if (e.message.contains('Waiting for approval')) {
          l.pendingApproval = true;
        } else if (e.status == 401) {
          message = '${l.hubName} no longer accepts this device (revoked). Pair again to reconnect.';
        } else if (e.offline) {
          message = '${l.hubName} is offline. Downloaded songs still play.';
        } else {
          message = e.message;
        }
      }
    }
    _saveLinks();
    notifyListeners();
  }

  /// Opt-in: exchange listening history with hubs (dedup by event id).
  Future<int> syncHistoryWith(List<Map<String, Object?>> local, void Function(List<Map<String, Object?>>) addRemote) async {
    if (!syncHistory) return 0;
    var n = 0;
    for (final l in links.where((l) => _online[l.hubId] == true)) {
      final r = await client.call(l, 'POST', '/sync/history', {'have': [for (final s in local) s['id']], 'sessions': local});
      final remote = (r['sessions'] as List).cast<Map>().map((m) => m.cast<String, Object?>()).toList();
      addRemote(remote);
      n += remote.length;
    }
    return n;
  }

  // ------------------------------------------------------------ handoff
  HubLink? _linkForDevice(String deviceId) {
    for (final e in _remoteDevices.entries) {
      if (e.value.any((d) => d['id'] == deviceId)) return links.where((l) => l.hubId == e.key).firstOrNull;
    }
    return null;
  }

  /// Sends playback to another device. This device keeps playing until the
  /// destination confirms it started, then pauses — never both at once.
  @override
  Future<String> handoff(String deviceId, {Duration timeout = const Duration(seconds: 20)}) async {
    final link = _linkForDevice(deviceId);
    final snap = playback.snapshot();
    if (link == null) return 'That device is not reachable through a paired hub.';
    if (snap == null) return 'Nothing is playing.';
    try {
      final h = await client.call(link, 'POST', '/handoff', {'target': deviceId, 'snapshot': snap.toJson()});
      final epoch = h['epoch'];
      final end = DateTime.now().add(timeout);
      while (DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        final st = await client.call(link, 'GET', '/handoff/status?epoch=$epoch');
        if (st['state'] == 'accepted') {
          await playback.pause();
          return _sayRet('Now playing on ${_nameOf(deviceId)}.');
        }
        if (st['state'] == 'failed') return _sayRet('${_nameOf(deviceId)} couldn\'t start: ${st['reason']}. Still playing here.');
      }
      return _sayRet('${_nameOf(deviceId)} didn\'t respond. Still playing here.');
    } on HubError catch (e) {
      return _sayRet('Handoff failed: ${e.message}. Still playing here.');
    }
  }

  String _sayRet(String m) {
    _say(m);
    return m;
  }

  String _nameOf(String id) {
    for (final list in _remoteDevices.values) {
      for (final d in list) {
        if (d['id'] == id) return '${d['name']}';
      }
    }
    return 'the other device';
  }

  /// "Play here": take over whatever another device is playing.
  @override
  Future<String> continueHere() async {
    for (final l in links.where((l) => _online[l.hubId] == true)) {
      try {
        final st = await client.call(l, 'GET', '/playback/state');
        final snap = PlaybackSnapshot.tryFromJson(st['snapshot']);
        if (snap == null || st['owner'] == identity.id) continue;
        final missing = await playback.restore(snap, library.byStableId, play: true);
        if (!playback.hasMedia) return _sayRet('None of those songs can play on this device.');
        final h = await client.call(l, 'POST', '/handoff', {'target': identity.id, 'snapshot': snap.toJson()});
        await client.call(l, 'POST', '/handoff/ack', {'epoch': h['epoch']});
        return _sayRet('Continuing here${missing.isEmpty ? '' : ' (${missing.length} songs unavailable on this device were skipped)'}.');
      } on HubError catch (_) {}
    }
    return _sayRet('Nothing is playing on your other devices.');
  }

  /// Periodic work while the app is open: incoming handoffs, ownership,
  /// remote commands, publishing state. Background limits apply.
  Future<void> tick() async {
    for (final l in List.of(links)) {
      if (l.pendingApproval) continue;
      try {
        final h = (await client.call(l, 'GET', '/handoff/pending'))['handoff'] as Map?;
        _online[l.hubId] = true;
        if (h != null) await _acceptHandoff(l, h.cast<String, Object?>());
        final cmds = (await client.call(l, 'GET', '/remote/pending'))['commands'] as List;
        for (final c in cmds.cast<Map>()) {
          final rc = RemoteCommand.tryFromJson(c);
          if (rc == null) continue;
          final ack = await linkPlay.run(rc);
          try {
            await client.call(l, 'POST', '/remote/ack', ack.toJson());
          } on HubError catch (_) {}
        }
        if (linkPlay.enabled && playback.hasMedia) {
          await client.call(l, 'POST', '/remote/state', {'state': {...linkPlay.state(), 'boot': _boot}});
        }
        if (playback.playing) {
          final r = await client.call(l, 'POST', '/playback/state', {'snapshot': playback.snapshot()?.toJson()});
          if (r['accepted'] == false && r['owner'] != identity.id) {
            await playback.pause(); // another device took over: avoid double playback
            _say('Playback moved to ${_nameOf('${r['owner']}')}.');
          }
        }
      } on HubError catch (e) {
        _online[l.hubId] = !e.offline;
      }
    }
    notifyListeners();
  }

  Future<void> _acceptHandoff(HubLink l, Map<String, Object?> h) async {
    final snap = PlaybackSnapshot.tryFromJson(h['snapshot']);
    if (snap == null) {
      await client.call(l, 'POST', '/handoff/fail', {'epoch': h['epoch'], 'reason': 'Invalid playback state'});
      return;
    }
    final missing = await playback.restore(snap, library.byStableId, play: true);
    if (!playback.hasMedia) {
      await client.call(l, 'POST', '/handoff/fail', {'epoch': h['epoch'], 'reason': '${missing.length} songs are not available on ${l.hubName == '' ? 'this device' : deviceName}'});
      _say('Couldn\'t continue here: those songs aren\'t available on this device.');
      return;
    }
    await client.call(l, 'POST', '/handoff/ack', {'epoch': h['epoch']});
    _say('Continuing from ${_nameOf('${h['from']}')}${missing.isEmpty ? '' : ' (${missing.length} unavailable songs skipped)'}.');
  }

  @override
  Future<String> sendRemote(String deviceId, String command) async {
    final link = _linkForDevice(deviceId);
    if (link == null) return 'Not reachable';
    return sendCommand(deviceId, command);
  }

  // ---------------------------------------------------------- downloads
  @override
  Future<String> download(List<Track> tracks, {bool pin = false}) async {
    var ok = 0, failed = 0;
    String? lastMsg;
    for (final t in tracks) {
      if (!t.uri.startsWith('hub:')) {
        ok++; // already on this device
        continue;
      }
      final hubId = t.uri.substring(4, t.uri.indexOf('/'));
      final link = links.where((l) => l.hubId == hubId).firstOrNull;
      final tok = _tokens[hubId];
      if (link == null || tok == null) {
        failed++;
        lastMsg = 'Hub not reachable';
        continue;
      }
      final id = t.uri.substring(t.uri.indexOf('/') + 1);
      final base = link.addresses.first;
      String sha = '';
      int size = 0;
      String ext = 'bin';
      try {
        final r = await HttpClient().getUrl(Uri.parse('$base/hash/$id?t=${Uri.encodeQueryComponent(tok)}')).then((q) => q.close());
        final j = jsonDecode(await utf8.decodeStream(r)) as Map;
        sha = '${j['sha256'] ?? ''}';
        size = (j['size'] as int?) ?? 0;
        ext = '${j['ext'] ?? 'bin'}';
      } catch (_) {
        failed++;
        lastMsg = '${link.hubName} is offline';
        continue;
      }
      final res = await downloads.download(t.stableId, HubClient.streamUrl(base, id, tok), size: size, ext: ext, expectedSha: sha, pin: pin);
      res.ok ? ok++ : failed++;
      if (!res.ok) lastMsg = res.message;
    }
    final m = failed == 0 ? 'Downloaded $ok songs for offline listening' : 'Downloaded $ok, $failed not yet: $lastMsg';
    _say(m);
    return m;
  }

  /// Downloads + verifies everything in the given playlists and reports a
  /// verified offline status. Nothing pinned is ever evicted.
  @override
  Future<({int ready, List<String> missing})> prepareForTravel(List<String> playlistIds) async {
    final tracks = <Track>[];
    final missing = <String>[];
    for (final id in playlistIds) {
      final r = playlists.resolve(id);
      tracks.addAll(r.playable);
      missing.addAll(r.unavailable);
    }
    await download(tracks, pin: true);
    final bad = await downloads.verifyAll(tracks.where((t) => t.uri.startsWith('hub:')).map((t) => t.stableId));
    var ready = 0;
    for (final t in tracks) {
      if (availableOffline(t) && !bad.contains(t.stableId) && (t.uri.startsWith('hub:') || await File(t.uri).exists() || t.uri.contains('://'))) {
        ready++;
      } else {
        missing.add(t.stableId);
      }
    }
    _say(missing.isEmpty ? 'Ready for travel: all $ready songs verified offline.' : '$ready songs ready offline, ${missing.length} not available offline.');
    return (ready: ready, missing: missing);
  }

  // -------------------------------------------------------- subsonic
  @override
  Future<String> addSubsonic(String url, String user, String password) async {
    final c = SubsonicClient(url, user, password);
    try {
      await c.ping();
    } catch (e) {
      return _sayRet('Could not connect: $e');
    }
    final key = identity.id.substring(4, 10) + DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    await credentials.write('subsonic.$key', password);
    final list = (jsonDecode(_prefs.getString('devices.subsonic.v1') ?? '[]') as List)..add({'key': key, 'url': url, 'user': user});
    await _prefs.setString('devices.subsonic.v1', jsonEncode(list));
    _subsonic[key] = c;
    final songs = await c.allSongs();
    library.replaceSource('subsonic:$key/', [
      for (final s in songs)
        Track(
            uri: 'subsonic:$key/${s.id}',
            title: s.title,
            artist: s.artist,
            album: s.album,
            albumArtist: s.albumArtist ?? '',
            genre: s.genre ?? '',
            trackNo: s.track,
            discNo: s.disc,
            year: s.year,
            durationMs: s.seconds == null ? null : s.seconds! * 1000,
            kind: MediaKind.audio),
    ]);
    return _sayRet('Added ${songs.length} songs from the Subsonic server');
  }

  // -------------------------------------------------------- hosting
  @override
  bool get canHost => !kIsWeb && (Platform.isLinux || Platform.isMacOS || Platform.isWindows);

  @override
  Future<String> startHostedHub(List<String> musicDirs, {String name = ''}) async {
    if (!canHost) return 'Hosting a hub is available on desktop computers. On phones, background limits make an always-on server unreliable.';
    hostedHub = HubServer(dataDir: p.join(appDir, 'hub'), musicDirs: musicDirs, name: name.isEmpty ? '$deviceName Hub' : name);
    try {
      await hostedHub!.start();
      _beacon = HubBeacon(hubId: hostedHub!.identity.id, name: hostedHub!.name, apiPort: hostedHub!.boundPort);
      await _beacon!.start();
    } catch (e) {
      hostedHub = null;
      return _sayRet('Could not start the hub: $e');
    }
    return _sayRet('Hub running on port ${hostedHub!.boundPort}');
  }

  @override
  Future<void> stopHostedHub() async {
    _beacon?.stop();
    await hostedHub?.stop();
    hostedHub = null;
    notifyListeners();
  }

  @override
  Future<void> startDiscovery() async {
    discovery ??= HubDiscovery();
    if (await discovery!.start()) discovery!.changes.listen((_) => notifyListeners());
  }

  // -------------------------------------------------------- view
  @override
  List<DeviceRow> get rows {
    final out = <DeviceRow>[
      DeviceRow(
        id: identity.id,
        name: '$deviceName (this device)',
        type: deviceType,
        online: true,
        connection: 'Local',
        sources: '${library.all.where((t) => !t.uri.startsWith('hub:') && !t.uri.startsWith('subsonic:')).length} local · ${downloads.items.values.where((i) => i.complete).length} offline copies',
        isThisDevice: true,
        isPlaying: playback.playing,
      ),
    ];
    for (final l in links) {
      out.add(DeviceRow(
        id: l.hubId,
        hubId: l.hubId,
        name: l.hubName,
        type: 'hub',
        online: _online[l.hubId] == true,
        connection: l.pendingApproval ? 'Waiting for approval' : l.method,
        sources: '${library.all.where((t) => t.uri.startsWith(hubPrefix(l.hubId))).length} songs',
        lastSyncUtc: l.lastSyncUtc,
      ));
      for (final d in _remoteDevices[l.hubId] ?? const <Map<String, Object?>>[]) {
        if (d['id'] == identity.id) continue;
        out.add(DeviceRow(
          id: '${d['id']}',
          hubId: l.hubId,
          name: '${d['name']}',
          type: '${d['type']}',
          online: d['online'] == true,
          connection: 'Via ${l.hubName}',
          sources: 'Plays from ${l.hubName}',
          isPlaying: _owners[l.hubId] == d['id'],
        ));
      }
    }
    return out;
  }

  @override
  Map<DeviceCapability, String> get capabilityStatus => {
        DeviceCapability.librarySync: links.isEmpty ? 'Pair a hub to sync playlists' : 'On (playlists; listening history ${syncHistory ? 'on' : 'off — opt-in'})',
        DeviceCapability.streaming: links.isEmpty && _subsonic.isEmpty ? 'Pair a hub or add a Subsonic server' : 'Available when the source is reachable',
        DeviceCapability.remoteControl: links.isEmpty ? 'Needs a paired hub' : 'Available for devices paired to the same hub',
        DeviceCapability.handoff: links.isEmpty ? 'Needs a paired hub' : 'Available (one device plays at a time)',
        DeviceCapability.multiRoom: 'Not available — synchronized playback needs clock sync, buffering and drift correction that are not implemented',
      };

  // DeviceDirectory (Music Brain)
  @override
  List<Map<String, Object?>> describe() => [
        for (final r in rows.where((r) => !r.isThisDevice && r.type != 'hub')) {'id': r.id, 'name': r.name, 'type': r.type, 'online': r.online},
      ];

  @override
  bool exists(String id) => describe().any((d) => d['id'] == id);

  // -------------------------------------------------- DeviceApi adapters
  @override
  List<({String name, String address, String baseUrl})> get discovered =>
      [for (final h in discovery?.found.values ?? const <DiscoveredHub>[]) (name: h.name, address: h.address, baseUrl: h.baseUrl)];
  @override
  HostedHubView? get hosted => hostedHub == null ? null : _HostedView(hostedHub!);
  @override
  int get usedBytes => downloads.usedBytes;
  @override
  int get quotaBytes => downloads.quotaBytes;
  @override
  set quotaBytes(int v) {
    downloads.quotaBytes = v;
    _prefs.setInt('downloads.quotaMb', v ~/ (1024 * 1024));
    notifyListeners();
  }
  @override
  bool get wifiOnly => downloads.wifiOnly;
  @override
  set wifiOnly(bool v) {
    downloads.wifiOnly = v;
    _prefs.setBool('downloads.wifiOnly', v);
    notifyListeners();
  }
  @override
  List<({String trackId, int size, bool pinned})> get offlineItems =>
      [for (final i in downloads.items.values.where((i) => i.complete)) (trackId: i.trackId, size: i.size, pinned: i.pinned)];
  @override
  Future<void> setPinned(String trackId, bool pinned) async {
    await downloads.setPinned(trackId, pinned);
    notifyListeners();
  }
  @override
  Future<void> removeDownload(String trackId) async {
    await downloads.remove(trackId);
    notifyListeners();
  }
  @override
  Future<List<String>> verifyDownloads() => downloads.verifyAll();

  @override
  void dispose() {
    _poll?.cancel();
    discovery?.stop();
    _beacon?.stop();
    hostedHub?.stop();
    super.dispose();
  }
}

class _HostedView implements HostedHubView {
  _HostedView(this.h);
  final HubServer h;
  @override
  String get identityId => h.identity.id;
  @override
  int get port => h.boundPort;
  @override
  ({String code, String uri}) newCode(String host) {
    final c = h.newPairingCode();
    return (code: c.code, uri: h.pairingUri(c, host));
  }
  @override
  List<({String id, String name})> get devices => [for (final d in h.devices.values) (id: d.id, name: d.name)];
  @override
  List<({String id, String name})> get pending => [for (final d in h.pendingApproval.values) (id: d.id, name: d.name)];
  @override
  Future<bool> revoke(String id) => h.revoke(id);
  @override
  Future<void> approve(String id) => h.approve(id);
}
