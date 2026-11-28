import 'dart:async';

import 'tools.dart';

/// Provider-neutral conversation item.
class BrainMessage {
  BrainMessage.user(this.text)
      : role = 'user',
        toolCalls = const [],
        toolResults = const [],
        raw = null;
  BrainMessage.assistant(this.text, {this.toolCalls = const [], this.raw})
      : role = 'assistant',
        toolResults = const [];
  BrainMessage.toolResults(this.toolResults)
      : role = 'tool',
        text = '',
        toolCalls = const [],
        raw = null;

  final String role; // user | assistant | tool
  final String text;
  final List<ToolCall> toolCalls;
  final List<ToolResult> toolResults;

  /// Provider-native assistant payload, replayed unchanged (e.g. Claude
  /// content blocks including thinking blocks, OpenAI output items).
  final Object? raw;
}

class ToolResult {
  ToolResult(this.callId, this.name, this.content, {this.isError = false});
  final String callId;
  final String name;
  final String content; // JSON text
  final bool isError;
}

class TokenUsage {
  const TokenUsage(this.input, this.output);
  final int input;
  final int output;
}

class ProviderTurn {
  ProviderTurn({required this.text, required this.toolCalls, required this.usage, this.raw, this.refused = false});
  final String text;
  final List<ToolCall> toolCalls;
  final TokenUsage usage;
  final Object? raw;
  final bool refused;
}

enum ProviderAvailability { ready, needsSetup, unavailable }

class ProviderStatus {
  const ProviderStatus(this.availability, this.summary, {this.detail = const []});
  final ProviderAvailability availability;
  final String summary;

  /// Exact setup steps or the reason it is unavailable — shown verbatim.
  final List<String> detail;
  bool get ready => availability == ProviderAvailability.ready;
}

class BrainCancelled implements Exception {
  @override
  String toString() => 'Cancelled';
}

class ProviderError implements Exception {
  /// The message is redacted on construction so no code path can show a key.
  ProviderError(String message, {this.retryAfter, this.kind = 'error'}) : message = redactSecrets(message);
  final String message;
  final Duration? retryAfter;

  /// auth | rate_limit | overloaded | network | refusal | budget | error
  final String kind;
  @override
  String toString() => redactSecrets(message);
}

class CancelToken {
  bool _cancelled = false;
  final _c = Completer<void>();
  bool get cancelled => _cancelled;
  Future<void> get whenCancelled => _c.future;
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _c.complete();
  }
}

abstract class BrainProvider {
  String get id;
  String get name;

  /// Calls nothing remote unless needed; never reports "ready" without a
  /// real credential or reachable endpoint.
  Future<ProviderStatus> status();

  Future<ProviderTurn> turn(List<BrainMessage> history, List<ToolSpec> tools, String system, {CancelToken? cancel});
}
