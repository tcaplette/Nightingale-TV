import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_scope.dart';
import '../app_state.dart';
import '../l10n/tr.dart';
import '../theme/tv_theme.dart';
import 'widgets/settings_rows.dart';
import 'widgets/tv_focus.dart';

/// The one-time notice after the lineup was rebuilt for one home per title
/// (lineup-rewrite D10): why the channels changed, how many there are now,
/// and where the undo point is. Shown the first time the TV screen comes
/// up after the rebuild; dismissed, it doesn't show again on this device.
abstract final class LineupRewriteNotice {
  static const okKey = ValueKey('notice-lineup-rebuilt-ok');
  static bool _showing = false;

  static Future<void> maybeShow(BuildContext context) async {
    final app = AppScope.read(context);
    if (!app.settings.lineupRewriteNotice || _showing) return;
    _showing = true;
    try {
      await showDialog<void>(
        context: context,
        barrierColor: Colors.black87,
        builder: (context) {
          final g = context.guide;
          return Dialog(
            backgroundColor: g.panel,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(g.radius * 2),
              side: BorderSide(color: g.cellBorder, width: 2),
            ),
            child: Padding(
              padding: EdgeInsets.all(dialogPadding(context)),
              child: SizedBox(
                width: dialogWidth(context, 1000, padding: dialogPadding(context)),
                child: dialogBody(
                  context,
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr.lineupRebuiltTitle, style: g.display(48, weight: FontWeight.w800)),
                      const SizedBox(height: 16),
                      Text(tr.lineupRebuiltMessage(app.generatedChannelCount), style: g.body(28, color: g.textDim)),
                      const SizedBox(height: 40),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TvButton(key: okKey, label: tr.ok, autofocus: true, onPressed: () => Navigator.pop(context)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
      await app.dismissLineupRewriteNotice();
    } finally {
      _showing = false;
    }
  }
}

/// The Channels setting's value as the menu says it: "Automatic (up to 41)"
/// or the number.
String channelLimitLabel(AppState app, int? limit) =>
    limit == null ? tr.channelsAutomaticUpTo(app.maxChannelLimit) : '$limit';

/// The Channels page's Number of channels row (lineup-rewrite D6,
/// menu-reorganization D7): left and right step the
/// number (Automatic past the top), applied once the steps stop; OK, a
/// click or a tap opens the picker. [guard] asks for a grown-up's PIN on a
/// kid profile; while [locked], stepping waits for OK.
class ChannelLimitButton extends StatefulWidget {
  const ChannelLimitButton({super.key, required this.locked, required this.guard});

  static const buttonKey = ValueKey('menu-channel-limit');

  final bool locked;
  final VoidCallback Function(FutureOr<void> Function() action) guard;

  /// How long stepping waits for another step before the lineup changes.
  static const settle = Duration(milliseconds: 700);

  @override
  State<ChannelLimitButton> createState() => _ChannelLimitButtonState();
}

class _ChannelLimitButtonState extends State<ChannelLimitButton> {
  /// The value being stepped to, not yet applied; [_stepping] while set.
  int? _pending;
  bool _stepping = false;
  Timer? _apply;
  AppState? _app;

  /// Counts steps, so an earlier step's apply finishing doesn't end a
  /// newer one.
  int _steps = 0;

  @override
  void dispose() {
    _apply?.cancel();
    // Steps taken just before leaving still count.
    if (_stepping) unawaited(_app?.setChannelLimit(_pending));
    super.dispose();
  }

  /// One step down ([by] -1) or up: below Automatic is the lineup's size
  /// less one; past the top is Automatic.
  void _step(AppState app, int by) {
    final current = _stepping ? _pending : app.settings.generatedChannelLimit;
    final top = app.maxChannelLimit;
    int? next;
    if (current == null) {
      if (by > 0) return;
      next = (app.generatedChannelCount - 1).clamp(app.minChannelLimit, top);
    } else {
      final n = current + by;
      next = n > top ? null : n.clamp(app.minChannelLimit, top);
    }
    if (next == current) return;
    _app = app;
    setState(() {
      _pending = next;
      _stepping = true;
    });
    _apply?.cancel();
    final step = ++_steps;
    _apply = Timer(ChannelLimitButton.settle, () async {
      await app.setChannelLimit(next);
      if (mounted && step == _steps) setState(() => _stepping = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final value = _stepping ? _pending : app.settings.generatedChannelLimit;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (widget.locked || event is KeyUpEvent) return KeyEventResult.ignored;
        final rtl = Directionality.of(context) == TextDirection.rtl;
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowRight) {
          _step(app, (key == LogicalKeyboardKey.arrowRight) != rtl ? 1 : -1);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: SettingsRow(
        key: ChannelLimitButton.buttonKey,
        label: tr.menuNumberOfChannels,
        value: channelLimitLabel(app, value),
        icon: Icons.view_list,
        locked: widget.locked,
        onPressed: widget.guard(() async {
          _apply?.cancel();
          if (_stepping) {
            await app.setChannelLimit(_pending);
            if (mounted) setState(() => _stepping = false);
          }
          if (!context.mounted) return;
          final picked = await pickChannelLimit(context, app);
          if (picked != null) await app.setChannelLimit(picked.$1);
        }),
      ),
    );
  }
}

/// The Channels picker: Automatic, then every number the library fills,
/// the most first. Returns the choice (`(null,)` is Automatic), or null
/// when backed out of.
Future<(int?,)?> pickChannelLimit(BuildContext context, AppState app) => showChoicePicker<int?>(
      context,
      title: tr.howManyChannels,
      help: '${tr.channelsFillUpTo(app.maxChannelLimit)} ${tr.channelsAutomaticHelp}',
      choices: [null, for (var n = app.maxChannelLimit; n >= app.minChannelLimit; n--) n],
      selected: app.settings.generatedChannelLimit,
      label: (n) => n == null ? tr.channelsAutomaticUpTo(app.maxChannelLimit) : '$n',
      keyOf: (n) => ValueKey('channel-limit-${n ?? 'auto'}'),
    );

/// The menu's Music channels switch (lineup-rewrite D6), on the Channels
/// page.
class MusicChannelsButton extends StatelessWidget {
  const MusicChannelsButton({super.key, required this.locked, required this.guard});

  static const buttonKey = ValueKey('menu-music-channels');

  final bool locked;
  final VoidCallback Function(FutureOr<void> Function() action) guard;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final on = app.settings.musicChannels;
    return SettingsSwitchRow(
      key: buttonKey,
      label: tr.musicChannels,
      icon: Icons.music_note,
      on: on,
      locked: locked,
      onChanged: (_) => guard(() => app.setMusicChannels(!on))(),
    );
  }
}
