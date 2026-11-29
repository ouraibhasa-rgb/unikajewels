// Runs the Wi-Fi transfer receiver on its own, for manual and browser
// testing:  dart run tool/transfer_server_demo.dart <destDir> [loopback]
import 'dart:convert';
import 'dart:io';

import 'package:retrowheel/transfer/transfer_server.dart';

Future<void> main(List<String> args) async {
  final dest = args.isEmpty ? 'transfer_out' : args[0];
  final s = TransferServer(destDir: dest, partDir: '$dest/.parts', port: 0, deviceName: 'Demo Receiver');
  final urls = await s.start(address: args.length > 1 ? InternetAddress.loopbackIPv4 : null);
  stdout.writeln(jsonEncode({'urls': urls, 'code': s.approvalCode}));
  s.changes.listen((_) {
    for (final f in s.files.values) {
      stdout.writeln(jsonEncode({'file': f.name, 'state': f.state, 'received': f.received, 'msg': f.message}));
    }
  });
}
