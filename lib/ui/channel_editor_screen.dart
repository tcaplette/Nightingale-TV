import 'dart:async';

import 'package:flutter/material.dart';

import '../platform/platform_info.dart';
import '../app_scope.dart';
import '../app_state.dart';
import '../channels/schedule.dart';
import '../live/live_tv_manager.dart';
import '../channels/channel.dart';
import '../commercials/break_plan.dart';
import '../commercials/commercial_pool.dart';
import '../icons/custom_icons.dart';
import '../theme/tv_theme.dart';
import 'break_plan_editor_screen.dart';
import 'icon_picker_screen.dart';
import 'menu_screen.dart' show confirm, showMessage;
import 'retro_look_screen.dart';
import 'share_notice.dart';
import 'sharing_screen.dart' show ShareChannelsScreen;
import 'source_picker_screen.dart';
import 'widgets/channel_logo.dart';
import 'widgets/adaptive.dart';
import 'widgets/screen_layout.dart';
import 'widgets/settings_rows.dart';
import 'widgets/tv_focus.dart';
import '../l10n/tr.dart';
import 'widgets/server_text.dart';
import 'widgets/directional_icons.dart';

/// Rename, renumber, re-icon, reorder or hide channels.
class ChannelEditorScreen extends StatefulWidget {
  const ChannelEditorScreen({super.key});

  @override
  State<ChannelEditorScreen> createState() => _ChannelEditorScreenState();
}

class _ChannelEditorScreenState extends State<ChannelEditorScreen> {
  String? _selectedId;
  final _name = TextEditingController();

  /// Each setting row's focus, by setting: a picker hands it back to its
  /// row, and rows coming and going below it don't move it (D8).
  final _settings = <String, FocusNode>{};
  FocusNode _setting(String id) => _settings.putIfAbsent(id, () => FocusNode(debugLabel: 'setting $id'));

  /// The channel's settings: the keyboard scrolls them to the name box, and
  /// a rename scrolls back to the heading showing the result.
  final _detailScroll = ScrollController();

  /// Each row's focus, so a tapped row holds it too: the list comes back to
  /// it, and the side-by-side layout keeps it selected after turning.
  final _rows = <String, FocusNode>{};
  FocusNode _listRow(String id) => _rows.putIfAbsent(id, () => FocusNode(debugLabel: 'channel $id'));

