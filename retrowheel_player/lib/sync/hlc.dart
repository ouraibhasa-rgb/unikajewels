/// Hybrid logical clock: monotonic timestamps that tolerate skewed device
/// clocks. Encoded as `millis(15)-counter(4)-node`, so
/// plain string comparison gives a total order across devices.
class Hlc implements Comparable<Hlc> {
  const Hlc(this.millis, this.counter, this.node);

  final int millis;
  final int counter;
  final String node;

  static Hlc zero(String node) => Hlc(0, 0, node);

  /// Next timestamp for a local event.
  Hlc send(int nowMillis) {
    final m = nowMillis > millis ? nowMillis : millis;
    return Hlc(m, m == millis ? counter + 1 : 0, node);
  }

  /// Merge a remote timestamp (on receiving an op).
  Hlc receive(Hlc remote, int nowMillis) {
    final m = [millis, remote.millis, nowMillis].reduce((a, b) => a > b ? a : b);
    int c;
    if (m == millis && m == remote.millis) {
      c = (counter > remote.counter ? counter : remote.counter) + 1;
    } else if (m == millis) {
      c = counter + 1;
    } else if (m == remote.millis) {
      c = remote.counter + 1;
    } else {
      c = 0;
    }
    return Hlc(m, c, node);
  }

  String encode() => '${millis.toString().padLeft(15, '0')}-${counter.toString().padLeft(4, '0')}-$node';

  static Hlc parse(String s) {
    final parts = s.split('-');
    if (parts.length < 3) throw FormatException('bad hlc', s);
    return Hlc(int.parse(parts[0]), int.parse(parts[1]), parts.sublist(2).join('-'));
  }

  @override
  int compareTo(Hlc o) => encode().compareTo(o.encode());

  @override
  String toString() => encode();
}
