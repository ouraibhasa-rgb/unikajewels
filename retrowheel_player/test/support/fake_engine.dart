import 'dart:async';

import 'package:media_kit/media_kit.dart' hide Track;
import 'package:retrowheel/player/media_engine.dart';

/// Deterministic in-memory engine that mimics libmpv playlist semantics.
class FakeEngine implements MediaEngine {
  final _playing = StreamController<bool>.broadcast(sync: true);
  final _buffering = StreamController<bool>.broadcast(sync: true);
  final _position = StreamController<Duration>.broadcast(sync: true);
  final _duration = StreamController<Duration>.broadcast(sync: true);
  final _volume = StreamController<double>.broadcast(sync: true);
  final _playlist = StreamController<EnginePlaylist>.broadcast(sync: true);
  final _error = StreamController<String>.broadcast(sync: true);

  List<String> ids = [];
  int index = -1;
  bool isPlaying = false;
  Duration pos = Duration.zero;
  Duration lastSeek = Duration.zero;
  double vol = 100;
  EngineLoop loop = EngineLoop.none;
  bool shuffled = false;
  final calls = <String>[];

  void _emitPlaylist() => _playlist.add(EnginePlaylist(List.of(ids), index));

  /// Test hooks.
  void emitDuration(Duration d) => _duration.add(d);
  void emitPosition(Duration p) {
    pos = p;
    _position.add(p);
  }

  void emitError(String e) => _error.add(e);
  final _sampleRate = StreamController<int>.broadcast(sync: true);
  void emitSampleRate(int sr) => _sampleRate.add(sr);
  @override
  Stream<int> get sampleRate => _sampleRate.stream;

  @override
  Stream<bool> get playing => _playing.stream;
  @override
  Stream<bool> get buffering => _buffering.stream;
  @override
  Stream<Duration> get position => _position.stream;
  @override
  Stream<Duration> get duration => _duration.stream;
  @override
  Stream<double> get volume => _volume.stream;
  @override
  Stream<EnginePlaylist> get playlist => _playlist.stream;
  @override
  Stream<String> get error => _error.stream;
  @override
  Player? get nativePlayer => null;

  Duration? openedAt;
  final options = <String, String>{};
  List<String> openedUris = [];

  @override
  Future<void> open(List<String> uris, int i, {bool play = true, Duration? start, List<String>? ids}) async {
    calls.add('open');
    openedUris = List.of(uris);
    this.ids = List.of(ids ?? uris);
    index = i;
    isPlaying = play;
    openedAt = start;
    if (start != null) emitPosition(start);
    _emitPlaylist();
    _playing.add(play);
  }

  @override
  Future<void> add(String uri, {String? id}) async {
    ids.add(id ?? uri);
    _emitPlaylist();
  }

  @override
  Future<void> remove(int i) async {
    if (i < 0 || i >= ids.length) return;
    ids.removeAt(i);
    if (i < index) index--;
    if (index >= ids.length) index = ids.length - 1;
    _emitPlaylist();
  }

  @override
  Future<void> move(int from, int to) async {
    final cur = ids[index];
    final x = ids.removeAt(from);
    ids.insert(to, x);
    index = ids.indexOf(cur);
    _emitPlaylist();
  }

  final List<List<String>> commands = [];
  @override
  Future<bool> command(List<String> args) async {
    if (rejectOptions) return false;
    commands.add(args);
    return true;
  }

  final Map<String, String> properties = {};
  @override
  Future<String?> getProperty(String name) async => properties[name];

  bool rejectOptions = false;
  @override
  Future<bool> setOption(String name, String value) async {
    if (rejectOptions) return false;
    options[name] = value;
    return true;
  }

  @override
  Future<void> playOrPause() async {
    calls.add('playOrPause');
    isPlaying = !isPlaying;
    _playing.add(isPlaying);
  }

  @override
  Future<void> play() async {
    isPlaying = true;
    _playing.add(true);
  }

  @override
  Future<void> pause() async {
    isPlaying = false;
    _playing.add(false);
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    isPlaying = false;
    _playing.add(false);
  }

  @override
  Future<void> next() async {
    calls.add('next');
    if (index < ids.length - 1) {
      index++;
    } else if (loop == EngineLoop.all) {
      index = 0;
    }
    _emitPlaylist();
  }

  @override
  Future<void> previous() async {
    calls.add('previous');
    if (index > 0) index--;
    _emitPlaylist();
  }

  @override
  Future<void> jump(int i) async {
    index = i;
    _emitPlaylist();
  }

  @override
  Future<void> seek(Duration to) async {
    calls.add('seek');
    lastSeek = to;
    emitPosition(to);
  }

  @override
  Future<void> setVolume(double v) async {
    vol = v;
    _volume.add(v);
  }

  @override
  Future<void> setShuffle(bool on) async {
    shuffled = on;
    if (on && ids.length > 1) {
      // Engine reorders its playlist; current item moves to the front.
      final cur = ids[index];
      ids = [cur, ...ids.where((e) => e != cur).toList().reversed];
      index = 0;
      _emitPlaylist();
    }
  }

  @override
  Future<void> setLoop(EngineLoop mode) async => loop = mode;

  @override
  Future<void> dispose() async {}
}
