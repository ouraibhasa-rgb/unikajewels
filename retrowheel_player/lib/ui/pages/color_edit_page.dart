import 'package:material_ui/material_ui.dart';

import '../../nav/nav.dart';
import '../../theme/wheel_theme.dart';
import '../widgets/fit_box.dart';

/// HSV editor for one theme slot. Wheel adjusts the active channel, center
/// cycles Hue → Saturation → Brightness. Sliders work by touch too.
class ColorEditPage extends WheelPage with IdleExempt {
  ColorEditPage(this.slot);

  final ThemeSlot slot;
  int channel = 0; // 0 hue, 1 saturation, 2 value

  @override
  String get title => slot.label;

  HSVColor get _hsv => HSVColor.fromColor(services.theme.theme[slot]);

  void _set(HSVColor c) => services.theme.setColor(slot, c.toColor());

  @override
  void onRotate(int steps) {
    final c = _hsv;
    switch (channel) {
      case 0:
        _set(c.withHue((c.hue + steps * 4) % 360));
      case 1:
        _set(c.withSaturation((c.saturation + steps * 0.02).clamp(0.0, 1.0)));
      default:
        _set(c.withValue((c.value + steps * 0.02).clamp(0.0, 1.0)));
    }
  }

  @override
  void onCenter() => channel = (channel + 1) % 3;

  @override
  Widget build(BuildContext context) => _ColorEditView(page: this);
}

class _ColorEditView extends StatelessWidget {
  const _ColorEditView({required this.page});
  final ColorEditPage page;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = s.theme.theme;
    final hsv = HSVColor.fromColor(t[page.slot]);
    final hex = '#${t[page.slot].toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
    return LayoutBuilder(builder: (context, box) {
      final base = (box.maxHeight / 12).clamp(10.0, 20.0);
      Widget row(int ch, String label, double value, double max, List<Color> track, ValueChanged<double> onChanged) {
        final active = page.channel == ch;
        return GestureDetector(
          onTap: () {
            page.channel = ch;
            s.nav.refresh();
          },
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: base * 0.5, vertical: base * 0.15),
            decoration: BoxDecoration(
              color: active ? t.highlight.withValues(alpha: 0.15) : null,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: active ? t.highlight : Colors.transparent),
            ),
            child: Row(children: [
              SizedBox(
                width: base * 5.5,
                child: Text(label, style: TextStyle(color: t.screenText, fontSize: base * 0.9, fontWeight: active ? FontWeight.w700 : FontWeight.w400)),
              ),
              Expanded(
                child: SizedBox(
                  height: base * 1.6,
                  child: Stack(alignment: Alignment.center, children: [
                    Container(
                      height: base * 0.55,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(base), gradient: LinearGradient(colors: track)),
                    ),
                    SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 0,
                        activeTrackColor: Colors.transparent,
                        inactiveTrackColor: Colors.transparent,
                        thumbColor: t.screenText,
                        overlayShape: SliderComponentShape.noOverlay,
                        thumbShape: RoundSliderThumbShape(enabledThumbRadius: base * 0.45),
                      ),
                      child: Slider(value: value.clamp(0, max), max: max, onChanged: (v) {
                        page.channel = ch;
                        onChanged(v);
                      }),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        );
      }

      void set(HSVColor c) => s.theme.setColor(page.slot, c.toColor());
      return Padding(
        padding: EdgeInsets.all(base * 0.6),
        child: FitBox(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: base * 2.6,
              height: base * 2.6,
              decoration: BoxDecoration(
                color: t[page.slot],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: t.screenText.withValues(alpha: 0.4)),
              ),
            ),
            SizedBox(width: base),
            Flexible(child: Text(hex, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.screenText, fontSize: base * 1.2, fontWeight: FontWeight.w700, letterSpacing: 1))),
          ]),
          SizedBox(height: base * 0.6),
          row(0, 'Hue', hsv.hue, 360,
              [for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor()],
              (v) => set(hsv.withHue(v))),
          row(1, 'Saturation', hsv.saturation, 1,
              [hsv.withSaturation(0).toColor(), hsv.withSaturation(1).toColor()], (v) => set(hsv.withSaturation(v))),
          row(2, 'Brightness', hsv.value, 1,
              [Colors.black, hsv.withValue(1).toColor()], (v) => set(hsv.withValue(v))),
          Text('Wheel: adjust  •  Center: next channel  •  Menu: done',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.screenText.withValues(alpha: 0.6), fontSize: base * 0.7)),
        ])),
      );
    });
  }
}
