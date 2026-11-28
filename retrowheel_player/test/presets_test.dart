import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:retrowheel/audio/dsp.dart';
import 'package:retrowheel/audio/sound_presets.dart';
import 'package:retrowheel/devices/link_play.dart';
import 'package:retrowheel/player/playback_controller.dart';
import 'package:retrowheel/ui/pages/menu_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_engine.dart';
import 'support/harness.dart';
import 'ui_music_test.dart' show pumpApp, go, settle;

final hasFfmpeg = () {
  try {
    return Process.runSync('ffmpeg', ['-version']).exitCode == 0;
  } catch (_) {
    return false;
  }
}();

/// Gain (dB) FFmpeg's own filters apply to a sine at [f], measured as an
/// RMS difference against the unprocessed tone.
double measureDb(String filters, double f, {int sr = 48000}) {
  double rms(String af) {
    final r = Process.runSync('ffmpeg', [
      '-hide_banner', '-nostats', '-f', 'lavfi', '-i', 'sine=f=$f:sample_rate=$sr:d=1.5',
      '-af', 'aformat=sample_fmts=fltp,volume=0.25${af.isEmpty ? '' : ',$af'},atrim=start=0.5,astats=metadata=0:measure_overall=RMS_level:measure_perchannel=none',
      '-f', 'null', '-'
    ]);
    final m = RegExp(r'RMS level dB: (-?[\d.]+)').firstMatch('${r.stderr}');
    return double.parse(m!.group(1)!);
  }

  return rms(filters) - rms('');
}

String chain(DspGraph g) => g.filters().where((f) => !f.startsWith('alimiter')).join(',');

DspGraph graphFor(SoundPreset p, {bool head = true}) =>
    DspGraph(bandGains: p.bands, preampDb: p.preampDb + (head ? autoHeadroomDb(p) : 0), spatial: p.spatial, limiter: false, enabled: true);

Future<SoundPresets> presets({Map<String, Object> prefs = const {}, DspCaps? caps, String? output, FakeEngine? engine}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final e = engine ?? FakeEngine();
  final pb = PlaybackController(engineFactory: () => e)..isAndroid = false;
  return SoundPresets(await SharedPreferences.getInstance(), pb, caps: caps ?? DspCaps.forPlatform('linux'), outputName: () => output);
}

