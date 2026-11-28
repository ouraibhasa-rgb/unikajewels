// End-to-end playback test against the real libmpv engine.
//
//   flutter test integration_test/formats_test.dart -d linux \
//     --dart-define=MEDIA_DIR=/path/to/sample/media
//
// Every file in MEDIA_DIR must be discovered by the scanner and must start
// playing (duration known, position advancing, no engine error).

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart' hide Track;
import 'package:media_kit_video/media_kit_video.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/library/fs_scan.dart';
import 'package:retrowheel/library/track.dart';
import 'package:retrowheel/player/playback_controller.dart';

const mediaDir = String.fromEnvironment('MEDIA_DIR');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  late List<Track> tracks;

  testWidgets('scanner finds and classifies every sample', (tester) async {
    expect(mediaDir, isNotEmpty, reason: 'pass --dart-define=MEDIA_DIR=...');
    tracks = (await tester.runAsync(() => scanRoots([mediaDir])))!;
    tracks.sort((a, b) => a.uri.compareTo(b.uri));
    expect(tracks, isNotEmpty);
    for (final t in tracks) {
      final name = t.uri.split('/').last;
      expect(t.kind, name.startsWith('v') ? MediaKind.video : MediaKind.audio, reason: name);
    }
    debugPrint('SCANNED ${tracks.length} files');
  });

  testWidgets('every format plays', (tester) async {
    final pb = PlaybackController();
    await tester.pumpWidget(MaterialApp(
      home: ListenableBuilder(
        listenable: pb,
        builder: (_, _) => pb.current?.isVideo == true
            ? Video(controller: pb.videoController, controls: NoVideoControls)
            : const SizedBox(),
      ),
    ));
    final failures = <String>[];
    for (final t in tracks) {
      final name = t.uri.split('/').last;
      // Don't block: like the real app, keep rendering frames while the
      // engine opens the file (video surfaces initialise on a frame).
      final opening = pb.playQueue([t], 0);
      final native = pb.player.nativePlayer!;
      bool videoOk() => !t.isVideo || ((native.state.width ?? 0) > 0);
      var ok = false;
      // Success = duration known, >1.5 s played, video frames sized, and no
      // error left standing.
      for (var i = 0; i < 80 && !ok; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
        ok = pb.duration > Duration.zero && pb.position.value > const Duration(milliseconds: 1500) &&
            pb.error == null && videoOk();
      }
      await tester.runAsync(() => opening.timeout(const Duration(seconds: 2), onTimeout: () {}));
      final w = native.state.width;
      final line = '${ok ? 'PASS' : 'FAIL'} $name dur=${pb.duration.inMilliseconds}ms '
          'pos=${pb.position.value.inMilliseconds}ms video=${t.isVideo ? '${w}x${native.state.height}' : '-'} err=${pb.error}';
      debugPrint(line);
      if (!ok) failures.add(line);
      await tester.runAsync(() => pb.pause());
    }
    await tester.runAsync(() => pb.stop());
    expect(failures, isEmpty);
  });
}
