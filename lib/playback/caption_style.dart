import 'dart:math';

import 'package:flutter/widgets.dart';

import '../l10n/tr.dart';
import 'caption_size.dart';

/// The eight caption colors: the CEA-708 primaries Android's caption
/// settings and every TV offer (caption-style D1).
enum CaptionColor {
  white(Color(0xffffffff)),
  yellow(Color(0xffffff00)),
  green(Color(0xff00ff00)),
  cyan(Color(0xff00ffff)),
  blue(Color(0xff0000ff)),
  magenta(Color(0xffff00ff)),
  red(Color(0xffff0000)),
  black(Color(0xff000000));

  const CaptionColor(this.rgb);

  /// Opaque.
  final Color rgb;

  String get label => switch (this) {
        white => tr.captionColorWhite,
        yellow => tr.captionColorYellow,
        green => tr.captionColorGreen,
        cyan => tr.captionColorCyan,
        blue => tr.captionColorBlue,
        magenta => tr.captionColorMagenta,
        red => tr.captionColorRed,
        black => tr.captionColorBlack,
      };

  static CaptionColor? fromName(Object? name) => values.where((c) => c.name == name).firstOrNull;

  /// The nearest of the eight to [argb] by RGB distance (its alpha ignored).
  static CaptionColor nearest(int argb) {
    int d(CaptionColor c) {
      final r = ((argb >> 16) & 0xff) - (c.rgb.toARGB32() >> 16 & 0xff);
      final g = ((argb >> 8) & 0xff) - (c.rgb.toARGB32() >> 8 & 0xff);
      final b = (argb & 0xff) - (c.rgb.toARGB32() & 0xff);
      return r * r + g * g + b * b;
    }

    return values.reduce((a, b) => d(b) < d(a) ? b : a);
  }
}

/// The line drawn round the letters.
enum CaptionEdge {
  none,
  outline,
  dropShadow,
  raised,
  depressed;

  String get label => switch (this) {
        none => tr.captionEdgeNone,
        outline => tr.captionEdgeOutline,
        dropShadow => tr.captionEdgeDropShadow,
        raised => tr.captionEdgeRaised,
        depressed => tr.captionEdgeDepressed,
      };

  static CaptionEdge? fromName(Object? name) => values.where((e) => e.name == name).firstOrNull;
}

/// The four fonts: the app's own, and the generic families Android, Linux
/// (fontconfig aliases) and browsers all resolve.
enum CaptionFont {
  standard(null),
  sansSerif('sans-serif'),
  serif('serif'),
  monospace('monospace');

  const CaptionFont(this.family);

  /// The family to ask for; null keeps the app's.
  final String? family;

  String get label => switch (this) {
        standard => tr.captionFontDefault,
        sansSerif => tr.captionFontSans,
        serif => tr.captionFontSerif,
        monospace => tr.captionFontMono,
      };

  static CaptionFont? fromName(Object? name) => values.where((f) => f.name == name).firstOrNull;
}

/// The text opacities, in percent, opaque first.
const captionTextOpacities = [100, 75, 50, 25];

/// The background opacities, in percent, none first.
const captionBackgroundOpacities = [0, 25, 50, 75, 100];

int _nearestStep(List<int> steps, num percent) =>
    steps.reduce((a, b) => (b - percent).abs() < (a - percent).abs() ? b : a);

/// A concrete look: what [CaptionText] draws.
@immutable
class CaptionLook {
  const CaptionLook({
    this.textColor = CaptionColor.white,
    this.textOpacity = 100,
    this.backgroundColor = CaptionColor.black,
    this.backgroundOpacity = 75,
    this.edge = CaptionEdge.none,
    this.font = CaptionFont.standard,
    this.backgroundAlpha,
  });

  final CaptionColor textColor;

  /// Percent, one of [captionTextOpacities].
  final int textOpacity;
  final CaptionColor backgroundColor;

  /// Percent, one of [captionBackgroundOpacities].
  final int backgroundOpacity;
  final CaptionEdge edge;
  final CaptionFont font;

  /// An exact background alpha (0–255) in place of [backgroundOpacity]:
  /// only Default's 67% box (`0xaa`), as captions always looked.
  final int? backgroundAlpha;

  /// Default: white on a 67% black box, as captions looked before styles.
  static const standard = CaptionLook(backgroundOpacity: 75, backgroundAlpha: 0xaa);

