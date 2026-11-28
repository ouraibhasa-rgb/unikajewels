import 'dart:convert';
import 'dart:math' as math;

/// Music Presets: data model, factory curves, response maths and the
/// libmpv/FFmpeg filter chain. Pure Dart (no Flutter), so it is shared by
/// the app, the hub and tests.
///
/// EQ uses FFmpeg's `equalizer` filter (RBJ peaking biquad) — the only
/// audio filter present in the Android libmpv build. Spatial effects use
/// FFmpeg `aecho` and only run where that filter exists.

/// Fixed 10-band centre frequencies (Hz), one octave apart.
const eqFrequencies = <int>[32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];

/// Band width as a Q factor (≈ 1 octave).
const eqQ = 1.41;
const bandMinDb = -12.0, bandMaxDb = 12.0;
const preampMinDb = -12.0, preampMaxDb = 6.0;

/// Q of the very wide "preamp" band. Measured with FFmpeg 7: within
/// 0.02 dB of the set gain from 20 Hz to 20 kHz at 44.1/48/96 kHz.
const preampQ = 0.001;

enum PresetCategory { neutral, genre, tone, space, personal }

extension PresetCategoryLabel on PresetCategory {
  String get label => switch (this) {
        PresetCategory.neutral => 'Neutral',
        PresetCategory.genre => 'Genre',
        PresetCategory.tone => 'Tone & Clarity',
        PresetCategory.space => 'Listening Setup & Space',
        PresetCategory.personal => 'My Presets',
      };
}

/// Simple room simulation (multi-tap echo), not convolution reverb.
class Spatial {
  const Spatial({this.roomSize = 0.4, this.decay = 0.4, this.mix = 0.2});
  final double roomSize; // 0…1 → first reflection 12…80 ms
  final double decay; // 0…1
  final double mix; // 0…1 wet amount

  Spatial copyWith({double? roomSize, double? decay, double? mix}) => Spatial(
        roomSize: (roomSize ?? this.roomSize).clamp(0, 1).toDouble(),
        decay: (decay ?? this.decay).clamp(0, 1).toDouble(),
        mix: (mix ?? this.mix).clamp(0, 1).toDouble(),
      );

  int get baseDelayMs => (12 + roomSize * 68).round();
  List<int> get delaysMs => [for (final k in const [1.0, 1.7, 2.6, 3.7]) (baseDelayMs * k).round()];
  List<double> get decays => [for (final k in const [0.7, 0.5, 0.35, 0.22]) (k * (0.25 + 0.75 * decay) * mix)];

  /// FFmpeg aecho: out = (in*in_gain + Σ delayed*decay_i) * out_gain.
  /// out_gain keeps the worst-case sum at or below the dry level.
  String get filter {
    final d = decays;
    final sum = d.fold<double>(0, (a, b) => a + b);
    final out = 1 / (1 + sum);
    return 'aecho@space=in_gain=1:out_gain=${_f(out)}:delays=${delaysMs.join('|')}:decays=${d.map(_f).join('|')}';
  }

  Map<String, Object> toJson() => {'roomSize': roomSize, 'decay': decay, 'mix': mix};
  static Spatial fromJson(Map j) => Spatial(
        roomSize: _num(j['roomSize'], 0, 1, 'roomSize'),
        decay: _num(j['decay'], 0, 1, 'decay'),
        mix: _num(j['mix'], 0, 1, 'mix'),
      );
  @override
  bool operator ==(Object other) => other is Spatial && other.roomSize == roomSize && other.decay == decay && other.mix == mix;
  @override
  int get hashCode => Object.hash(roomSize, decay, mix);
}

class SoundPreset {
  const SoundPreset({
    required this.id,
    required this.name,
    required this.category,
    required this.bands,
    this.preampDb = 0,
    this.spatial,
    this.note = '',
  });

  final String id;
  final String name;
  final PresetCategory category;

  /// Gains in dB for [eqFrequencies].
  final List<double> bands;

  /// User preamp (dB). Automatic headroom is applied on top of this.
  final double preampDb;
  final Spatial? spatial;
  final String note;

