import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n/tr.dart';
import '../platform/platform_info.dart';
import '../playback/caption_size.dart';
import '../playback/caption_style.dart';
import '../theme/tv_theme.dart';
import 'widgets/side_scroll_row.dart';
import 'widgets/tv_focus.dart';

/// The presets in the order the controls show them: Use system style on
/// Android only, Default, the four presets, Custom.
List<CaptionPreset> get captionPresetChoices => [
      for (final p in CaptionPreset.values)
        if (p != CaptionPreset.system || PlatformInfo.isAndroid) p,
    ];

/// The Style row (caption-style D5): one radio row of the presets, the style
/// in force selected; choosing one saves and applies it at once. With
/// [onCustomize], a Customize button after them.
class CaptionStylePresets extends StatelessWidget {
  const CaptionStylePresets({super.key, required this.app, this.onCustomize});

  final AppState app;
  final VoidCallback? onCustomize;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app.captionLook,
        builder: (context, _) {
          final selected = app.captionPreset;
          return CaptionRadioRow(
            children: [
              for (final p in captionPresetChoices)
                TvToggle(
                  key: ValueKey('caption-preset-${p.name}'),
                  label: p.label,
                  radio: true,
                  on: p == selected,
                  onPressed: () => app.setCaptionPreset(p),
                ),
              if (onCustomize != null)
                TvButton(key: const ValueKey('caption-customize'), label: tr.captionCustomize, icon: Icons.tune, onPressed: onCustomize),
            ],
          );
        },
      );
}

/// One row of choices on a single line, scrolled sideways as focus moves
/// along it, so Up and Down always move between rows and Left and Right
/// within one (caption-style D5).
class CaptionRadioRow extends StatefulWidget {
  const CaptionRadioRow({super.key, required this.children});

  final List<Widget> children;

  @override
  State<CaptionRadioRow> createState() => _CaptionRadioRowState();
}

class _CaptionRadioRowState extends State<CaptionRadioRow> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // Pointer arrows when the choices don't all fit (pointer-focus).
  @override
  Widget build(BuildContext context) => SideScrollRow(
        controller: _scroll,
        fade: context.guide.panel,
        child: SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          // Clipped to the panel: choices scrolled out of view don't draw past
          // its edge. The padding keeps a focused choice's ring and glow inside it.
          clipBehavior: Clip.hardEdge,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, child) in widget.children.indexed) ...[
                if (i > 0) const SizedBox(width: 12),
                child,
              ],
            ],
          ),
        ),
      );
}

/// A line drawn in the style and size in force, for when nothing is
/// captioned at that moment.
class CaptionSample extends StatelessWidget {
  const CaptionSample({super.key, required this.app, this.scale = 1});

  final AppState app;
  final double scale;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app.captionLook, app.captionSize]),
        builder: (context, _) => SizedBox(
          // As tall as Extra large, so the rows below don't move.
          height: CaptionSize.extraLarge.px * 1.4 * scale,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: CaptionText([tr.sampleCaption], look: app.captionLook.value, size: app.captionSize.value, boxScale: scale),
          ),
        ),
      );
}

/// Every Custom part, a labelled radio row each (caption-style D5). Changing
/// one makes the style Custom, starting from the look in force, saved and
/// applied at once.
class CaptionStyleParts extends StatelessWidget {
  const CaptionStyleParts({super.key, required this.app, this.autofocus = false});

  final AppState app;

  /// Focus starts on the text color in force (the panel).
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    Widget part<T>(String title, String id, List<T> values, T selected, String Function(T) label, CaptionLook Function(CaptionLook, T) set,
            {bool first = false}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: g.display(24, weight: FontWeight.w700)),
              const SizedBox(height: 10),
              CaptionRadioRow(
                children: [
                  for (final v in values)
                    TvToggle(
                      key: ValueKey('caption-$id-$v'),
                      label: label(v),
                      radio: true,
                      on: v == selected,
                      autofocus: first && autofocus && v == selected,
                      onPressed: () => app.setCaptionPart((look) => set(look, v)),
                    ),
                ],
              ),
            ],
          ),
        );
    return ListenableBuilder(
      listenable: app.captionLook,
      builder: (context, _) {
        final look = app.captionLook.value;
        String color(CaptionColor c) => c.label;
        String percent(int p) => tr.captionPercent(p);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            part(tr.captionTextColor, 'text', CaptionColor.values, look.textColor, color, (l, v) => l.copyWith(textColor: v),
                first: true),
            part(tr.captionTextOpacity, 'textOpacity', captionTextOpacities, look.textOpacity, percent,
                (l, v) => l.copyWith(textOpacity: v)),
            part(tr.captionBackgroundColor, 'background', CaptionColor.values, look.backgroundColor, color,
                (l, v) => l.copyWith(backgroundColor: v)),
            part(tr.captionBackgroundOpacity, 'backgroundOpacity', captionBackgroundOpacities, look.backgroundOpacity, percent,
                (l, v) => l.copyWith(backgroundOpacity: v)),
            part(tr.captionEdge, 'edge', CaptionEdge.values, look.edge, (e) => e.label, (l, v) => l.copyWith(edge: v)),
            part(tr.captionFont, 'font', CaptionFont.values, look.font, (f) => f.label, (l, v) => l.copyWith(font: v)),
          ],
        );
      },
    );
  }
}

/// The style panel (caption-style D5): a side panel over the playing
/// picture, leaving the bottom-centre captions in view, with a sample line
/// and every Custom part. Changes show on the captions as they're made;
/// Back closes it.
Future<void> showCaptionStylePanel(BuildContext context, AppState app) => showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: tr.captionStyleTitle,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (context, _, _) => CaptionStylePanel(app: app),
    );

class CaptionStylePanel extends StatelessWidget {
  const CaptionStylePanel({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final width = (MediaQuery.sizeOf(context).width * 0.36).clamp(420.0, 720.0);
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Material(
        key: const ValueKey('caption-style-panel'),
        color: g.panel.withValues(alpha: 0.94),
        child: SizedBox(
          width: width,
          height: double.infinity,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: FocusTraversalGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr.captionStyleTitle, style: g.display(40, weight: FontWeight.w800)),
                    const SizedBox(height: 14),
                    CaptionSample(app: app, scale: width / 1100),
                    const SizedBox(height: 20),
                    CaptionStyleParts(app: app, autofocus: true),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
