import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../nav/nav.dart';

class MenuEntry {
  const MenuEntry(
    this.label, {
    this.onSelect,
    this.detail,
    this.chevron = false,
    this.checked = false,
    this.swatch,
    this.icon,
    this.onLong,
    this.semanticHint,
  });

  /// Long-press center (or long-press row / context key): item options.
  final VoidCallback? onLong;
  final String? semanticHint;

  final String label;
  final String? detail;
  final bool chevron;
  final bool checked;
  final Color? swatch;
  final IconData? icon;
  final VoidCallback? onSelect;

  /// A plain explanatory line: nothing happens on select and there is no value.
  bool get isInfo => onSelect == null && onLong == null && !chevron && detail == null && icon == null && !checked && swatch == null;
}

/// Scrollable list page — the bread and butter of the player UI.
class MenuPage extends WheelPage {
  MenuPage(this.title, this.builder, {this.emptyHint = 'Nothing here yet', this.header});

  /// Optional widget above the list (e.g. a search field).
  final Widget Function(BuildContext context)? header;

  @override
  final String title;
  final List<MenuEntry> Function(AppServices s) builder;
  final String emptyHint;

  int selected = 0;
  int _top = 0;
  int _visible = 6;
  List<MenuEntry>? _cache;
  int _cacheEpoch = -1;

  List<MenuEntry> get entries {
    if (_cache == null || _cacheEpoch != nav.epoch) {
      final focused = _cache != null && selected < _cache!.length ? _cache![selected].label : null;
      _cache = builder(services);
      _cacheEpoch = nav.epoch;
      // Items may appear or disappear (e.g. Now Playing); keep the
      // highlight on the same item instead of letting the list shift under it.
      if (focused != null) {
        final i = _cache!.indexWhere((e) => e.label == focused);
        if (i >= 0) selected = i;
      }
      if (selected >= _cache!.length) selected = math.max(0, _cache!.length - 1);
    }
    return _cache!;
  }

  /// Forces the next build to re-run [builder] (after in-page mutations).
  void invalidate() => _cache = null;

  @override
  void onRotate(int steps) {
    final n = entries.length;
    if (n == 0) return;
    selected = (selected + steps).clamp(0, n - 1);
  }

  @override
  void onCenter() {
    final e = entries;
    if (e.isEmpty) return;
    e[selected].onSelect?.call();
    invalidate();
  }

  @override
  void onCenterLong() {
    final e = entries;
    if (e.isEmpty) return;
    e[selected].onLong?.call();
    invalidate();
  }

  void _ensureVisible(int count) {
    if (selected < _top) _top = selected;
    if (selected >= _top + _visible) _top = selected - _visible + 1;
    _top = _top.clamp(0, math.max(0, count - _visible));
  }

  @override
  Widget build(BuildContext context) {
    final view = _MenuView(page: this);
    if (header == null) return view;
    return Column(children: [header!(context), Expanded(child: view)]);
  }
}

class _MenuView extends StatefulWidget {
  const _MenuView({required this.page});
  final MenuPage page;

  @override
  State<_MenuView> createState() => _MenuViewState();
}

