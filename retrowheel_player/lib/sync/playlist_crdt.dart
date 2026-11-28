import 'dart:math';

import 'hlc.dart';

/// Operation-based, convergent playlist model.
///
/// * Every change is an [PlaylistOp] with a unique [PlaylistOp.id]; applying
///   the same op twice is a no-op (idempotent), and applying a set of ops in
///   any order yields the same playlist (convergent).
/// * Scalar fields (name, description, cover, deleted) are last-writer-wins
///   by HLC timestamp.
/// * Entries have their own ids, so the same track can appear twice
///   intentionally. Position is a fractional key (LWW per entry); removal is
///   a tombstone that beats concurrent moves.
/// * Track references are *stable track ids*, never file paths.
class PlaylistOp {
  PlaylistOp({
    required this.id,
    required this.playlistId,
    required this.type,
    required this.ts,
    this.data = const {},
  });

  final String id;
  final String playlistId;
  final String type; // create | set | add | move | remove | delete
  final String ts; // encoded Hlc
  final Map<String, Object?> data;

  Map<String, Object?> toJson() => {'id': id, 'p': playlistId, 't': type, 'ts': ts, 'd': data};

  static PlaylistOp? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'], p = raw['p'], t = raw['t'], ts = raw['ts'], d = raw['d'];
    if (id is! String || p is! String || t is! String || ts is! String) return null;
    if (!const {'create', 'set', 'add', 'move', 'remove', 'delete'}.contains(t)) return null;
    try {
      Hlc.parse(ts);
    } catch (_) {
      return null;
    }
    return PlaylistOp(id: id, playlistId: p, type: t, ts: ts, data: d is Map ? Map<String, Object?>.from(d) : const {});
  }
}

class PlaylistEntry {
  PlaylistEntry(this.entryId, this.trackId, this.pos, this.posTs, this.addedTs);
  final String entryId;
  String trackId; // empty = placeholder (a move/remove arrived before its add)
  String pos;
  String posTs;
  final String addedTs;
  bool removed = false;
}

enum PlaylistKind { manual, smart }

class PlaylistState {
  PlaylistState(this.id);
  final String id;
  final Map<String, (Object?, String)> fields = {}; // field -> (value, ts)
  final Map<String, PlaylistEntry> entries = {};
  String createdTs = '';

  T? _f<T>(String k) => fields[k]?.$1 as T?;
  String get name => _f<String>('name') ?? 'Untitled Playlist';
  String get description => _f<String>('description') ?? '';
  String? get cover => _f<String>('cover');
  bool get deleted => _f<bool>('deleted') ?? false;
  PlaylistKind get kind => _f<String>('kind') == 'smart' ? PlaylistKind.smart : PlaylistKind.manual;

  /// Smart playlist rule (JSON) — re-evaluated, never baked into entries.
  Map<String, Object?>? get rule => _f<Map<String, Object?>>('rule');

  List<PlaylistEntry> get ordered {
    final list = entries.values.where((e) => !e.removed && e.trackId.isNotEmpty).toList()
      ..sort((a, b) {
        final c = a.pos.compareTo(b.pos);
        return c != 0 ? c : a.entryId.compareTo(b.entryId);
      });
    return list;
  }

  List<String> get trackIds => [for (final e in ordered) e.trackId];
}

/// Fractional index keys over base-36 digits: always able to find a key
/// strictly between two others, so reordering never rewrites siblings.
class FracIndex {
  static const _digits = '0123456789abcdefghijklmnopqrstuvwxyz';

  static String between(String? a, String? b) {
    a ??= '';
    b ??= '';
    final sb = StringBuffer();
    var i = 0;
    while (true) {
      final da = i < a.length ? _digits.indexOf(a[i]) : 0;
      final db = (b.isEmpty || i >= b.length) ? 36 : _digits.indexOf(b[i]);
      if (db - da > 1) {
        sb.write(_digits[(da + db) ~/ 2]);
        return sb.toString();
      }
      sb.write(_digits[da]);
      i++;
      if (i > 64) {
        sb.write('i');
        return sb.toString();
      }
    }
  }
}

/// Holds every playlist's state plus the op log used for sync.
class PlaylistCrdt {
  PlaylistCrdt(this.node);

  final String node;
  Hlc _clock = Hlc.zero('x');
  final Map<String, PlaylistState> _lists = {};
  final Map<String, PlaylistOp> _log = {};
  final Random _rng = Random.secure();

  int Function() now = () => DateTime.now().millisecondsSinceEpoch;

  Iterable<PlaylistState> get visible => _lists.values.where((p) => !p.deleted);
  PlaylistState? operator [](String id) => _lists[id];
  Iterable<PlaylistOp> get log => _log.values;
  int get opCount => _log.length;

  String newId(String prefix) {
    final b = List<int>.generate(10, (_) => _rng.nextInt(256));
    return '$prefix${b.map((x) => x.toRadixString(16).padLeft(2, '0')).join()}';
  }

  String _tick() {
    if (_clock.node != node) _clock = Hlc(_clock.millis, _clock.counter, node);
    _clock = _clock.send(now());
    return _clock.encode();
  }

  PlaylistOp _local(String playlistId, String type, Map<String, Object?> data) {
    final op = PlaylistOp(id: newId('op_'), playlistId: playlistId, type: type, ts: _tick(), data: data);
    apply(op);
    return op;
  }