  @override
  void dispose() {
    _name.dispose();
    for (final node in _settings.values) {
      node.dispose();
    }
    _detailScroll.dispose();
    for (final node in _rows.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _select(Channel ch) {
    if (_selectedId == ch.id) return;
    setState(() {
      _selectedId = ch.id;
      _name.text = ch.displayName;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final g = context.guide;
    final channels = app.allChannels;
    if (_selectedId == null && channels.isNotEmpty) {
      _selectedId = channels.first.id;
      _name.text = channels.first.displayName;
    }
    final selected = channels.where((c) => c.id == _selectedId).firstOrNull;
    final layout = ScreenLayout.of(context);
    final portrait = layout.isPortrait;

    final rows = [
      for (final (i, ch) in channels.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Builder(
            builder: (rowContext) => TvFocusable(
              autofocus: i == 0,
              focusNode: _listRow(ch.id),
              onPressed: () {
                _select(ch);
                _listRow(ch.id).requestFocus();
                // Upright, the channel's settings are a page of their own.
                ListDetail.open(rowContext);
              },
              onFocusChanged: (f) {
                if (f) _select(ch);
              },
              builder: (context, focused) {
                final isSelected = ch.id == _selectedId && !portrait;
                final fg = g.text;
                // Outline rather than fill: a solid yellow row would
                // hide yellow channel icons.
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 100),
                  height: 84,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: focused || isSelected ? g.cellBorder : g.cell,
                    borderRadius: BorderRadius.circular(g.radius),
                    border: Border.all(color: focused ? g.focus : Colors.transparent, width: 4),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 70,
                        child: Text(
                          '${ch.number}',
                          style: g.display(38, weight: FontWeight.w800, color: g.accent),
                        ),
                      ),
                      ChannelLogo(icon: ch.icon, size: 56, width: 90, fallbackText: ch.displayName),
                      const SizedBox(width: 18),
                      Expanded(
                        child: ServerText(
                          ch.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: g.display(30, weight: FontWeight.w600, color: fg),
                        ),
                      ),
                      if (ch.favorite) Icon(Icons.star, color: fg, size: 28),
                      if (ch.hidden) Icon(Icons.visibility_off, color: fg, size: 28),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
    ];

    final list = FocusTraversalGroup(
      child: ListView(
        padding: portrait
            ? EdgeInsetsDirectional.fromSTEB(layout.gutter, 24, layout.gutter, 32)
            : const EdgeInsetsDirectional.fromSTEB(80, 32, 24, 32),
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: TvButton(label: tr.newChannel, icon: Icons.add, onPressed: () => _newChannel(context)),
            ),
          ),
          ...rows,
        ],
      ),
    );

    return TvPage(
      title: tr.menuEditChannels,
      hints: tr.channelsEditOk,
      onBack: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListDetail(
              list: list,
              hasSelection: selected != null,
              detailTitle: selected?.name ?? '',
              // What's selected when the page builds (it may build before
              // this screen does).
              detail: (context) {
                final ch = AppScope.read(context).allChannels.where((c) => c.id == _selectedId).firstOrNull;
                return ch == null
                    ? Center(child: Text(tr.noChannelsYet, style: g.display(40)))
                    : FocusTraversalGroup(child: _details(context, ch));
              },
              tv: (context, list, detail) => Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 720, child: list),
                  Expanded(child: detail),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _details(BuildContext context, Channel ch) {
    final app = AppScope.read(context);
    final g = context.guide;
    final schedule = app.scheduleFor(ch);
    final loop = schedule is ChannelSchedule ? schedule.loop?.loopLength : null;
    final blockCount = app.blocks.where((b) => b.channelId == ch.id).length;
    // A live channel (live-tv-sources): its source's stream, with no
    // playlist, order, breaks, blocks or premieres to set.
    final live = ch.isLive ? app.live.lookup(ch) : null;

    final portrait = ScreenLayout.of(context).isPortrait;

    // The channel's settings as rows, in the channel-editor order (D8).
    final channel = <Widget>[
      // The name box stays inline: it shows its value as a row would.
      Row(
        children: [
          Expanded(
            child: TvTextField(controller: _name, label: tr.channelName, onSubmitted: (_) => _saveName(ch)),
          ),
          const SizedBox(width: 16),
          TvButton(label: tr.rename, icon: Icons.check, onPressed: () => _saveName(ch)),
        ],
      ),
      _row('number', label: tr.number3, icon: Icons.tag, value: '${ch.number}', onPressed: () async {
        await showChannelNumberDialog(context, ch);
        _focusAfterBuild(_setting('number'));
      }),
      _row('icon', label: tr.icon, icon: Icons.image, chevron: true, onPressed: () async {
        final icon = await Navigator.of(context).push<ChannelIcon>(MaterialPageRoute(builder: (_) => IconPickerScreen(channel: ch)));
        if (icon != null) await app.updateChannel(ch, icon: icon);
      }),
      if (live != null)
        _row('source-logo',
            label: tr.sourcesLogo,
            icon: Icons.settings_input_antenna,
            onPressed: () => app.updateChannel(ch, icon: LiveTvManager.defaultIcon(live.info))),
      _switch('favorite',
          label: tr.favorite, icon: Icons.star, on: ch.favorite, onChanged: (on) => app.updateChannel(ch, favorite: on)),
      _switch('show-in-guide',
          label: tr.showInGuide, icon: Icons.visibility, on: !ch.hidden, onChanged: (on) => app.updateChannel(ch, hidden: !on)),
      if (_canShare(context, ch))
        _row('share',
            label: tr.sharingShareEllipsis,
            icon: Icons.ios_share,
            chevron: true,
            onPressed: () =>
                Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => ShareChannelsScreen(initial: {ch.id})))),
    ];

    final rule = ch.playsPrograms ? ch.slotRule : null;
    final whatPlays = <Widget>[
      if (ch.playsPrograms && ch.isCustom)
        _row('content', label: tr.menuContent, icon: Icons.video_library, chevron: true, onPressed: () => _editContent(context, ch)),
      if (!ch.blockOnly && !ch.isLive && !ch.isYouTube)
        _row('order',
            label: tr.menuOrder,
            icon: Icons.shuffle,
            // Music channels only shuffle, never the same artist twice in a row.
            value: ch.isMusic ? PlaybackOrder.random.label : ch.order.label,
            onPressed: ch.isMusic
                ? () {}
                : () => _pick<PlaybackOrder>(context, 'order',
                    title: tr.menuOrder,
                    choices: PlaybackOrder.values,
                    selected: ch.order,
                    label: (o) => o.label,
                    keyOf: (o) => 'order-${o.name}',
                    onPick: (order) async {
                      final notice = order == ch.order ? null : app.shareStopNotice(ch);
                      await app.updateChannel(ch, order: order);
                      if (context.mounted) await _retuneIfWatching(context, ch);
                      if (context.mounted) await afterShareEdit(context, ch, notice);
                    })),
      if (ch.playsPrograms) ..._slotRows(context, ch, rule),
      if (!ch.blockOnly && !ch.isMusic && !ch.isLive && !ch.isYouTube)
        _switch('premieres',
            label: tr.newEpisodePremieres,
            icon: Icons.fiber_new,
            on: ch.premieres,
            onChanged: (on) async {
              final tuner = AppScope.tunerOf(context);
              await app.setChannelPremieres(ch, on);
              // A show's premieres may have moved on or off the tuned channel.
              if (tuner.channel != null) await tuner.reschedule();
            }),
      if (ch.playsPrograms && app.canReshuffle(ch))
        _row('reshuffle', label: tr.menuReshuffleNow, icon: Icons.shuffle_on, onPressed: () async {
          final tuner = AppScope.tunerOf(context);
          final notice = app.shareStopNotice(ch);
          await app.reshuffleChannel(ch);
          if (tuner.channel?.id == ch.id) await tuner.reschedule();
          if (context.mounted) await afterShareEdit(context, ch, notice);
        }),
    ];

    final main = app.settings;
    final onScreen = <Widget>[
      if (!ch.isLive && !ch.isYouTube)
        _row('commercials',
            label: tr.commercials,
            icon: Icons.campaign,
            value: ch.commercialPlan?.mode.label ?? tr.mainSetting(main.commercialPlan.mode.label),
            onPressed: () => _pick<BreakMode?>(context, 'commercials',
                title: tr.commercials,
                choices: [null, BreakMode.off, BreakMode.automatic, BreakMode.custom],
                selected: ch.commercialPlan?.mode,
                label: (m) => switch (m) {
                      null => tr.mainSetting(main.commercialPlan.mode.label),
                      BreakMode.off => tr.off,
                      BreakMode.automatic => tr.automatic,
                      BreakMode.custom => tr.custom2,
                    },
                keyOf: (m) => 'commercials-${m?.name ?? 'main'}',
                onPick: (mode) async {
                  switch (mode) {
                    case null:
                      await _setPlan(context, ch, null);
                    case BreakMode.off:
                      await _setPlan(context, ch, BreakPlan.off);
                    case BreakMode.automatic:
                      await _setPlan(context, ch, BreakPlan.automatic);
                    case BreakMode.custom:
                      // Starts from the channel's own settings, else the main ones.
                      final start = (ch.commercialPlan ?? main.commercialPlan).roles;
                      final roles = await Navigator.of(context).push<CustomRoles>(MaterialPageRoute(
                          builder: (_) => BreakPlanEditorScreen(initial: start, title: tr.breaksOn(ch.displayName))));
                      if (roles != null && context.mounted) {
                        await _setPlan(context, ch, BreakPlan(mode: BreakMode.custom, roles: roles));
                      }
                  }
                })),
      // Nothing is drawn over a YouTube picture: no logo or retro look on it.
      if (!ch.isYouTube) ...[
        _row('channel-logo',
            label: tr.channelLogo2,
            icon: Icons.branding_watermark,
            value: ch.logoMode?.label ?? tr.mainSetting(main.logoMode.label),
            onPressed: () => _pick<LogoMode?>(context, 'channel-logo',
                title: tr.channelLogo2,
                help: tr.theChannelLogo,
                choices: [null, ...LogoMode.values],
                selected: ch.logoMode,
                label: (m) => m?.label ?? tr.mainSetting(main.logoMode.label),
                keyOf: (m) => 'logo-${m?.name ?? 'main'}',
                onPick: (mode) => app.setChannelLogoMode(ch, mode))),
        _row('retro',
            label: tr.retroLook,
            icon: Icons.filter_vintage,
            value: channelRetroValue(ch),
            chevron: true,
            onPressed: () =>
                Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => ChannelRetroPage(channelId: ch.id)))),
      ],
    ];

    final remove = <Widget>[
      if (ch.playsPrograms && ch.isCustom)
        _row('remove', label: tr.removeChannel, icon: Icons.delete, danger: true, onPressed: () => _remove(context, ch)),
    ];

    final sections = [
      (tr.channel3, channel),
      if (whatPlays.isNotEmpty) (tr.menuWhatPlays, whatPlays),
      if (onScreen.isNotEmpty) (tr.menuOnScreen, onScreen),
      if (remove.isNotEmpty) (null, remove),
    ];

    return ListView(
      controller: _detailScroll,
      padding: ScreenLayout.of(context).pagePadding(const EdgeInsetsDirectional.fromSTEB(40, 32, 100, 32)),
      children: [
        Row(
          children: [
            ChannelLogo(icon: ch.icon, size: portrait ? 96 : 150, width: portrait ? 150 : 240, fallbackText: ch.displayName),
            SizedBox(width: portrait ? 24 : 32),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.channel2(ch.number),
                    style: g.display(30, weight: FontWeight.w800, color: g.accent),
                  ),
                  ServerText(
                    ch.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: g.display(portrait ? 40 : 56, weight: FontWeight.w800),
                  ),
                  Text(
                    ch.isYouTube
                        // Its source is its YouTube channel (youtube-subscriptions D7).
                        ? [tr.youTubeChannelSource(app.youTubeTitleOf(ch)), tr.programs(ch.playlist.length)].join(' · ')
                        : ch.isLive
                        ? [
                            tr.liveLabel,
                            if (live != null) live.source.name,
                            if (live?.info.number case final n?) tr.channelThere(n),
                          ].joinShown(' · ')
                        : [
                      if (ch.blockOnly) tr.programmingBlocksOnly else tr.programs(ch.playlist.length),
                      if (loop != null) tr.repeatsEvery(_loopText(loop)),
                      if (blockCount > 0) tr.programmingBlocks2(blockCount),
                    ].joinShown(' · '),
                    style: g.body(24, color: g.textDim),
                  ),
                ],
              ),
            ),
          ],
        ),
        ..._shareDetails(context, ch),
        const SizedBox(height: 36),
        for (final (i, (title, rows)) in sections.indexed)
          SettingsSection(title: title, last: i == sections.length - 1, children: rows),
      ],
    );
  }

  /// A setting's row, keyed and focused by [id].
  Widget _row(String id,
          {required String label,
          IconData? icon,
          String? value,
          bool chevron = false,
          bool danger = false,
          required VoidCallback onPressed}) =>
      SettingsRow(
        key: ValueKey('editor-$id'),
        focusNode: _setting(id),
        label: label,
        icon: icon,
        value: value,
        chevron: chevron,
        danger: danger,
        onPressed: onPressed,
      );

  Widget _switch(String id,
          {required String label, IconData? icon, required bool on, required ValueChanged<bool> onChanged}) =>
      SettingsSwitchRow(key: ValueKey('editor-$id'), focusNode: _setting(id), label: label, icon: icon, on: on, onChanged: onChanged);

  /// Opens [id]'s picker; a pick runs [onPick], and the row keeps the focus.
  Future<void> _pick<T>(BuildContext context, String id,
      {required String title,
      String? help,
      required List<T> choices,
      required T selected,
      required String Function(T choice) label,
      required String Function(T choice) keyOf,
      required Future<void> Function(T choice) onPick}) async {
    final picked = await showChoicePicker<T>(context,
        title: title, help: help, choices: choices, selected: selected, label: label, keyOf: (c) => ValueKey(keyOf(c)));
    if (picked != null && context.mounted) await onPick(picked.$1);
    _focusAfterBuild(_setting(id));
  }

  /// Slot length and, with one set, Tail, Filler pool, Offline image and
  /// Use the default card (slot-duration). They're below Slot length, so
  /// they come and go without moving its focus.
  List<Widget> _slotRows(BuildContext context, Channel ch, SlotRule? rule) {
    final app = AppScope.read(context);
    final pools = [
      for (final p in app.settings.commercialPools)
        if (p.kind == PoolKind.commercials) p,
    ];
    String poolName(String? id) => pools.where((p) => p.id == id).firstOrNull?.name ?? tr.allPools;
    return [
      _row('slot-length',
          label: tr.slotLength2,
          icon: Icons.timer,
          value: rule == null ? tr.off : tr.min(rule.length.inMinutes),
          onPressed: () => _pick<Duration?>(context, 'slot-length',
              title: tr.slotLength2,
              choices: [null, ...SlotRule.lengths],
              selected: rule?.length,
              label: (d) => d == null ? tr.off : tr.min(d.inMinutes),
              keyOf: (d) => 'slot-${d?.inMinutes ?? 'off'}',
              onPick: (length) =>
                  _setRule(context, ch, length == null ? null : rule?.copyWith(length: length) ?? SlotRule(length: length)))),
      if (rule != null) ...[
        _row('tail',
            label: tr.tail,
            icon: Icons.more_time,
            value: rule.tail.label,
            onPressed: () => _pick<TailMode>(context, 'tail',
                title: tr.tail,
                choices: TailMode.values,
                selected: rule.tail,
                label: (t) => t.label,
                keyOf: (t) => 'tail-${t.name}',
                onPick: (tail) => _setRule(context, ch, rule.copyWith(tail: tail)))),
        if (rule.tail != TailMode.offline)
          _row('filler-pool',
              label: tr.fillerPool2,
              icon: DirectionalIcons.playlistPlay,
              value: poolName(rule.poolId),
              onPressed: () => _pick<String?>(context, 'filler-pool',
                  title: tr.fillerPool2,
                  choices: [null, for (final p in pools) p.id],
                  selected: pools.any((p) => p.id == rule.poolId) ? rule.poolId : null,
                  label: poolName,
                  keyOf: (id) => 'pool-${id ?? 'all'}',
                  onPick: (id) => _setRule(context, ch, rule.copyWith(poolId: () => id)))),
        _row('offline-image',
            label: tr.offlineImage,
            icon: Icons.image,
            value: rule.offlineImage == null ? tr.defaultCard : tr.menuYourImage,
            onPressed: () => _pickOfflineImage(context, ch, rule)),
        if (rule.offlineImage != null)
          _row('default-card', label: tr.menuUseDefaultCard, icon: Icons.restore, onPressed: () async {
            await _setRule(context, ch, rule.copyWith(offlineImage: () => null));
            _focusAfterBuild(_setting('offline-image'));
          }),
      ],
    ];
  }

  /// Focuses [node] after this change's frame: what had focus is gone.
  void _focusAfterBuild(FocusNode node) => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) node.requestFocus();
      });

  /// A new slot rule keeps the program on air: what's playing plays on.
  Future<void> _setRule(BuildContext context, Channel ch, SlotRule? rule) async {
    final tuner = AppScope.tunerOf(context);
    await AppScope.read(context).setSlotRule(ch, rule);
    if (tuner.channel?.id == ch.id) await tuner.reschedule();
  }

  Future<void> _pickOfflineImage(BuildContext context, Channel ch, SlotRule rule) async {
    try {
      final name = await pickFullScreenImage(context);
      if (name == null || !context.mounted) return;
      await _setRule(context, ch, rule.copyWith(offlineImage: () => name));
    } on CustomIconException catch (e) {
      if (context.mounted) await showMessage(context, title: tr.offlineImage, message: e.message);
    }
  }

  /// New channel: added only on Done with something to play.
  Future<void> _newChannel(BuildContext context) async {
    final created = await Navigator.of(context).push<Channel>(MaterialPageRoute(
      builder: (route) => SourcePickerScreen(
        title: tr.newChannel,
        initial: const ChannelSource(includeEpisodes: false),
        name: AppState.customChannelName,
        order: PlaybackOrder.random,
        onDone: (source, name, order) async {
          final navigator = Navigator.of(route);
          try {
            final ch = await AppScope.read(context).createCustomChannel(name, source, order: order);
            navigator.pop(ch);
            return null;
          } on StateError catch (e) {
            return e.message;
          }
        },
      ),
    ));
    if (created == null || !mounted) return;
    setState(() {
      _selectedId = created.id;
      _name.text = created.displayName;
    });
    _focusAfterBuild(_listRow(created.id));
  }

  Future<void> _editContent(BuildContext context, Channel ch) async {
    final app = AppScope.read(context);
    final tuner = AppScope.tunerOf(context);
    final notice = app.shareStopNotice(ch);
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (route) => SourcePickerScreen(
        title: tr.contentOf(ch.displayName),
        initial: ch.source,
        onDone: (source, _, _) async {
          final navigator = Navigator.of(route);
          try {
            await app.setChannelSource(ch, source);
            if (tuner.channel?.id == ch.id) await tuner.reschedule();
            navigator.pop();
            return null;
          } on StateError catch (e) {
            return e.message;
          }
        },
      ),
    ));
    if (context.mounted) await afterShareEdit(context, ch, notice);
  }

  /// Share… is offered on a channel that can be shared, in a build and
  /// profile with sharing set up.
  bool _canShare(BuildContext context, Channel ch) {
    // Screens shown on their own (a web admin preview, tests) have no
    // household: no sharing there.
    final household = context.getInheritedWidgetOfExactType<HouseholdScope>()?.notifier;
    final profile = household?.current;
    final sharing = household?.sharing;
    if (sharing == null || profile == null || !sharing.isLinked(profile)) return false;
    return !ch.isSharedCopy && AppScope.read(context).shareProblem(ch) == null;
  }

  /// A shared copy's details: who shared it, the match count, Keep
  /// updated, or "No longer updated".
  List<Widget> _shareDetails(BuildContext context, Channel ch) {
    final link = ch.share;
    if (link == null || !link.isCopy) return const [];
    final g = context.guide;
    final app = AppScope.read(context);
    return [
      const SizedBox(height: 24),
      Text(tr.sharingSharedBy(link.ownerName ?? '', link.ownerHandle ?? ''), style: g.body(28, weight: FontWeight.w600)),
      Text(tr.sharingMatched(link.matched, link.total), style: g.body(24, color: g.textDim)),
      const SizedBox(height: 12),
      if (link.ended)
        Text(tr.sharingNoLongerUpdated, style: g.body(26, weight: FontWeight.w600, color: g.accent))
      else
        Wrap(spacing: 16, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          TvToggle(
            label: tr.sharingKeepUpdated,
            on: link.keepUpdated,
            onPressed: () => app.setKeepUpdated(ch, !link.keepUpdated),
          ),
          Text(tr.sharingKeepUpdatedHelp(link.ownerName ?? ''), style: g.body(22, color: g.textDim)),
        ]),
    ];
  }

  Future<void> _remove(BuildContext context, Channel ch) async {
    final ok = await confirm(context,
        title: tr.remove2(ch.displayName),
        message: tr.theChannelGoesAway,
        action: tr.remove);
    if (!ok || !context.mounted) return;
    final app = AppScope.read(context);
    final tuner = AppScope.tunerOf(context);
    final navigator = Navigator.of(context);
    final portrait = ScreenLayout.of(context).isPortrait;
    // Whoever's watching it moves on first.
    if (tuner.channel?.id == ch.id) await tuner.channelUp();
    await app.deleteUserChannel(ch);
    if (!mounted) return;
    setState(() => _selectedId = null);
    if (portrait) navigator.pop();
    if (app.allChannels.firstOrNull case final first?) _focusAfterBuild(_listRow(first.id));
  }

  Future<void> _saveName(Channel ch) async {
    if (PlatformInfo.hasTouch) {
      for (final position in _detailScroll.positions) {
        unawaited(position.animateTo(0, duration: const Duration(milliseconds: 150), curve: Curves.easeOut));
      }
    }
    // A blank name isn't saved: the box goes back to the one that stands.
    if (_name.text.trim().isEmpty) {
      _name.text = ch.displayName;
      return;
    }
    // The box shows a generated name translated; unchanged, it isn't a rename.
    if (_name.text == ch.displayName) return;
    await AppScope.read(context).updateChannel(ch, name: _name.text);
  }

  Future<void> _retuneIfWatching(BuildContext context, Channel ch) async {
    final tuner = AppScope.tunerOf(context);
    if (tuner.channel?.id == ch.id) await tuner.retune();
  }

  /// A new break plan keeps the program on air: what's playing plays on.
  Future<void> _setPlan(BuildContext context, Channel ch, BreakPlan? plan) async {
    final tuner = AppScope.tunerOf(context);
    await AppScope.read(context).setChannelPlan(ch, plan);
    if (tuner.channel?.id == ch.id) await tuner.reschedule();
  }

  static String _loopText(Duration d) {
    if (d.inHours >= 48) return tr.days2((d.inHours / 24).toStringAsFixed(1));
    if (d.inHours >= 1) return tr.hrMin(d.inHours, d.inMinutes % 60);
    return tr.min(d.inMinutes);
  }
}

