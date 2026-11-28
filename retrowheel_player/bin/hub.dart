// RetroWheel Personal Music Hub — headless, no UI required.
//
//   dart run bin/hub.dart --music ~/Music --name "Home Hub"
//   dart compile exe bin/hub.dart -o retrowheel-hub   (single binary)
//
// Console commands while running:
//   pair            show a new 8-character pairing code (valid 5 minutes)
//   devices         list paired devices
//   approve <id>    approve a pending device (with --approval)
//   revoke <id>     revoke a device immediately
//   rescan          re-index music folders
//   quit
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:retrowheel/devices/discovery.dart';
import 'package:retrowheel/devices/hub_server.dart';
import 'package:retrowheel/devices/identity.dart';

Future<void> main(List<String> args) async {
  String? opt(String name) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  final music = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--music' && i + 1 < args.length) music.add(args[i + 1]);
  }
  if (music.isEmpty || args.contains('--help')) {
    print('Usage: hub --music <folder> [--music <folder>…] [--name "Home Hub"] [--port 47810] [--data ~/.retrowheel-hub] [--approval] [--no-discovery]');
    exit(music.isEmpty ? 64 : 0);
  }
  final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '.';
  final hub = HubServer(
    dataDir: opt('data') ?? '$home/.retrowheel-hub',
    musicDirs: music,
    name: opt('name') ?? 'Music Hub',
    port: int.tryParse(opt('port') ?? '') ?? 47810,
    requireApproval: args.contains('--approval'),
    log: (m) => print('[hub] $m'),
  );
  await hub.start();
  HubBeacon? beacon;
  if (!args.contains('--no-discovery')) {
    beacon = HubBeacon(hubId: hub.identity.id, name: hub.name, apiPort: hub.boundPort);
    await beacon.start();
  }
  final addrs = <String>[];
  for (final nic in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
    addrs.addAll(nic.addresses.map((a) => a.address));
  }
  print('Hub fingerprint: ${DeviceIdentity.display(hub.identity.id)}  (compare on the device you pair)');
  print('Addresses: ${addrs.map((a) => '$a:${hub.boundPort}').join(', ')}');
  print('Type "pair" to show a pairing code.');

  ProcessSignal.sigint.watch().listen((_) async {
    beacon?.stop();
    await hub.stop();
    exit(0);
  });

  await for (final line in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    final parts = line.trim().split(RegExp(r'\s+'));
    switch (parts.first) {
      case 'pair':
        final c = hub.newPairingCode();
        print('Pairing code: ${c.code.substring(0, 4)}-${c.code.substring(4)}  (expires in 5 minutes, single use)');
        if (addrs.isNotEmpty) print('QR text: ${hub.pairingUri(c, addrs.first)}');
      case 'devices':
        if (hub.devices.isEmpty) print('No paired devices.');
        for (final d in hub.devices.values) {
          print('${d.id}  ${d.name} (${d.type})  fingerprint ${DeviceIdentity.display(d.id)}');
        }
        for (final d in hub.pendingApproval.values) {
          print('PENDING ${d.id}  ${d.name}  fingerprint ${DeviceIdentity.display(d.id)}');
        }
      case 'approve':
        if (parts.length > 1) await hub.approve(parts[1]);
      case 'revoke':
        if (parts.length > 1) print(await hub.revoke(parts[1]) ? 'Revoked.' : 'No such device.');
      case 'rescan':
        await hub.rescan();
      case 'quit' || 'exit':
        beacon?.stop();
        await hub.stop();
        exit(0);
      case '':
        break;
      default:
        print('Commands: pair, devices, approve <id>, revoke <id>, rescan, quit');
    }
  }
}