  bool get isFactory => category != PresetCategory.personal;
  bool get isFlat => bands.every((g) => g == 0) && preampDb == 0 && spatial == null;
  bool get needsSpatial => spatial != null;

  SoundPreset copyWith({String? id, String? name, PresetCategory? category, List<double>? bands, double? preampDb, Spatial? spatial, bool clearSpatial = false, String? note}) =>
      SoundPreset(
        id: id ?? this.id,
        name: name ?? this.name,
        category: category ?? this.category,
        bands: bands ?? this.bands,
        preampDb: preampDb ?? this.preampDb,
        spatial: clearSpatial ? null : (spatial ?? this.spatial),
        note: note ?? this.note,
      );

  SoundPreset withBand(int i, double db) => copyWith(bands: [for (var k = 0; k < bands.length; k++) k == i ? _round(db.clamp(bandMinDb, bandMaxDb)) : bands[k]]);

  bool sameSoundAs(SoundPreset o) =>
      preampDb == o.preampDb && spatial == o.spatial && List.generate(bands.length, (i) => bands[i] == o.bands[i]).every((x) => x);

  // ------------------------------------------------------------ file format
  static const format = 'retrowheel-sound-preset';
  static const version = 1;
  static const maxFileBytes = 16 * 1024;

  Map<String, Object?> toJson() => {
        'format': format,
        'version': version,
        'name': name,
        'bands': [for (var i = 0; i < eqFrequencies.length; i++) {'hz': eqFrequencies[i], 'gainDb': bands[i]}],
        'preampDb': preampDb,
        if (spatial != null) 'spatial': spatial!.toJson(),
        if (note.isNotEmpty) 'note': note,
      };

  String export() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Strict import: validates format, version, every value and range.
  /// Throws [PresetFormatError] with a user-facing message.
  static SoundPreset import(String text, {required String id}) {
    if (text.length > maxFileBytes) throw PresetFormatError('File is too large for a preset');
    Object? j;
    try {
      j = jsonDecode(text);
    } catch (_) {
      throw PresetFormatError('Not a valid preset file (not JSON)');
    }
    if (j is! Map) throw PresetFormatError('Not a valid preset file');
    if (j['format'] != format) throw PresetFormatError('Not a RetroWheel sound preset');
    final v = j['version'];
    if (v is! int) throw PresetFormatError('Missing version');
    if (v > version) throw PresetFormatError('This preset was made by a newer version of the app (format $v)');
    if (v < 1) throw PresetFormatError('Unknown preset version');
    final name = j['name'];
    if (name is! String || name.trim().isEmpty) throw PresetFormatError('Preset has no name');
    final bands = j['bands'];
    if (bands is! List || bands.length != eqFrequencies.length) throw PresetFormatError('Expected ${eqFrequencies.length} EQ bands');
    final gains = <double>[];
    for (var i = 0; i < bands.length; i++) {
      final b = bands[i];
      if (b is! Map || b['hz'] != eqFrequencies[i]) throw PresetFormatError('Band ${i + 1} must be ${eqFrequencies[i]} Hz');
      gains.add(_num(b['gainDb'], bandMinDb, bandMaxDb, '${eqFrequencies[i]} Hz gain'));
    }
    final sp = j['spatial'];
    if (sp != null && sp is! Map) throw PresetFormatError('Bad spatial settings');
    final clean = name.replaceAll(RegExp(r'[\u0000-\u001f]'), '').trim();
    return SoundPreset(
      id: id,
      name: clean.length > 40 ? clean.substring(0, 40) : clean,
      category: PresetCategory.personal,
      bands: gains,
      preampDb: j['preampDb'] == null ? 0 : _num(j['preampDb'], preampMinDb, preampMaxDb, 'Preamp'),
      spatial: sp == null ? null : Spatial.fromJson(sp as Map),
      note: j['note'] is String ? (j['note'] as String).substring(0, math.min(200, (j['note'] as String).length)) : '',
    );
  }
}

class PresetFormatError implements Exception {
  PresetFormatError(this.message);
  final String message;
  @override
  String toString() => message;
}

double _num(Object? v, double lo, double hi, String what) {
  if (v is! num || v.isNaN || v.isInfinite) throw PresetFormatError('$what is not a number');
  if (v < lo || v > hi) throw PresetFormatError('$what must be between $lo and $hi');
  return _round(v.toDouble());
}

