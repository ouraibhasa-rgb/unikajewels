import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'credentials.dart';
import 'provider.dart';
import 'tools.dart';

Future<http.Response> _post(http.Client c, Uri url, Map<String, String> headers, Object body, CancelToken? cancel, {Duration timeout = const Duration(seconds: 90)}) async {
  if (cancel?.cancelled ?? false) throw BrainCancelled();
  final fut = c.post(url, headers: headers, body: jsonEncode(body)).timeout(timeout);
  if (cancel == null) return fut;
  return Future.any([fut, cancel.whenCancelled.then<http.Response>((_) => throw BrainCancelled())]);
}

ProviderError _httpError(http.Response r, String provider) {
  final retry = int.tryParse(r.headers['retry-after'] ?? '');
  String msg;
  try {
    final j = jsonDecode(r.body);
    msg = (j is Map && j['error'] is Map) ? '${(j['error'] as Map)['message']}' : r.body;
  } catch (_) {
    msg = r.body;
  }
  if (msg.length > 300) msg = '${msg.substring(0, 300)}…';
  final kind = switch (r.statusCode) {
    401 || 403 => 'auth',
    429 => 'rate_limit',
    529 || 503 => 'overloaded',
    _ => 'error',
  };
  return ProviderError('$provider ${r.statusCode}: ${redactSecrets(msg)}', retryAfter: retry == null ? null : Duration(seconds: retry), kind: kind);
}

// =============================================================== Claude

/// Claude via the Messages API with the user's own API key (raw HTTP:
/// there is no official Dart SDK). Assistant content — including thinking
/// blocks — is sent back unchanged on the next turn.
class AnthropicProvider implements BrainProvider {
  AnthropicProvider(this.creds, {http.Client? client, this.model = 'claude-opus-5-5', this.effort = 'low'}) : _c = client ?? http.Client();

  final CredentialStore creds;
  final http.Client _c;
  String model;

  /// Thinking depth/cost; Opus 5.5 thinking cannot be disabled.
  String effort;

  static const keyName = 'anthropic.apiKey';

  @override
  String get id => 'anthropic';
  @override
  String get name => 'Claude (your API key)';

  @override
  Future<ProviderStatus> status() async {
    if (kIsWeb) {
      return const ProviderStatus(ProviderAvailability.unavailable, 'Not available in the browser',
          detail: ['API keys cannot be stored safely in a web page. Use the desktop or mobile app, or deploy the app backend (see docs/BACKEND.md).']);
    }
    final k = await creds.read(keyName);
    if (k == null || k.isEmpty) {
      return const ProviderStatus(ProviderAvailability.needsSetup, 'No API key', detail: [
        'Create a key at console.anthropic.com (Claude Platform). Usage is billed to that Claude Platform account.',
        'This is separate from a Claude Pro/Max subscription, which cannot be used here.',
      ]);
    }
    return ProviderStatus(ProviderAvailability.ready, 'Key saved securely · model $model');
  }

  @override
  Future<ProviderTurn> turn(List<BrainMessage> history, List<ToolSpec> tools, String system, {CancelToken? cancel}) async {
    final key = await creds.read(keyName);
    if (key == null) throw ProviderError('No Claude API key saved', kind: 'auth');
    final messages = <Map<String, Object?>>[];
    for (final m in history) {
      switch (m.role) {
        case 'user':
          messages.add({'role': 'user', 'content': m.text});
        case 'assistant':
          messages.add({'role': 'assistant', 'content': m.raw ?? [{'type': 'text', 'text': m.text}]});
        case 'tool':
          // All results of one turn go back in a single user message.
          messages.add({
            'role': 'user',
            'content': [
              for (final r in m.toolResults) {'type': 'tool_result', 'tool_use_id': r.callId, 'content': r.content, if (r.isError) 'is_error': true},
            ],
          });
      }
    }
    final body = {
      'model': model,
      'max_tokens': 4096,
      'system': system,
      'messages': messages,
      'output_config': {'effort': effort},
      'fallbacks': 'default',
      'tools': [
        for (final t in tools) {'name': t.name, 'description': t.description, 'input_schema': t.schema, 'strict': true},
      ],
    };
    final r = await _post(_c, Uri.parse('https://api.anthropic.com/v1/messages'), {
      'x-api-key': key,
      'anthropic-version': '2026-10-21',
      'anthropic-beta': 'server-side-fallback-2026-07-01',
      'content-type': 'application/json',
    }, body, cancel);
    if (r.statusCode != 200) throw _httpError(r, 'Claude');
    final j = jsonDecode(r.body) as Map<String, Object?>;
    final content = (j['content'] as List? ?? const []).cast<Map<String, Object?>>();
    final usage = j['usage'] as Map? ?? const {};
    final stop = j['stop_reason'];
    if (stop == 'refusal') {
      return ProviderTurn(text: 'The provider declined this request.', toolCalls: const [], usage: TokenUsage(usage['input_tokens'] as int? ?? 0, usage['output_tokens'] as int? ?? 0), refused: true);
    }
    final text = content.where((b) => b['type'] == 'text').map((b) => b['text']).join('\n').trim();
    final calls = [
      for (final b in content.where((b) => b['type'] == 'tool_use'))
        ToolCall(id: b['id'] as String, name: b['name'] as String, args: Map<String, Object?>.from((b['input'] as Map?) ?? const {})),
    ];
    return ProviderTurn(
      text: stop == 'max_tokens' && calls.isEmpty ? '$text\n(Reply was cut short.)' : text,
      toolCalls: calls,
      usage: TokenUsage(usage['input_tokens'] as int? ?? 0, usage['output_tokens'] as int? ?? 0),
      raw: content,
    );
  }
}

