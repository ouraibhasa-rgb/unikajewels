import 'package:material_ui/material_ui.dart';

import '../audio/dsp.dart';
import '../core/capabilities.dart';
import '../devices/device_api.dart';
import '../devices/device_view.dart';
import '../devices/identity.dart';
import '../nav/nav.dart';
import 'pages/field_header.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';

DeviceApi? _ds(AppServices s) => s.maybe<DeviceApi>();

String _ago(int utc) {
  if (utc == 0) return 'never';
  final d = DateTime.now().toUtc().difference(DateTime.fromMillisecondsSinceEpoch(utc, isUtc: true));
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes} min ago';
  if (d.inDays < 1) return '${d.inHours} h ago';
  return '${d.inDays} d ago';
}

IconData _icon(String type) => switch (type) {
      'tablet' => Icons.tablet_mac_rounded,
      'desktop' => Icons.desktop_windows_rounded,
      'tv' => Icons.tv_rounded,
      'hub' => Icons.dns_rounded,
      'web' => Icons.public_rounded,
      _ => Icons.smartphone_rounded,
    };

MenuPage myDevicesMenu() => MenuPage('My Devices', (s) {
      final ds = _ds(s);
      if (ds == null || !ds.supported) {
        return [MenuEntry(ds?.unsupportedReason ?? 'My Devices is available in the native apps.')];
      }
      return [
        for (final r in ds.rows)
          MenuEntry(r.name,
              icon: _icon(r.type),
              detail: '${r.online ? 'online' : 'offline'}${r.isPlaying ? ' · playing' : ''}',
              chevron: true,
              onSelect: () => s.nav.push(deviceDetail(r.id))),
        MenuEntry('Pair a Hub…', icon: Icons.add_link_rounded, chevron: true, onSelect: () => s.nav.push(PairPage())),
        MenuEntry('Find Hubs on This Network', icon: Icons.wifi_find_rounded, chevron: true, onSelect: () {
          ds.startDiscovery();
          s.nav.push(discoveredMenu());
        }),
        if (ds.canHost) MenuEntry(ds.hosted == null ? 'Host a Music Hub Here' : 'This Computer\'s Hub', icon: Icons.dns_rounded, chevron: true, onSelect: () => s.nav.push(hostMenu())),
        MenuEntry('Play Here (continue from another device)', icon: Icons.download_for_offline_outlined, onSelect: () => s.run(ds.continueHere)),
        MenuEntry('Sync Now', icon: Icons.sync_rounded, onSelect: () => s.run(() async {
              await ds.syncNow();
              return ds.message ?? 'Synced';
            })),
        MenuEntry('Downloads & Offline', icon: Icons.offline_pin_outlined, chevron: true, onSelect: () => s.nav.push(downloadsMenu())),
        MenuEntry('Add Subsonic Server…', icon: Icons.cloud_queue_rounded, chevron: true, onSelect: () => s.nav.push(SubsonicPage())),
        MenuEntry('What Works Between Devices', chevron: true, onSelect: () => s.nav.push(TextPage('Capabilities', [
              for (final e in ds.capabilityStatus.entries) '${e.key.title}: ${e.value}',
            ]))),
        MenuEntry('Listening Away from Home', chevron: true, onSelect: () => s.nav.push(remoteAccessPage())),
        MenuEntry('Allow Link & Play on This Device', detail: ds.linkPlayReceive ? 'On' : 'Off (opt-in)', onSelect: () {
          ds.linkPlayReceive = !ds.linkPlayReceive;
          s.nav.toast(ds.linkPlayReceive ? 'Paired devices on your hub can now control playback here' : 'Remote commands will be refused');
        }),
        MenuEntry('Sync Listening History', detail: ds.syncHistory ? 'On' : 'Off (opt-in)', onSelect: () => ds.syncHistory = !ds.syncHistory),
        if (ds.message != null) MenuEntry(ds.message!),
      ];
    });

