import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_scope.dart';
import '../app_state.dart';
import '../channels/channel.dart';
import '../icons/custom_icons.dart';
import '../platform/device_images.dart';
import '../platform/platform_info.dart';
import '../playback/device_effects.dart';
import '../theme/tv_theme.dart';
import 'device_image_picker_screen.dart';
import 'menu_screen.dart';
import 'widgets/broadcast_cards.dart';
import 'widgets/crt_effects.dart';
import 'widgets/overlay_style.dart';
import 'widgets/retro_frame.dart';
import 'widgets/screen_layout.dart';
import 'widgets/settings_rows.dart';
import 'widgets/tv_focus.dart';
import '../l10n/tr.dart';

/// Said wherever these settings are changed.
String get retroExportNote => tr.theseSettingsApply;

/// A picture for a full-screen use (an offline card, a surround): the file
/// picker, or the device's own pictures on a TV with none. Its name in the
/// custom logos folder, or null when none was picked.
Future<String?> pickFullScreenImage(BuildContext context) async {
  final icons = AppScope.read(context).icons;
  if (PlatformInfo.isAndroid && !await DeviceImages.hasDocumentPicker()) {
    if (!context.mounted) return null;
    // Android TVs have no document picker: the device's own pictures.
    final image = await Navigator.of(context)
        .push<DeviceImage>(MaterialPageRoute(builder: (_) => const DeviceImagePickerScreen()));
    if (image == null) return null;
    final Uint8List bytes;
    try {
      bytes = await DeviceImages.read(image, limit: CustomIconStore.maxSourceBytes);
    } on PlatformException {
      throw CustomIconException(tr.couldntReadThat);
    }
    return icons.importOfflineBytes(bytes, image.name);
  }
  return icons.pickAndImportOffline();
}

/// One setting's heading and radio buttons.
class RetroRadios<T> extends StatelessWidget {
  const RetroRadios({
    super.key,
    required this.title,
    required this.values,
    required this.selected,
    required this.label,
    required this.onPick,
    this.autofocus = false,
    this.note,
    this.disabled = false,
  });

  final String title;
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onPick;
  final bool autofocus;

  /// Under the heading ("Not available on this device").
  final String? note;