// =============================================================== OpenAI

/// OpenAI via the Responses API with the user's own API key. Implemented
/// against the documented request/response shape; not live-verified in
/// this build environment (no key / no network access to the API).
class OpenAIProvider implements BrainProvider {
  OpenAIProvider(this.creds, {http.Client? client, this.model = 'gpt-5-mini'}) : _c = client ?? http.Client();
  final CredentialStore creds;
  final http.Client _c;
  String model;

  static const keyName = 'openai.apiKey';

  @override
  String get id => 'openai';
  @override
  String get name => 'OpenAI (your API key)';

  @override
  Future<ProviderStatus> status() async {
    if (kIsWeb) {
      return const ProviderStatus(ProviderAvailability.unavailable, 'Not available in the browser',
          detail: ['API keys cannot be stored safely in a web page. Use the desktop or mobile app, or the app backend.']);
    }
    final k = await creds.read(keyName);
    if (k == null || k.isEmpty) {
      return const ProviderStatus(ProviderAvailability.needsSetup, 'No API key', detail: [
        'Create an API key at platform.openai.com. Usage is billed to that OpenAI API account.',
        'A ChatGPT subscription is separate and is not used by an API key.',
      ]);
    }
    return ProviderStatus(ProviderAvailability.ready, 'Key saved securely · model $model');
  }

  @override
  Future<ProviderTurn> turn(List<BrainMessage> history, List<ToolSpec> tools, String system, {CancelToken? cancel}) async {
    final key = await creds.read(keyName);
    if (key == null) throw ProviderError('No OpenAI API key saved', kind: 'auth');
    final input = <Object?>[];
    for (final m in history) {
      switch (m.role) {
        case 'user':
          input.add({'role': 'user', 'content': m.text});
        case 'assistant':
          if (m.raw is List) {
            input.addAll(m.raw as List);
          } else {
            input.add({'role': 'assistant', 'content': m.text});
          }
        case 'tool':
          for (final r in m.toolResults) {
            input.add({'type': 'function_call_output', 'call_id': r.callId, 'output': r.content});
          }
      }
    }
    final body = {
      'model': model,
      'instructions': system,
      'input': input,
      'store': false,
      'include': ['reasoning.encrypted_content'],
      'tools': [
        for (final t in tools) {'type': 'function', 'name': t.name, 'description': t.description, 'parameters': t.schema},
      ],
    };
    final r = await _post(_c, Uri.parse('https://api.openai.com/v1/responses'),
        {'authorization': 'Bearer $key', 'content-type': 'application/json'}, body, cancel);
    if (r.statusCode != 200) throw _httpError(r, 'OpenAI');
    final j = jsonDecode(r.body) as Map<String, Object?>;
    final output = (j['output'] as List? ?? const []).cast<Map<String, Object?>>();
    final text = StringBuffer();
    final calls = <ToolCall>[];
    for (final item in output) {
      if (item['type'] == 'message') {
        for (final c in (item['content'] as List? ?? const []).cast<Map>()) {
          if (c['type'] == 'output_text') text.write(c['text']);
          if (c['type'] == 'refusal') text.write(c['refusal']);
        }
      } else if (item['type'] == 'function_call') {
        Map<String, Object?> args;
        try {
          args = Map<String, Object?>.from(jsonDecode(item['arguments'] as String? ?? '{}') as Map);
        } catch (_) {
          args = {'__invalid_json__': true};
        }
        calls.add(ToolCall(id: item['call_id'] as String, name: item['name'] as String, args: args));
      }
    }
    final u = j['usage'] as Map? ?? const {};
    return ProviderTurn(text: text.toString().trim(), toolCalls: calls, usage: TokenUsage(u['input_tokens'] as int? ?? 0, u['output_tokens'] as int? ?? 0), raw: output);
  }
}