MenuPage deviceDetail(String id) => MenuPage('Device', (s) {
      final ds = _ds(s)!;
      final r = ds.rows.where((x) => x.id == id).firstOrNull;
      if (r == null) return const [MenuEntry('This device is no longer paired')];
      return [
        MenuEntry(r.name, icon: _icon(r.type)),
        MenuEntry('Type', detail: r.type),
        MenuEntry('Status', detail: r.online ? 'Online' : 'Offline'),
        MenuEntry('Music', detail: r.sources),
        MenuEntry('Connection', detail: r.connection),
        if (r.type == 'hub') MenuEntry('Last Sync', detail: _ago(r.lastSyncUtc)),
        MenuEntry('Identity', detail: DeviceIdentity.display(r.id)),
        if (r.isThisDevice) ...[
          MenuEntry('Rename This Device…', chevron: true, onSelect: () => s.nav.push(_RenamePage())),
          MenuEntry('Play Here', onSelect: () => s.run(ds.continueHere)),
        ] else if (r.type == 'hub') ...[
          MenuEntry('Sync Now', onSelect: () => s.run(() async {
                await ds.syncNow();
                return ds.message ?? 'Synced';
              })),
          MenuEntry('Add Another Address (e.g. Tailscale)…', chevron: true, onSelect: () => s.nav.push(_AddressPage(r.hubId!))),
          MenuEntry('Unpair from This Hub…', chevron: true, onSelect: () => s.nav.push(MenuPage('Unpair?', (s) => [
                MenuEntry('Cancel', onSelect: s.nav.back),
                MenuEntry('Unpair (downloaded songs stay)', onSelect: () {
                  ds.unpair(r.hubId!);
                  s.nav.popToRoot();
                }),
              ]))),
        ] else ...[
          MenuEntry('Link & Play: Control ${r.name}', icon: Icons.settings_remote_rounded, chevron: true, onSelect: () => s.nav.push(remoteControlPage(r.id, r.name))),
          if (s.playback.hasMedia)
            MenuEntry('Play Up Next on ${r.name}', icon: Icons.cast_rounded, onSelect: () => s.run(() => ds.playOn(r.id, s.playback.queue, s.playback.index))),
          MenuEntry('Continue Playback There (handoff)', icon: Icons.swap_horiz_rounded, onSelect: () => s.run(() => ds.handoff(r.id))),
          const MenuEntry('Remote control is not synchronized multi-room audio.'),
        ],
      ];
    });

class PairPage extends MenuPage with IdleExempt {
  PairPage({this.address = ''}) : super('Pair a Hub', (s) => const []);
  String address;
  String code = '';

  @override
  List<MenuEntry> get entries => [
        MenuEntry('Pair', icon: Icons.link_rounded, onSelect: () => services.run(() async {
              final m = await _ds(services)!.pair(address, code);
              if (m.startsWith('Paired') || m.startsWith('Waiting')) nav.back();
              return m;
            })),
        MenuEntry('Cancel', onSelect: nav.back),
        MenuEntry('This device: ${DeviceIdentity.display(_ds(services)!.identityId)}'),
        const MenuEntry('Check the hub shows the same identity before approving.'),
      ];

  @override
  Widget Function(BuildContext)? get header => (c) => Column(mainAxisSize: MainAxisSize.min, children: [
        FieldHeader(label: 'Hub address or QR text', hint: '192.168.1.20 or rwpair://…', initial: address, onChanged: (v) => address = v),
        FieldHeader(label: 'Pairing code', hint: 'XXXX-XXXX', onChanged: (v) => code = v),
      ]);
}

MenuPage discoveredMenu() => MenuPage('Hubs on This Network', (s) {
      final found = _ds(s)!.discovered;
      return [
        for (final h in found)
          MenuEntry(h.name, detail: h.address, chevron: true, onSelect: () => s.nav.push(PairPage(address: h.baseUrl))),
        if (found.isEmpty) const MenuEntry('Searching… (guest Wi-Fi and some routers block discovery — pair by address instead)'),
        MenuEntry('Enter Address Manually…', chevron: true, onSelect: () => s.nav.push(PairPage())),
      ];
    });

