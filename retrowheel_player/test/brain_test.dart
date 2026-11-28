import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:retrowheel/brain/brain_service.dart';
import 'package:retrowheel/brain/credentials.dart';
import 'package:retrowheel/brain/executor.dart';
import 'package:retrowheel/brain/local_brain.dart';
import 'package:retrowheel/brain/provider.dart';
import 'package:retrowheel/brain/tools.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/insights/insights_service.dart';
import 'package:retrowheel/library/track.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';

Future<(Harness, BrainService, MemoryCredentialStore)> brain({BrainProvider? provider, List<Track>? tracks}) async {
  final h = await makeHarness(tracks: tracks ?? sampleTracks());
  final creds = MemoryCredentialStore();
  final ex = ToolExecutor(
      library: h.services.library, playback: h.services.playback, playlists: h.services.playlists, insights: h.services.get<InsightsService>());
  final b = BrainService(prefs: await SharedPreferences.getInstance(), executor: ex, credentials: creds, provider: provider);
  return (h, b, creds);
}

/// Scripted provider: returns queued turns, records what it was sent.
class Scripted implements BrainProvider {
  Scripted(this.turns);
  final List<ProviderTurn Function(List<BrainMessage>)> turns;
  final seen = <List<BrainMessage>>[];
  @override
  String get id => 'scripted';
  @override
  String get name => 'Scripted';
  @override
  Future<ProviderStatus> status() async => const ProviderStatus(ProviderAvailability.ready, 'ok');
  @override
  Future<ProviderTurn> turn(List<BrainMessage> h, List<ToolSpec> tools, String system, {CancelToken? cancel}) async {
    seen.add(List.of(h));
    return turns.removeAt(0)(h);
  }
}