class _MenuViewState extends State<_MenuView> {
  double _dragAccum = 0;

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final s = AppScope.of(context);
    final t = s.theme.theme;
    final items = page.entries;
    return LayoutBuilder(builder: (context, box) {
      final rowH = (box.maxHeight / 7).clamp(30.0, 52.0);
      page._visible = math.max(1, (box.maxHeight / rowH).floor());
      page._ensureVisible(items.length);
      if (items.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(page.emptyHint,
                textAlign: TextAlign.center,
                style: TextStyle(color: t.screenText.withValues(alpha: 0.7), fontSize: rowH * 0.36)),
          ),
        );
      }
      final end = math.min(items.length, page._top + page._visible);
      final fontSize = rowH * 0.42;
      final showBar = items.length > page._visible;
      return Listener(
        // Mouse wheel / trackpad on desktop & web behave like the click wheel.
        onPointerSignal: (e) {
          if (e is PointerScrollEvent && e.scrollDelta.dy != 0) {
            s.nav.rotate(e.scrollDelta.dy > 0 ? 1 : -1);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (d) {
            _dragAccum -= d.delta.dy;
            while (_dragAccum.abs() >= rowH * 0.8) {
              final dir = _dragAccum > 0 ? 1 : -1;
              _dragAccum -= dir * rowH * 0.8;
              s.nav.rotate(dir);
            }
          },
          onVerticalDragEnd: (_) => _dragAccum = 0,
          child: Stack(children: [
            Column(children: [
              for (var i = page._top; i < end; i++)
                _Row(
                  entry: items[i],
                  height: rowH,
                  fontSize: fontSize,
                  selected: i == page.selected,
                  rightInset: showBar ? 10 : 0,
                  onTap: () {
                    page.selected = i;
                    s.nav.center();
                  },
                  onLong: items[i].onLong == null
                      ? null
                      : () {
                          page.selected = i;
                          s.nav.centerLong();
                        },
                ),
            ]),
            if (showBar)
              Positioned(
                right: 2,
                top: 2,
                bottom: 2,
                width: 6,
                child: _ScrollBar(top: page._top, visible: page._visible, total: items.length, color: t.screenText),
              ),
          ]),
        ),
      );
    });
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.entry,
    required this.height,
    required this.fontSize,
    required this.selected,
    required this.onTap,
    required this.rightInset,
    this.onLong,
  });

  final VoidCallback? onLong;

  final MenuEntry entry;
  final double height;
  final double fontSize;
  final bool selected;
  final VoidCallback onTap;
  final double rightInset;

  @override
  Widget build(BuildContext context) {
    final t = AppScope.of(context).theme.theme;
    final fg = selected ? t.highlightText : t.screenText;
    return Semantics(
      button: true,
      selected: selected,
      label: [entry.label, if (entry.detail != null) entry.detail!, if (entry.checked) 'selected'].join(', '),
      hint: entry.semanticHint ?? (onLong != null ? 'Long press for options' : null),
      onLongPress: onLong,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLong,
        child: Container(
          height: height,
          margin: EdgeInsets.only(right: rightInset),
          padding: EdgeInsets.symmetric(horizontal: height * 0.28),
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color.lerp(t.highlight, Colors.white, 0.18)!, t.highlight],
                  )
                : null,
          ),
          child: Row(children: [
            if (entry.icon != null) ...[
              Icon(entry.icon, size: fontSize * 1.1, color: fg),
              SizedBox(width: height * 0.2),
            ],
            if (entry.checked) ...[
              Icon(Icons.check_rounded, size: fontSize * 1.05, color: fg),
              SizedBox(width: height * 0.15),
            ],
            Expanded(
              // The name matters more than the value: two-thirds of the row.
              flex: 2,
              child: Text(
                entry.label,
                // Explanatory lines (nothing to select, no value) may use two
                // lines so they are not cut off; selectable rows stay one line.
                maxLines: entry.isInfo ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: fg,
                    fontSize: entry.isInfo ? fontSize * 0.78 : fontSize,
                    height: entry.isInfo ? 1.15 : null,
                    fontWeight: entry.isInfo ? FontWeight.w500 : FontWeight.w600),
              ),
            ),
            if (entry.detail != null)
              Flexible(
                child: Padding(
                  padding: EdgeInsets.only(left: height * 0.2),
                  child: Text(entry.detail!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: fg.withValues(alpha: 0.75), fontSize: fontSize * 0.85)),
                ),
              ),
            if (entry.swatch != null)
              Container(
                width: fontSize * 1.2,
                height: fontSize * 1.2,
                margin: EdgeInsets.only(left: height * 0.2),
                decoration: BoxDecoration(
                  color: entry.swatch,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: fg.withValues(alpha: 0.5)),
                ),
              ),
            if (entry.chevron) Icon(Icons.chevron_right_rounded, size: fontSize * 1.3, color: fg),
          ]),
        ),
      ),
    );
  }
}

class _ScrollBar extends StatelessWidget {
  const _ScrollBar({required this.top, required this.visible, required this.total, required this.color});
  final int top, visible, total;
  final Color color;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final h = box.maxHeight;
        final thumb = math.max(12.0, h * visible / total);
        final maxTop = math.max(1, total - visible);
        final y = (h - thumb) * (top / maxTop);
        return Stack(children: [
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: color.withValues(alpha: 0.35)),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Positioned(
            top: y,
            left: 0,
            right: 0,
            height: thumb,
            child: Container(
              decoration: BoxDecoration(color: color.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(3)),
            ),
          ),
        ]);
      });
}