/// Number (channel-editor): a box for typing [ch]'s new number, opened with
/// the keyboard and the current number in it. Saving a number another
/// channel has swaps the two; below 1 isn't accepted.
Future<void> showChannelNumberDialog(BuildContext context, Channel ch) => showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => _ChannelNumberDialog(channel: ch, app: AppScope.read(context)),
    );

class _ChannelNumberDialog extends StatefulWidget {
  const _ChannelNumberDialog({required this.channel, required this.app});

  final Channel channel;
  final AppState app;

  @override
  State<_ChannelNumberDialog> createState() => _ChannelNumberDialogState();
}

class _ChannelNumberDialogState extends State<_ChannelNumberDialog> {
  late final _number = TextEditingController(text: '${widget.channel.number}');
  String? _error;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final number = int.tryParse(_number.text.trim());
    if (number == null || number < 1) {
      setState(() => _error = tr.menuNumberTooLow);
      return;
    }
    final navigator = Navigator.of(context);
    if (number != widget.channel.number) await widget.app.updateChannel(widget.channel, number: number);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final padding = dialogPadding(context);
    final error = _error;
    return Dialog(
      backgroundColor: g.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(g.radius * 2),
        side: BorderSide(color: g.cellBorder, width: 2),
      ),
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: SizedBox(
          width: dialogWidth(context, 820, padding: padding),
          child: FocusTraversalGroup(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr.menuNumberTitle, style: g.display(48, weight: FontWeight.w800)),
                const SizedBox(height: 12),
                Text(tr.menuNumberSwap, style: g.body(26, color: g.textDim)),
                const SizedBox(height: 24),
                // Made for typing: focused with the keyboard open (text-entry).
                TvTextField(
                  controller: _number,
                  label: tr.number3,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  leftToRight: true,
                  onSubmitted: (_) => _save(),
                ),
                if (error != null) ...[
                  const SizedBox(height: 16),
                  Text(error, style: g.body(26, weight: FontWeight.w600, color: g.nowLine)),
                ],
                const SizedBox(height: 32),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    TvButton(label: tr.save, icon: Icons.check, onPressed: _save),
                    TvButton(label: tr.cancel, onPressed: () => Navigator.pop(context)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
