import 'dart:convert';

import 'provider.dart';
import 'tools.dart';

/// Offline assistant: understands common music requests with plain rules
/// and emits the same validated tool calls a cloud model would. No account,
/// no network, no model.
class LocalBrain implements BrainProvider {
  @override
  String get id => 'local';
  @override
  String get name => 'Built-in (offline)';

  @override
  Future<ProviderStatus> status() async => const ProviderStatus(ProviderAvailability.ready, 'Always available · works offline',
      detail: ['Understands requests like "make a calm 45-minute playlist", "play something I loved but haven\'t heard in six months", "which songs in this playlist aren\'t available offline", "find duplicate albums", "sleep in 30 minutes", "continue on my tablet".']);

  int _n = 0;
  ToolCall _call(String name, Map<String, Object?> args) => ToolCall(id: 'local_${_n++}', name: name, args: args);

  static int? _minutes(String s) {
    final m = RegExp(r'(\d{1,3})\s*-?\s*(?:min|minute)').firstMatch(s);
    if (m != null) return int.parse(m.group(1)!);
    final h = RegExp(r'(\d{1,2}|an?|one|two)\s*-?\s*hours?').firstMatch(s);
    if (h != null) {
      final w = h.group(1)!;
      final n = int.tryParse(w) ?? (w == 'two' ? 2 : 1);
      return n * 60;
    }
    return null;
  }

  static int? _days(String s) {
    final m = RegExp(r'(\d{1,3}|a|one|two|three|six|twelve)\s+(day|week|month|year)s?').firstMatch(s);
    if (m == null) return null;
    const words = {'a': 1, 'one': 1, 'two': 2, 'three': 3, 'six': 6, 'twelve': 12};
    final n = int.tryParse(m.group(1)!) ?? words[m.group(1)!] ?? 1;
    return n * switch (m.group(2)!) { 'day' => 1, 'week' => 7, 'month' => 30, _ => 365 };
  }

