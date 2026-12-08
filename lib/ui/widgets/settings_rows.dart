import 'dart:math';

import 'package:flutter/material.dart';

import '../../theme/tv_theme.dart';
import 'screen_layout.dart';
import 'tv_focus.dart';

/// A settings row (menu-reorganization D3): its icon and label at the start,
/// its value in dimmer text at the end, and a chevron when it opens a page.
/// The menu, its category pages and the channel editor are built of these.
///
/// Built on [TvFocusable], so a moving pointer focuses it, it scrolls itself
/// into view and stays alive while focused, as buttons do; OK, a click and a
/// tap press it. Focused, it has the app's one focus look, [TvButton]'s.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.label,
    this.icon,
    this.value,
    this.chevron = false,
    this.badge = 0,
    this.danger = false,
    this.locked = false,
    this.onPressed,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChanged,
    this.trailing,
  });

  final String label;
  final IconData? icon;

  /// The setting's current value, if it has one.
  final String? value;

  /// It opens a page.
  final bool chevron;

  /// A count in a pill after the label (waiting shares); none at 0.
  final int badge;

  /// Deletes, resets or signs out: drawn in red.
  final bool danger;

  /// Needs a grown-up's PIN first (a kid profile): a lock in place of the icon.
  final bool locked;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool autofocus;
  final ValueChanged<bool>? onFocusChanged;

  /// Drawn at the end, after the value (a switch).
  final Widget Function(BuildContext context, bool focused)? trailing;

  /// The row's height in the TV layout (taller when its label wraps); upright
  /// it's at least [minUpright]. 76, not 88, so the menu's ten top-level rows
  /// and the Channels page fit on a 1080p screen without scrolling.
  static const height = 76.0;
  static const minUpright = 76.0;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final portrait = ScreenLayout.of(context).isPortrait;
    return TvFocusable(
      onPressed: onPressed,
      autofocus: autofocus,
      focusNode: focusNode,
      onFocusChanged: onFocusChanged,
      builder: (context, focused) {
        final fg = focused ? g.onFocus : (danger ? g.nowLine : (onPressed == null ? g.textDim : g.text));
        final dim = focused ? g.onFocus.withValues(alpha: 0.75) : g.textDim;
        final shownIcon = locked ? Icons.lock : icon;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          constraints: BoxConstraints(minHeight: portrait ? minUpright : height),
          padding: const EdgeInsetsDirectional.fromSTEB(28, 8, 20, 8),
          decoration: BoxDecoration(
            color: focused ? (danger ? g.nowLine : g.focus) : g.cell,
            borderRadius: BorderRadius.circular(g.radius * 2),
            border: Border.all(color: focused ? Colors.white : g.cellBorder, width: 2),
            boxShadow: focused ? [BoxShadow(color: g.focus.withValues(alpha: 0.45), blurRadius: 18)] : null,
          ),
          child: Row(
            children: [
              if (shownIcon != null) ...[
                Icon(shownIcon, size: 32, color: fg),
                const SizedBox(width: 20),
              ],
              Expanded(
                child: _LabelAndValue(
                  label: label,
                  value: value,
                  badge: badge,
                  labelStyle: g.display(30, weight: FontWeight.w600, color: fg),
                  valueStyle: g.body(28, color: dim),
                  badgeColor: g.nowLine,
                  badgeStyle: g.display(26, weight: FontWeight.w800, color: Colors.white),
                ),
              ),
              if (trailing case final trailing?) ...[
                const SizedBox(width: 16),
                trailing(context, focused),
              ],
              if (chevron) ...[
                const SizedBox(width: 8),
                Icon(Icons.chevron_right, size: 40, color: dim),
              ] else
                const SizedBox(width: 8),
            ],
          ),
        );
      },
    );
  }
}

/// The label, then the value at the far end. The label has priority: it
/// keeps its whole width if it can and wraps to a second line before the
/// value is shortened, so a long German label stays readable.
class _LabelAndValue extends StatelessWidget {
  const _LabelAndValue({
    required this.label,
    required this.value,
    required this.badge,
    required this.labelStyle,
    required this.valueStyle,
    required this.badgeColor,
    required this.badgeStyle,
  });

  final String label;
  final String? value;
  final int badge;
  final TextStyle labelStyle;
  final TextStyle valueStyle;
  final Color badgeColor;
  final TextStyle badgeStyle;

  static const _gap = 24.0;

