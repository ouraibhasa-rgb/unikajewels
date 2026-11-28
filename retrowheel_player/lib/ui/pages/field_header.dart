import 'package:material_ui/material_ui.dart';

import '../../nav/nav.dart';

/// Themed single-line text field used at the top of search/picker pages and
/// in forms. Keeps the Classic look (screen colours, compact height).
class FieldHeader extends StatefulWidget {
  const FieldHeader({
    super.key,
    required this.hint,
    required this.onChanged,
    this.initial = '',
    this.onSubmitted,
    this.autofocus = false,
    this.label,
  });

  final String hint;
  final String initial;
  final String? label;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  @override
  State<FieldHeader> createState() => _FieldHeaderState();
}

class _FieldHeaderState extends State<FieldHeader> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppScope.of(context).theme.theme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
      child: TextField(
        controller: _c,
        autofocus: widget.autofocus,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        textInputAction: TextInputAction.search,
        style: TextStyle(color: t.screenText, fontSize: 15),
        cursorColor: t.accent,
        decoration: InputDecoration(
          isDense: true,
          labelText: widget.label,
          hintText: widget.hint,
          hintStyle: TextStyle(color: t.screenText.withValues(alpha: 0.5)),
          labelStyle: TextStyle(color: t.screenText.withValues(alpha: 0.7)),
          prefixIcon: widget.label == null ? Icon(Icons.search_rounded, size: 18, color: t.screenText.withValues(alpha: 0.7)) : null,
          prefixIconConstraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          filled: true,
          fillColor: t.screenText.withValues(alpha: 0.06),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: t.screenText.withValues(alpha: 0.2))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: t.screenText.withValues(alpha: 0.2))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: t.accent, width: 1.5)),
        ),
      ),
    );
  }
}