MenuPage hostMenu() => MenuPage('Music Hub', (s) {
      final ds = _ds(s)!;
      final hub = ds.hosted;
      if (hub == null) {
        final roots = {for (final t in s.library.all.where((t) => !t.uri.contains(':/') && t.uri.startsWith('/'))) _dirOf(t.uri)}.toList();
        return [
          MenuEntry('Start Hub with Library Folders', detail: '${roots.length} folders', onSelect: () => s.run(() => ds.startHostedHub(roots))),
          const MenuEntry('Serves only the folders listed, to paired devices.'),
          const MenuEntry('For an always-on hub, run the headless hub on a computer or NAS (see README).'),
        ];
      }
      return [
        MenuEntry('Hub Identity', detail: DeviceIdentity.display(hub.identityId)),
        MenuEntry('Port', detail: '${hub.port}'),
        MenuEntry('Show Pairing Code', chevron: true, onSelect: () {
          final c = hub.newCode('this-computer');
          s.nav.push(TextPage('Pairing Code', [
            '${c.code.substring(0, 4)}-${c.code.substring(4)}',
            'Enter this code on the device you want to pair, with this computer\'s address. It works once and expires in 5 minutes.',
            'Hub identity: ${DeviceIdentity.display(hub.identityId)}',
          ]));
        }),
        for (final d in hub.devices)
          MenuEntry(d.name, detail: DeviceIdentity.display(d.id), chevron: true, onSelect: () => s.nav.push(MenuPage(d.name, (s) => [
                MenuEntry('Identity', detail: DeviceIdentity.display(d.id)),
                MenuEntry('Revoke Access Now', onSelect: () async {
                  await hub.revoke(d.id);
                  s.nav.back();
                  s.nav.toast('${d.name} revoked');
                }),
              ]))),
        for (final d in hub.pending)
          MenuEntry('Approve ${d.name}?', detail: DeviceIdentity.display(d.id), onSelect: () => hub.approve(d.id)),
        MenuEntry('Stop Hub', onSelect: ds.stopHostedHub),
      ];
    });

String _dirOf(String path) => path.substring(0, path.lastIndexOf('/').clamp(1, path.length));

MenuPage downloadsMenu() => MenuPage('Downloads & Offline', (s) {
      final ds = _ds(s)!;
      final dm = ds;
      final mb = dm.usedBytes ~/ (1024 * 1024);
      return [
        MenuEntry('Storage Used', detail: '$mb MB of ${dm.quotaBytes ~/ (1024 * 1024)} MB'),
        MenuEntry('Storage Limit', detail: '${dm.quotaBytes ~/ (1024 * 1024)} MB', onSelect: () {
          const steps = [1024, 4096, 16384, 65536];
          final cur = dm.quotaBytes ~/ (1024 * 1024);
          final next = steps[(steps.indexOf(cur) + 1) % steps.length];
          dm.quotaBytes = next * 1024 * 1024;
          s.nav.refresh();
        }),
        MenuEntry('Download on Wi-Fi Only', detail: dm.wifiOnly ? 'On' : 'Off', onSelect: () {
          dm.wifiOnly = !dm.wifiOnly;
          s.nav.refresh();
        }),
        MenuEntry('Stream Quality', detail: ds.transcode == 'original' ? 'Original file' : ds.transcode, onSelect: () {
          const steps = ['original', 'opus128', 'mp3_192'];
          ds.transcode = steps[(steps.indexOf(ds.transcode) + 1) % steps.length];
          s.nav.refresh();
        }),
        MenuEntry('Prepare for Travel…', icon: Icons.luggage_rounded, chevron: true, onSelect: () => s.nav.push(travelMenu())),
        MenuEntry('Verify Downloads', onSelect: () => s.run(() async {
              final bad = await dm.verifyDownloads();
              return bad.isEmpty ? 'All downloads verified' : '${bad.length} downloads failed verification and will be re-downloaded';
            })),
        for (final it in dm.offlineItems)
          MenuEntry(s.library.byStableId(it.trackId)?.title ?? it.trackId,
              detail: '${it.size ~/ 1024} KB${it.pinned ? ' · pinned' : ''}',
              onSelect: () async {
                await dm.setPinned(it.trackId, !it.pinned);
                s.nav.refresh();
              },
              onLong: () async {
                await dm.removeDownload(it.trackId);
                s.nav.toast('Removed offline copy');
                s.nav.refresh();
              },
              semanticHint: 'Select to pin or unpin, long press to remove'),
      ];
    });

