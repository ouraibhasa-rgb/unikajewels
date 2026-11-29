import 'package:flutter/foundation.dart';

import '../audio/dsp.dart';

/// Features whose availability depends on the device, OS, audio engine,
/// source, output or a linked receiver.
enum Feature {
  localPlayback('Play music stored on this device'),
  backgroundAudio('Keep playing with the screen off'),
  systemControls('Lock-screen, headset and notification controls'),
  assistantTransport('Voice assistant: play, pause, next, previous'),
  assistantSearch('Voice assistant: "play <album/artist/playlist/book> on RetroWheel"'),
  transferReceive('Receive music over Wi-Fi'),
  transferSend('Send music to another RetroWheel'),
  shareImport('Share files to RetroWheel'),
  musicPresets('Music Presets (EQ)'),
  spatialEffects('Hall / Room spatial effects'),
  audiobookChapters('Embedded audiobook chapters'),
  speedControl('Playback speed with pitch kept'),
  linkPlay('Link & Play (control or be controlled)'),
  homeWidget('Home-screen widget'),
  dimBrightness('Dim Music Screen lowers brightness'),
  tvLayout('TV layout for remotes'),
  folderPicker('Add a whole folder'),
  visualizerSignal('Signal-driven visualizer');

  const Feature(this.label);
  final String label;
}

enum CapState { available, unsupported, temporarilyUnavailable }

class Capability {
  const Capability(this.feature, this.state, [this.reason = '', this.recovery]);
  final Feature feature;
  final CapState state;
  final String reason;

  /// What the user can do about a temporary problem.
  final String? recovery;
  bool get shown => state != CapState.unsupported;
}

/// One shared picture of what works here. Menus read the committed
/// snapshot, which only changes at navigation boundaries (opening or
/// leaving a screen), so items never jump under the wheel.
class CapabilityModel extends ChangeNotifier {
  CapabilityModel({required this.platform, required this.dsp, this.isTv = false});

  /// android | ios | macos | windows | linux | web
  final String platform;
  final DspCaps dsp;
  bool isTv;

  bool _hubOffline = false;
  bool _transferSupported = true;
  bool _devicesSupported = true;

  /// Capabilities reported by linked receivers (from Link & Play state).
  final Map<String, DspCaps> receiverAudio = {};

  Map<Feature, Capability> _committed = {};
  Map<Feature, Capability> get snapshot => _committed;

  static String currentPlatform() {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.windows => 'windows',
      TargetPlatform.linux => 'linux',
      _ => 'other',
    };
  }

  void update({bool? hubOffline, bool? transferSupported, bool? devicesSupported}) {
    _hubOffline = hubOffline ?? _hubOffline;
    _transferSupported = transferSupported ?? _transferSupported;
    _devicesSupported = devicesSupported ?? _devicesSupported;
  }

  Map<Feature, Capability> compute() {
    final p = platform;
    final web = p == 'web', android = p == 'android', ios = p == 'ios';
    Capability c(Feature f, bool ok, [String why = '']) => Capability(f, ok ? CapState.available : CapState.unsupported, why);
    return {
      Feature.localPlayback: c(Feature.localPlayback, true),
      Feature.backgroundAudio: c(Feature.backgroundAudio, android || ios || web, 'Desktop apps keep playing while open; there is no screen-off mode.'),
      Feature.systemControls: c(Feature.systemControls, android || ios || p == 'macos' || web, 'This platform has no system media controls integration in RetroWheel yet.'),
      Feature.assistantTransport: c(Feature.assistantTransport, android || ios,
          'Voice assistants control RetroWheel through the phone or tablet media controls only.'),
      Feature.assistantSearch: c(Feature.assistantSearch, android,
          ios ? 'Siri "play … in RetroWheel" needs an Apple media intent that is not built yet. Siri can still pause, resume and skip.' : 'Not available on this platform.'),
      Feature.transferReceive: c(Feature.transferReceive, _transferSupported && !web, 'The browser version cannot receive files.'),
      Feature.transferSend: c(Feature.transferSend, _transferSupported && !web, 'The browser version cannot send files.'),
      Feature.shareImport: c(Feature.shareImport, android, ios ? 'On iPhone/iPad use the Files app or Transfer Music.' : 'Use Add Files or Transfer Music.'),
      Feature.musicPresets: c(Feature.musicPresets, dsp.eq, dsp.note),
      Feature.spatialEffects: c(Feature.spatialEffects, dsp.spatial, 'This device\'s audio engine has no echo effect.'),
      Feature.audiobookChapters: c(Feature.audiobookChapters, !web, 'The browser version does not read chapters.'),
      Feature.speedControl: c(Feature.speedControl, true),
      Feature.linkPlay: _devicesSupported && !web
          ? (_hubOffline
              ? const Capability(Feature.linkPlay, CapState.temporarilyUnavailable, 'Your hub is offline.', 'Start the hub on your computer or check Wi-Fi, then choose Sync Now in My Devices.')
              : c(Feature.linkPlay, true))
          : c(Feature.linkPlay, false, 'Device features need the installed app.'),
      Feature.homeWidget: c(Feature.homeWidget, android && !isTv, ios ? 'An iPhone widget is not built yet.' : 'Not available here.'),
      Feature.dimBrightness: c(Feature.dimBrightness, android, 'This platform does not let apps lower screen brightness; the Dim screen is black instead.'),
      Feature.tvLayout: c(Feature.tvLayout, !web, 'Not used in the browser.'),
      Feature.folderPicker: c(Feature.folderPicker, !web && !ios, ios ? 'iPhone/iPad: use the Files app, then Scan Device.' : 'Browsers cannot open folders.'),
      Feature.visualizerSignal: c(Feature.visualizerSignal, false,
          'RetroWheel\'s audio engine does not give the app the decoded sound on every platform, so the indicator is a playback animation, not a live measurement.'),
    };
  }

  /// Applies pending changes. Called by navigation when a screen opens or
  /// closes — never while the user is turning the wheel inside a list.
  void commit() {
    final next = compute();
    final changed = next.length != _committed.length || next.entries.any((e) => _committed[e.key]?.state != e.value.state);
    _committed = next;
    if (changed) notifyListeners();
  }

  bool has(Feature f) => (_committed.isEmpty ? compute() : _committed)[f]?.shown ?? false;
  Capability of(Feature f) => (_committed.isEmpty ? compute() : _committed)[f]!;
}
