/// Platform-neutral view models for the My Devices screen.
class DeviceRow {
  DeviceRow({
    required this.id,
    required this.name,
    required this.type,
    required this.online,
    required this.connection,
    required this.sources,
    this.isThisDevice = false,
    this.isPlaying = false,
    this.lastSyncUtc = 0,
    this.hubId,
  });
  final String id;
  final String name;
  final String type;
  final bool online;
  final String connection;
  final String sources;
  final bool isThisDevice;
  final bool isPlaying;
  final int lastSyncUtc;
  final String? hubId;
}

/// The five capabilities are kept separate on purpose.
enum DeviceCapability { librarySync, streaming, remoteControl, handoff, multiRoom }

extension DeviceCapabilityInfo on DeviceCapability {
  String get title => switch (this) {
        DeviceCapability.librarySync => 'Library & playlist sync',
        DeviceCapability.streaming => 'Stream from another device',
        DeviceCapability.remoteControl => 'Remote control',
        DeviceCapability.handoff => 'Continue playback (handoff)',
        DeviceCapability.multiRoom => 'Synchronized multi-room audio',
      };
}
