/// The only actions an AI provider may request. Everything is validated
/// against the real library before execution; nothing here can delete
/// files, overwrite metadata, spend money or run commands.
library;

enum ToolRisk { read, direct, confirm }

class ToolSpec {
  const ToolSpec(this.name, this.description, this.schema, this.risk);
  final String name;
  final String description;
  final Map<String, Object?> schema; // JSON Schema (object)
  final ToolRisk risk;
}

Map<String, Object?> _obj(Map<String, Object?> props, List<String> required) =>
    {'type': 'object', 'properties': props, 'required': required, 'additionalProperties': false};
const _ids = {'type': 'array', 'items': {'type': 'string'}, 'maxItems': 500};

const mixKinds = ['onRepeat', 'morning', 'evening', 'forgotten', 'discoveries', 'mood', 'balanced'];

final List<ToolSpec> brainTools = [
  ToolSpec('search_library', 'Search the user\'s local library. Returns stable track ids with title/artist/album/genre/duration. Use this to find real track ids before any other action.',
      _obj({'query': {'type': 'string', 'maxLength': 200}, 'limit': {'type': 'integer', 'minimum': 1, 'maximum': 100}}, ['query']), ToolRisk.read),
  ToolSpec('build_mix', 'Build a candidate list from listening history with explanations. kinds: onRepeat, morning, evening, forgotten (not heard for a while), discoveries, mood, balanced. Optional minutes (target length), mood, min_days_since_played.',
      _obj({
        'kind': {'type': 'string', 'enum': mixKinds},
        'minutes': {'type': 'integer', 'minimum': 5, 'maximum': 600},
        'mood': {'type': 'string', 'maxLength': 40},
        'min_days_since_played': {'type': 'integer', 'minimum': 0, 'maximum': 3650},
      }, ['kind']), ToolRisk.read),
  ToolSpec('get_listening_summary', 'Aggregate listening statistics (counts only, no raw history).', _obj({}, []), ToolRisk.read),
  ToolSpec('list_playlists', 'List playlist ids and names.', _obj({}, []), ToolRisk.read),
  ToolSpec('check_offline', 'For a playlist, report which tracks are playable offline on this device and which are not.',
      _obj({'playlist_id': {'type': 'string', 'maxLength': 64}}, ['playlist_id']), ToolRisk.read),
  ToolSpec('find_duplicate_albums', 'Find albums that look like duplicates (same name with case/punctuation/edition differences). Returns suggestions only.', _obj({}, []), ToolRisk.read),
  ToolSpec('list_devices', 'List paired devices and whether they are online and can play.', _obj({}, []), ToolRisk.read),
  ToolSpec('play_tracks', 'Play these library track ids now (replaces the queue).',
      _obj({'track_ids': _ids, 'shuffle': {'type': 'boolean'}}, ['track_ids']), ToolRisk.direct),
  ToolSpec('queue_tracks', 'Add track ids to Up Next, either next or at the end.',
      _obj({'track_ids': _ids, 'position': {'type': 'string', 'enum': ['next', 'end']}}, ['track_ids', 'position']), ToolRisk.direct),
  ToolSpec('set_sleep_timer', 'Pause playback after N minutes (0 cancels).',
      _obj({'minutes': {'type': 'integer', 'minimum': 0, 'maximum': 600}}, ['minutes']), ToolRisk.direct),
  ToolSpec('continue_on_device', 'Hand off current playback (queue, position, shuffle/repeat) to a paired device id.',
      _obj({'device_id': {'type': 'string', 'maxLength': 80}}, ['device_id']), ToolRisk.direct),
  ToolSpec('create_playlist', 'Create a new playlist from track ids. The user must confirm a preview first.',
      _obj({'name': {'type': 'string', 'minLength': 1, 'maxLength': 120}, 'description': {'type': 'string', 'maxLength': 500}, 'track_ids': _ids}, ['name', 'track_ids']),
      ToolRisk.confirm),
  ToolSpec('add_to_playlist', 'Add track ids to an existing playlist. The user must confirm a preview first.',
      _obj({'playlist_id': {'type': 'string', 'maxLength': 64}, 'track_ids': _ids}, ['playlist_id', 'track_ids']), ToolRisk.confirm),
];

ToolSpec? toolByName(String name) {
  for (final t in brainTools) {
    if (t.name == name) return t;
  }
  return null;
}

class ToolCall {
  ToolCall({required this.id, required this.name, required this.args});
  final String id;
  final String name;
  final Map<String, Object?> args;
}

