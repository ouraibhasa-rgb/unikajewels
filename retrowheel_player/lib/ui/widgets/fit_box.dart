import 'package:material_ui/material_ui.dart';

/// Lays [child] out at the available width and natural height, then scales
/// it down uniformly if it would not fit vertically. Guarantees no overflow
/// on tiny screens, split-screen, landscape phones and huge accessibility
/// text, while looking normal everywhere else.
class FitBox extends StatelessWidget {
  const FitBox({super.key, required this.child, this.alignment = Alignment.center});

  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (!box.hasBoundedWidth || !box.hasBoundedHeight) return child;
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: SizedBox(width: box.maxWidth, child: child),
        );
      });
}