MenuPage travelMenu() {
  final chosen = <String>{};
  return MenuPage('Prepare for Travel', (s) => [
        MenuEntry('Download & Verify ${chosen.length} Playlists', icon: Icons.check_rounded, onSelect: () => s.run(() async {
              if (chosen.isEmpty) return 'Choose playlists first';
              final r = await _ds(s)!.prepareForTravel(chosen.toList());
              return r.missing.isEmpty ? 'Verified: all ${r.ready} songs play offline' : '${r.ready} ready; ${r.missing.length} will NOT play offline';
            })),
        for (final p in s.playlists.playlists)
          MenuEntry(p.name, detail: '${p.trackIds.length}', checked: chosen.contains(p.id), onSelect: () {
            chosen.contains(p.id) ? chosen.remove(p.id) : chosen.add(p.id);
          }),
        const MenuEntry('Downloaded travel songs are pinned and never removed automatically.'),
      ]);
}

TextPage remoteAccessPage() => TextPage('Away from Home', const [
      'Streaming from your hub needs an internet connection and a hub that is switched on and reachable. If it is off, songs you downloaded still play.',
      'Recommended: use a private network you already have, such as Tailscale. Install it on the hub computer and on this device, then add the hub\'s Tailscale address (for example 100.x.y.z or hub.your-tailnet.ts.net) under My Devices › your hub › Add Another Address.',
      'Tailscale encrypts traffic between your devices. RetroWheel does not route your other traffic through it and does not include its own VPN.',
      'On the same Wi-Fi, traffic between this device and the hub is authenticated but not encrypted.',
      'Not available in this build: an app-run relay for difficult networks, and cloud copies of your library. Both need servers, storage and costs that are not set up.',
    ]);

class _RenamePage extends MenuPage {
  _RenamePage() : super('Rename', (s) => const []);
  String name = '';
  @override
  List<MenuEntry> get entries => [
        MenuEntry('Save', onSelect: () {
          _ds(services)!.renameSelf(name);
          nav.back();
        }),
        MenuEntry('Cancel', onSelect: nav.back),
      ];
  @override
  Widget Function(BuildContext)? get header => (c) => FieldHeader(label: 'Device name', hint: '', initial: _ds(services)!.deviceName, autofocus: true, onChanged: (v) => name = v);
}

class _AddressPage extends MenuPage {
  _AddressPage(this.hubId) : super('Add Address', (s) => const []);
  final String hubId;
  String address = '';
  @override
  List<MenuEntry> get entries => [
        MenuEntry('Save', onSelect: () {
          _ds(services)!.addAddress(hubId, address);
          nav.back();
        }),
        MenuEntry('Cancel', onSelect: nav.back),
      ];
  @override
  Widget Function(BuildContext)? get header => (c) => FieldHeader(label: 'Address', hint: '100.x.y.z or name.ts.net', autofocus: true, onChanged: (v) => address = v);
}

class SubsonicPage extends MenuPage {
  SubsonicPage() : super('Subsonic Server', (s) => const []);
  String url = '', user = '', password = '';
  @override
  List<MenuEntry> get entries => [
        MenuEntry('Connect', onSelect: () => services.run(() async {
              final m = await _ds(services)!.addSubsonic(url, user, password);
              if (m.startsWith('Added')) nav.back();
              return m;
            })),
        MenuEntry('Cancel', onSelect: nav.back),
        MenuEntry('Works with Navidrome and other OpenSubsonic servers. ${(_ds(services)?.secretsInKeyring ?? false) ? 'The password is kept in the system keyring.' : 'No system keyring was found, so the password is kept in a file only your user account can read.'}'),
      ];
  @override
  Widget Function(BuildContext)? get header => (c) => Column(mainAxisSize: MainAxisSize.min, children: [
        FieldHeader(label: 'Server URL', hint: 'https://music.example.com', onChanged: (v) => url = v),
        FieldHeader(label: 'Username', hint: '', onChanged: (v) => user = v),
        _Password(onChanged: (v) => password = v),
      ]);
}

