import 'package:material_ui/material_ui.dart';

/// Every colour slot of the player. Users can edit each one.
enum ThemeSlot {
  backdrop('Backdrop'),
  body('Body'),
  bodyShade('Body Shade'),
  screen('Screen'),
  screenText('Screen Text'),
  highlight('Selection'),
  highlightText('Selection Text'),
  wheel('Wheel'),
  wheelLabel('Wheel Labels'),
  center('Center Button'),
  accent('Accent');

  const ThemeSlot(this.label);
  final String label;
}

/// Immutable look of the player shell.
@immutable
class WheelTheme {
  const WheelTheme({required this.id, required this.name, required this.colors, this.glossy = true});

  final String id;
  final String name;
  final Map<ThemeSlot, Color> colors;

  /// Adds a soft specular sheen to body and wheel.
  final bool glossy;

  Color operator [](ThemeSlot s) => colors[s] ?? Colors.grey;

  Color get backdrop => this[ThemeSlot.backdrop];
  Color get body => this[ThemeSlot.body];
  Color get bodyShade => this[ThemeSlot.bodyShade];
  Color get screen => this[ThemeSlot.screen];
  Color get screenText => this[ThemeSlot.screenText];
  Color get highlight => this[ThemeSlot.highlight];
  Color get highlightText => this[ThemeSlot.highlightText];
  Color get wheel => this[ThemeSlot.wheel];
  Color get wheelLabel => this[ThemeSlot.wheelLabel];
  Color get center => this[ThemeSlot.center];
  Color get accent => this[ThemeSlot.accent];

  Brightness get systemBrightness =>
      ThemeData.estimateBrightnessForColor(backdrop);

  WheelTheme withColor(ThemeSlot slot, Color c) => WheelTheme(
        id: 'custom',
        name: 'Custom',
        colors: {...colors, slot: c},
        glossy: glossy,
      );

  WheelTheme withGloss(bool g) => WheelTheme(id: 'custom', name: 'Custom', colors: colors, glossy: g);

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'glossy': glossy,
        'colors': {for (final e in colors.entries) e.key.name: e.value.toARGB32()},
      };

  static WheelTheme? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final cols = raw['colors'];
    if (cols is! Map) return null;
    final base = WheelPresets.all.first;
    final map = <ThemeSlot, Color>{...base.colors};
    for (final slot in ThemeSlot.values) {
      final v = cols[slot.name];
      if (v is int) map[slot] = Color(v);
    }
    return WheelTheme(
      id: raw['id'] is String ? raw['id'] as String : 'custom',
      name: raw['name'] is String ? raw['name'] as String : 'Custom',
      colors: map,
      glossy: raw['glossy'] is bool ? raw['glossy'] as bool : true,
    );
  }
}

/// Built-in looks. Original colourways; tweak any slot from Themes > Customize.
class WheelPresets {
  WheelPresets._();

  static WheelTheme _t(String id, String name, List<int> c, {bool glossy = true}) => WheelTheme(
        id: id,
        name: name,
        glossy: glossy,
        colors: {for (var i = 0; i < ThemeSlot.values.length; i++) ThemeSlot.values[i]: Color(c[i])},
      );

