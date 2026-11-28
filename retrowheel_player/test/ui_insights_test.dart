import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;
import 'package:retrowheel/insights/insights_service.dart';
import 'package:retrowheel/insights/listen_models.dart';
import 'package:retrowheel/insights/recommender.dart';

import 'ui_music_test.dart' show pumpApp, go, settle;
import 'ui_test.dart' show devices;

void main() {
  testWidgets('mixes: make, play, refresh keeps queue, save as playlist, undo', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Music');
    await go(tester, h, 'Mixes');
    await go(tester, h, 'Your Balanced Mix');
    await go(tester, h, 'Make This Mix');
    final ins = h.services.get<InsightsService>();
    expect(ins.mixes[MixKind.balanced].current!.trackIds, isNotEmpty);
    await go(tester, h, 'Play');
    final queue = List.of(h.services.playback.queue);
    h.nav.back();
    await go(tester, h, 'Refresh Now');
    expect(h.services.playback.queue, queue, reason: 'refresh never replaces the active queue');
    await go(tester, h, 'Save as Playlist');
    expect(h.services.playlists.playlists.single.name, startsWith('Your Balanced Mix'));
    await go(tester, h, 'Restore Previous Version');
    await go(tester, h, 'Why These Songs?');
    expect(find.textContaining('Not much listening history'), findsWidgets, reason: 'sparse history is explained');
    await settle(tester);
  });

  testWidgets('custom refresh time and freshness from the UI', (tester) async {
    final h = await pumpApp(tester);
    await go(tester, h, 'Music');
    await go(tester, h, 'Mixes');
    await go(tester, h, 'Your Balanced Mix');
    await go(tester, h, 'Refresh Schedule');
    await go(tester, h, 'Custom Weekly…');
    await go(tester, h, 'Friday');
    await go(tester, h, '21:__');
    await go(tester, h, ':45');
    final st = h.services.get<InsightsService>().mixes[MixKind.balanced];
    expect(st.schedule.label, 'Weekly, Fri 21:45');
    expect(st.nextRunUtc, isNotNull);
    expect(h.nav.top.title, 'Your Balanced Mix');
    await settle(tester);
  });

  testWidgets('feedback, private session, delete history from the UI', (tester) async {
    final h = await pumpApp(tester);
    final ins = h.services.get<InsightsService>();
    final t = h.services.library.songs.first;
    await go(tester, h, 'Music');
    await go(tester, h, 'Songs');
    h.nav.centerLong();
    await tester.pump(const Duration(milliseconds: 300));
    await go(tester, h, 'Dislike (never in mixes)');
    expect(ins.profile.tracks[t.stableId]!.disliked, isTrue);
    h.nav.popToRoot();
    await go(tester, h, 'Settings');
    await go(tester, h, 'Listening & Privacy');
    await go(tester, h, 'Private Session');
    expect(h.services.settings.privateSession, isTrue);
    ins.history.add([ListenSession(id: 'z', trackId: t.stableId, startedAtUtc: 1, tzOffsetMin: 0, listenedMs: 1, coveredMs: 1, durationMs: 1, endedBy: 'end', appSession: 'a')]);
    await go(tester, h, 'Delete All History…');
    await go(tester, h, 'Delete History, Profile and Mixes');
    expect(ins.history.sessions, isEmpty);
    expect(ins.history.feedback, isEmpty);
    await go(tester, h, 'Your Listening Profile');
    expect(find.textContaining('Not enough listening'), findsOneWidget);
    await settle(tester);
  });

  testWidgets('switching listener keeps separate histories', (tester) async {
    final h = await pumpApp(tester);
    final me = h.services.get<InsightsService>();
    me.history.add([ListenSession(id: 'm1', trackId: 'x', startedAtUtc: 1, tzOffsetMin: 0, listenedMs: 1, coveredMs: 1, durationMs: 1, endedBy: 'end', appSession: 'a')]);
    await go(tester, h, 'Settings');
    await go(tester, h, 'Listening & Privacy');
    await go(tester, h, 'Listener');
    await go(tester, h, 'Add Listener…');
    await tester.enterText(find.byType(TextField), 'Sam');
    await go(tester, h, 'Add and Switch');
    final sam = h.services.get<InsightsService>();
    expect(identical(sam, me), isFalse);
    expect(sam.history.sessions, isEmpty);
    expect(me.history.sessions.length, 1);
    sam.dispose(); // stops its refresh timer
    await settle(tester);
  });

  group('insights screens on every device size', () {
    for (final e in devices.entries) {
      testWidgets(e.key, (tester) async {
        final h = await pumpApp(tester, size: e.value);
        await go(tester, h, 'Music');
        await go(tester, h, 'Mixes');
        await go(tester, h, 'Morning Mix');
        await go(tester, h, 'Make This Mix');
        await go(tester, h, 'Refresh Schedule');
        await go(tester, h, 'Daily at 07:00');
        h.nav.popToRoot();
        await go(tester, h, 'Settings');
        await go(tester, h, 'Listening & Privacy');
        await go(tester, h, 'Your Listening Profile');
        expect(tester.takeException(), isNull);
        await settle(tester);
      });
    }
  });
}

