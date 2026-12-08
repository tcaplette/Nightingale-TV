import 'package:flutter/material.dart';

import '../../l10n/tr.dart';
import '../../theme/tv_theme.dart';
import 'tv_focus.dart';

/// Where the viewer watches: the guide (live channels) or On Demand
/// (on-demand-navigation D1–D3).
enum Destination { guide, onDemand }

extension on Destination {
  String get label => switch (this) {
        Destination.guide => tr.guide2,
        Destination.onDemand => tr.onDemandTitle,
      };

  IconData get icon => switch (this) {
        Destination.guide => Icons.live_tv,
        Destination.onDemand => Icons.video_library,
      };
}

/// The landscape **Guide | On Demand** switch: in the guide's header, in
/// place of its title, and in the On Demand screen's title bar.
///
/// In the guide, whose header keeps its own highlight (keys there move the
/// guide, not focus), [highlighted] says which segment has it and [onHover]
/// moves it with the pointer. With [focusable], each segment is a real focus
/// stop instead (the On Demand screen's title bar).
class DestinationSwitch extends StatelessWidget {
  const DestinationSwitch({
    super.key,
    required this.selected,
    required this.onSelect,
    this.highlighted,
    this.onHover,
    this.focusable = false,
  });

  final Destination selected;
  final ValueChanged<Destination> onSelect;

  /// The segment with the header's highlight, if any.
  final Destination? highlighted;
  final ValueChanged<Destination>? onHover;
  final bool focusable;

  /// The space between the segments.
  static const gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: g.panel.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(g.radius * 2 + 4),
        border: Border.all(color: g.cellBorder, width: 2),
      ),
      // Apart, so a focused segment never fuses with the selected one
      // (menu-reorganization D9).
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final (i, d) in Destination.values.indexed) ...[
          if (i > 0) const SizedBox(width: gap),
          _segment(context, d),
        ],
      ]),
    );
  }

  Widget _segment(BuildContext context, Destination d) {
    final key = ValueKey('destination:${d.name}');
    Widget look(bool lit) => _Segment(destination: d, selected: d == selected, lit: lit);
    if (focusable) {
      return Semantics(
        key: key,
        button: true,
        selected: d == selected,
        child: TvFocusable(onPressed: () => onSelect(d), builder: (_, focused) => look(focused)),
      );
    }
    return Semantics(
      key: key,
      button: true,
      selected: d == selected,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => onHover?.call(d),
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onSelect(d), child: look(highlighted == d)),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({required this.destination, required this.selected, required this.lit});

  final Destination destination;
  final bool selected;

  /// It has the focus highlight.
  final bool lit;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    // Lit: the app's one focus look. Selected and not lit: accent text with
    // an underline, no fill, so only a lit segment is ever solid (D9).
    final fg = lit ? g.onFocus : (selected ? g.accent : g.text);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
      decoration: BoxDecoration(
        color: lit ? g.focus : Colors.transparent,
        borderRadius: BorderRadius.circular(g.radius * 2),
        border: Border.all(color: lit ? Colors.white : Colors.transparent, width: 2),
        boxShadow: lit ? [BoxShadow(color: g.focus.withValues(alpha: 0.45), blurRadius: 18)] : null,
      ),
      child: IntrinsicWidth(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(destination.icon, size: 28, color: fg),
          const SizedBox(width: 10),
          Text(destination.label, maxLines: 1, style: g.display(28, weight: FontWeight.w800, color: fg)),
        ]),
        const SizedBox(height: 3),
        // The underline marks the selected segment; its room is kept on the
        // other, so the two stay the same height.
        Container(
          key: selected && !lit ? const ValueKey('destination-underline') : null,
          height: 3,
          decoration: BoxDecoration(
            color: selected && !lit ? g.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ]),
      ),
    );
  }
}

/// The portrait **Guide | On Demand** bar along the bottom of the watch
/// screen and the On Demand screen (portrait-layout, on-demand-navigation
/// D3): icon and label, touch-sized, clear of the system's navigation area.
class DestinationBar extends StatelessWidget {
  const DestinationBar({super.key, required this.selected, required this.onSelect});

  final Destination selected;
  final ValueChanged<Destination> onSelect;

  /// The bar's height above the safe area.
  static const height = 96.0;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Material(
      color: g.header,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: SizedBox(
          height: height,
          child: Row(children: [
            for (final d in Destination.values)
              Expanded(
                child: Semantics(
                  key: ValueKey('destination-bar:${d.name}'),
                  button: true,
                  selected: d == selected,
                  excludeSemantics: true,
                  label: d.label,
                  onTap: () => onSelect(d),
                  child: InkWell(
                    onTap: () => onSelect(d),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                        decoration: BoxDecoration(
                          color: d == selected ? g.accent : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(d.icon, size: 34, color: d == selected ? g.onFocus : g.textDim),
                      ),
                      const SizedBox(height: 4),
                      Text(d.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: g.body(24, weight: d == selected ? FontWeight.w800 : FontWeight.w600, color: d == selected ? g.accent : g.textDim)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