void main() {
  group('factory presets', () {
    test('every requested preset exists, in its category, within range', () {
      final names = factoryPresets.map((p) => p.name).toList();
      expect(names, [
        'Neutral / Flat', 'Pop', 'Rock', 'Jazz', 'Classical', 'Hip-Hop', 'Electronic / Dance', 'Folk / Acoustic', 'R&B', 'Metal',
        'Bass Boost', 'Treble Boost', 'Vocal', 'Podcast / Speech', 'Headphones', 'Speakers', 'Acoustic / Live', 'Hall', 'Room',
      ]);
      for (final p in factoryPresets) {
        expect(p.bands.length, eqFrequencies.length);
        expect(p.bands.every((g) => g >= bandMinDb && g <= bandMaxDb), isTrue);
        expect(p.isFactory, isTrue);
      }
      expect(factoryById('flat')!.isFlat, isTrue);
      expect(factoryById('hall')!.needsSpatial && factoryById('room')!.needsSpatial, isTrue);
      expect(factoryById('live')!.needsSpatial, isFalse, reason: 'Acoustic/Live is an EQ curve and says so');
      expect(factoryById('headphones')!.note, contains('Not calibrated'));
    });

    test('automatic headroom keeps the highest point of every curve at or below 0 dB', () {
      for (final p in factoryPresets) {
        final peak = peakResponseDb(p) + autoHeadroomDb(p);
        expect(peak, lessThanOrEqualTo(0.0), reason: p.name);
        if (peakResponseDb(p) > 0.05) expect(autoHeadroomDb(p), lessThan(0), reason: p.name);
      }
      expect(autoHeadroomDb(factoryById('flat')!), 0);
    });
  });

  group('measured against FFmpeg (same filters as the app)', () {
    test('flat and bypass leave the signal unchanged', () {
      final flat = graphFor(factoryById('flat')!);
      for (final f in [32.0, 1000.0, 15000.0]) {
        expect(measureDb(chain(flat), f).abs(), lessThan(0.02), reason: '$f Hz');
      }
    }, skip: !hasFfmpeg);

    test('measured response matches the model within 0.3 dB (Rock, Speech, Treble Boost)', () {
      final report = StringBuffer();
      for (final id in ['rock', 'speech', 'treble_boost']) {
        final p = factoryById(id)!;
        final g = graphFor(p);
        for (final f in [32.0, 90.0, 250.0, 1000.0, 3000.0, 8000.0, 16000.0]) {
          final model = responseDb(p, f) + autoHeadroomDb(p);
          final got = measureDb(chain(g), f);
          report.writeln('$id ${f.round()} Hz: model ${model.toStringAsFixed(2)} measured ${got.toStringAsFixed(2)}');
          expect((got - model).abs(), lessThan(0.3), reason: '$id at $f Hz');
        }
      }
      // ignore: avoid_print
      print(report);
    }, skip: !hasFfmpeg);

    test('headroom prevents clipping on a demanding bass-heavy signal', () {
      double peak(String af) {
        final r = Process.runSync('ffmpeg', [
          '-hide_banner', '-nostats',
          '-f', 'lavfi', '-i', 'aevalsrc=0.33*sin(2*PI*40*t)+0.33*sin(2*PI*70*t)+0.32*sin(2*PI*110*t):s=48000:d=2',
          '-af', 'aformat=sample_fmts=fltp${af.isEmpty ? '' : ',$af'},astats=metadata=0:measure_overall=Peak_level:measure_perchannel=none',
          '-f', 'null', '-'
        ]);
        return double.parse(RegExp(r'Peak level dB: (-?[\d.]+)').firstMatch('${r.stderr}')!.group(1)!);
      }

      final p = factoryById('bass_boost')!;
      final input = peak('');
      final noHead = peak(chain(graphFor(p, head: false)));
      final withHead = peak(chain(graphFor(p)));
      // ignore: avoid_print
      print('bass boost peaks: input ${input.toStringAsFixed(2)} dBFS, without headroom ${noHead.toStringAsFixed(2)}, with ${withHead.toStringAsFixed(2)}');
      expect(noHead, greaterThan(0), reason: 'the test signal really would clip');
      expect(withHead, lessThanOrEqualTo(0.0));
    }, skip: !hasFfmpeg);

    test('low sample rates (22.05/32 kHz): bands above Nyquist are left out and FFmpeg accepts the chain', () {
      final rock = factoryById('rock')!;
      for (final sr in [22050, 32000, 44100]) {
        final g = graphFor(rock).forSampleRate(sr);
        final r = Process.runSync('ffmpeg', [
          '-hide_banner', '-nostats', '-f', 'lavfi', '-i', 'sine=f=1000:sample_rate=$sr:d=0.5',
          '-af', 'aformat=sample_fmts=fltp,${chain(g)}', '-f', 'null', '-'
        ]);
        expect('${r.stderr}', isNot(contains('Invalid')), reason: '$sr Hz');
        expect(g.filters().any((f) => f.contains('f=16000')), sr > 35556, reason: '$sr Hz');
      }
      expect(measureDb(chain(graphFor(factoryById('flat')!).forSampleRate(22050)), 1000, sr: 22050).abs(), lessThan(0.02));
    }, skip: !hasFfmpeg);

    test('stereo is processed the same as mono', () {
      final g = chain(graphFor(factoryById('vocal')!));
      double stereo(String af) {
        final r = Process.runSync('ffmpeg', [
          '-hide_banner', '-nostats', '-f', 'lavfi', '-i', 'sine=f=2000:sample_rate=48000:d=1.5',
          '-af', 'aformat=sample_fmts=fltp:channel_layouts=stereo,volume=0.25${af.isEmpty ? '' : ',$af'},atrim=start=0.5,astats=metadata=0:measure_overall=RMS_level:measure_perchannel=none',
          '-f', 'null', '-'
        ]);
        return double.parse(RegExp(r'RMS level dB: (-?[\d.]+)').firstMatch('${r.stderr}')!.group(1)!);
      }

      expect((stereo(g) - stereo('') - measureDb(g, 2000)).abs(), lessThan(0.02));
    }, skip: !hasFfmpeg);

    test('spatial (Hall) filter is accepted by FFmpeg and does not raise the peak level', () {
      final hall = factoryById('hall')!;
      final r = Process.runSync('ffmpeg', [
        '-hide_banner', '-nostats', '-f', 'lavfi', '-i', 'sine=f=440:sample_rate=48000:d=1',
        '-af', 'aformat=sample_fmts=fltp,volume=0.9,${hall.spatial!.filter},astats=metadata=0:measure_overall=Peak_level:measure_perchannel=none',
        '-f', 'null', '-'
      ]);
      expect(r.exitCode, 0, reason: '${r.stderr}');
      final peak = double.parse(RegExp(r'Peak level dB: (-?[\d.]+)').firstMatch('${r.stderr}')!.group(1)!);
      expect(peak, lessThanOrEqualTo(20 * math.log(0.9) / math.ln10 + 0.01));
    }, skip: !hasFfmpeg);
  });

  group('controller', () {
    test('one preset at a time; edits become personal copies; factory stays intact', () async {
      final sp = await presets();
      sp.select('rock');
      sp.select('jazz');
      expect(sp.selected.id, 'jazz', reason: 'presets replace, never stack');
      expect(sp.graph().bandGains, factoryById('jazz')!.bands);
      sp.setBand(0, 7);
      expect(sp.edited, isTrue);
      expect(factoryById('jazz')!.bands[0], 2, reason: 'factory untouched');
      expect(sp.saveEdits(), contains('Factory presets stay unchanged'));
      final mine = sp.saveAsNew('Jazz');
      expect(mine.name, 'Jazz (2)', reason: 'no duplicate names');
      expect(mine.bands[0], 7);
      expect(sp.selected.id, mine.id);
      sp.setBand(0, 3);
      expect(sp.saveEdits(), isNull);
      expect(sp.personal.single.bands[0], 3);
      final dup = sp.duplicate(mine.id);
      sp.rename(dup.id, 'Late Night');
      expect(sp.personal.map((p) => p.name), ['Jazz (2)', 'Late Night']);
      sp.delete(mine.id);
      expect(sp.selected.id, 'flat', reason: 'deleting the active preset returns to Flat');
      expect(sp.rename('rock', 'x'), isNotNull);
    });

    test('reset edits, return to flat, values clamp and round', () async {
      final sp = await presets();
      sp.select('pop');
      sp.setBand(3, 40);
      expect(sp.current.bands[3], bandMaxDb);
      sp.setPreamp(-30);
      expect(sp.current.preampDb, preampMinDb);
      sp.resetEdits();
      expect(sp.current.bands, factoryById('pop')!.bands);
      sp.setBand(2, factoryById('pop')!.bands[2]);
      expect(sp.edited, isFalse, reason: 'editing back to the original is not an edit');
      sp.select('flat');
      expect(sp.graph().bandGains.every((g) => g == 0), isTrue);
    });

    test('bypass zeroes processing; level-matched bypass keeps the headroom', () async {
      final sp = await presets();
      sp.select('bass_boost');
      final head = sp.headroomDb;
      sp.setBypass(true);
      expect(sp.graph().bandGains.every((g) => g == 0), isTrue);
      expect(sp.graph().preampDb, head);
      sp.setLevelMatch(false);
      expect(sp.graph().preampDb, 0);
      expect(sp.graph().spatial, isNull);
    });

    test('settings persist across restarts', () async {
      final sp = await presets();
      sp.select('vocal');
      sp.setBand(5, 4.5);
      sp.saveAsNew('Voices');
      sp.setBand(1, -3);
      sp.setBypass(true);
      final again = SoundPresets(await SharedPreferences.getInstance(), sp.playback, caps: DspCaps.forPlatform('linux'));
      expect(again.selected.name, 'Voices');
      expect(again.current.bands[1], -3, reason: 'unsaved edit survives restart');
      expect(again.bypass, isTrue);
    });

    test('older versions migrate: EQ names map to presets, Loudness becomes a personal preset', () async {
      var sp = await presets(prefs: {'audio.v1': jsonEncode({'eq': 'bass'})});
      expect(sp.selected.id, 'bass_boost');
      sp = await presets(prefs: {'audio.v1': jsonEncode({'eq': 'loudness'})});
      expect(sp.selected.name, 'Loudness (earlier EQ)');
      expect(sp.selected.isFactory, isFalse);
      sp = await presets(prefs: {'presets.v1': '{not json'});
      expect(sp.selected.id, 'flat', reason: 'corrupt settings fall back safely');
    });

    test('import/export: round trip and strict validation', () async {
      final sp = await presets();
      sp.select('rock');
      sp.setPreamp(-2);
      final text = sp.current.export();
      expect(jsonDecode(text)['version'], SoundPreset.version);
      expect(jsonDecode(text)['bands'][0], {'hz': 32, 'gainDb': 4.0});
      final imported = sp.importText(text);
      expect(imported.bands, sp.current.bands);
      expect(imported.preampDb, -2);
      expect(imported.isFactory, isFalse);
      Map<String, Object?> base() => jsonDecode(text) as Map<String, Object?>;
      void bad(Object? j, String msg) => expect(() => sp.importText(j is String ? j : jsonEncode(j)), throwsA(isA<PresetFormatError>().having((e) => e.message, 'm', contains(msg))));
      bad('nope', 'not JSON');
      bad({...base(), 'format': 'other'}, 'Not a RetroWheel');
      bad({...base(), 'version': 99}, 'newer version');
      bad({...base(), 'bands': (base()['bands'] as List).take(5).toList()}, 'Expected 10');
      bad({...base(), 'bands': [for (final b in base()['bands'] as List) {...b as Map, 'gainDb': 50}]}, 'between');
      bad({...base(), 'bands': [for (final b in base()['bands'] as List) {...b as Map, 'hz': 99}]}, 'must be 32 Hz');
      bad({...base(), 'bands': [for (final b in base()['bands'] as List) {...b as Map, 'gainDb': 'NaN'}]}, 'not a number');
      bad({...base(), 'preampDb': 40}, 'Preamp');
      bad({...base(), 'name': ''}, 'no name');
      bad({...base(), 'spatial': {'roomSize': 3, 'decay': 0, 'mix': 0}}, 'roomSize');
      bad('x' * 20000, 'too large');
    });

    test('Android: Hall and Room are unavailable, never faked with EQ; normal playback kept', () async {
      final sp = await presets(caps: DspCaps.forPlatform('android'));
      expect(sp.select('hall'), contains('echo'));
      expect(sp.selected.id, 'flat');
      expect(sp.setSpatial(const Spatial()), isNotNull);
      final imported = sp.importText(factoryById('room')!.copyWith(name: 'Imported room').export());
      expect(sp.select(imported.id), isNotNull);
      expect(sp.select('rock'), isNull);
      expect(sp.graph().spatial, isNull);
      expect(sp.graph().limiter, isFalse);
      final web = await presets(caps: DspCaps.forPlatform('web'));
      expect(web.select('rock'), isNotNull, reason: 'no processing in the browser');
    });

    test('per-output settings only where the output is identified; never switched silently otherwise', () async {
      var name = 'auto';
      SharedPreferences.setMockInitialValues({});
      final pb = PlaybackController(engineFactory: FakeEngine.new);
      final sp = SoundPresets(await SharedPreferences.getInstance(), pb, caps: DspCaps.forPlatform('linux'), outputName: () => name);
      expect(sp.setPerOutput(true), isNotNull, reason: '"auto" is not a reliable output');
      name = 'alsa/headphones';
      expect(sp.setPerOutput(true), isNull);
      sp.select('rock');
      name = 'alsa/speakers';
      sp.select('speakers');
      name = 'alsa/headphones';
      sp.outputChanged();
      expect(sp.selected.id, 'rock');
      sp.setPerOutput(false);
      name = 'alsa/speakers';
      sp.outputChanged();
      expect(sp.selected.id, 'rock', reason: 'global mode never switches on its own');
    });
  });

  group('engine', () {
    test('preset switches update gains live (no chain rebuild); spatial on/off rebuilds', () async {
      final e = FakeEngine();
      final sp = await presets(engine: e);
      final pb = sp.playback;
      await pb.playQueue(sampleTracks().take(2).toList(), 0);
      await Future<void>.delayed(Duration.zero);
      expect(e.options['af'], contains('equalizer@b0'));
      final rebuilds = pb.dspRebuilds;
      e.commands.clear();
      sp.select('rock');
      await Future<void>.delayed(Duration.zero);
      expect(pb.dspRebuilds, rebuilds, reason: 'same filters, new gains');
      expect(e.commands.length, eqFrequencies.length + 1);
      expect(e.commands.first, ['af-command', 'rwdsp', 'g', isA<String>(), 'equalizer@pre']);
      sp.setBypass(true);
      sp.setBypass(false);
      await Future<void>.delayed(Duration.zero);
      expect(pb.dspRebuilds, rebuilds, reason: 'bypass is instant');
      sp.select('hall');
      await Future<void>.delayed(Duration.zero);
      expect(pb.dspRebuilds, rebuilds + 1);
      expect(e.options['af'], contains('aecho@space'));
      expect(e.options['af'], contains('alimiter'));
      expect(e.calls.where((c) => c == 'open').length, 1, reason: 'music never restarts');
    });

    test('a low-sample-rate file rebuilds the chain without the bands it cannot hold', () async {
      final e = FakeEngine();
      final sp = await presets(engine: e);
      await sp.playback.playQueue(sampleTracks().take(1).toList(), 0);
      await Future<void>.delayed(Duration.zero);
      sp.select('rock');
      expect(e.options['af'], contains('equalizer@b9'));
      e.emitSampleRate(22050);
      await Future<void>.delayed(Duration.zero);
      expect(e.options['af'], isNot(contains('equalizer@b9')));
      e.commands.clear();
      sp.select('jazz');
      await Future<void>.delayed(Duration.zero);
      expect(e.commands.any((c) => c.contains('equalizer@b9')), isFalse);
      e.emitSampleRate(44100);
      await Future<void>.delayed(Duration.zero);
      expect(e.options['af'], contains('equalizer@b9'));
    });

    test('regression: saved audio settings apply on the first song, not only after visiting Audio', () async {
      final h = await makeHarness(prefs: {'audio.v1': jsonEncode({'g': false, 'rg': 'album'})}, tracks: sampleTracks());
      await h.services.playback.playQueue(h.services.library.songs, 0);
      await Future<void>.delayed(Duration.zero);
      expect(h.engine.options['gapless-audio'], 'no');
      expect(h.engine.options['replaygain'], 'album');
    });
  });

  group('Link & Play', () {
    test('the receiver applies the preset and reports what it confirmed', () async {
      final sp = await presets(caps: DspCaps.forPlatform('android'));
      final h = await makeHarness(tracks: sampleTracks());
      final ex = LinkPlayExecutor(h.services.playback, h.services.library.byStableId)
        ..enabled = true
        ..deviceName = 'TV'
        ..sound = SoundTarget(describe: sp.describe, select: sp.select, setBypass: sp.setBypass);
      RemoteCommand rc(String type, Map<String, Object?> a) =>
          RemoteCommand(id: RemoteCommand.newId(), type: type, args: a, issuedAt: 0, expiresAt: DateTime.now().millisecondsSinceEpoch + 10000);
      expect((await ex.run(rc('sound_preset', {'id': 'rock'}))).status, AckStatus.applied);
      final hall = await ex.run(rc('sound_preset', {'id': 'hall'}));
      expect(hall.status, AckStatus.rejected);
      expect(hall.reason, contains('echo'));
      await ex.run(rc('sound_bypass', {'on': true}));
      final st = ex.state()['sound'] as Map;
      expect(st['preset'], 'Rock');
      expect(st['bypass'], true);
      expect((st['caps'] as Map)['spatial'], false);
      expect((st['available'] as List), isNot(contains('hall')));
      expect(RemoteCommand.validate({'id': RemoteCommand.newId(), 'type': 'sound_preset', 'args': {'id': 'rock'}}, isGuest: true), startsWith('Guests'));
      expect(RemoteCommand.validate({'id': RemoteCommand.newId(), 'type': 'sound_preset', 'args': {'id': '../x'}}, isGuest: false), contains('Bad arguments'));
    });
  });

  group('screens', () {
    testWidgets('Music Presets sits directly above Music Brain; choose, edit with the wheel, compare', (tester) async {
      final h = await pumpApp(tester);
      final root = (h.nav.top as MenuPage).entries.map((e) => e.label).toList();
      expect(root.indexOf('Music Presets') + 1, root.indexOf('Music Brain'));
      await go(tester, h, 'Music Presets');
      await go(tester, h, 'Genre');
      await go(tester, h, 'Rock');
      final sp = h.services.get<SoundPresets>();
      expect(sp.selected.id, 'rock');
      h.nav.back();
      await tester.pump();
      await go(tester, h, 'Edit Sound');
      await go(tester, h, '1 kHz');
      expect(find.textContaining('Range −12.0 dB to +12.0 dB'), findsOneWidget);
      h.nav.rotate(4);
      await tester.pump();
      expect(sp.current.bands[5], -1 + 2.0);
      expect(find.text('+1.0 dB'), findsOneWidget);
      h.nav.center();
      await tester.pump();
      expect(find.text('Save as New Preset…'), findsNothing, reason: 'save options are on the main presets page');
      h.nav.back();
      await tester.pump();
      expect((h.nav.top as MenuPage).entries.map((e) => e.label), contains('Save as New Preset…'));
      await go(tester, h, 'Compare: Bypass Processing');
      expect(sp.bypass, isTrue);
      await settle(tester);
    });
  });
}