  /// Shown but not selectable.
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: g.display(24, weight: FontWeight.w800, color: disabled ? g.textDim : g.accent)),
          if (note != null) Text(note!, style: g.body(22, color: g.textDim)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              for (final (i, v) in values.indexed)
                TvToggle(
                  label: label(v),
                  radio: true,
                  autofocus: autofocus && i == 0,
                  on: v == selected,
                  onPressed: disabled ? null : () => onPick(v),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The channel's Retro look row's value: "Main setting" while it follows
/// every main retro setting, else "Set for this channel".
String channelRetroValue(Channel channel) =>
    channel.retro.followsMain ? tr.menuMainSettingOnly : tr.menuSetForChannel;

/// One channel's retro look (channel-editor): Picture shape, Surround, CRT
/// effect and Overlay theme as rows, each with a picker that starts with
/// "Main setting (x)", and the note that none of it is in exported streams.
class ChannelRetroPage extends StatelessWidget {
  const ChannelRetroPage({super.key, required this.channelId});

  /// The channel, looked up on each build: a change replaces its object.
  final String channelId;

  Future<void> _pickSurroundImage(BuildContext context, Channel channel) async {
    final app = AppScope.read(context);
    try {
      final name = await pickFullScreenImage(context);
      if (name == null) return;
      await app.setChannelRetro(
          channel, channel.retro.copyWith(surround: () => Surround.image, surroundImage: () => name));
    } on CustomIconException catch (e) {
      if (context.mounted) await showMessage(context, title: tr.surroundImage, message: e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final g = context.guide;
    final channel = app.allChannels.where((c) => c.id == channelId).firstOrNull;
    final layout = ScreenLayout.of(context);
    if (channel == null) {
      return TvPage(title: tr.retroLook, onBack: () => Navigator.of(context).pop(), child: const SizedBox.shrink());
    }
    final own = channel.retro;
    final main = app.settings.retro;
    String mainLabel(String value) => tr.mainSetting(value);

    /// A row with its picker: the channel's own value or the main one.
    Widget choice<T extends Enum>({
      required String id,
      required String title,
      required List<T> values,
      required T? selected,
      required T mainValue,
      required String Function(T value) label,
      required Future<void> Function(T? value) onPick,
      bool autofocus = false,
    }) {
      String name(T? v) => v == null ? mainLabel(label(mainValue)) : label(v);
      return SettingsRow(
        key: ValueKey('retro-$id'),
        label: title,
        value: name(selected),
        autofocus: autofocus,
        onPressed: () async {
          final picked = await showChoicePicker<T?>(
            context,
            title: title,
            help: retroExportNote,
            choices: [null, ...values],
            selected: selected,
            label: name,
            keyOf: (v) => ValueKey('retro-$id-${v?.name ?? 'main'}'),
          );
          if (picked != null) await onPick(picked.$1);
        },
      );
    }

    final rows = [
      Padding(
        padding: const EdgeInsetsDirectional.only(start: 8, bottom: 24),
        child: Text(retroExportNote, style: g.body(24, color: g.textDim)),
      ),
      SettingsSection(
        last: true,
        children: [
          choice<PictureShape>(
            id: 'shape',
            title: tr.pictureShape2,
            values: PictureShape.values,
            selected: own.shape,
            mainValue: main.shape,
            label: (v) => v.label,
            autofocus: true,
            onPick: (v) => app.setChannelRetro(channel, own.copyWith(shape: () => v)),
          ),
          choice<Surround>(
            id: 'surround',
            title: tr.surround2,
            values: Surround.values,
            selected: own.surround,
            mainValue: main.surround,
            label: (v) => v.label,
            onPick: (v) async {
              if (v == Surround.image) {
                await _pickSurroundImage(context, channel);
              } else {
                await app.setChannelRetro(channel, own.copyWith(surround: () => v, surroundImage: () => null));
              }
            },
          ),
          choice<CrtStyle>(
            id: 'crt',
            title: tr.crtEffect2,
            values: CrtStyle.values,
            selected: own.crt,
            mainValue: main.crt,
            label: (v) => v.label,
            onPick: (v) => app.setChannelRetro(channel, own.copyWith(crt: () => v)),
          ),
          choice<OverlayThemeName>(
            id: 'overlay',
            title: tr.overlayTheme2,
            values: OverlayThemeName.values,
            selected: own.overlay,
            mainValue: main.overlay,
            label: (v) => v.label,
            onPick: (v) => app.setChannelRetro(channel, own.copyWith(overlay: () => v)),
          ),
        ],
      ),
    ];
    return TvPage(
      title: '${tr.retroLook} · ${channel.displayName}',
      onBack: () => Navigator.of(context).pop(),
      child: FocusTraversalGroup(
        child: ListView(
          padding: layout.pagePadding(const EdgeInsetsDirectional.fromSTEB(100, 32, 100, 40)),
          children: [
            Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1100), child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: rows,
              )),
            ),
          ],
        ),
      ),
    );
  }
}

/// The main picture shape, surround, CRT effect and overlay theme, the Custom
/// style and this device's switch, with a live preview.
class RetroLookScreen extends StatefulWidget {
  const RetroLookScreen({super.key});

  static String get switchLabel => tr.effectsOnThis;
  static String get switchHelp => tr.offTurnsOff;
  static String get notAvailable => tr.notAvailableOn;

  @override
  State<RetroLookScreen> createState() => _RetroLookScreenState();
}

class _RetroLookScreenState extends State<RetroLookScreen> {
  @override
  void initState() {
    super.initState();
    // Whether to mark curvature and glow as unavailable.
    CrtShader.instance.ensureLoaded();
  }