  static int _alpha(int percent) => (percent * 255 / 100).round();

  Color get text => textColor.rgb.withAlpha(_alpha(textOpacity));

  Color get background => backgroundColor.rgb.withAlpha(backgroundAlpha ?? _alpha(backgroundOpacity));

  /// Black, or white round black text, as opaque as the text.
  Color get edgeColor =>
      (textColor == CaptionColor.black ? CaptionColor.white : CaptionColor.black).rgb.withAlpha(_alpha(textOpacity));

  /// The lit side of Raised and Depressed: the other of black and white.
  Color get edgeLight =>
      (textColor == CaptionColor.black ? CaptionColor.black : CaptionColor.white).rgb.withAlpha(_alpha(textOpacity));

  /// The same look as a Custom style, its parts on the options' steps
  /// (Default's 67% box becomes 75%).
  CaptionStyle toCustom() => CaptionStyle.custom(CaptionLook(
      textColor: textColor,
      textOpacity: textOpacity,
      backgroundColor: backgroundColor,
      backgroundOpacity: backgroundOpacity,
      edge: edge,
      font: font));

  /// Another part changed; [backgroundAlpha] kept while the background is.

  CaptionLook copyWith(
          {CaptionColor? textColor,
          int? textOpacity,
          CaptionColor? backgroundColor,
          int? backgroundOpacity,
          CaptionEdge? edge,
          CaptionFont? font}) =>
      CaptionLook(
        textColor: textColor ?? this.textColor,
        textOpacity: textOpacity ?? this.textOpacity,
        backgroundColor: backgroundColor ?? this.backgroundColor,
        backgroundOpacity: backgroundOpacity ?? this.backgroundOpacity,
        edge: edge ?? this.edge,
        font: font ?? this.font,
        backgroundAlpha: backgroundColor == null && backgroundOpacity == null ? backgroundAlpha : null,
      );

  Map<String, Object?> toJson() => {
        'textColor': textColor.name,
        'textOpacity': textOpacity,
        'backgroundColor': backgroundColor.name,
        'backgroundOpacity': backgroundOpacity,
        'edge': edge.name,
        'font': font.name,
        'backgroundAlpha': ?backgroundAlpha,
      };

  /// Null when any part is missing or unknown.
  static CaptionLook? fromJson(Object? json) {
    if (json is! Map) return null;
    final text = CaptionColor.fromName(json['textColor']);
    final background = CaptionColor.fromName(json['backgroundColor']);
    final edge = CaptionEdge.fromName(json['edge']);
    final font = CaptionFont.fromName(json['font']);
    final textOpacity = json['textOpacity'];
    final backgroundOpacity = json['backgroundOpacity'];
    if (text == null || background == null || edge == null || font == null) return null;
    if (!captionTextOpacities.contains(textOpacity) || !captionBackgroundOpacities.contains(backgroundOpacity)) return null;
    final alpha = json['backgroundAlpha'];
    return CaptionLook(
        backgroundAlpha: alpha is int && alpha >= 0 && alpha <= 255 ? alpha : null,
        textColor: text,
        textOpacity: textOpacity as int,
        backgroundColor: background,
        backgroundOpacity: backgroundOpacity as int,
        edge: edge,
        font: font);
  }

  /// Android's caption style (CaptioningManager's user style, as
  /// `MainActivity.captionStyle` sends it) on the nearest options (D3); null
  /// when there's none. A part the system leaves unset is Default's.
  static CaptionLook? fromSystem(Object? map) {
    if (map is! Map) return null;
    int? color(String key) => map['${key}Set'] == false ? null : (map[key] is int ? map[key] as int : null);
    int alphaPercent(int argb) => ((argb >>> 24) & 0xff) * 100 ~/ 255;
    var look = standard;
    final fore = color('foreground');
    if (fore != null) {
      look = look.copyWith(
          textColor: CaptionColor.nearest(fore), textOpacity: _nearestStep(captionTextOpacities, alphaPercent(fore)));
    }
    var back = color('background');
    final window = color('window');
    // A clear background with a window color: the window is the box.
    if (back != null && (back >>> 24) == 0 && window != null && (window >>> 24) != 0) back = window;
    if (back != null) {
      look = look.copyWith(
          backgroundColor: CaptionColor.nearest(back),
          backgroundOpacity: _nearestStep(captionBackgroundOpacities, alphaPercent(back)));
    }
    final edge = switch (map['edgeType']) {
      1 => CaptionEdge.outline,
      2 => CaptionEdge.dropShadow,
      3 => CaptionEdge.raised,
      4 => CaptionEdge.depressed,
      _ => CaptionEdge.none,
    };
    final typeface = map['typeface'];
    final font = typeface is! String || typeface.isEmpty
        ? CaptionFont.standard
        : typeface.contains('mono')
            ? CaptionFont.monospace
            : typeface.contains('serif') && !typeface.contains('sans')
                ? CaptionFont.serif
                : CaptionFont.sansSerif;
    return look.copyWith(edge: edge, font: font);
  }

