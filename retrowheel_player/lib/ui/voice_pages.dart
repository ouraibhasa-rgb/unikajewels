import 'package:flutter/foundation.dart';

import '../assistant/voice_router.dart';
import '../core/capabilities.dart';
import '../devices/device_api.dart';
import 'pages/menu_page.dart';
import 'pages/text_page.dart';

/// Settings › Voice Assistant. RetroWheel has no microphone feature of its
/// own: the phone's assistant (Google Assistant/Gemini, Siri) sends
/// commands through the system media controls.
MenuPage voiceAssistantMenu() => MenuPage('Voice Assistant', (s) {
      final v = s.get<VoiceRouter>();
      final caps = s.get<CapabilityModel>();
      final ios = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
      final search = caps.has(Feature.assistantSearch);
      final ds = s.maybe<DeviceApi>();
      return [
        MenuEntry(ios ? 'Siri: pause, resume, next, previous' : 'Google Assistant / Gemini: pause, resume, next, previous', detail: 'system'),
        if (search) const MenuEntry('Play by name: "Play <album, artist, playlist, audiobook or song> on RetroWheel"', detail: 'library'),
        MenuEntry('Commands Control', detail: v.destinationName, chevron: true, onSelect: () => s.nav.push(_destinationMenu())),
        MenuEntry('Example Phrases', chevron: true, onSelect: () => s.nav.push(voiceExamplesPage(search: search, ios: ios))),
        if (v.lastCommand.isNotEmpty) MenuEntry('Last: ${v.lastCommand}', detail: v.lastResult),
        const MenuEntry('RetroWheel never uses the microphone. Speech is handled by your assistant, which then sends RetroWheel a text command.'),
        if (ds == null || !ds.supported) const MenuEntry('Controlling another device by voice needs a paired hub (My Devices).'),
      ];
    });

MenuPage _destinationMenu() => MenuPage('Commands Control', (s) {
      final v = s.get<VoiceRouter>();
      final ds = s.maybe<DeviceApi>();
      final receivers = ds?.rows.where((r) => !r.isThisDevice && r.type != 'hub').toList() ?? const [];
      return [
        MenuEntry('This Device', checked: v.destination == null, onSelect: () {
          v.setDestination(null);
          s.nav.back();
        }),
        for (final r in receivers)
          MenuEntry(r.name, checked: v.destination == r.id, detail: r.online ? 'online' : 'offline', onSelect: () {
            v.setDestination(r.id);
            s.nav.back();
            s.nav.toast('Voice commands now go to ${r.name} (it must allow Link & Play)');
          }),
        if (receivers.isEmpty) const MenuEntry('No paired receivers. Pair a TV or another device in My Devices to control it by voice.'),
        const MenuEntry('When a receiver is chosen and nothing plays on this device, play, pause and skip also go to it. If it is offline, nothing changes and the assistant is told.'),
      ];
    });

TextPage voiceExamplesPage({required bool search, required bool ios}) => TextPage('Example Phrases', [
      if (!ios) ...[
        '"Hey Google, pause." · "Hey Google, next song." · "Hey Google, resume."',
        if (search) ...[
          '"Hey Google, play the album Night Drive on RetroWheel."',
          '"Hey Google, play Synth Club on RetroWheel." (an artist)',
          '"Hey Google, play my playlist Evening Picks on RetroWheel."',
          '"Hey Google, play the audiobook The Lighthouse Keeper on RetroWheel." (continues where you stopped)',
        ],
        'These phrases were checked against RetroWheel\'s own request handling with sample music. Whether your assistant forwards a request to RetroWheel depends on your phone, language, region and assistant version; it has not been confirmed on a real phone yet.',
      ] else ...[
        '"Hey Siri, pause." · "Hey Siri, skip." · "Hey Siri, resume." These work for whatever is playing in RetroWheel, through the system Now Playing controls.',
        'Asking Siri to play a specific album or book in RetroWheel is not available yet (it needs an Apple media intent).',
      ],
      'Not supported: Alexa, and playing directly on HomePod, Echo or Nest speakers. Those need a cloud music service, and RetroWheel never uploads your files to make that work.',
    ]);
