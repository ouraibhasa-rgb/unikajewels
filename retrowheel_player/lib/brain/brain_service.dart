import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'credentials.dart';
import 'executor.dart';
import 'local_brain.dart';
import 'provider.dart';
import 'tools.dart';

class BrainReply {
  BrainReply({required this.text, this.proposal, this.actions = const [], this.error});
  final String text;
  final Proposal? proposal;
  final List<String> actions; // what was executed, for the transcript
  final String? error;
}

class ChatLine {
  ChatLine(this.who, this.text);
  final String who; // you | brain | action | error
  final String text;
  Map<String, String> toJson() => {'w': who, 't': text};
}

/// Music Brain: the built-in, offline assistant. It understands common
/// music requests with local rules and acts only through validated tools.
/// No external AI provider, account, key or network is involved.
class BrainService extends ChangeNotifier {
  BrainService({
    required SharedPreferences prefs,
    required this.executor,
    CredentialStore? credentials,
    BrainProvider? provider,
  })  : _prefs = prefs,
        provider = provider ?? LocalBrain() {
    _loadHistory();
    _removeLegacyAiData(credentials);
  }

  final SharedPreferences _prefs;
  final ToolExecutor executor;

  /// Always the local engine in the app; tests may inject a scripted one.
  final BrainProvider provider;

  /// One-time cleanup after external AI was removed (v1.2): deletes any
  /// previously saved provider keys and settings. Device-linking keys are
  /// left untouched.
  Future<void> _removeLegacyAiData(CredentialStore? credentials) async {
    if (_prefs.getBool('brain.legacyAiRemoved') == true) return;
    for (final k in _prefs.getKeys().where((k) =>
        k == 'brain.provider' || k == 'brain.notes' || k == 'brain.shareNotes' || k.startsWith('brain.model.') ||
        k.startsWith('brain.ollama.') || k.startsWith('brain.use.') || k.startsWith('brain.limit.')).toList()) {
      await _prefs.remove(k);
    }
    try {
      await credentials?.delete('anthropic.apiKey');
      await credentials?.delete('openai.apiKey');
    } catch (_) {
      // Secure storage unavailable (e.g. web): nothing was stored there.
    }
    await _prefs.setBool('brain.legacyAiRemoved', true);
  }

  final List<ChatLine> transcript = [];
  final List<BrainMessage> _conversation = [];
  Proposal? pending;
  CancelToken? _inFlight;
  bool get busy => _inFlight != null;

  void _loadHistory() {
    try {
      for (final m in (jsonDecode(_prefs.getString('brain.history.v1') ?? '[]') as List).cast<Map>()) {
        transcript.add(ChatLine('${m['w']}', '${m['t']}'));
      }
    } catch (_) {}
  }

  void _saveHistory() {
    final keep = transcript.length > 200 ? transcript.sublist(transcript.length - 200) : transcript;
    _prefs.setString('brain.history.v1', jsonEncode(keep.map((l) => l.toJson()).toList()));
  }

  void deleteHistory() {
    transcript.clear();
    _conversation.clear();
    pending = null;
    _prefs.remove('brain.history.v1');
    notifyListeners();
  }

  void cancel() => _inFlight?.cancel();

  /// The local engine reads only the conversation, not a prompt.
  static const _system = '';

  /// Sends a request. Failures (offline, auth, limits, provider outage) are
  /// reported in the reply; playback is never touched by an error path.
  Future<BrainReply> ask(String text, {CancelToken? cancel}) async {
    final token = cancel ?? CancelToken();
    _inFlight = token;
    pending = null;
    transcript.add(ChatLine('you', text));
    _conversation.add(BrainMessage.user(text));
    notifyListeners();
    final actions = <String>[];
    final p = provider;
    try {
      for (var step = 0; step < 6; step++) {
        if (token.cancelled) throw BrainCancelled();
        final turn = await p.turn(_conversation, brainTools, _system, cancel: token);
        _conversation.add(BrainMessage.assistant(turn.text, toolCalls: turn.toolCalls, raw: turn.raw));
        if (turn.refused || turn.toolCalls.isEmpty) {
          return _finish(turn.text.isEmpty ? (actions.isEmpty ? 'Done.' : actions.last) : turn.text, actions);
        }
        if (turn.text.isNotEmpty) transcript.add(ChatLine('brain', turn.text));
        final results = <ToolResult>[];
        Proposal? proposal;
        for (final c in turn.toolCalls) {
          try {
            final prop = executor.proposalFor(c);
            if (prop != null) {
              proposal ??= prop;
              results.add(ToolResult(c.id, c.name, jsonEncode({'status': 'awaiting_user_confirmation'})));
              continue;
            }
            final out = await executor.run(c);
            final msg = (jsonDecode(out) as Map)['message'];
            if (msg is String) {
              actions.add(msg);
              transcript.add(ChatLine('action', msg));
            }
            results.add(ToolResult(c.id, c.name, out));
          } on ValidationError catch (e) {
            results.add(ToolResult(c.id, c.name, jsonEncode({'error': e.message}), isError: true));
          }
        }
        _conversation.add(BrainMessage.toolResults(results));
        if (proposal != null) {
          pending = proposal;
          return _finish(proposal.title, actions, proposal: proposal);
        }
      }
      return _finish(actions.isEmpty ? 'I stopped after several steps without finishing.' : actions.join(' '), actions);
    } on BrainCancelled {
      return _finish('Cancelled.', actions, error: 'cancelled');
    } on ProviderError catch (e) {
      return _finish('Music Brain error: ${e.message}. Music keeps playing.', actions, error: e.kind);
    } catch (e) {
      return _finish('Music Brain hit a problem (${redactSecrets('$e')}). Music keeps playing.', actions, error: 'internal');
    } finally {
      if (identical(_inFlight, token)) _inFlight = null;
    }
  }

  BrainReply _finish(String text, List<String> actions, {Proposal? proposal, String? error}) {
    transcript.add(ChatLine(error == null ? 'brain' : 'error', text));
    if (proposal != null) {
      for (final l in proposal.preview.take(12)) {
        transcript.add(ChatLine('brain', '  • $l'));
      }
    }
    _saveHistory();
    notifyListeners();
    return BrainReply(text: text, proposal: proposal, actions: actions, error: error);
  }

  /// Applies or discards the pending bulk change.
  Future<String> resolvePending(bool approve) async {
    final p = pending;
    pending = null;
    if (p == null) return 'Nothing to confirm';
    if (!approve) {
      transcript.add(ChatLine('brain', 'Discarded — nothing was changed.'));
      _saveHistory();
      notifyListeners();
      return 'Discarded';
    }
    try {
      final out = await executor.run(p.call, confirmed: true);
      final msg = (jsonDecode(out) as Map)['message'] as String? ?? 'Done';
      transcript.add(ChatLine('action', msg));
      _saveHistory();
      notifyListeners();
      return msg;
    } on ValidationError catch (e) {
      return 'Could not apply: ${e.message}';
    }
  }
}