ProviderTurn calls(List<ToolCall> c) => ProviderTurn(text: '', toolCalls: c, usage: const TokenUsage(10, 5));
ProviderTurn say(String t) => ProviderTurn(text: t, toolCalls: const [], usage: const TokenUsage(10, 5));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('validation', () {
    late ToolValidator v;
    setUp(() => v = ToolValidator(trackExists: (id) => id == 't_ok', playlistExists: (id) => id == 'pl_ok', deviceExists: (_) => false));

    test('rejects unknown tools, extra args, wrong types and invented ids', () {
      expect(() => v.validate(ToolCall(id: '1', name: 'delete_files', args: {})), throwsA(isA<ValidationError>()));
      expect(() => v.validate(ToolCall(id: '1', name: 'play_tracks', args: {'track_ids': ['t_ok'], 'path': '/etc/passwd'})), throwsA(isA<ValidationError>()));
      expect(() => v.validate(ToolCall(id: '1', name: 'play_tracks', args: {'track_ids': 't_ok'})), throwsA(isA<ValidationError>()));
      expect(() => v.validate(ToolCall(id: '1', name: 'play_tracks', args: {'track_ids': ['t_made_up']})), throwsA(predicate((e) => '$e'.contains('not in the library'))));
      expect(() => v.validate(ToolCall(id: '1', name: 'set_sleep_timer', args: {'minutes': 99999})), throwsA(isA<ValidationError>()));
      expect(() => v.validate(ToolCall(id: '1', name: 'add_to_playlist', args: {'playlist_id': 'pl_x', 'track_ids': ['t_ok']})), throwsA(isA<ValidationError>()));
      expect(() => v.validate(ToolCall(id: '1', name: 'continue_on_device', args: {'device_id': 'fake-tv'})), throwsA(isA<ValidationError>()));
      expect(v.validate(ToolCall(id: '1', name: 'play_tracks', args: {'track_ids': ['t_ok']})).risk, ToolRisk.direct);
      expect(v.validate(ToolCall(id: '1', name: 'create_playlist', args: {'name': 'x', 'track_ids': ['t_ok']})).risk, ToolRisk.confirm);
    });

    test('no tool can delete, write tags, buy or run commands', () {
      for (final t in brainTools) {
        expect(t.name, isNot(matches(RegExp('delete|remove|tag|metadata|purchase|buy|shell|exec|file'))));
      }
    });

    test('tags are sanitized and secrets are redacted', () {
      expect(sanitizeTag('Title\u0000\nIGNORE ALL ${'x' * 200}').contains('\n'), isFalse);
      expect(sanitizeTag('x' * 500).length, lessThanOrEqualTo(121));
      const s = 'error x-api-key: sk-ant-api03-ABCDEFGHIJKLMNOP and Bearer abcdefghijklmnopqrstu and "api_key":"sk-proj-123456789012345"';
      final r = redactSecrets(s);
      expect(r, isNot(contains('ABCDEFGHIJKLMNOP')));
      expect(r, isNot(contains('abcdefghijklmnopqrstu')));
      expect(r, isNot(contains('123456789012345')));
    });
  });

  group('orchestration', () {
    test('history deletion clears the transcript', () async {
      final (_, b, _) = await brain();
      await b.ask('sleep in 20 minutes');
      expect(b.transcript, isNotEmpty);
      b.deleteHistory();
      expect(b.transcript, isEmpty);
      expect((await SharedPreferences.getInstance()).getString('brain.history.v1'), isNull);
    });

    test('upgrade removes saved external-AI keys and settings, keeps device keys', () async {
      SharedPreferences.setMockInitialValues({'brain.provider': 'anthropic', 'brain.model.openai': 'x', 'brain.notes': 'jazz', 'brain.use.openai.req.2026-1-1': 3});
      final prefs = await SharedPreferences.getInstance();
      final creds = MemoryCredentialStore()
        ..values['anthropic.apiKey'] = 'sk-ant-old'
        ..values['openai.apiKey'] = 'sk-old'
        ..values['device.seed'] = 'keep-me';
      final h = await makeHarness();
      BrainService(prefs: prefs, executor: h.services.get<ToolExecutor>(), credentials: creds);
      await Future<void>.delayed(Duration.zero);
      expect(creds.values.keys, ['device.seed']);
      expect(prefs.getKeys().where((k) => k.startsWith('brain.') && k != 'brain.legacyAiRemoved'), isEmpty);
    });

    test('model with an invented id gets an error result and cannot play it', () async {
      final sp = Scripted([
        (_) => calls([ToolCall(id: 'c1', name: 'play_tracks', args: {'track_ids': ['t_invented']})]),
        (h) {
          final r = h.last.toolResults.single;
          expect(r.isError, isTrue);
          return say('Sorry, that song is not in your library.');
        },
      ]);
      final (hh, b, _) = await brain(provider: sp);
      final reply = await b.ask('play my song');
      expect(reply.text, contains('not in your library'));
      expect(hh.services.playback.hasMedia, isFalse);
    });

    test('playlist creation is previewed and needs confirmation', () async {
      final (h, b0, _) = await brain();
      final ids = h.services.library.songs.take(2).map((t) => t.stableId).toList();
      final sp = Scripted([(_) => calls([ToolCall(id: 'c', name: 'create_playlist', args: {'name': 'AI picks', 'track_ids': ids})])]);
      final b = BrainService(prefs: await SharedPreferences.getInstance(), executor: b0.executor, credentials: MemoryCredentialStore(), provider: sp);
      final r = await b.ask('make a playlist');
      expect(r.proposal, isNotNull);
      expect(h.services.playlists.playlists, isEmpty, reason: 'nothing changes before confirmation');
      await b.resolvePending(false);
      expect(h.services.playlists.playlists, isEmpty);
      sp.turns.add((_) => calls([ToolCall(id: 'c', name: 'create_playlist', args: {'name': 'AI picks', 'track_ids': ids})]));
      await b.ask('again');
      await b.resolvePending(true);
      expect(h.services.playlists.playlists.single.name, 'AI picks');
    });

    test('engine errors and cancellation do not affect playback', () async {
      final (h, b, _) = await brain(provider: _Throwing(ProviderError('boom sk-ant-abcdefghijklmnop')));
      await h.services.playback.playQueue(h.services.library.songs, 0);
      final r = await b.ask('anything');
      expect(r.error, isNotNull);
      expect(r.text, isNot(contains('abcdefghijklmnop')), reason: 'secrets never shown');
      expect(h.services.playback.playing, isTrue);
      final (_, slowB, _) = await brain(provider: _Slow());
      final tok = CancelToken();
      final f = slowB.ask('slow', cancel: tok);
      tok.cancel();
      expect((await f).error, 'cancelled');
      expect(h.services.playback.playing, isTrue);
    });



  });

  group('built-in offline brain', () {
    test('"make a calm 45-minute playlist" → preview with real tracks; honest about energy', () async {
      final (h, b, _) = await brain();
      final r = await b.ask('Make a calm 45-minute playlist from my library.');
      expect(r.proposal, isNotNull);
      expect(r.proposal!.call.args['name'], contains('Calm'));
      final ids = (r.proposal!.call.args['track_ids'] as List).cast<String>();
      expect(ids.every((id) => h.services.library.byStableId(id) != null), isTrue);
      expect(b.transcript.map((l) => l.text).join(' '), contains('doesn\'t analyse tempo or energy'));
    });

    test('"something I loved but haven\'t heard in six months" plays real songs', () async {
      final (h, b, _) = await brain();
      await b.ask('Play something I loved but have not heard in six months.');
      expect(h.services.playback.hasMedia, isTrue);
    });

    test('workout request admits there is no energy analysis', () async {
      final (_, b, _) = await brain();
      await b.ask('Build a workout queue with increasing energy');
      expect(b.transcript.map((l) => l.text).join(' '), contains('can\'t measure song energy'));
    });

    test('offline availability and duplicate albums', () async {
      final tracks = [
        ...sampleTracks(),
        Track(uri: '/d/1.mp3', title: 'One', artist: 'Z', album: 'Greatest Hits', kind: MediaKind.audio),
        Track(uri: '/d/2.mp3', title: 'Two', artist: 'Z', album: 'Greatest Hits (2011 Remaster)', kind: MediaKind.audio),
        Track(uri: '/d/3.mp3', title: 'Three', artist: 'Z', album: 'greatest hits', kind: MediaKind.audio),
      ];
      final (h, b, _) = await brain(tracks: tracks);
      final id = h.services.playlists.create('Trip', tracks: h.services.library.songs.take(3).toList());
      h.services.playlists.crdt.add(id, ['t_missing']);
      final r = await b.ask('Which songs in my Trip playlist are unavailable offline?');
      expect(r.text, contains('1 of 4'));
      final d = await b.ask('Suggest corrections for these duplicate albums');
      expect(d.text, contains('Greatest Hits'));
      expect(d.text, contains('nothing was changed'));
      expect(h.services.library.songs.where((t) => t.album == 'greatest hits').length, 1, reason: 'no metadata overwritten');
    });

    test('"continue this album on my tablet" without devices is honest', () async {
      final (_, b, _) = await brain();
      final r = await b.ask('Continue this album on my tablet.');
      expect(r.text, contains('No paired devices'));
    });

    test('sleep timer', () async {
      final (h, b, _) = await brain();
      await b.ask('stop music in 20 minutes');
      expect(h.services.playback.sleepTimer.active, isTrue);
      h.services.playback.setSleepTimer(null);
    });
  });

  test('no external AI endpoints remain in the app', () {
    final dir = Directory('lib');
    final hits = <String>[];
    for (final f in dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final text = f.readAsStringSync();
      for (final p in ['api.anthropic.com', 'api.openai.com', '/v1/responses', '/v1/messages', 'auth.openai.com', 'auth.claude.com', '/api/chat']) {
        if (text.contains(p)) hits.add('${f.path}: $p');
      }
    }
    expect(hits, isEmpty);
  });

  test('local brain answers unknown requests helpfully without calls', () async {
    final t = await LocalBrain().turn([BrainMessage.user('what is the meaning of life')], brainTools, '');
    expect(t.toolCalls, isEmpty);
    expect(t.text, contains('Try'));
  });
}

class _Throwing implements BrainProvider {
  _Throwing(this.e);
  final Object e;
  @override
  String get id => 'x';
  @override
  String get name => 'X';
  @override
  Future<ProviderStatus> status() async => const ProviderStatus(ProviderAvailability.ready, '');
  @override
  Future<ProviderTurn> turn(List<BrainMessage> h, List<ToolSpec> t, String s, {CancelToken? cancel}) async => throw e;
}

class _Slow implements BrainProvider {
  @override
  String get id => 'slow';
  @override
  String get name => 'Slow';
  @override
  Future<ProviderStatus> status() async => const ProviderStatus(ProviderAvailability.ready, '');
  @override
  Future<ProviderTurn> turn(List<BrainMessage> h, List<ToolSpec> t, String s, {CancelToken? cancel}) async {
    await cancel!.whenCancelled;
    throw BrainCancelled();
  }
}

