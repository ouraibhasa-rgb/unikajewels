import 'package:material_ui/material_ui.dart';

import '../../nav/nav.dart';

/// Static, scrollable text (About, help).
class TextPage extends WheelPage {
  TextPage(this.title, this.lines);

  @override
  final String title;
  final List<String> lines;
  final ScrollController scroll = ScrollController();

  @override
  void onRotate(int steps) {
    if (!scroll.hasClients) return;
    final p = scroll.position;
    scroll.jumpTo((p.pixels + steps * 24).clamp(0, p.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppScope.of(context).theme.theme;
    return LayoutBuilder(builder: (context, box) {
      final base = (box.maxHeight / 14).clamp(11.0, 18.0);
      return ListView(
        controller: scroll,
        padding: EdgeInsets.all(base),
        children: [
          for (final l in lines)
            Padding(
              padding: EdgeInsets.only(bottom: base * 0.5),
              child: Text(l, style: TextStyle(color: t.screenText, fontSize: base, height: 1.3)),
            ),
        ],
      );
    });
  }
}