  @override
  Future<ProviderTurn> turn(List<BrainMessage> history, List<ToolSpec> tools, String system, {CancelToken? cancel}) async {
    final lastUser = history.lastWhere((m) => m.role == 'user', orElse: () => BrainMessage.user(''));
    final s = lastUser.text.toLowerCase();
    final afterUser = history.sublist(history.lastIndexOf(lastUser) + 1);
    final results = [for (final m in afterUser.where((m) => m.role == 'tool')) ...m.toolResults];
    const zero = TokenUsage(0, 0);

    // Second step: we have tool results → act on them or summarise.
    if (results.isNotEmpty) {
      final last = results.last;
      if (last.isError) return ProviderTurn(text: 'I couldn\'t do that: ${last.content}', toolCalls: const [], usage: zero);
      final data = jsonDecode(last.content);
      if (last.name == 'build_mix' && data is Map) {
        final ids = (data['track_ids'] as List? ?? const []).whereType<String>().toList();
        final note = data['note'] as String?;
        if (ids.isEmpty) {
          return ProviderTurn(text: note ?? 'I couldn\'t find songs for that yet.', toolCalls: const [], usage: zero);
        }
        final wantsPlaylist = s.contains('playlist');
        final minutes = _minutes(s);
        final name = _title(s, minutes);
        return ProviderTurn(
          text: note ?? '',
          toolCalls: [
            wantsPlaylist ? _call('create_playlist', {'name': name, 'track_ids': ids}) : _call('play_tracks', {'track_ids': ids}),
          ],
          usage: zero,
        );
      }
      if (last.name == 'list_devices' && data is Map) {
        final devices = (data['devices'] as List? ?? const []).cast<Map>();
        final want = RegExp(r'on (?:my )?(\w+)').firstMatch(s)?.group(1);
        final match = devices.where((d) => d['online'] == true && (want == null || '${d['name']} ${d['type']}'.toLowerCase().contains(want))).toList();
        if (match.isEmpty) {
          return ProviderTurn(text: devices.isEmpty ? 'No paired devices yet. Pair one in Settings › My Devices.' : 'I couldn\'t find an online device matching "${want ?? ''}".', toolCalls: const [], usage: zero);
        }
        return ProviderTurn(text: '', toolCalls: [_call('continue_on_device', {'device_id': match.first['id']})], usage: zero);
      }
      if (last.name == 'list_playlists' && data is Map) {
        final lists = (data['playlists'] as List? ?? const []).cast<Map>();
        final named = lists.where((p) => s.contains('${p['name']}'.toLowerCase())).toList();
        final pick = named.isNotEmpty ? named.first : (lists.isNotEmpty ? lists.first : null);
        if (pick == null) return ProviderTurn(text: 'You have no playlists yet.', toolCalls: const [], usage: zero);
        return ProviderTurn(text: '', toolCalls: [_call('check_offline', {'playlist_id': pick['id']})], usage: zero);
      }
      if (last.name == 'search_library' && data is Map && RegExp(r'^(?:play|put on|queue)').hasMatch(s.trim())) {
        final ids = [for (final t in (data['tracks'] as List? ?? const []).cast<Map>()) t['id'] as String];
        if (ids.isEmpty) return ProviderTurn(text: 'No matching songs in your library.', toolCalls: const [], usage: zero);
        return ProviderTurn(
            text: '',
            toolCalls: [s.trim().startsWith('queue') ? _call('queue_tracks', {'track_ids': ids, 'position': 'next'}) : _call('play_tracks', {'track_ids': ids})],
            usage: zero);
      }
      return ProviderTurn(text: _summarise(last.name, data), toolCalls: const [], usage: zero);
    }

    // First step: interpret the request.
    if (RegExp(r'sleep|stop (?:playing|music) (?:in|after)').hasMatch(s)) {
      return ProviderTurn(text: '', toolCalls: [_call('set_sleep_timer', {'minutes': _minutes(s) ?? 30})], usage: zero);
    }
    if (RegExp(r'continue|hand ?off|move (?:this|playback|music)|play (?:it )?on (?:my )?').hasMatch(s) && RegExp(r'tablet|phone|ipad|laptop|desktop|computer|device|tv|speaker|on my').hasMatch(s)) {
      return ProviderTurn(text: '', toolCalls: [_call('list_devices', {})], usage: zero);
    }
    if (s.contains('offline') || s.contains('unavailable') || s.contains('download')) {
      return ProviderTurn(text: '', toolCalls: [_call('list_playlists', {})], usage: zero);
    }
    if (s.contains('duplicate')) {
      return ProviderTurn(text: '', toolCalls: [_call('find_duplicate_albums', {})], usage: zero);
    }
    if (RegExp(r"haven'?t heard|not heard|forgot|loved but|long time|while since|rediscover").hasMatch(s)) {
      return ProviderTurn(text: '', toolCalls: [_call('build_mix', {'kind': 'forgotten', 'min_days_since_played': ?_days(s), 'minutes': ?_minutes(s)})], usage: zero);
    }
    if (s.contains('workout') || s.contains('gym') || s.contains('run')) {
      return ProviderTurn(
          text: 'I can\'t measure song energy without audio analysis, so I\'m using songs you tagged "Workout" (or your most-played songs if there are none), not a verified energy ramp.',
          toolCalls: [_call('build_mix', {'kind': 'mood', 'mood': 'Workout', 'minutes': ?_minutes(s)})],
          usage: zero);
    }
    for (final mood in const ['calm', 'focus', 'party', 'sleep', 'happy', 'sad', 'commute']) {
      if (s.contains(mood)) {
        final cap = mood[0].toUpperCase() + mood.substring(1);
        return ProviderTurn(
            text: mood == 'calm' ? 'Using songs you tagged "Calm" and your evening listening. RetroWheel doesn\'t analyse tempo or energy, so "calm" means what you tagged.' : '',
            toolCalls: [_call('build_mix', {'kind': 'mood', 'mood': cap, 'minutes': ?_minutes(s)})],
            usage: zero);
      }
    }
    if (s.contains('morning')) return ProviderTurn(text: '', toolCalls: [_call('build_mix', {'kind': 'morning', 'minutes': ?_minutes(s)})], usage: zero);
    if (s.contains('evening') || s.contains('wind down') || s.contains('night')) {
      return ProviderTurn(text: '', toolCalls: [_call('build_mix', {'kind': 'evening', 'minutes': ?_minutes(s)})], usage: zero);
    }
    if (s.contains('on repeat') || s.contains('most played') || s.contains('favourite') || s.contains('favorite')) {
      return ProviderTurn(text: '', toolCalls: [_call('build_mix', {'kind': 'onRepeat', 'minutes': ?_minutes(s)})], usage: zero);
    }
    if (s.contains('new') || s.contains('discover')) return ProviderTurn(text: '', toolCalls: [_call('build_mix', {'kind': 'discoveries'})], usage: zero);
    final play = RegExp(r'^(?:play|put on|queue)\s+(.+)$').firstMatch(s.trim());
    if (play != null) {
      return ProviderTurn(text: '', toolCalls: [_call('search_library', {'query': play.group(1)!, 'limit': 50})], usage: zero);
    }
    if (s.contains('playlist') || s.contains('mix') || _minutes(s) != null) {
      return ProviderTurn(text: '', toolCalls: [_call('build_mix', {'kind': 'balanced', 'minutes': ?_minutes(s)})], usage: zero);
    }
    if (s.contains('stats') || s.contains('how much') || s.contains('summary')) {
      return ProviderTurn(text: '', toolCalls: [_call('get_listening_summary', {})], usage: zero);
    }
    return ProviderTurn(
        text: 'I can build mixes and playlists, bring back forgotten favourites, check offline availability, find duplicate albums, set a sleep timer or continue on another device. Try "make a calm 45-minute playlist".',
        toolCalls: const [],
        usage: zero);
  }

  static String _title(String s, int? minutes) {
    final mood = const ['calm', 'focus', 'workout', 'party', 'sleep', 'morning', 'evening'].where(s.contains).firstOrNull;
    final base = mood == null ? 'My Mix' : '${mood[0].toUpperCase()}${mood.substring(1)} Mix';
    return minutes == null ? base : '$base · $minutes min';
  }

  static String _summarise(String tool, Object? data) {
    if (data is! Map) return 'Done.';
    switch (tool) {
      case 'search_library':
        final n = (data['tracks'] as List? ?? const []).length;
        return n == 0 ? 'No matching songs in your library.' : 'Found $n songs.';
      case 'check_offline':
        final off = (data['unavailable'] as List? ?? const []);
        final total = data['total'] ?? 0;
        if (off.isEmpty) return 'All $total songs in "${data['name']}" can play offline on this device.';
        return '${off.length} of $total songs in "${data['name']}" are not available offline here: ${off.take(8).map((t) => t is Map ? t['title'] : t).join(', ')}${off.length > 8 ? '…' : ''}.';
      case 'find_duplicate_albums':
        final g = (data['groups'] as List? ?? const []).cast<Map>();
        if (g.isEmpty) return 'No likely duplicate albums found.';
        return 'Possible duplicates (suggestions only — nothing was changed):\n${g.take(10).map((x) => '• ${(x['names'] as List).join(' / ')} → keep "${x['suggested']}"').join('\n')}';
      case 'get_listening_summary':
        return 'Counted plays: ${data['qualifying_plays']} across ${data['tracks_played']} songs. Most active: ${data['top_time']}.';
      default:
        return data['message'] as String? ?? 'Done.';
    }
  }
}
