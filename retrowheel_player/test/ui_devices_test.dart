import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:retrowheel/app.dart';
import 'package:retrowheel/brain/credentials.dart';
import 'package:retrowheel/devices/device_service_io.dart';
import 'package:retrowheel/devices/device_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';
import 'ui_music_test.dart' show go, settle;
import 'ui_test.dart' show devices;

void main() {
  for (final e in {'phone': const Size(390, 844), ...devices}.entries) {
    testWidgets('My Devices screens: ${e.key}', (tester) async {
      tester.view.physicalSize = e.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = (await tester.runAsync(() => makeHarness(tracks: sampleTracks())))!;
      final dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('rwui')))!;
      final ds = DeviceService(
          library: h.services.library,
          playback: h.services.playback,
          playlists: h.services.playlists,
          credentials: MemoryCredentialStore(),
          prefs: (await tester.runAsync(SharedPreferences.getInstance))!,
          appDir: dir.path);
      await tester.runAsync(() => ds.init(startPolling: false));
      h.services.register<DeviceApi>(ds);
      await tester.pumpWidget(RetroWheelApp(services: h.services));
      await tester.pump();
      await go(tester, h, 'Settings');
      await go(tester, h, 'My Devices');
      expect(find.textContaining('(this device)'), findsOneWidget);
      await go(tester, h, 'What Works Between Devices');
      expect(find.textContaining('Library & playlist sync:'), findsOneWidget);
      expect(ds.capabilityStatus.values.last, startsWith('Not available'), reason: 'multi-room is honestly unavailable');
      h.nav.back();
      await go(tester, h, 'Pair a Hub…');
      h.nav.back();
      await go(tester, h, 'Downloads & Offline');
      await go(tester, h, 'Prepare for Travel…');
      h.nav.back();
      h.nav.back();
      await go(tester, h, 'Listening Away from Home');
      expect(find.textContaining('needs an internet connection'), findsOneWidget);
      expect(tester.takeException(), isNull);
      ds.dispose();
      await settle(tester);
      await tester.runAsync(() => dir.delete(recursive: true));
    });
  }
}