class _Password extends StatelessWidget {
  const _Password({required this.onChanged});
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        child: TextField(obscureText: true, onChanged: onChanged, decoration: const InputDecoration(isDense: true, labelText: 'Password', border: OutlineInputBorder())),
      );
}

/// Now Playing › Play On…
MenuPage playOnMenu() => MenuPage('Play On', (s) {
      final ds = _ds(s);
      final targets = ds == null || !ds.supported ? <DeviceRow>[] : ds.rows.where((r) => !r.isThisDevice && r.type != 'hub').toList();
      return [
        for (final r in targets)
          MenuEntry(r.name, icon: _icon(r.type), detail: r.online ? 'online' : 'offline', onSelect: () {
            s.nav.back();
            s.run(() => ds!.handoff(r.id));
          }),
        if (targets.isEmpty) const MenuEntry('No other devices — pair a hub in Settings › My Devices'),
      ];
    });

/// Link & Play remote: the other device plays; this one only sends
/// commands. Leaving this screen (or closing the app) does not stop it.
MenuPage remoteControlPage(String id, String name) {
  Map<String, Object?>? st;
  var loading = false;
  Future<void> refresh(AppServices s) async {
    if (loading) return;
    loading = true;
    st = await s.get<DeviceApi>().remoteState(id);
    loading = false;
    // Remember what the receiver itself can do (shown in Device Capabilities).
    final snd = (st?['sound'] as Map?);
    if (snd != null) s.maybe<CapabilityModel>()?.receiverAudio[name] = DspCaps.fromJson(snd['caps']);
    s.nav.refresh();
  }

  var first = true;
  return MenuPage('Control $name', (s) {
    final ds = s.get<DeviceApi>();
    if (first) {
      first = false;
      refresh(s);
    }
    Future<String> send(String type, [Map<String, Object?> args = const {}, int? qv]) async {
      final r = await ds.sendCommand(id, type, args: args, queueVersion: qv);
      await refresh(s);
      return r;
    }

    final m = st;
    final playing = m?['playing'] == true;
    final pos = (m?['positionMs'] as int?) ?? 0;
    final vol = (m?['volume'] as int?) ?? 50;
    final queue = ((m?['queue'] as List?) ?? const []).cast<Map>();
    final qv = m?['queueVersion'] as int?;
    final idx = (m?['index'] as int?) ?? -1;
    final stale = m != null && m['online'] != true;
    return [
      MenuEntry('Plays on: $name · from your hub · this device is the remote'),
      if (stale) ...[
        MenuEntry('No update from $name for over 30 seconds. It may be asleep, in standby, or the app was closed, so what is shown may be out of date.'),
        MenuEntry('Continue on This Device', icon: Icons.phone_android_rounded, onSelect: () => s.run(ds.continueHere)),
      ],
      MenuEntry(m == null ? (loading ? 'Connecting…' : '$name has not shared playback yet. Turn on "Allow Link & Play" there.') : '${m['title'] ?? 'Nothing playing'}${m['artist'] == null ? '' : ' — ${m['artist']}'}',
          detail: m == null ? null : (m['online'] == true ? (playing ? 'playing' : 'paused') : 'last seen'), onSelect: () => refresh(s)),
      MenuEntry(playing ? 'Pause' : 'Play', icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded, onSelect: () => s.run(() => send(playing ? 'pause' : 'play'))),
      MenuEntry('Next', icon: Icons.skip_next_rounded, onSelect: () => s.run(() => send('next'))),
      MenuEntry('Previous', icon: Icons.skip_previous_rounded, onSelect: () => s.run(() => send('previous'))),
      MenuEntry('Back 15 s', icon: Icons.replay_10_rounded, onSelect: () => s.run(() => send('seek', {'positionMs': (pos - 15000).clamp(0, 1 << 30)}))),
      MenuEntry('Forward 15 s', icon: Icons.forward_10_rounded, onSelect: () => s.run(() => send('seek', {'positionMs': pos + 15000}))),
      MenuEntry('Volume', detail: '$vol', onSelect: null),
      MenuEntry('Volume Up', icon: Icons.volume_up_rounded, onSelect: () => s.run(() => send('volume', {'level': (vol + 10).clamp(0, 100)}))),
      MenuEntry('Volume Down', icon: Icons.volume_down_rounded, onSelect: () => s.run(() => send('volume', {'level': (vol - 10).clamp(0, 100)}))),
      MenuEntry('Shuffle', detail: m?['shuffle'] == true ? 'On' : 'Off', onSelect: () => s.run(() => send('shuffle', {'on': m?['shuffle'] != true}))),
      MenuEntry('Repeat', detail: '${m?['repeat'] ?? 'off'}', onSelect: () {
        const order = ['off', 'all', 'one'];
        final next = order[(order.indexOf('${m?['repeat'] ?? 'off'}') + 1) % 3];
        s.run(() => send('repeat', {'mode': next}));
      }),
      _soundEntry(s, id, name, m, send),
      if (s.playback.hasMedia)
        MenuEntry('Play My Up Next There', icon: Icons.cast_rounded, onSelect: () => s.run(() => ds.playOn(id, s.playback.queue, s.playback.index))),
      if (queue.isNotEmpty) const MenuEntry('Up Next there (hold center to remove):'),
      for (var i = 0; i < queue.length; i++)
        MenuEntry('${queue[i]['title']}', icon: i == idx ? Icons.volume_up_rounded : null,
            onSelect: i == idx ? null : () => s.run(() => send('move', {'from': i, 'to': (idx + 1).clamp(0, queue.length - 1)}, qv)),
            onLong: i == idx ? null : () => s.run(() => send('remove', {'index': i}, qv)),
            semanticHint: 'Select to play next, hold for remove'),
      MenuEntry('Refresh', icon: Icons.refresh_rounded, onSelect: () => refresh(s)),
      const MenuEntry('Music plays on the other device from your hub. Closing this screen or this app does not stop it.'),
    ];
  });
}

