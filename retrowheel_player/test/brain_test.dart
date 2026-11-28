import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:retrowheel/brain/brain_service.dart';
import 'package:retrowheel/brain/credentials.dart';
import 'package:retrowheel/brain/executor.dart';
import 'package:retrowheel/brain/local_brain.dart';
import 'package:retrowheel/brain/provider.dart';
import 'package:retrowheel/brain/providers_account.dart';
import 'package:retrowheel/brain/providers_http.dart';
import 'package:retrowheel/brain/tools.dart';
import 'package:retrowheel/core/media_formats.dart';
import 'package:retrowheel/insights/insights_service.dart';
import 'package:retrowheel/library/track.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';

Future<(Harness, BrainService, MemoryCredentialStore)> brain({Map<String, BrainProvider>? providers, List<Track>? tracks}) async {
  final h = await makeHarness(tracks: tracks ?? sampleTracks());
  final creds = MemoryCredentialStore();
  final ex = ToolExecutor(
      library: h.services.library, playback: h.services.playback, playlists: h.services.playlists, insights: h.services.get<InsightsService>());
  final b = BrainService(prefs: await SharedPreferences.getInstance(), executor: ex, credentials: creds, providers: providers);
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
    test('model with an invented id gets an error result and cannot play it', () async {
      final sp = Scripted([
        (_) => calls([ToolCall(id: 'c1', name: 'play_tracks', args: {'track_ids': ['t_invented']})]),
        (h) {
          final r = h.last.toolResults.single;
          expect(r.isError, isTrue);
          return say('Sorry, that song is not in your library.');
        },
      ]);
      final (hh, b, _) = await brain(providers: {'local': sp});
      final reply = await b.ask('play my song');
      expect(reply.text, contains('not in your library'));
      expect(hh.services.playback.hasMedia, isFalse);
    });

    test('playlist creation is previewed and needs confirmation', () async {
      final (h, b0, _) = await brain();
      final ids = h.services.library.songs.take(2).map((t) => t.stableId).toList();
      final sp = Scripted([(_) => calls([ToolCall(id: 'c', name: 'create_playlist', args: {'name': 'AI picks', 'track_ids': ids})])]);
      final b = BrainService(prefs: await SharedPreferences.getInstance(), executor: b0.executor, credentials: MemoryCredentialStore(), providers: {'local': sp});
      final r = await b.ask('make a playlist');
      expect(r.proposal, isNotNull);
      expect(h.services.playlists.playlists, isEmpty, reason: 'nothing changes before confirmation');
      await b.resolvePending(false);
      expect(h.services.playlists.playlists, isEmpty);
      final sp2 = Scripted([(_) => calls([ToolCall(id: 'c', name: 'create_playlist', args: {'name': 'AI picks', 'track_ids': ids})])]);
      b.providers['local'] = sp2;
      await b.ask('again');
      await b.resolvePending(true);
      expect(h.services.playlists.playlists.single.name, 'AI picks');
    });

    test('provider outage, auth failure and cancellation do not affect playback', () async {
      final (h, b, _) = await brain(providers: {
        'local': _Throwing(ProviderError('boom', kind: 'overloaded')),
      });
      await h.services.playback.playQueue(h.services.library.songs, 0);
      final r = await b.ask('anything');
      expect(r.error, 'overloaded');
      expect(h.services.playback.playing, isTrue);
      b.providers['local'] = _Throwing(ProviderError('401 bad key sk-ant-abcdefghijklmnop', kind: 'auth'));
      final r2 = await b.ask('anything');
      expect(r2.text, isNot(contains('abcdefghijklmnop')), reason: 'keys never shown');
      final slow = _Slow();
      b.providers['local'] = slow;
      final tok = CancelToken();
      final f = b.ask('slow', cancel: tok);
      tok.cancel();
      expect((await f).error, 'cancelled');
      expect(h.services.playback.playing, isTrue);
    });

    test('budget limits stop calls before they happen', () async {
      final sp = Scripted([(_) => say('hi'), (_) => say('hi again')]);
      final (_, b, _) = await brain(providers: {'anthropic': sp});
      b.providerId = 'anthropic';
      // Scripted reports id "scripted"; limits apply to that id.
      b.usage.dailyRequestLimit = 1;
      await b.ask('one');
      final r = await b.ask('two');
      expect(r.error, 'budget');
      expect(sp.turns.length, 1, reason: 'second call never sent');
    });

    test('history deletion and disconnect remove data and keys', () async {
      final (_, b, creds) = await brain();
      await b.saveKey('anthropic', 'sk-ant-test-key-123456');
      await b.ask('sleep in 20 minutes');
      expect(b.transcript, isNotEmpty);
      b.deleteHistory();
      expect(b.transcript, isEmpty);
      expect((await SharedPreferences.getInstance()).getString('brain.history.v1'), isNull);
      b.providerId = 'anthropic';
      await b.disconnect('anthropic');
      expect(creds.values, isEmpty);
      expect(b.providerId, 'local');
    });

    test('preference notes are only sent when the user opts in', () async {
      final sp = Scripted([(_) => say('a'), (_) => say('b')]);
      String? sys;
      final cap = _Capture(sp, (s) => sys = s);
      final (_, b, _) = await brain(providers: {'local': cap});
      b.preferenceNotes = 'I love jazz';
      await b.ask('x');
      expect(sys, isNot(contains('I love jazz')));
      b.shareNotes = true;
      await b.ask('y');
      expect(sys, contains('I love jazz'));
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

  group('provider adapters (mocked HTTP — not live-verified)', () {
    test('Claude: request shape, tool loop with content replay, usage', () async {
      final bodies = <Map<String, dynamic>>[];
      final headers = <Map<String, String>>[];
      var n = 0;
      final client = MockClient((req) async {
        headers.add(req.headers);
        bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
        if (n++ == 0) {
          return http.Response(jsonEncode({
            'content': [
              {'type': 'thinking', 'thinking': '', 'signature': 'sig'},
              {'type': 'tool_use', 'id': 'tu1', 'name': 'search_library', 'input': {'query': 'amber'}},
            ],
            'stop_reason': 'tool_use',
            'usage': {'input_tokens': 100, 'output_tokens': 20},
          }), 200);
        }
        return http.Response(jsonEncode({
          'content': [
            {'type': 'text', 'text': 'Found it.'}
          ],
          'stop_reason': 'end_turn',
          'usage': {'input_tokens': 120, 'output_tokens': 5},
        }), 200);
      });
      final creds = MemoryCredentialStore()..values[AnthropicProvider.keyName] = 'sk-ant-x';
      final (_, b, _) = await brain(providers: {'anthropic': AnthropicProvider(creds, client: client)});
      b.providerId = 'anthropic';
      final r = await b.ask('find amber');
      expect(r.text, 'Found it.');
      expect(headers.first['x-api-key'], 'sk-ant-x');
      expect(headers.first['anthropic-version'], '2026-10-21');
      expect(bodies.first['model'], 'claude-opus-5-5');
      expect(bodies.first.containsKey('temperature'), isFalse);
      expect(bodies.first['tools'], isNotEmpty);
      final second = bodies[1]['messages'] as List;
      expect((second[1]['content'] as List).first['type'], 'thinking', reason: 'assistant content replayed unchanged');
      expect((second[2]['content'] as List).single['type'], 'tool_result');
      expect((second[2]['content'] as List).single['content'], contains('Amber'));
      expect((second[2]['content'] as List).single['content'], isNot(contains('/m/')), reason: 'no file paths sent');
    });

    test('Claude: refusal, rate limit with retry-after, auth', () async {
      final creds = MemoryCredentialStore()..values[AnthropicProvider.keyName] = 'k';
      Future<ProviderTurn> run(http.Response resp) =>
          AnthropicProvider(creds, client: MockClient((_) async => resp)).turn([BrainMessage.user('x')], brainTools, 's');
      final refused = await run(http.Response(jsonEncode({'content': [], 'stop_reason': 'refusal', 'usage': {}}), 200));
      expect(refused.refused, isTrue);
      await expectLater(run(http.Response('{"error":{"message":"slow down"}}', 429, headers: {'retry-after': '7'})),
          throwsA(isA<ProviderError>().having((e) => e.kind, 'kind', 'rate_limit').having((e) => e.retryAfter, 'retry', const Duration(seconds: 7))));
      await expectLater(run(http.Response('{"error":{"message":"invalid x-api-key"}}', 401)), throwsA(isA<ProviderError>().having((e) => e.kind, 'kind', 'auth')));
      await expectLater(run(http.Response('{}', 529)), throwsA(isA<ProviderError>().having((e) => e.kind, 'kind', 'overloaded')));
      final noKey = AnthropicProvider(MemoryCredentialStore());
      expect((await noKey.status()).availability, ProviderAvailability.needsSetup);
    });

    test('OpenAI Responses: function calls parsed, invalid JSON args rejected by validator', () async {
      final client = MockClient((req) async {
        final body = jsonDecode(req.body) as Map;
        expect(req.headers['authorization'], 'Bearer sk-test');
        expect(body['store'], false);
        return http.Response(jsonEncode({
          'output': [
            {'type': 'function_call', 'call_id': 'c1', 'name': 'set_sleep_timer', 'arguments': '{"minutes": 15}'},
            {'type': 'function_call', 'call_id': 'c2', 'name': 'play_tracks', 'arguments': '{not json'},
          ],
          'usage': {'input_tokens': 5, 'output_tokens': 5},
        }), 200);
      });
      final creds = MemoryCredentialStore()..values[OpenAIProvider.keyName] = 'sk-test';
      final t = await OpenAIProvider(creds, client: client).turn([BrainMessage.user('x')], brainTools, 's');
      expect(t.toolCalls.first.args['minutes'], 15);
      final v = ToolValidator(trackExists: (_) => true, playlistExists: (_) => true, deviceExists: (_) => true);
      expect(() => v.validate(t.toolCalls[1]), throwsA(isA<ValidationError>()));
    });

    test('Ollama: status reflects reachability and installed models', () async {
      final down = OllamaProvider(client: MockClient((_) async => throw const SocketLike()));
      expect((await down.status()).availability, ProviderAvailability.unavailable);
      final up = OllamaProvider(client: MockClient((_) async => http.Response('{"models":[{"name":"llama3.2:latest"}]}', 200)));
      expect((await up.status()).ready, isTrue);
      final missing = OllamaProvider(model: 'qwen3', client: MockClient((_) async => http.Response('{"models":[{"name":"llama3.2:latest"}]}', 200)));
      expect((await missing.status()).availability, ProviderAvailability.needsSetup);
    });

    test('account connections never report a fake success', () async {
      for (final p in [ChatGptSignInProvider(), ClaudePlatformProvider(), AppManagedProvider()]) {
        final st = await p.status();
        expect(st.ready, isFalse);
        expect(st.detail, isNotEmpty);
        await expectLater(p.turn([BrainMessage.user('x')], brainTools, ''), throwsA(isA<ProviderError>()));
      }
      final cp = (await ClaudePlatformProvider().status()).detail.join(' ');
      expect(cp, contains('Pro or Max'));
      final gpt = (await ChatGptSignInProvider().status()).detail.join(' ');
      expect(gpt, contains('never ask for your ChatGPT password'));
    });
  });

  test('local brain answers unknown requests helpfully without calls', () async {
    final t = await LocalBrain().turn([BrainMessage.user('what is the meaning of life')], brainTools, '');
    expect(t.toolCalls, isEmpty);
    expect(t.text, contains('Try'));
  });
}

class SocketLike implements Exception {
  const SocketLike();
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

class _Capture implements BrainProvider {
  _Capture(this.inner, this.onSystem);
  final BrainProvider inner;
  final void Function(String) onSystem;
  @override
  String get id => inner.id;
  @override
  String get name => inner.name;
  @override
  Future<ProviderStatus> status() => inner.status();
  @override
  Future<ProviderTurn> turn(List<BrainMessage> h, List<ToolSpec> t, String s, {CancelToken? cancel}) {
    onSystem(s);
    return inner.turn(h, t, s, cancel: cancel);
  }
}
