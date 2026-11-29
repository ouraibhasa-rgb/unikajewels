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
import 'package:retrowheel/audio/dsp.dart';
import 'package:retrowheel/audio/sound_presets.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:retrowheel/library/fs_scan.dart';
import 'package:retrowheel/library/track.dart';
import 'package:retrowheel/player/playback_controller.dart';
import 'package:retrowheel/devices/hub_client.dart';
import 'package:retrowheel/devices/hub_server.dart';
import 'package:retrowheel/devices/identity.dart';
import 'dart:io';
import 'dart:typed_data';
import 'dart:math' as math;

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

  testWidgets('gapless, ReplayGain, EQ and normalization are accepted by libmpv and audio keeps playing', (tester) async {
    final pb = PlaybackController();
    final audio = tracks.where((t) => !t.isVideo).toList();
    await tester.runAsync(() async {
      await pb.playQueue(audio.take(3).toList(), 0);
      await pb.setDsp(DspGraph(bandGains: factoryById('bass_boost')!.bands, preampDb: autoHeadroomDb(factoryById('bass_boost')!), spatial: null, limiter: true, enabled: true));
      await pb.applyAudio(const AudioSettings(gapless: true, replayGain: 'track', normalize: true));
    });
    debugPrint('AUDIO SUPPORT ${pb.audioSupport}');
    expect(pb.audioSupport.values.every((v) => v), isTrue, reason: '${pb.audioSupport}');
    final dynamic native = pb.player.nativePlayer!.platform;
    final af = await tester.runAsync(() async => await native.getProperty('af') as String);
    debugPrint('AF=$af');
    expect(af, contains('dynaudnorm'));
    var advanced = false;
    for (var i = 0; i < 40 && !advanced; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      advanced = pb.position.value > const Duration(milliseconds: 1200);
    }
    expect(advanced, isTrue, reason: 'filters must not stall playback');
    // Gapless: the next track starts when the first ends, with no error.
    await tester.runAsync(() => pb.seek(pb.duration - const Duration(milliseconds: 400)));
    for (var i = 0; i < 40 && pb.index == 0; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    }
    debugPrint('GAPLESS index=${pb.index} err=${pb.error}');
    expect(pb.index, 1);
    await tester.runAsync(() => pb.stop());
  });

  testWidgets('hub streaming: real libmpv plays an authorized hub stream and seeks via Range', (tester) async {
    final tmp = await Directory.systemTemp.createTemp('rwit');
    final hub = HubServer(dataDir: tmp.path, musicDirs: [mediaDir], port: 0, name: 'IT Hub');
    final pb = PlaybackController();
    await tester.runAsync(() async {
      await hub.start(address: InternetAddress.loopbackIPv4);
      final client = HubClient(await DeviceIdentity.generate());
      final link = await client.pair('http://127.0.0.1:${hub.boundPort}', hub.newPairingCode().code, name: 'IT', type: 'desktop');
      final lib = await client.call(link, 'GET', '/library');
      final mp3 = (lib['tracks'] as List).cast<Map>().firstWhere((t) => t['ext'] == 'mp3');
      final tok = await client.streamToken(link);
      final track = tracks.firstWhere((t) => t.stableId == mp3['id']);
      pb.resolveUri = (_) => HubClient.streamUrl(link.addresses.first, mp3['id'] as String, tok);
      await pb.playQueue([track], 0);
    });
    var ok = false;
    for (var i = 0; i < 60 && !ok; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      ok = pb.position.value > const Duration(milliseconds: 600) && pb.duration > Duration.zero;
    }
    debugPrint('HUB STREAM pos=${pb.position.value} dur=${pb.duration} err=${pb.error}');
    expect(ok, isTrue);
    await tester.runAsync(() => pb.seek(const Duration(milliseconds: 2200)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    debugPrint('HUB SEEK pos=${pb.position.value}');
    expect(pb.position.value, greaterThan(const Duration(milliseconds: 2000)));
    await tester.runAsync(() async {
      await pb.stop();
      await hub.stop();
      await tmp.delete(recursive: true);
    });
  });

  testWidgets('Music Presets: live switches, rapid edits, bypass and spatial never stop playback', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final pb = PlaybackController();
    final sp = SoundPresets(await tester.runAsync(SharedPreferences.getInstance) as SharedPreferences, pb, caps: DspCaps.forPlatform('linux'));
    // A 12 s music-like test signal (chord + noise) so playback spans all changes.
    final dir = Directory.systemTemp.createTempSync('rw_live');
    final song = '${dir.path}/chord.flac';
    Process.runSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-f', 'lavfi', '-i',
      'aevalsrc=0.2*sin(2*PI*110*t)+0.15*sin(2*PI*440*t)+0.1*sin(2*PI*3000*t):s=44100:d=12', song]);
    await tester.runAsync(() => pb.playQueue([Track.fromName(song, MediaKind.audio)], 0));
    Future<void> wait(int ms) async {
      await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
    }
    // Audio output can take a moment to start here; wait (bounded) for it.
    Future<bool> until(bool Function() ok, {int maxMs = 10000}) async {
      for (var t = 0; t < maxMs && !ok(); t += 100) {
        await wait(100);
      }
      return ok();
    }

    expect(await until(() => pb.position.value > const Duration(milliseconds: 300)), isTrue, reason: 'playback started');
    final dynamic native = pb.player.nativePlayer!.platform;
    final start = pb.position.value;
    final rebuilds = pb.dspRebuilds;
    for (final id in ['rock', 'jazz', 'speech', 'bass_boost', 'flat', 'pop']) {
      sp.select(id);
      await wait(60);
    }
    for (var i = 0; i < 20; i++) {
      sp.setBand(i % 10, (i % 5) * 2.0 - 4);
    }
    sp.setBypass(true);
    await wait(100);
    sp.setBypass(false);
    await wait(300);
    expect(pb.dspRebuilds, rebuilds, reason: 'gain-only changes are live commands');
    expect(pb.error, isNull);
    expect(await until(() => pb.position.value > start + const Duration(milliseconds: 500)), isTrue, reason: 'music kept going, not restarted');
    final beforeHall = pb.position.value;
    sp.select('hall');
    expect(await until(() => pb.position.value > beforeHall + const Duration(milliseconds: 300)), isTrue, reason: 'continues after the spatial rebuild');
    final af = await tester.runAsync(() async => await native.getProperty('af') as String);
    debugPrint('PRESET AF=$af');
    expect(af, contains('aecho'));
    expect(pb.error, isNull);
    expect(pb.playing, isTrue);
    await tester.runAsync(() => pb.stop());
  });

  testWidgets('Music Presets measured through the real engine output (ao=pcm)', (tester) async {
    final dir = Directory.systemTemp.createTempSync('rw_eq');
    Future<double> runTone(String presetId, double hz) async {
      final tone = '${dir.path}/tone_${hz.round()}.wav';
      if (!File(tone).existsSync()) {
        Process.runSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-f', 'lavfi', '-i', 'sine=f=$hz:sample_rate=48000:d=2', '-af', 'volume=0.25', tone]);
      }
      final out = '${dir.path}/out_${presetId}_${hz.round()}.wav';
      SharedPreferences.setMockInitialValues({});
      final pb = PlaybackController();
      final sp = SoundPresets(await tester.runAsync(SharedPreferences.getInstance) as SharedPreferences, pb, caps: DspCaps.forPlatform('linux'));
      sp.select(presetId);
      await tester.runAsync(() async {
        await pb.player.setOption('ao', 'pcm');
        await pb.player.setOption('ao-pcm-file', out);
        await pb.player.setOption('audio-samplerate', '48000');
        await pb.applyAudio(pb.audio);
        await pb.playQueue([Track.fromName(tone, MediaKind.audio)], 0);
      });
      for (var i = 0; i < 80 && (pb.position.value < const Duration(milliseconds: 1900)); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      }
      await tester.runAsync(() => pb.player.dispose());
      final r = Process.runSync('ffmpeg', ['-hide_banner', '-nostats', '-i', out, '-af', 'atrim=start=0.5:end=1.5,astats=metadata=0:measure_overall=RMS_level:measure_perchannel=none', '-f', 'null', '-']);
      return double.parse(RegExp(r'RMS level dB: (-?[\d.]+)').firstMatch('${r.stderr}')!.group(1)!);
    }

    final report = StringBuffer();
    for (final hz in [64.0, 1000.0, 8000.0]) {
      final flat = await runTone('flat', hz);
      for (final id in ['bass_boost', 'treble_boost']) {
        final p = factoryById(id)!;
        final got = await runTone(id, hz) - flat;
        final model = responseDb(p, hz) + autoHeadroomDb(p);
        report.writeln('ENGINE $id ${hz.round()} Hz: model ${model.toStringAsFixed(2)} dB, measured ${got.toStringAsFixed(2)} dB');
        expect((got - model).abs(), lessThan(0.5), reason: '$id $hz Hz');
      }
    }
    debugPrint('$report');
  });

  testWidgets('live preset change (af-command) really changes the engine output', (tester) async {
    // Records the real-time PulseAudio output (ao=pcm is untimed, so it
    // cannot show a change made mid-song).
    final dir = Directory.systemTemp.createTempSync('rw_live_eq');
    final tone = '${dir.path}/tone.wav';
    Process.runSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-f', 'lavfi', '-i', 'sine=f=1000:sample_rate=48000:d=10', '-af', 'volume=0.25', tone]);
    final sink = (Process.runSync('pactl', ['get-default-sink']).stdout as String).trim();
    final out = '${dir.path}/rec.wav';
    final rec = await tester.runAsync(() => Process.start('parec', ['-d', '$sink.monitor', '--file-format=wav', '--rate=48000', '--channels=1', out]));
    SharedPreferences.setMockInitialValues({});
    final pb = PlaybackController();
    final sp = SoundPresets((await tester.runAsync(SharedPreferences.getInstance))!, pb, caps: DspCaps.forPlatform('linux'));
    Future<void> waitPos(Duration d) async {
      for (var i = 0; i < 300 && pb.position.value < d; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      }
    }

    await tester.runAsync(() => pb.playQueue([Track.fromName(tone, MediaKind.audio)], 0));
    await waitPos(const Duration(seconds: 4));
    final rebuilds = pb.dspRebuilds;
    sp.select('bass_boost'); // same topology → af-command only
    final switchedAt = pb.position.value;
    await waitPos(const Duration(milliseconds: 9500));
    rec!.kill();
    await tester.runAsync(() => rec.exitCode);
    await tester.runAsync(() => pb.player.dispose());
    expect(pb.dspRebuilds, rebuilds);
    // RMS per 0.25 s window; ignore silence before/after the song.
    final r = Process.runSync('ffmpeg', ['-hide_banner', '-nostats', '-i', out, '-af',
      'asetnsamples=12000,astats=metadata=1:reset=1,ametadata=print:key=lavfi.astats.Overall.RMS_level:file=-', '-f', 'null', '-']);
    final levels = [for (final m in RegExp(r'RMS_level=(-?[\d.]+)').allMatches('${r.stdout}')) double.parse(m.group(1)!)].where((v) => v > -60).toList();
    expect(levels.length, greaterThan(12), reason: 'recording captured the song');
    final before = levels.sublist(2, 6).reduce((a, b) => a + b) / 4;
    final after = levels.sublist(levels.length - 6, levels.length - 2).reduce((a, b) => a + b) / 4;
    final model = responseDb(factoryById('bass_boost')!, 1000) + autoHeadroomDb(factoryById('bass_boost')!);
    debugPrint('LIVE-EQ switched at $switchedAt: before ${before.toStringAsFixed(2)} dB, after ${after.toStringAsFixed(2)} dB, change ${(after - before).toStringAsFixed(2)} dB, model ${model.toStringAsFixed(2)} dB');
    expect((after - before - model).abs(), lessThan(0.5));
    // Click check: no 10 ms window around the switch peaks above the steady
    // pre-switch peak (a coefficient jump would show as a spike).
    final p = Process.runSync('ffmpeg', ['-hide_banner', '-nostats', '-i', out, '-af',
      'asetnsamples=480,astats=metadata=1:reset=1,ametadata=print:key=lavfi.astats.Overall.Peak_level:file=-', '-f', 'null', '-']);
    final peaks = [for (final m in RegExp(r'Peak_level=(-?[\d.]+|-inf)').allMatches('${p.stdout}')) double.tryParse(m.group(1)!) ?? -200];
    final active = peaks.where((v) => v > -60).toList();
    final steady = active.sublist(20, 120).reduce(math.max);
    final worst = active.reduce(math.max);
    debugPrint('CLICK-CHECK steady peak ${steady.toStringAsFixed(2)} dBFS, worst window ${worst.toStringAsFixed(2)} dBFS');
    expect(worst - steady, lessThan(0.5), reason: 'no click/spike when the preset changed');
  });

  testWidgets('audiobooks: M4B embedded chapters and speed with pitch correction on the real engine', (tester) async {
    final dir = Directory.systemTemp.createTempSync('rw_m4b');
    final meta = File('${dir.path}/chapters.txt')..writeAsStringSync(''';FFMETADATA1
title=Test Book
artist=Test Author
genre=Audiobook
[CHAPTER]
TIMEBASE=1/1000
START=0
END=4000
title=Opening
[CHAPTER]
TIMEBASE=1/1000
START=4000
END=9000
title=The Middle
[CHAPTER]
TIMEBASE=1/1000
START=9000
END=14000
title=The End
''');
    final book = '${dir.path}/Test Book.m4b';
    final r = Process.runSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-f', 'lavfi', '-i', 'sine=f=300:d=14', '-i', meta.path,
      '-map_metadata', '1', '-map_chapters', '1', '-c:a', 'aac', '-b:a', '64k', '-f', 'ipod', book]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    final pb = PlaybackController();
    Future<void> wait(int ms) async => tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
    await tester.runAsync(() => pb.playQueue([Track.fromName(book, MediaKind.audio)], 0));
    // Read chapters as soon as the file is loaded (as the app does on track start).
    var ch = <({String title, Duration start})>[];
    for (var i = 0; i < 200 && ch.isEmpty; i++) {
      ch = (await tester.runAsync(pb.chapters))!;
      if (ch.isEmpty) await wait(25);
    }
    debugPrint('M4B CHAPTERS ${ch.map((c) => '${c.title}@${c.start.inMilliseconds}').join(', ')}');
    expect(ch.map((c) => c.title), ['Opening', 'The Middle', 'The End']);
    expect(ch[1].start, const Duration(seconds: 4));
    await tester.runAsync(() => pb.player.dispose());

    // Speed with pitch correction, measured from the engine's own output
    // (ao=pcm): at 2× a 20 s tone must come out ~10 s long and still 300 Hz.
    final long = '${dir.path}/long.m4b';
    Process.runSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-f', 'lavfi', '-i', 'sine=f=300:d=20', '-c:a', 'aac', '-f', 'ipod', long]);
    Future<({double seconds, double hz})> render(double speed) async {
      final out = '${dir.path}/speed_$speed.wav';
      final p2 = PlaybackController();
      await tester.runAsync(() async {
        await p2.player.setOption('ao', 'pcm');
        await p2.player.setOption('ao-pcm-file', out);
        await p2.player.setOption('audio-samplerate', '48000');
        await p2.player.setOption('audio-channels', 'mono');
        await p2.setSpeed(speed);
        await p2.playQueue([Track.fromName(long, MediaKind.audio)], 0);
      });
      final dynamic native = p2.player.nativePlayer!.platform;
      for (var i = 0; i < 300; i++) {
        await wait(100);
        if (await tester.runAsync(() async => await native.getProperty('idle-active')) == 'yes' && i > 5) break;
      }
      expect(await tester.runAsync(() async => await native.getProperty('audio-pitch-correction')), 'yes');
      await tester.runAsync(() => p2.player.dispose());
      final bytes = File(out).readAsBytesSync();
      final hdr = ByteData.sublistView(bytes);
      final channels = hdr.getUint16(22, Endian.little), rateHz = hdr.getUint32(24, Endian.little);
      final bits = hdr.getUint16(34, Endian.little);
      final bps = bits ~/ 8;
      final data = ByteData.sublistView(bytes, 44);
      final n = data.lengthInBytes ~/ (bps * channels); // frames
      double sample(int i) => bps == 4 ? data.getFloat32(i * bps * channels, Endian.little) : data.getInt16(i * bps * channels, Endian.little) / 32768;
      var crossings = 0;
      var prev = 0.0;
      for (var i = 0; i < n; i++) {
        final v = sample(i); // first channel
        if (i > 0 && prev < 0 && v >= 0) crossings++;
        prev = v;
      }
      final seconds = n / rateHz;
      return (seconds: seconds, hz: crossings / seconds);
    }

    final normal = await render(1.0), fast = await render(2.0);
    debugPrint('SPEED 1x: ${normal.seconds.toStringAsFixed(2)} s at ${normal.hz.toStringAsFixed(0)} Hz; 2x: ${fast.seconds.toStringAsFixed(2)} s at ${fast.hz.toStringAsFixed(0)} Hz');
    expect(normal.seconds, closeTo(20, 0.6));
    expect(fast.seconds, closeTo(10, 0.6), reason: 'twice as fast');
    expect(fast.hz, closeTo(300, 15), reason: 'pitch preserved (would be 600 Hz without correction)');
  });
}