double _round(double v) => (v * 10).roundToDouble() / 10;
String _f(double v) => v.toStringAsFixed(4).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');

// -------------------------------------------------------------- factory set
SoundPreset _p(String id, String name, PresetCategory c, List<num> g, {Spatial? spatial, String note = ''}) =>
    SoundPreset(id: id, name: name, category: c, bands: [for (final x in g) x.toDouble()], spatial: spatial, note: note);

const _startingPoint = 'A starting point to adjust to taste, not a correct sound for this kind of music.';

/// Factory presets. Never modified; edits are saved as personal copies.
final factoryPresets = <SoundPreset>[
  _p('flat', 'Neutral / Flat', PresetCategory.neutral, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], note: 'No EQ boosts or cuts and no spatial effect.'),
  _p('pop', 'Pop', PresetCategory.genre, [-1, 0, 1, 2, 3, 2, 1, 1, 2, 2], note: _startingPoint),
  _p('rock', 'Rock', PresetCategory.genre, [4, 3, 2, 0, -1, -1, 1, 2, 3, 3], note: _startingPoint),
  _p('jazz', 'Jazz', PresetCategory.genre, [2, 2, 1, 1, -1, -1, 0, 1, 2, 2], note: _startingPoint),
  _p('classical', 'Classical', PresetCategory.genre, [3, 2, 1, 0, 0, 0, -1, -1, 1, 2], note: _startingPoint),
  _p('hiphop', 'Hip-Hop', PresetCategory.genre, [5, 4, 2, 1, -1, -1, 0, 1, 1, 2], note: _startingPoint),
  _p('electronic', 'Electronic / Dance', PresetCategory.genre, [4, 4, 1, 0, -1, 0, 1, 2, 3, 3], note: _startingPoint),
  _p('folk', 'Folk / Acoustic', PresetCategory.genre, [-1, 0, 1, 2, 1, 1, 2, 2, 1, 0], note: _startingPoint),
  _p('rnb', 'R&B', PresetCategory.genre, [3, 5, 3, 1, -1, -1, 1, 1, 2, 2], note: _startingPoint),
  _p('metal', 'Metal', PresetCategory.genre, [4, 3, 0, -1, -2, 0, 2, 3, 3, 2], note: _startingPoint),
  _p('bass_boost', 'Bass Boost', PresetCategory.tone, [6, 5, 3, 1, 0, 0, 0, 0, 0, 0]),
  _p('treble_boost', 'Treble Boost', PresetCategory.tone, [0, 0, 0, 0, 0, 0, 1, 3, 5, 6]),
  _p('vocal', 'Vocal', PresetCategory.tone, [-2, -2, -1, 0, 2, 3, 3, 2, 0, -1]),
  _p('speech', 'Podcast / Speech', PresetCategory.tone, [-6, -4, -2, 0, 2, 3, 3, 2, 0, -2], note: 'Cuts rumble and lifts voice clarity.'),
  _p('headphones', 'Headphones', PresetCategory.space, [2, 1, 0, 0, 0, 0, -1, 0, 1, 1],
      note: 'A generic starting point. Not calibrated for any particular headphones.'),
  _p('speakers', 'Speakers', PresetCategory.space, [3, 2, 1, 0, 0, 0, 0, 0, 1, 1],
      note: 'A generic starting point. Not calibrated for any particular speakers or room.'),
  _p('live', 'Acoustic / Live', PresetCategory.space, [1, 1, 0, 0, 0, 1, 1, 2, 1, 0], note: 'EQ only: a little presence and air. No reverb.'),
  _p('hall', 'Hall', PresetCategory.space, [1, 1, 0, 0, 0, 0, 0, 0, 0, -1],
      spatial: const Spatial(roomSize: 0.85, decay: 0.6, mix: 0.35), note: 'Needs a spatial (echo) effect. Simple simulation, not a measured hall.'),
  _p('room', 'Room', PresetCategory.space, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      spatial: const Spatial(roomSize: 0.3, decay: 0.35, mix: 0.2), note: 'Needs a spatial (echo) effect. Simple simulation of a small room.'),
];