  @override
  bool operator ==(Object other) =>
      other is CaptionLook &&
      other.textColor == textColor &&
      other.textOpacity == textOpacity &&
      other.backgroundColor == backgroundColor &&
      other.backgroundOpacity == backgroundOpacity &&
      other.backgroundAlpha == backgroundAlpha &&
      other.edge == edge &&
      other.font == font;

  @override
  int get hashCode => Object.hash(textColor, textOpacity, backgroundColor, backgroundOpacity, backgroundAlpha, edge, font);

  @override
  String toString() => 'CaptionLook(${textColor.name} $textOpacity% on ${backgroundColor.name} '
      '${backgroundAlpha == null ? '$backgroundOpacity%' : 'a$backgroundAlpha'}, ${edge.name}, ${font.name})';
}

/// The presets, in the order the controls show them.
enum CaptionPreset {
  /// Android's caption style (Default where there's none).
  system,

  /// Default: white on a 67% black box.
  standard,
  whiteOnBlack,
  blackOnWhite,
  yellowOnBlack,
  yellowOnBlue,
  custom;

  String get label => switch (this) {
        system => tr.captionUseSystemStyle,
        standard => tr.captionPresetDefault,
        whiteOnBlack => tr.captionWhiteOnBlack,
        blackOnWhite => tr.captionBlackOnWhite,
        yellowOnBlack => tr.captionYellowOnBlack,
        yellowOnBlue => tr.captionYellowOnBlue,
        custom => tr.captionCustom,
      };

  static CaptionPreset? fromName(Object? name) => values.where((p) => p.name == name).firstOrNull;
}

/// A profile's chosen caption style (caption-style D1): a preset, or Custom
/// with its parts.
@immutable
class CaptionStyle {
  const CaptionStyle(this.preset) : look = null, assert(preset != CaptionPreset.custom);
  const CaptionStyle.custom(CaptionLook this.look) : preset = CaptionPreset.custom;

  final CaptionPreset preset;

  /// Custom's parts; null for a preset.
  final CaptionLook? look;

  static const system = CaptionStyle(CaptionPreset.system);
  static const standard = CaptionStyle(CaptionPreset.standard);

  /// A preset's fixed look; null for [CaptionPreset.system] and Custom.
  static CaptionLook? presetLook(CaptionPreset preset) => switch (preset) {
        CaptionPreset.standard => CaptionLook.standard,
        CaptionPreset.whiteOnBlack => const CaptionLook(backgroundOpacity: 100),
        CaptionPreset.blackOnWhite =>
          const CaptionLook(textColor: CaptionColor.black, backgroundColor: CaptionColor.white, backgroundOpacity: 100),
        CaptionPreset.yellowOnBlack => const CaptionLook(textColor: CaptionColor.yellow, backgroundOpacity: 100),
        CaptionPreset.yellowOnBlue =>
          const CaptionLook(textColor: CaptionColor.yellow, backgroundColor: CaptionColor.blue, backgroundOpacity: 100),
        CaptionPreset.system || CaptionPreset.custom => null,
      };

  /// What to draw: Custom's parts, a preset's look, or for [system] the
  /// system's style, Default where there's none.
  CaptionLook resolve(CaptionLook? systemStyle) =>
      look ?? presetLook(preset) ?? systemStyle ?? CaptionLook.standard;

  /// The style a profile that hasn't chosen (null) or chose [style] has in
  /// force.
  static CaptionLook resolveChosen(CaptionStyle? style, CaptionLook? systemStyle) =>
      (style ?? system).resolve(systemStyle);