// =============================================================== Ollama

/// Local or self-hosted model via an Ollama-compatible endpoint
/// (`/api/chat` with tools). Nothing leaves your network.
class OllamaProvider implements BrainProvider {
  OllamaProvider({http.Client? client, this.baseUrl = 'http://localhost:11434', this.model = 'llama3.2'}) : _c = client ?? http.Client();
  final http.Client _c;
  String baseUrl;
  String model;

  @override
  String get id => 'ollama';
  @override
  String get name => 'Local / self-hosted (Ollama)';

  @override
  Future<ProviderStatus> status() async {
    try {
      final r = await _c.get(Uri.parse('$baseUrl/api/tags')).timeout(const Duration(seconds: 3));
      if (r.statusCode != 200) return ProviderStatus(ProviderAvailability.unavailable, 'Server answered ${r.statusCode}', detail: [baseUrl]);
      final models = ((jsonDecode(r.body) as Map)['models'] as List? ?? const []).map((m) => (m as Map)['name']).whereType<String>().toList();
      if (models.isEmpty) {
        return ProviderStatus(ProviderAvailability.needsSetup, 'Connected, no models installed', detail: ['Run: ollama pull $model', baseUrl]);
      }
      if (!models.any((m) => m == model || m.startsWith('$model:'))) {
        return ProviderStatus(ProviderAvailability.needsSetup, 'Model "$model" not installed', detail: ['Installed: ${models.join(', ')}', 'Choose one of them or run: ollama pull $model']);
      }
      return ProviderStatus(ProviderAvailability.ready, 'Connected to $baseUrl · $model');
    } catch (e) {
      return ProviderStatus(ProviderAvailability.unavailable, 'Not reachable', detail: [
        'Could not reach $baseUrl.',
        'Install Ollama on this computer or a home server, run a tool-capable model, and enter its address. A desktop or home server can serve paired phones over your private network.',
      ]);
    }
  }

  @override
  Future<ProviderTurn> turn(List<BrainMessage> history, List<ToolSpec> tools, String system, {CancelToken? cancel}) async {
    final messages = <Map<String, Object?>>[
      {'role': 'system', 'content': system},
    ];
    for (final m in history) {
      switch (m.role) {
        case 'user':
          messages.add({'role': 'user', 'content': m.text});
        case 'assistant':
          messages.add({
            'role': 'assistant',
            'content': m.text,
            if (m.toolCalls.isNotEmpty)
              'tool_calls': [
                for (final c in m.toolCalls) {'function': {'name': c.name, 'arguments': c.args}},
              ],
          });
        case 'tool':
          for (final r in m.toolResults) {
            messages.add({'role': 'tool', 'content': r.content, 'tool_name': r.name});
          }
      }
    }
    final r = await _post(_c, Uri.parse('$baseUrl/api/chat'), {'content-type': 'application/json'}, {
      'model': model,
      'messages': messages,
      'stream': false,
      'tools': [
        for (final t in tools) {'type': 'function', 'function': {'name': t.name, 'description': t.description, 'parameters': t.schema}},
      ],
    }, cancel, timeout: const Duration(minutes: 3));
    if (r.statusCode != 200) throw _httpError(r, 'Ollama');
    final j = jsonDecode(r.body) as Map<String, Object?>;
    final msg = j['message'] as Map? ?? const {};
    var n = 0;
    final calls = [
      for (final c in (msg['tool_calls'] as List? ?? const []).cast<Map>())
        ToolCall(
          id: 'ollama_${n++}',
          name: '${(c['function'] as Map)['name']}',
          args: () {
            final a = (c['function'] as Map)['arguments'];
            if (a is Map) return Map<String, Object?>.from(a);
            try {
              return Map<String, Object?>.from(jsonDecode('$a') as Map);
            } catch (_) {
              return <String, Object?>{'__invalid_json__': true};
            }
          }(),
        ),
    ];
    return ProviderTurn(
      text: '${msg['content'] ?? ''}'.trim(),
      toolCalls: calls,
      usage: TokenUsage(j['prompt_eval_count'] as int? ?? 0, j['eval_count'] as int? ?? 0),
    );
  }
}