  //            backdrop    body        bodyShade   screen      scrText     hilite      hiText      wheel       wheelLbl    center      accent
  static final List<WheelTheme> all = [
    _t('pearl', 'Pearl White', [0xFFE9ECEF, 0xFFFAFAFA, 0xFFD9DCE0, 0xFFF4F7F9, 0xFF1C1C1E, 0xFF3D8FE0, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFA3A8AE, 0xFFE6E8EB, 0xFF3D8FE0]),
    _t('graphite', 'Graphite', [0xFF111214, 0xFF2C2D30, 0xFF141517, 0xFFE9EDF0, 0xFF111111, 0xFF4B87D6, 0xFFFFFFFF, 0xFF1D1E20, 0xFFB8BBC0, 0xFF2C2D30, 0xFF4B87D6]),
    _t('silver', 'Brushed Silver', [0xFFCFD3D8, 0xFFE3E6EA, 0xFFA9AEB5, 0xFFEFF3F6, 0xFF141414, 0xFF2E6FB8, 0xFFFFFFFF, 0xFFF7F8F9, 0xFF8D939A, 0xFFDDE0E4, 0xFF2E6FB8]),
    _t('crimson', 'Crimson', [0xFF2A0A0D, 0xFFC8102E, 0xFF7E0A1D, 0xFFF6F4F0, 0xFF1A1A1A, 0xFFC8102E, 0xFFFFFFFF, 0xFFF5F5F5, 0xFF9A9A9A, 0xFFE4E4E4, 0xFFC8102E]),
    _t('gold', 'Liquid Gold', [0xFF140F05, 0xFFE2C27A, 0xFF9C7A35, 0xFF1B1710, 0xFFF3E3B8, 0xFFD4AF37, 0xFF140F05, 0xFF2A2214, 0xFFE8CF8E, 0xFF3A2F1B, 0xFFD4AF37]),
    _t('mint', 'Mint', [0xFFDDF3EA, 0xFF9EE6C8, 0xFF5DBF98, 0xFFF4FBF8, 0xFF10261D, 0xFF178A62, 0xFFFFFFFF, 0xFFF7FFFB, 0xFF4E8F75, 0xFFCFEFE2, 0xFF178A62]),
    _t('ocean', 'Deep Ocean', [0xFF04111F, 0xFF0F4C81, 0xFF072A4A, 0xFF071B2E, 0xFFBFE3FF, 0xFF33B5FF, 0xFF04111F, 0xFF0A2E4F, 0xFF8CC9F2, 0xFF0F3D66, 0xFF33B5FF]),
    _t('sunset', 'Sunset', [0xFF2B0F2E, 0xFFFF7A59, 0xFFC2416B, 0xFFFFF4EC, 0xFF2B0F2E, 0xFFC2416B, 0xFFFFFFFF, 0xFFFFF1EA, 0xFFB0566A, 0xFFFFDCCD, 0xFFC2416B]),
    _t('lilac', 'Lilac', [0xFFEDE7F6, 0xFFC9B6F2, 0xFF8E73C9, 0xFFFBF9FF, 0xFF1F1533, 0xFF6C4AB6, 0xFFFFFFFF, 0xFFFFFFFF, 0xFF8B7AA8, 0xFFE9E1FA, 0xFF6C4AB6]),
    _t('retro', 'Retro Mono', [0xFF8C9A6E, 0xFFD8D6CC, 0xFFB2AF9F, 0xFF9DB38A, 0xFF1E2B16, 0xFF1E2B16, 0xFF9DB38A, 0xFFEDEBE3, 0xFF6F6C5E, 0xFFD3D0C5, 0xFF1E2B16], glossy: false),
    // Accessibility & classic additions (v1.1).
    _t('classic_silver', 'Classic Silver', [0xFFD7DADF, 0xFFE9EBEE, 0xFFB9BEC5, 0xFFDDE6EE, 0xFF0E0E10, 0xFF5B8FD9, 0xFFFFFFFF, 0xFFF4F5F7, 0xFF9AA0A8, 0xFFDCDFE3, 0xFF3C74C4]),
    _t('midnight', 'Midnight', [0xFF06070C, 0xFF151826, 0xFF0A0C14, 0xFF0F1220, 0xFFE6E9F5, 0xFF5E6AD2, 0xFFFFFFFF, 0xFF1B1F31, 0xFF9AA3C7, 0xFF222740, 0xFF7C88F0]),
    _t('monochrome', 'Monochrome', [0xFF1A1A1A, 0xFFF2F2F2, 0xFFBDBDBD, 0xFFFFFFFF, 0xFF000000, 0xFF000000, 0xFFFFFFFF, 0xFFFAFAFA, 0xFF616161, 0xFFE0E0E0, 0xFF000000], glossy: false),
    _t('high_contrast', 'High Contrast', [0xFF000000, 0xFF000000, 0xFF000000, 0xFF000000, 0xFFFFFFFF, 0xFFFFFF00, 0xFF000000, 0xFF000000, 0xFFFFFFFF, 0xFF1A1A1A, 0xFFFFFF00], glossy: false),
    _t('neon', 'Neon Night', [0xFF050508, 0xFF15151E, 0xFF07070B, 0xFF0B0B12, 0xFF00FFC6, 0xFFFF2BD6, 0xFF050508, 0xFF101018, 0xFF00FFC6, 0xFF1C1C28, 0xFFFF2BD6]),
  ];

  static WheelTheme byId(String id) => all.firstWhere((t) => t.id == id, orElse: () => all.first);
}