  TextPainter _painter(BuildContext context, String text, TextStyle style, int lines) => TextPainter(
        text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
        textDirection: Directionality.of(context),
        locale: Localizations.maybeLocaleOf(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: lines,
      );

  double _width(BuildContext context, String text, TextStyle style) {
    final painter = _painter(context, text, style, 1)..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble() + 1;
  }

  /// Whether [text] fits in [width] on two lines.
  bool _fits(BuildContext context, String text, TextStyle style, double width) {
    final painter = _painter(context, text, style, 2)..layout(maxWidth: max(0, width));
    final fits = !painter.didExceedMaxLines;
    painter.dispose();
    return fits;
  }

  @override
  Widget build(BuildContext context) {
    final badgeWidget = badge > 0
        ? Padding(
            padding: const EdgeInsetsDirectional.only(start: 14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(40)),
              child: Text('$badge', style: badgeStyle),
            ),
          )
        : null;
    final value = this.value;
    Widget labelText(int lines) =>
        Text(label, maxLines: lines, overflow: TextOverflow.ellipsis, style: labelStyle);
    if (value == null || value.isEmpty) {
      return Row(children: [Flexible(child: labelText(2)), ?badgeWidget]);
    }
    return LayoutBuilder(builder: (context, box) {
      final room = box.maxWidth - _gap - (badge > 0 ? 70 : 0);
      // No room at all while a row is squeezed to nothing (a turn's first
      // frame): nothing to show until it has some.
      if (room <= 0) return const SizedBox.shrink();
      final labelWidth = _width(context, label, labelStyle);
      final valueWidth = _width(context, value, valueStyle);
      // Both fit on a line; else they share the row by their widths, each
      // wrapping to a second line, the label keeping 40–70% of it.
      final labelRoom = labelWidth + valueWidth <= room
          ? labelWidth
          : min(labelWidth, (room * labelWidth / (labelWidth + valueWidth)).clamp(min(labelWidth, room * 0.4), room * 0.7).toDouble());
      // Too narrow for both side by side (a German value on a small phone):
      // the value goes under the label, as phone settings show it.
      if (!_fits(context, label, labelStyle, labelRoom) || !_fits(context, value, valueStyle, room - labelRoom)) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [Flexible(child: labelText(2)), ?badgeWidget]),
            const SizedBox(height: 2),
            Text(value, maxLines: 3, overflow: TextOverflow.ellipsis, style: valueStyle),
          ],
        );
      }
      return Row(
        children: [
          SizedBox(width: max(0, labelRoom), child: labelText(2)),
          ?badgeWidget,
          const SizedBox(width: _gap),
          Expanded(
            child: Text(value,
                maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: valueStyle),
          ),
        ],
      );
    });
  }
}

/// A row for a setting that's on or off: a switch at its end, flipped at
/// once by OK, a click or a tap.
class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.label,
    required this.on,
    required this.onChanged,
    this.icon,
    this.locked = false,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChanged,
  });

  final String label;
  final bool on;
  final ValueChanged<bool>? onChanged;
  final IconData? icon;
  final bool locked;
  final FocusNode? focusNode;
  final bool autofocus;
  final ValueChanged<bool>? onFocusChanged;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final onChanged = this.onChanged;
    return Semantics(
      toggled: on,
      child: SettingsRow(
        label: label,
        icon: icon,
        locked: locked,
        focusNode: focusNode,
        autofocus: autofocus,
        onFocusChanged: onFocusChanged,
        onPressed: onChanged == null ? null : () => onChanged(!on),
        trailing: (context, focused) {
          final track = on ? (focused ? g.onFocus : g.accent) : (focused ? g.onFocus.withValues(alpha: 0.35) : g.cellBorder);
          final thumb = on ? (focused ? g.focus : g.onFocus) : (focused ? g.focus : g.text);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 76,
            height: 42,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(21)),
            alignment: on ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: thumb, shape: BoxShape.circle),
            ),
          );
        },
      ),
    );
  }
}

/// A page's section: a small accent heading, then its rows 12 apart, and
/// 24 units before the next section.
class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key, this.title, required this.children, this.last = false});

  final String? title;
  final List<Widget> children;

  /// No room after it.
  final bool last;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final title = this.title;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8, bottom: 8),
              child: Text(title.toUpperCase(), style: g.display(24, weight: FontWeight.w800, color: g.accent)),
            ),
          for (final (i, row) in children.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            row,
          ],
        ],
      ),
    );
  }
}

/// A picker for a setting with a fixed set of choices (D3): [title], the
/// setting's [help] under it, then every choice as a radio with the current
/// one ([selected]) focused. Returns the pick in a record (so a null choice,
/// such as "Main setting", can be picked), or null on Back.
Future<(T,)?> showChoicePicker<T>(
  BuildContext context, {
  required String title,
  String? help,
  required List<T> choices,
  required T selected,
  required String Function(T choice) label,
  Key Function(T choice)? keyOf,
}) =>
    showDialog<(T,)>(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) {
        final g = context.guide;
        final padding = dialogPadding(context);
        return Dialog(
          backgroundColor: g.panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(g.radius * 2),
            side: BorderSide(color: g.cellBorder, width: 2),
          ),
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
              child: SizedBox(
                width: dialogWidth(context, 820, padding: padding),
                child: FocusTraversalGroup(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: g.display(48, weight: FontWeight.w800)),
                      if (help != null) ...[
                        const SizedBox(height: 12),
                        Text(help, style: g.body(26, color: g.textDim)),
                      ],
                      const SizedBox(height: 24),
                      Flexible(
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            for (final choice in choices)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TvToggle(
                                    key: keyOf?.call(choice),
                                    label: label(choice),
                                    radio: true,
                                    on: choice == selected,
                                    autofocus: choice == selected,
                                    onPressed: () => Navigator.pop(context, (choice,)),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
