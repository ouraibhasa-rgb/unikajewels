import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:retrowheel/brain/brain_service.dart';

import 'ui_music_test.dart' show pumpApp, go, settle;
import 'ui_test.dart' show devices;

void main() {
  testWidgets('ask Music Brain, preview, apply with center', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Music Brain');
    await tester.enterText(find.byType(TextField), 'Make a calm 45-minute playlist');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    final b = h.services.get<BrainService>();
    expect(b.pending, isNotNull);
    expect(find.text('Apply (center)'), findsOneWidget);
    expect(h.services.playlists.playlists, isEmpty);
    h.nav.center();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(h.services.playlists.playlists.single.name, contains('Calm'));
    await settle(tester);
  });

  testWidgets('provider screens show honest states', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Settings');
    await go(tester, h, 'Music Brain');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await go(tester, h, 'Connect ChatGPT');
    expect(find.text('Use This Provider'), findsNothing, reason: 'cannot select an unavailable provider');
    await go(tester, h, 'Details');
    expect(find.textContaining('needs an OAuth client issued to this app by OpenAI'), findsOneWidget);
    h.nav.back();
    h.nav.back();
    await go(tester, h, 'Claude (your API key)');
    await go(tester, h, 'Enter API Key…');
    await tester.enterText(find.byType(TextField), 'sk-ant-test-1234567890');
    await go(tester, h, 'Save Securely');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(find.text('sk-ant-test-1234567890'), findsNothing, reason: 'key never displayed');
    await settle(tester);
  });

  group('Music Brain screens on every device size', () {
    for (final e in devices.entries) {
      testWidgets(e.key, (tester) async {
        final h = await pumpApp(tester, size: e.value);
        await go(tester, h, 'Music Brain');
        await tester.enterText(find.byType(TextField), 'sleep in 10 minutes');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump();
        h.nav.popToRoot();
        await go(tester, h, 'Settings');
        await go(tester, h, 'Music Brain');
        await go(tester, h, 'Limits & Usage');
        expect(tester.takeException(), isNull);
        h.services.playback.setSleepTimer(null);
        await settle(tester);
      });
    }
  });
}
