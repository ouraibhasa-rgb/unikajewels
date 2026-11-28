/// Records shared by the hub server and clients (pure Dart).
class PairedDevice {
  PairedDevice({
    required this.id,
    required this.name,
    required this.type,
    required this.publicKeyB64,
    required this.pairedAtUtc,
    this.lastSeenUtc = 0,
    this.address = '',
    this.role = 'owner',
  });

  /// owner: full control; guest: play/pause/skip/volume only.
  String role;
  bool get isGuest => role == 'guest';

  final String id;
  String name;
  final String type; // phone | tablet | desktop | tv | web | hub
  final String publicKeyB64;
  final int pairedAtUtc;
  int lastSeenUtc;
  String address;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'type': type, 'pk': publicKeyB64, 'at': pairedAtUtc, 'seen': lastSeenUtc, 'addr': address, 'role': role};

  static PairedDevice? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'], name = raw['name'], type = raw['type'], pk = raw['pk'], at = raw['at'];
    if (id is! String || name is! String || type is! String || pk is! String || at is! int) return null;
    return PairedDevice(id: id, name: name, type: type, publicKeyB64: pk, pairedAtUtc: at, lastSeenUtc: (raw['seen'] as int?) ?? 0, address: (raw['addr'] as String?) ?? '', role: raw['role'] == 'guest' ? 'guest' : 'owner');
  }
}

const deviceTypes = {'phone', 'tablet', 'desktop', 'tv', 'web', 'hub'};

/// Short-lived pairing code. Crockford base32 without look-alike letters.
class PairingCode {
  PairingCode(this.code, this.expiresAtUtc, {this.role = 'owner'});
  final String role;
  final String code;
  final int expiresAtUtc;
  bool used = false;
  int attempts = 0;
}

String normalizeCode(String c) => c.toUpperCase().replaceAll(RegExp(r'[^0-9A-Z]'), '').replaceAll('O', '0').replaceAll('I', '1').replaceAll('L', '1');