/// Sound on the receiver: shows what *it* confirmed and what *its* engine
/// supports. Nothing is processed on this (silent) controller.
MenuEntry _soundEntry(AppServices s, String id, String name, Map<String, Object?>? m, Future<String> Function(String, [Map<String, Object?>, int?]) send) {
  final snd = (m?['sound'] as Map?)?.cast<String, Object?>();
  if (snd == null) return MenuEntry('Sound on $name', detail: 'not reported');
  final caps = DspCaps.fromJson(snd['caps']);
  final label = '${snd['preset']}${snd['edited'] == true ? ' (edited)' : ''}${snd['bypass'] == true ? ' · bypassed' : ''}';
  return MenuEntry('Sound on $name', detail: label, chevron: true, onSelect: () => s.nav.push(MenuPage('Sound on $name', (s) {
        final available = ((snd['available'] as List?) ?? const []).cast<String>().toSet();
        return [
          MenuEntry('Confirmed by $name: $label'),
          if (!caps.eq) MenuEntry('$name cannot process audio. Music plays normally.')
          else ...[
            MenuEntry('Bypass on $name', detail: snd['bypass'] == true ? 'On' : 'Off', onSelect: () => s.run(() => send('sound_bypass', {'on': snd['bypass'] != true}))),
            for (final p in factoryPresets)
              MenuEntry(p.name,
                  checked: snd['presetId'] == p.id,
                  detail: available.contains(p.id) ? null : 'not on $name',
                  onSelect: () => s.run(() async {
                        if (!available.contains(p.id)) return '${p.name} is not available on $name';
                        final r = await send('sound_preset', {'id': p.id});
                        s.nav.back();
                        return r;
                      })),
            MenuEntry('$name supports: EQ ${caps.eq ? 'yes' : 'no'} · spatial ${caps.spatial ? 'yes' : 'no'} · limiter ${caps.limiter ? 'yes' : 'no'}${caps.verified ? '' : ' (unverified)'}'),
          ],
          const MenuEntry('The preset runs on the device that plays the sound. Your own presets stay on that device.'),
        ];
      })));
}