SoundPreset? factoryById(String id) => factoryPresets.where((p) => p.id == id).firstOrNull;

/// Old versions stored a simple EQ name; map it to the new presets.
String? migrateLegacyEq(String old) => switch (old) {
      'flat' => 'flat',
      'bass' => 'bass_boost',
      'treble' => 'treble_boost',
      'vocal' => 'vocal',
      'loudness' => 'legacy_loudness',
      _ => null,
    };

/// The earlier "Loudness" EQ (60 Hz +4, 12 kHz +3) as a personal preset.
SoundPreset legacyLoudness() => _p('legacy_loudness', 'Loudness (earlier EQ)', PresetCategory.personal, [3, 4, 1, 0, 0, 0, 0, 1, 3, 2]);

// ----------------------------------------------------------- response maths
/// Magnitude (dB) of one FFmpeg `equalizer` (RBJ peaking) biquad.
double peakingDb(double f, double f0, double gainDb, double q, double fs) {
  if (gainDb == 0) return 0;
  if (f0 >= fs / 2) return 0; // FFmpeg cannot place a band at/above Nyquist
  final a = math.pow(10, gainDb / 40).toDouble();
  final w0 = 2 * math.pi * f0 / fs;
  final alpha = math.sin(w0) / (2 * q);
  final cw = math.cos(w0);
  final b0 = 1 + alpha * a, b1 = -2 * cw, b2 = 1 - alpha * a;
  final a0 = 1 + alpha / a, a1 = -2 * cw, a2 = 1 - alpha / a;
  final w = 2 * math.pi * f / fs;
  // |B(e^jw)|^2 / |A(e^jw)|^2
  double mag2(double c0, double c1, double c2) {
    final re = c0 + c1 * math.cos(w) + c2 * math.cos(2 * w);
    final im = -(c1 * math.sin(w) + c2 * math.sin(2 * w));
    return re * re + im * im;
  }

  return 10 * math.log(mag2(b0, b1, b2) / mag2(a0, a1, a2)) / math.ln10;
}

/// Combined EQ response (bands + user preamp, before headroom).
double responseDb(SoundPreset p, double f, {double fs = 48000}) {
  var db = peakingDb(f, 1000, p.preampDb, preampQ, fs);
  for (var i = 0; i < eqFrequencies.length; i++) {
    db += peakingDb(f, eqFrequencies[i].toDouble(), p.bands[i], eqQ, fs);
  }
  return db;
}

/// Highest point of the response between 20 Hz and 20 kHz.
double peakResponseDb(SoundPreset p, {double fs = 48000}) {
  var peak = -1e9;
  for (var i = 0; i <= 240; i++) {
    final f = 20 * math.pow(1000, i / 240).toDouble(); // 20 Hz … 20 kHz, log spaced
    if (f >= fs / 2) break;
    peak = math.max(peak, responseDb(p, f, fs: fs));
  }
  return peak;
}

/// Automatic headroom (dB, ≤ 0): pulls the whole curve down so its highest
/// point sits at 0 dB, plus a 0.5 dB safety margin when anything is boosted.
/// The spatial effect's own gain is already normalised in [Spatial.filter].
double autoHeadroomDb(SoundPreset p) {
  final peak = peakResponseDb(p);
  if (peak <= 0.05) return 0;
  return -_round(peak + 0.5);
}

// ------------------------------------------------------------- capabilities
/// What the audio engine on this device can do. Values come from checking
/// the actual libmpv/FFmpeg builds (see docs/AUDIO.md).
class DspCaps {
  const DspCaps({
    required this.platform,
    required this.eq,
    required this.liveUpdate,
    required this.spatial,
    required this.limiter,
    required this.normalize,
    required this.verified,
    this.note = '',
  });

  final String platform;
  final bool eq;
  final bool liveUpdate; // gains change without rebuilding the chain
  final bool spatial;
  final bool limiter;
  final bool normalize;

  /// True when the filters were confirmed in this platform's engine build.
  final bool verified;
  final String note;