  Future<void> _pickSurroundImage(AppState app) async {
    try {
      final name = await pickFullScreenImage(context);
      if (name == null) return;
      await app.setMainRetro(app.settings.retro.copyWith(surround: Surround.image, surroundImage: () => name));
    } on CustomIconException catch (e) {
      if (mounted) await showMessage(context, title: tr.surroundImage, message: e.message);
    }
  }

  List<Widget> _controls(AppState app) {
    final g = context.guide;
    final main = app.settings.retro;
    final custom = main.custom;
    void set(RetroSettings retro) => app.setMainRetro(retro);
    void setCustom(CrtValues values) => set(main.copyWith(custom: values));
    final device = DeviceEffects.instance;
    final shaderOk = CrtShader.instance.available.value != false;
    Widget level(String title, CrtLevel value, ValueChanged<CrtLevel> onPick, {bool off = false}) =>
        RetroRadios<CrtLevel>(
          title: title,
          values: CrtLevel.values,
          selected: value,
          label: (v) => v.label,
          onPick: onPick,
          disabled: off,
          note: off ? RetroLookScreen.notAvailable : null,
        );
    return [
      Text(retroExportNote, style: g.body(22, color: g.textDim)),
      const SizedBox(height: 18),
      RetroRadios<PictureShape>(
        title: tr.pictureShape,
        autofocus: true,
        values: PictureShape.values,
        selected: main.shape,
        label: (v) => v.label,
        onPick: (v) => set(main.copyWith(shape: v)),
      ),
      RetroRadios<Surround>(
        title: tr.surround,
        values: Surround.values,
        selected: main.surround,
        label: (v) => v.label,
        onPick: (v) {
          if (v == Surround.image) {
            _pickSurroundImage(app);
          } else {
            set(main.copyWith(surround: v, surroundImage: () => null));
          }
        },
      ),
      RetroRadios<CrtStyle>(
        title: tr.crtEffect,
        values: CrtStyle.values,
        selected: main.crt,
        label: (v) => v.label,
        onPick: (v) => set(main.copyWith(crt: v)),
      ),
      RetroRadios<OverlayThemeName>(
        title: tr.overlayTheme,
        values: OverlayThemeName.values,
        selected: main.overlay,
        label: (v) => v.label,
        onPick: (v) => set(main.copyWith(overlay: v)),
      ),
      RetroRadios<OverlayAccent>(
        title: tr.accent(main.overlay.label.toUpperCase()),
        values: OverlayAccent.values,
        selected: main.accentOf(main.overlay),
        label: (v) => v.label,
        onPick: (v) => set(main.copyWith(accents: {...main.accents, main.overlay: v})),
      ),
      Text(tr.customCrtStyle, style: g.display(26, weight: FontWeight.w800, color: g.accent)),
      const SizedBox(height: 14),
      level(tr.scanlines, custom.scanlines, (v) => setCustom(custom.copyWith(scanlines: v))),
      RetroRadios<int>(
        title: tr.lines,
        values: CrtValues.lineCounts,
        selected: custom.lines,
        label: (v) => '$v',
        onPick: (v) => setCustom(custom.copyWith(lines: v)),
      ),
      level(tr.mask, custom.mask, (v) => setCustom(custom.copyWith(mask: v))),
      level(tr.vignette, custom.vignette, (v) => setCustom(custom.copyWith(vignette: v))),
      level(tr.curvature, custom.curvature, (v) => setCustom(custom.copyWith(curvature: v)), off: !shaderOk),
      level(tr.glow, custom.glow, (v) => setCustom(custom.copyWith(glow: v)), off: !shaderOk),
      RetroRadios<CrtColor>(
        title: tr.color2,
        values: CrtColor.values,
        selected: custom.color,
        label: (v) => v.label,
        onPick: (v) => setCustom(custom.copyWith(color: v)),
      ),
      Text(tr.thisDevice, style: g.display(26, weight: FontWeight.w800, color: g.accent)),
      const SizedBox(height: 14),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TvToggle(
          label: RetroLookScreen.switchLabel,
          on: device.on,
          onPressed: () => device.setOn(!device.on),
        ),
      ),
      const SizedBox(height: 12),
      Text(RetroLookScreen.switchHelp, style: g.body(24, color: g.textDim)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final layout = ScreenLayout.of(context);
    return TvPage(
      title: tr.retroLook,
      hints: tr.moveOkSelectEsc,
      onBack: () => Navigator.of(context).pop(),
      child: ListenableBuilder(
        listenable: Listenable.merge([DeviceEffects.instance, CrtShader.instance.available]),
        builder: (context, _) {
          final list = FocusTraversalGroup(
            child: ListView(
              padding: layout.pagePadding(const EdgeInsetsDirectional.fromSTEB(100, 32, 40, 40)),
              children: _controls(app),
            ),
          );
          final preview = RetroPreview(retro: ResolvedRetro.of(ChannelRetro.main, app.settings.retro), app: app);
          if (layout.isPortrait) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExcludeFocus(child: AspectRatio(aspectRatio: 16 / 9, child: preview)),
                Expanded(child: list),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: list),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(0, 32, 80, 0),
                child: ExcludeFocus(child: SizedBox(width: 800, height: 450, child: preview)),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A built-in test picture with [retro] drawn on it, on the TV's canvas so the
/// overlays have their real proportions.
class RetroPreview extends StatelessWidget {
  const RetroPreview({super.key, required this.retro, this.app, this.channelNumber = 3});

  final ResolvedRetro retro;
  final AppState? app;
  final int channelNumber;

  /// The sample channel's icon: a color for the Channel color choices.
  static const sampleIcon = ChannelIcon(kind: ChannelIconKind.badge, value: 'TV', color: 0xFFC62828);

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: FittedBox(
        child: SizedBox.fromSize(
          size: ScreenLayout.tvCanvas,
          child: OverlayThemeScope.of(
            retro: retro,
            icon: sampleIcon,
            child: RetroFrame(
              retro: retro,
              icon: sampleIcon,
              app: app,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const CustomPaint(painter: _TestPicturePainter()),
                  PositionedDirectional(top: 60, end: 90, child: ChannelNumberOsd(text: '$channelNumber')),
                  PositionedDirectional(start: 90, bottom: 70, child: _SamplePanel()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A corner card in the theme, as the Up next card looks.
class _SamplePanel extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final g = OverlayStyle.of(context);
    return Container(
      width: 560,
      padding: const EdgeInsetsDirectional.fromSTEB(28, 20, 28, 24),
      decoration: g.panel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr.upNext8, style: g.display(24, weight: FontWeight.w800, color: g.accent)),
          const SizedBox(height: 4),
          Text(tr.testPattern, maxLines: 1, style: g.display(40, weight: FontWeight.w800)),
          Text(tr.yourChannelYour, maxLines: 1, style: g.body(24, color: g.textDim)),
        ],
      ),
    );
  }
}

/// Color bars over a gray ramp, the classic way to judge a picture.
class _TestPicturePainter extends CustomPainter {
  const _TestPicturePainter();

  static const _bars = [
    Color(0xFFC0C0C0),
    Color(0xFFC0C000),
    Color(0xFF00C0C0),
    Color(0xFF00C000),
    Color(0xFFC000C0),
    Color(0xFFC00000),
    Color(0xFF0000C0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final barWidth = size.width / _bars.length;
    final barHeight = size.height * 0.72;
    for (final (i, c) in _bars.indexed) {
      canvas.drawRect(Rect.fromLTWH(i * barWidth, 0, barWidth + 1, barHeight), Paint()..color = c);
    }
    canvas.drawRect(
      Rect.fromLTWH(0, barHeight, size.width, size.height - barHeight),
      Paint()
        ..shader = const LinearGradient(colors: [Color(0xFF000000), Color(0xFFFFFFFF)])
            .createShader(Rect.fromLTWH(0, barHeight, size.width, size.height - barHeight)),
    );
  }

  @override
  bool shouldRepaint(_TestPicturePainter oldDelegate) => false;
}