  /// Applies an op (local or remote). Returns false if already applied.
  bool apply(PlaylistOp op) {
    if (_log.containsKey(op.id)) return false;
    _log[op.id] = op;
    try {
      _clock = _clock.receive(Hlc.parse(op.ts), now());
      if (_clock.node != node) _clock = Hlc(_clock.millis, _clock.counter, node);
    } catch (_) {}
    final p = _lists.putIfAbsent(op.playlistId, () => PlaylistState(op.playlistId));
    void setField(String k, Object? v) {
      final cur = p.fields[k];
      if (cur == null || op.ts.compareTo(cur.$2) > 0) p.fields[k] = (v, op.ts);
    }

    switch (op.type) {
      case 'create':
        if (p.createdTs.isEmpty || op.ts.compareTo(p.createdTs) < 0) p.createdTs = op.ts;
        for (final e in op.data.entries) {
          setField(e.key, e.value);
        }
      case 'set':
        for (final e in op.data.entries) {
          if (const {'name', 'description', 'cover', 'kind', 'rule'}.contains(e.key)) setField(e.key, e.value);
        }
      case 'delete':
        setField('deleted', true);
      case 'add':
        final eid = op.data['entry'] as String?;
        final tid = op.data['track'] as String?;
        final pos = op.data['pos'] as String?;
        if (eid == null || tid == null || pos == null) break;
        final existing = p.entries[eid];
        if (existing == null) {
          p.entries[eid] = PlaylistEntry(eid, tid, pos, op.ts, op.ts);
        } else if (existing.trackId.isEmpty) {
          // Fill a placeholder; keep a newer position that arrived first.
          existing.trackId = tid;
          if (existing.pos.isEmpty || op.ts.compareTo(existing.posTs) > 0) {
            existing.pos = pos;
            existing.posTs = op.ts;
          }
        }
      case 'move':
        final eid = op.data['entry'] as String?;
        final pos = op.data['pos'] as String?;
        if (eid == null || pos == null) break;
        final e = p.entries[eid];
        if (e == null) {
          p.entries[eid] = PlaylistEntry(eid, '', pos, op.ts, op.ts); // placeholder
        } else if (op.ts.compareTo(e.posTs) > 0 || e.pos.isEmpty) {
          e.pos = pos;
          e.posTs = op.ts;
        }
      case 'remove':
        final e = p.entries[op.data['entry']];
        if (e != null) {
          e.removed = true; // tombstone wins over concurrent moves
        } else {
          // Remove arrived before its add: keep a tombstone entry.
          final eid = op.data['entry'] as String?;
          if (eid != null) p.entries[eid] = PlaylistEntry(eid, '', '', op.ts, op.ts)..removed = true;
        }
    }
    return true;
  }

  // ------------------------------------------------------------- local API
  String create(String name, {String description = '', String? cover, PlaylistKind kind = PlaylistKind.manual, Map<String, Object?>? rule}) {
    final id = newId('pl_');
    _local(id, 'create', {
      'name': name,
      'description': description,
      'cover': cover,
      'kind': kind.name,
      'rule': rule,
    });
    return id;
  }

  void update(String id, {String? name, String? description, String? cover}) {
    _local(id, 'set', {
      'name': ?name,
      'description': ?description,
      'cover': ?cover,
    });
  }

  void delete(String id) => _local(id, 'delete', const {});

  /// Appends tracks (or inserts after [afterEntry]). Returns new entry ids.
  List<String> add(String id, List<String> trackIds, {String? afterEntry}) {
    final p = _lists[id];
    if (p == null) return const [];
    final ordered = p.ordered;
    var idx = afterEntry == null ? ordered.length - 1 : ordered.indexWhere((e) => e.entryId == afterEntry);
    var prev = idx >= 0 ? ordered[idx].pos : null;
    final next = idx + 1 < ordered.length ? ordered[idx + 1].pos : null;
    final out = <String>[];
    for (final t in trackIds) {
      final pos = FracIndex.between(prev, next);
      final eid = newId('e_');
      _local(id, 'add', {'entry': eid, 'track': t, 'pos': pos});
      prev = pos;
      out.add(eid);
    }
    return out;
  }

  void remove(String id, String entryId) => _local(id, 'remove', {'entry': entryId});

  /// Moves entry to index [to] in the current visible order.
  void move(String id, String entryId, int to) {
    final p = _lists[id];
    if (p == null) return;
    final ordered = p.ordered.where((e) => e.entryId != entryId).toList();
    to = to.clamp(0, ordered.length);
    final before = to > 0 ? ordered[to - 1].pos : null;
    final after = to < ordered.length ? ordered[to].pos : null;
    _local(id, 'move', {'entry': entryId, 'pos': FracIndex.between(before, after)});
  }

  String duplicate(String id, {String? name}) {
    final p = _lists[id]!;
    final nid = create(name ?? '${p.name} Copy', description: p.description, cover: p.cover);
    add(nid, p.trackIds);
    return nid;
  }

  /// Ops this replica has that the peer (which has [known] op ids) lacks.
  List<PlaylistOp> missingFor(Set<String> known) => _log.values.where((o) => !known.contains(o.id)).toList()
    ..sort((a, b) => a.ts.compareTo(b.ts));
}