  static const none = DspCaps(platform: 'unknown', eq: false, liveUpdate: false, spatial: false, limiter: false, normalize: false, verified: false,
      note: 'This player cannot process audio.');

  static DspCaps forPlatform(String p) => switch (p) {
        'android' => const DspCaps(platform: 'android', eq: true, liveUpdate: true, spatial: false, limiter: false, normalize: false, verified: true,
            note: 'The Android audio engine includes only the equalizer filter. Hall and Room need an echo effect that is not included, and there is no limiter, so headroom is managed by lowering the level.'),
        'linux' => const DspCaps(platform: 'linux', eq: true, liveUpdate: true, spatial: true, limiter: true, normalize: true, verified: true,
            note: 'Uses the system FFmpeg, which includes equalizer, echo and limiter filters.'),
        'ios' || 'macos' || 'windows' => DspCaps(platform: p, eq: true, liveUpdate: true, spatial: false, limiter: false, normalize: true, verified: false,
            note: 'EQ is expected to work but has not been verified on this platform. Spatial effects stay off until the engine build is checked.'),
        'web' => const DspCaps(platform: 'web', eq: false, liveUpdate: false, spatial: false, limiter: false, normalize: false, verified: true,
            note: 'The browser version plays through the browser and has no audio processing.'),
        _ => none,
      };

  Map<String, Object> toJson() => {'platform': platform, 'eq': eq, 'spatial': spatial, 'limiter': limiter, 'verified': verified};
  static DspCaps fromJson(Object? j) {
    if (j is! Map) return none;
    return DspCaps(platform: '${j['platform']}', eq: j['eq'] == true, liveUpdate: false, spatial: j['spatial'] == true, limiter: j['limiter'] == true, normalize: false, verified: j['verified'] == true);
  }
}

// --------------------------------------------------------------- the chain
/// What actually goes to the engine. [topology] changes require rebuilding
/// the filter chain (a brief gap is possible); gain changes do not.
class DspGraph {
  DspGraph({required this.bandGains, required this.preampDb, required this.spatial, required this.limiter, required this.enabled, this.sampleRate = 48000});

  /// Sample rate of the current audio. FFmpeg rejects a band at or above
  /// half the sample rate (which would disable the whole chain), so bands
  /// above 45 % of it are left out for low-rate files (e.g. 22.05 kHz).
  final int sampleRate;
  bool bandActive(int i) => eqFrequencies[i] < sampleRate * 0.45;

  DspGraph forSampleRate(int sr) =>
      DspGraph(bandGains: bandGains, preampDb: preampDb, spatial: spatial, limiter: limiter, enabled: enabled, sampleRate: sr <= 0 ? 48000 : sr);

  final List<double> bandGains;

  /// User preamp + automatic headroom (dB).
  final double preampDb;
  final Spatial? spatial;
  final bool limiter;

  /// False = no EQ filters at all (platform without EQ).
  final bool enabled;

  static const label = 'rwdsp';

  String get topology => '${enabled ? 'eq${[for (var i = 0; i < eqFrequencies.length; i++) if (bandActive(i)) i].length}' : '-'}|${spatial == null ? '-' : spatial!.filter}|${limiter ? 'lim' : '-'}';

  /// Filters inside the lavfi graph. Bands are always present (at 0 dB when
  /// unused) so preset switches only send gain commands.
  List<String> filters() => [
        if (enabled) ...[
          'equalizer@pre=f=1000:t=q:w=$preampQ:g=${_f(preampDb)}',
          for (var i = 0; i < eqFrequencies.length; i++)
            if (bandActive(i)) 'equalizer@b$i=f=${eqFrequencies[i]}:t=q:w=$eqQ:g=${_f(bandGains[i])}',
        ],
        if (spatial != null) spatial!.filter,
        if (limiter) 'alimiter@limit=limit=0.97:level=disabled',
      ];

  /// af-command calls to move from the current gains to these (same topology).
  List<List<String>> gainCommands() => [
        ['af-command', label, 'g', _f(preampDb), 'equalizer@pre'],
        for (var i = 0; i < eqFrequencies.length; i++)
          if (bandActive(i)) ['af-command', label, 'g', _f(bandGains[i]), 'equalizer@b$i'],
      ];
}
