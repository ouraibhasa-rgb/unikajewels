/// When a mix refreshes. Times are *local wall-clock* times and survive
/// time-zone and daylight-saving changes; the next run is recomputed from
/// the current offset rather than stored as a fixed UTC instant.
class RefreshSchedule {
  const RefreshSchedule.manual() : kind = 'manual', hour = 0, minute = 0, weekday = 1, intervalHours = 0;
  const RefreshSchedule.daily({this.hour = 6, this.minute = 0}) : kind = 'daily', weekday = 1, intervalHours = 0;
  const RefreshSchedule.weekly({this.weekday = 1, this.hour = 6, this.minute = 0}) : kind = 'weekly', intervalHours = 0;
  const RefreshSchedule.interval(this.intervalHours) : kind = 'interval', hour = 0, minute = 0, weekday = 1;

  final String kind; // manual | daily | weekly | interval
  final int hour;
  final int minute;
  final int weekday; // 1 = Monday … 7 = Sunday
  final int intervalHours;

  String get label => switch (kind) {
        'daily' => 'Daily at ${_hm(hour, minute)}',
        'weekly' => 'Weekly, ${const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][weekday - 1]} ${_hm(hour, minute)}',
        'interval' => 'Every $intervalHours h',
        _ => 'Manual only',
      };

  static String _hm(int h, int m) => '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  Map<String, Object?> toJson() => {'k': kind, 'h': hour, 'm': minute, 'w': weekday, 'i': intervalHours};

  static RefreshSchedule fromJson(Object? raw) {
    if (raw is! Map) return const RefreshSchedule.manual();
    int n(String k, int lo, int hi, int d) {
      final v = raw[k];
      return v is int && v >= lo && v <= hi ? v : d;
    }

    return switch (raw['k']) {
      'daily' => RefreshSchedule.daily(hour: n('h', 0, 23, 6), minute: n('m', 0, 59, 0)),
      'weekly' => RefreshSchedule.weekly(weekday: n('w', 1, 7, 1), hour: n('h', 0, 23, 6), minute: n('m', 0, 59, 0)),
      'interval' => RefreshSchedule.interval(n('i', 1, 24 * 30, 24)),
      _ => const RefreshSchedule.manual(),
    };
  }

  /// Next run strictly after [fromUtc]. [offsetAt] returns the local UTC
  /// offset in effect at a UTC instant (injectable for DST/zone tests).
  DateTime? nextAfter(DateTime fromUtc, Duration Function(DateTime utc) offsetAt) {
    fromUtc = fromUtc.toUtc();
    switch (kind) {
      case 'interval':
        return fromUtc.add(Duration(hours: intervalHours));
      case 'daily':
      case 'weekly':
        final localNow = fromUtc.add(offsetAt(fromUtc));
        for (var d = 0; d <= 8; d++) {
          final day = DateTime.utc(localNow.year, localNow.month, localNow.day + d);
          if (kind == 'weekly' && day.weekday != weekday) continue;
          final wall = DateTime.utc(day.year, day.month, day.day, hour, minute);
          final utc = _wallToUtc(wall, offsetAt);
          if (utc.isAfter(fromUtc)) return utc;
        }
        return null;
      default:
        return null;
    }
  }

  /// Converts a local wall time to UTC. In a DST gap (time does not exist)
  /// this lands just after the gap; in an overlap it picks the first one.
  static DateTime _wallToUtc(DateTime wall, Duration Function(DateTime) offsetAt) {
    final before = offsetAt(wall.subtract(const Duration(hours: 14)));
    final after = offsetAt(wall.add(const Duration(hours: 14)));
    final cands = {wall.subtract(before), wall.subtract(after)}.toList()..sort();
    final valid = cands.where((c) => c.add(offsetAt(c)) == wall).toList();
    if (valid.isNotEmpty) return valid.first; // overlap: the first occurrence
    return cands.last; // gap: the first instant after the skipped hour
  }
}

Duration systemOffsetAt(DateTime utc) => utc.toLocal().timeZoneOffset;
