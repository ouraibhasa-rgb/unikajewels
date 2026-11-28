import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Same-network discovery by UDP broadcast. The beacon only advertises
/// that a hub exists (id, name, port); nothing is shared until a device
/// pairs and authenticates. Guest Wi-Fi and some routers block broadcast —
/// manual address entry always works.
const discoveryPort = 47811;

class HubBeacon {
  HubBeacon({required this.hubId, required this.name, required this.apiPort});
  final String hubId;
  final String name;
  final int apiPort;
  RawDatagramSocket? _sock;
  Timer? _t;

  Future<void> start() async {
    _sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    _sock!.broadcastEnabled = true;
    final msg = utf8.encode(jsonEncode({'svc': 'retrowheel-hub', 'v': 1, 'id': hubId, 'name': name, 'port': apiPort}));
    _t = Timer.periodic(const Duration(seconds: 2), (_) {
      try {
        _sock?.send(msg, InternetAddress('255.255.255.255'), discoveryPort);
      } catch (_) {}
    });
  }

  void stop() {
    _t?.cancel();
    _sock?.close();
  }
}

class DiscoveredHub {
  DiscoveredHub(this.id, this.name, this.address, this.port, this.seenAt);
  final String id;
  final String name;
  final String address;
  final int port;
  final DateTime seenAt;
  String get baseUrl => 'http://$address:$port';
}

/// Listens for beacons. On iOS, receiving broadcasts may additionally need
/// Apple's multicast networking entitlement; use manual connection there.
class HubDiscovery {
  RawDatagramSocket? _sock;
  final Map<String, DiscoveredHub> found = {};
  final _changes = StreamController<void>.broadcast();
  Stream<void> get changes => _changes.stream;

  Future<bool> start() async {
    try {
      _sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, discoveryPort, reuseAddress: true);
    } catch (_) {
      return false; // port busy or not permitted: manual connection still works
    }
    _sock!.listen((ev) {
      if (ev != RawSocketEvent.read) return;
      final d = _sock!.receive();
      if (d == null || d.data.length > 1024) return;
      try {
        final j = jsonDecode(utf8.decode(d.data)) as Map;
        if (j['svc'] != 'retrowheel-hub') return;
        final id = j['id'] as String, name = '${j['name']}', port = j['port'] as int;
        found[id] = DiscoveredHub(id, name.length > 60 ? name.substring(0, 60) : name, d.address.address, port, DateTime.now());
        _changes.add(null);
      } catch (_) {}
    });
    return true;
  }

  void stop() {
    _sock?.close();
    _changes.close();
  }
}