  Map<String, Object?> toJson() => {'preset': preset.name, if (look != null) ...look!.toJson()};

  /// The look of [style] where there's no system style (the web player): a
  /// profile following the system's gets Default (web-player D6).
  static Map<String, Object?> lookJson(CaptionStyle? style) => resolveChosen(style, null).toJson();

  /// Null (not chosen) when missing or holding anything unknown.
  static CaptionStyle? fromJson(Object? json) {
    if (json is! Map) return null;
    final preset = CaptionPreset.fromName(json['preset']);
    if (preset == null) return null;
    if (preset != CaptionPreset.custom) return CaptionStyle(preset);
    final look = CaptionLook.fromJson(json);
    return look == null ? null : CaptionStyle.custom(look);
  }

  @override
  bool operator ==(Object other) => other is CaptionStyle && other.preset == preset && other.look == look;

  @override
  int get hashCode => Object.hash(preset, look);

  @override
  String toString() => look == null ? preset.name : 'custom $look';
}

/// Around the caption text, inside the box the picture is in.
const captionPadding = EdgeInsets.fromLTRB(16, 0, 16, 24);

/// How much captions shrink in a box smaller than the canvas (the guide's
/// preview, the portrait picture); never more than 1.
double captionBoxScale(Size box) => sqrt((box.width * box.height / (1920 * 1080)).clamp(0.0, 1.0));

/// Text captions in [look] at [size] × [boxScale], centred, one box behind
/// each line (caption-style D2): the one renderer on every player.
class CaptionText extends StatelessWidget {
  const CaptionText(this.lines, {super.key, required this.look, required this.size, this.boxScale = 1});

  final List<String> lines;
  final CaptionLook look;
  final CaptionSize size;
  final double boxScale;

  /// The text style of [look] at [fontSize], with its edge's shadows; the
  /// outline is a separate stroke pass ([build]).
  static TextStyle styleOf(CaptionLook look, double fontSize) {
    final edge = look.edgeColor;
    final light = look.edgeLight;
    final u = fontSize / 100;
    return TextStyle(
      height: 1.4,
      fontSize: fontSize,
      letterSpacing: 0,
      wordSpacing: 0,
      fontFamily: look.font.family,
      fontWeight: FontWeight.normal,
      color: look.text,
      shadows: switch (look.edge) {
        CaptionEdge.dropShadow => [Shadow(color: edge, offset: Offset(6 * u, 6 * u), blurRadius: 2 * u)],
        CaptionEdge.raised => [
            Shadow(color: light, offset: Offset(-3 * u, -3 * u)),
            Shadow(color: edge, offset: Offset(3 * u, 3 * u)),
          ],
        CaptionEdge.depressed => [
            Shadow(color: edge, offset: Offset(-3 * u, -3 * u)),
            Shadow(color: light, offset: Offset(3 * u, 3 * u)),
          ],
        CaptionEdge.none || CaptionEdge.outline => null,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final line in lines)
        if (line.trim().isNotEmpty) line.trim(),
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    final text = shown.join('\n');
    final style = styleOf(look, size.px * boxScale);
    final background = look.background;
    final boxed = background.a == 0 ? null : (Paint()..color = background);
    Widget layer(TextStyle s) => Text(text, style: s, textAlign: TextAlign.center, textScaler: TextScaler.noScaling);
    if (look.edge != CaptionEdge.outline) {
      return layer(boxed == null ? style : style.copyWith(background: boxed));
    }
    // Outline: a stroked copy under the fill, the box under both.
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = style.fontSize! * 0.08
      ..strokeJoin = StrokeJoin.round
      ..color = look.edgeColor;
    return Stack(
      alignment: Alignment.center,
      children: [
        layer(style.copyWith(color: null, foreground: stroke, background: boxed)),
        layer(style),
      ],
    );
  }
}

/// Text captions over the picture: bottom centre in the space given, inside
/// [captionPadding], shrunk with a box smaller than the canvas. The players
/// draw their text cues with it.
class CaptionOverlay extends StatelessWidget {
  const CaptionOverlay(this.lines, {super.key, required this.look, required this.size});

  final List<String> lines;
  final CaptionLook look;
  final CaptionSize size;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => Padding(
          padding: captionPadding,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: CaptionText(lines, look: look, size: size, boxScale: captionBoxScale(constraints.biggest)),
          ),
        ),
      );
}