class ValidationError implements Exception {
  ValidationError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Structural JSON-schema check for our (small, closed) schemas, plus
/// semantic checks against the library: every track id must exist.
class ToolValidator {
  ToolValidator({required this.trackExists, required this.playlistExists, required this.deviceExists});

  final bool Function(String id) trackExists;
  final bool Function(String id) playlistExists;
  final bool Function(String id) deviceExists;

  ToolSpec validate(ToolCall c) {
    final spec = toolByName(c.name);
    if (spec == null) throw ValidationError('Unknown tool "${c.name}". Allowed: ${brainTools.map((t) => t.name).join(', ')}');
    _check(spec.schema, c.args, c.name);
    final ids = c.args['track_ids'];
    if (ids is List) {
      final bad = ids.where((x) => !trackExists(x as String)).toList();
      if (bad.isNotEmpty) {
        throw ValidationError('These track ids are not in the library: ${bad.take(5).join(', ')}${bad.length > 5 ? ' …' : ''}. Use search_library to get real ids.');
      }
      if (ids.isEmpty && c.name != 'set_sleep_timer') throw ValidationError('track_ids is empty');
    }
    final pid = c.args['playlist_id'];
    if (pid is String && !playlistExists(pid)) throw ValidationError('Unknown playlist_id "$pid". Use list_playlists.');
    final did = c.args['device_id'];
    if (did is String && !deviceExists(did)) throw ValidationError('Unknown or unpaired device "$did". Use list_devices.');
    return spec;
  }

  void _check(Map<String, Object?> schema, Object? v, String path) {
    switch (schema['type']) {
      case 'object':
        if (v is! Map) throw ValidationError('$path must be an object');
        final props = (schema['properties'] as Map).cast<String, Object?>();
        for (final r in (schema['required'] as List? ?? const [])) {
          if (!v.containsKey(r)) throw ValidationError('$path.$r is required');
        }
        for (final k in v.keys) {
          if (!props.containsKey(k)) throw ValidationError('$path.$k is not allowed');
          _check((props[k] as Map).cast<String, Object?>(), v[k], '$path.$k');
        }
      case 'array':
        if (v is! List) throw ValidationError('$path must be an array');
        final max = schema['maxItems'] as int?;
        if (max != null && v.length > max) throw ValidationError('$path has too many items (max $max)');
        final items = (schema['items'] as Map).cast<String, Object?>();
        for (var i = 0; i < v.length; i++) {
          _check(items, v[i], '$path[$i]');
        }
      case 'string':
        if (v is! String) throw ValidationError('$path must be a string');
        final maxL = schema['maxLength'] as int?, minL = schema['minLength'] as int?;
        if (maxL != null && v.length > maxL) throw ValidationError('$path too long');
        if (minL != null && v.trim().length < minL) throw ValidationError('$path too short');
        final en = schema['enum'] as List?;
        if (en != null && !en.contains(v)) throw ValidationError('$path must be one of ${en.join(', ')}');
      case 'integer':
        if (v is! int) throw ValidationError('$path must be an integer');
        final mn = schema['minimum'] as int?, mx = schema['maximum'] as int?;
        if ((mn != null && v < mn) || (mx != null && v > mx)) throw ValidationError('$path out of range');
      case 'boolean':
        if (v is! bool) throw ValidationError('$path must be true or false');
    }
  }
}

/// Library metadata is untrusted (it comes from file tags). Strip control
/// characters and cap length before it ever reaches a model, and always
/// send it as JSON data, never as instructions.
String sanitizeTag(String s, {int max = 120}) {
  final clean = s.replaceAll(RegExp(r'[\u0000-\u001F\u007F  ]'), ' ').trim();
  return clean.length > max ? '${clean.substring(0, max)}…' : clean;
}

/// Removes anything that looks like a credential from text that may be
/// logged or shown (error messages from providers, debug output).
String redactSecrets(String s) => s
    .replaceAll(RegExp(r'sk-ant-[A-Za-z0-9_\-]{8,}'), 'sk-ant-***')
    .replaceAll(RegExp(r'sk-[A-Za-z0-9_\-]{12,}'), 'sk-***')
    .replaceAllMapped(RegExp(r'(Bearer\s+)[A-Za-z0-9._\-]{12,}'), (m) => '${m[1]}***')
    .replaceAllMapped(RegExp(r'("?(?:api[_-]?key|x-api-key|authorization)"?\s*[:=]\s*"?)[^",\s}]{6,}', caseSensitive: false),
        (m) => '${m[1]}***');
