import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../channels/channel.dart';
import '../channels/channel_groups.dart';
import '../channels/schedule.dart';
import '../theme/tv_theme.dart';
import 'audio_picker.dart';
import 'captions_picker.dart';
import 'quality_picker.dart';
import '../playback/tuner.dart';
import '../sharing/share_client.dart';
import '../sharing/watch_party.dart';
import 'format.dart';
import 'guide_view.dart';
import 'tv_screen.dart';
import 'widgets/destination_switch.dart';
import 'widgets/broadcast_cards.dart';
import 'widgets/channel_logo.dart';
import 'widgets/friend_avatar_stack.dart';
import 'widgets/new_tag.dart';
import 'widgets/screen_layout.dart';
import 'widgets/transport_bar.dart';
import 'widgets/tv_focus.dart';
import 'on_demand_screens.dart' show showProgramCard;
import '../l10n/tr.dart';
import 'widgets/server_text.dart';

/// The TV screen and the guide in one, for a phone or tablet held upright
/// (portrait-layout): the player on top, what's on, the channel group tabs
/// and a channel list. [TvScreen] owns it and its keys, Back and tuning.
class PortraitWatchScreen extends StatefulWidget {
  const PortraitWatchScreen({
    super.key,
    required this.picture,
    required this.onTune,
    required this.onMenu,
    required this.onFullScreen,
    this.onSleep,
    this.onCaptions,
    this.onAudio,
    this.onQuality,
    this.onTouch,
    this.numberEntry,
    this.toast,
    this.watchPrivately,
    this.watchTogether,
    this.partyBar,
    this.party,
    this.watchersOf,
    this.onDemand,
    this.onOnDemand,
  });

  /// Opens the On Demand screen from the Guide | On Demand bar along the
  /// bottom (portrait-layout, on-demand-navigation D3); null in a watch
  /// party, where the bar doesn't show.
  final VoidCallback? onOnDemand;

  /// More of this show or Watch on demand (on-demand D2), under the now
  /// card.
  final ({String label, VoidCallback onPressed})? onDemand;

  /// The TV screen's picture, drawn in the player.
  final Widget picture;
  final ValueChanged<Channel> onTune;
  final VoidCallback onMenu;
  final VoidCallback onFullScreen;

  /// Opens the sleep timer picker (a Sleep button before Menu).
  final VoidCallback? onSleep;

  /// Opens the captions picker (a Captions button beside Menu).
  final VoidCallback? onCaptions;

  /// Opens the audio picker (an Audio button between Captions and Quality,
  /// audio-tracks); inert on a YouTube channel.
  final VoidCallback? onAudio;

  /// Opens the quality picker (a Quality button after Audio,
  /// player-options); "Auto" and inert on a YouTube channel.
  final VoidCallback? onQuality;

  /// Any tap or press on the screen (cancels the exit prompt).
  final VoidCallback? onTouch;

  /// The channel number being typed, or tuned to, for the player's corner.
  final String? numberEntry;
  final String? toast;

  /// Watch privately (friend-presence): a button after Captions, while
  /// Show what I'm watching is Friends.
  final ({String label, IconData icon, VoidCallback onPressed})? watchPrivately;

  /// Watch together (watch-together): a button after Captions, before
  /// Watch privately.
  final ({String label, IconData icon, VoidCallback onPressed})? watchTogether;

  /// In a watch party: its members, reactions, Invite and Leave, under the
  /// player.
  final Widget? partyBar;

  /// In a watch party, the transport acts on the whole party.
  final WatchParty? party;

  /// The friends watching a shared channel, for its row and the now panel.
  final List<ShareProfile> Function(Channel? channel)? watchersOf;

  /// A channel row's height, in canvas units.
  static const rowHeight = 150.0;

  /// The tab row's height: tabs a finger can hit.
  static const tabRowHeight = 92.0;

  /// How long the player's buttons stay up after a tap.
  static const controlsFor = Duration(seconds: 3);

  /// How long they stay with the transport controls among them.
  static const transportFor = Duration(seconds: 5);

  @override
  State<PortraitWatchScreen> createState() => PortraitWatchScreenState();
}

class PortraitWatchScreenState extends State<PortraitWatchScreen> {
  late String _tab;
  late DateTime _now;
  Timer? _clock;
  bool _controls = true;
  Timer? _controlsTimer;
  final _scroll = ScrollController();
  final _tunedRow = FocusNode(debugLabel: 'tuned channel');

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _tab = savedGuideTab(AppScope.read(context));
    // The guide's clock: what's on now and next stays current.
    _clock = Timer.periodic(const Duration(seconds: 5), (_) => setState(() => _now = DateTime.now()));
    // The player's buttons show at first, so they can be found.
    _controlsTimer = Timer(PortraitWatchScreen.controlsFor, _hideControls);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToTuned());
  }

  @override
  void dispose() {
    _clock?.cancel();
    _controlsTimer?.cancel();
    _scroll.dispose();
    _tunedRow.dispose();
    super.dispose();
  }

  void _hideControls() {
    if (mounted) setState(() => _controls = false);
  }

  void _showControls() {
    widget.onTouch?.call();
    showControls();
  }

  /// Shows the player's buttons (a tap, or a media key).
  void showControls() {
    _controlsTimer?.cancel();
    setState(() => _controls = true);
    final transport = AppScope.tunerOf(context).canTimeshift;
    _controlsTimer = Timer(transport ? PortraitWatchScreen.transportFor : PortraitWatchScreen.controlsFor, () {
      // Not with a seek pending.
      if (mounted && AppScope.tunerOf(context).seekTarget != null) {
        showControls();
      } else {
        _hideControls();
      }
    });
  }

  List<Channel> _channels() => shownGuideTab(AppScope.read(context).guideTabs(), _tab).channels;

  /// Scrolls the tuned channel into view, a row below the top.
  void _scrollToTuned() {
    if (!mounted || !_scroll.hasClients) return;
    final tuned = AppScope.tunerOf(context).channel;
    final i = _channels().indexWhere((c) => c.id == tuned?.id);
    final target = i <= 0 ? 0.0 : (i - 1) * PortraitWatchScreen.rowHeight;
    _scroll.jumpTo(min(target, _scroll.position.maxScrollExtent));
  }

  /// Gives the tuned channel's row keyboard focus (or the first row's).
  void focusTuned() {
    _scrollToTuned();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_tunedRow.context != null) {
        _tunedRow.requestFocus();
      } else {
        FocusScope.of(context).nextFocus();
      }
    });
  }

  void _selectTab(GuideTab tab) {
    widget.onTouch?.call();
    if (tab.id == _tab) return;
    setState(() => _tab = tab.id);
    unawaited(AppScope.read(context).setGuideTab(tab.id));
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToTuned());
  }

  Future<void> _showSchedule(Channel ch) async {
    widget.onTouch?.call();
    final picked = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.guide.panel,
      barrierColor: Colors.black87,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(context.guide.radius * 3))),
      builder: (_) => ChannelScheduleSheet(channel: ch, from: DateTime.now()),
    );
    if (!mounted) return;
    if (picked == true) widget.onTune(ch);
    // A program's card (on-demand D3).
    if (picked is ScheduledProgram) {
      await showProgramCard(context,
          channel: ch, program: picked, inParty: widget.party?.active ?? false, onWatchChannel: () => widget.onTune(ch));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final tuner = AppScope.tunerOf(context);
    final g = context.guide;
    final layout = ScreenLayout.of(context);
    final padding = MediaQuery.paddingOf(context);
    final tabs = app.guideTabs();
    final tab = shownGuideTab(tabs, _tab);
    final channels = tab.channels;
    final tuned = tuner.channel;
    return DecoratedBox(
      decoration: g.backdrop,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(color: Colors.black, child: SizedBox(height: padding.top)),
          _player(g),
          ?widget.partyBar,
          if (tuned != null)
            PortraitNowPanel(
              channel: tuned,
              now: tuner.shifted ? tuner.viewNow() : _now,
              inBreak: tuner.inBreak,
              gutter: layout.gutter,
              schedule: tuner.schedule,
              behind: tuner.shifted ? tuner.behind : null,
              watchers: widget.watchersOf?.call(tuned) ?? const [],
            ),
          if (widget.onDemand case final od?)
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(layout.gutter, 4, layout.gutter, 12),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TvButton(
                  key: const ValueKey('portrait-on-demand'),
                  label: od.label,
                  icon: Icons.video_library,
                  onPressed: () {
                    widget.onTouch?.call();
                    od.onPressed();
                  },
                ),
              ),
            ),
          GuideTabRow(
            tabs: tabs,
            selected: tab.id,
            focused: false,
            height: PortraitWatchScreen.tabRowHeight,
            sidePadding: layout.gutter,
            fontSize: 26,
            onSelect: _selectTab,
          ),
          // Which server each colour is (guide-server-colors).
          if (app.guideColorsOn)
            Container(
              height: 44,
              color: g.header,
              padding: EdgeInsets.symmetric(horizontal: layout.gutter),
              alignment: AlignmentDirectional.centerStart,
              child: GuideColorKey(entries: guideKeyEntries(app), fontSize: 20),
            ),
          Expanded(
            child: Stack(
              children: [
                if (channels.isEmpty)
                  Center(child: Text(tr.noChannels, style: g.display(36, color: g.textDim)))
                else
                  FocusTraversalGroup(
                    child: ListView.builder(
                      controller: _scroll,
                      itemExtent: PortraitWatchScreen.rowHeight,
                      // The bar, when it's there, keeps clear of the system's
                      // navigation area itself.
                      padding: EdgeInsets.only(bottom: widget.onOnDemand == null ? padding.bottom : 0),
                      itemCount: channels.length,
                      itemBuilder: (context, i) {
                        final ch = channels[i];
                        final isTuned = ch.id == tuned?.id;
                        return _ChannelRow(
                          key: ValueKey(ch.id),
                          channel: ch,
                          schedule: app.scheduleFor(ch),
                          now: _now,
                          tuned: isTuned,
                          gutter: layout.gutter,
                          focusNode: isTuned ? _tunedRow : null,
                          watchers: widget.watchersOf?.call(ch) ?? const [],
                          onTap: () {
                            widget.onTouch?.call();
                            widget.onTune(ch);
                          },
                          onLongPress: () => _showSchedule(ch),
                        );
                      },
                    ),
                  ),
                if (widget.toast case final toast?)
                  PositionedDirectional(
                    top: 16,
                    start: layout.gutter,
                    end: layout.gutter,
                    child: IgnorePointer(child: Center(child: TvToast(toast))),
                  ),
              ],
            ),
          ),
          if (widget.onOnDemand case final onOnDemand?)
            DestinationBar(
              selected: Destination.guide,
              onSelect: (d) {
                widget.onTouch?.call();
                if (d == Destination.onDemand) onOnDemand();
              },
            ),
        ],
      ),
    );
  }

  /// The live picture at 16:9, with the TV screen's overlays; a tap shows
  /// Full screen and Menu and the transport controls, a long-press opens the
  /// menu.
  Widget _player(GuideTheme g) {
    final tuner = AppScope.tunerOf(context);
    if (tuner.channel?.isYouTube == true) return _youTubePlayer(g, tuner);
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _showControls,
        onLongPress: () {
          widget.onTouch?.call();
          widget.onMenu();
        },
        child: ColoredBox(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              FittedBox(
                child: SizedBox.fromSize(
                  size: ScreenLayout.tvCanvas,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      widget.picture,
                      if (widget.numberEntry case final text?)
                        PositionedDirectional(top: 60, end: 90, child: ChannelNumberOsd(text: text))
                      else if (tuner.paused && !_controls)
                        const PositionedDirectional(top: 60, end: 90, child: PausedChip()),
                    ],
                  ),
                ),
              ),
              IgnorePointer(
                ignoring: !_controls,
                child: AnimatedOpacity(
                  opacity: _controls ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Stack(
                    children: [
                      if (tuner.canTimeshift && _controls)
                        Positioned.fill(
                          child: TransportBar(
                            tuner: tuner,
                            party: widget.party,
                            compact: true,
                            onInteract: _showControls,
                          ),
                        ),
                      // Sleep, Menu and Captions fit the player's width on the
                      // narrowest phones: the row scales down rather than
                      // running off the left edge.
                      PositionedDirectional(
                        top: 12,
                        end: 12,
                        start: 12,
                        child: Align(
                          alignment: AlignmentDirectional.topEnd,
                          child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.topEnd,
                          child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.onSleep case final onSleep?) ...[
                              _PlayerButton(label: tr.sleep, icon: Icons.bedtime, onPressed: () {
                                widget.onTouch?.call();
                                onSleep();
                              }),
                              const SizedBox(width: 12),
                            ],
                            _PlayerButton(label: tr.menu, icon: Icons.settings, onPressed: () {
                              widget.onTouch?.call();
                              widget.onMenu();
                            }),
                            if (widget.onCaptions case final onCaptions?) ...[
                              const SizedBox(width: 12),
                              _PlayerButton(label: captionsButtonLabel(tuner), icon: Icons.closed_caption, onPressed: () {
                                widget.onTouch?.call();
                                onCaptions();
                              }),
                            ],
                            if (widget.onAudio case final onAudio?) ...[
                              const SizedBox(width: 12),
                              _audioButton(tuner, onAudio),
                            ],
                            if (widget.onQuality case final onQuality?) ...[
                              const SizedBox(width: 12),
                              _qualityButton(tuner, onQuality),
                            ],
                            if (widget.watchTogether case final b?) ...[
                              const SizedBox(width: 12),
                              _PlayerButton(label: b.label, icon: b.icon, onPressed: () {
                                widget.onTouch?.call();
                                b.onPressed();
                              }),
                            ],
                            if (widget.watchPrivately case final b?) ...[
                              const SizedBox(width: 12),
                              _PlayerButton(label: b.label, icon: b.icon, onPressed: () {
                                widget.onTouch?.call();
                                b.onPressed();
                              }),
                            ],
                          ],
                        ),
                        ),
                        ),
                      ),
                      Positioned(  // physical: beside the compact transport bar's seek bar, which stays left to right
                        bottom: 12,
                        right: 12,
                        child: _PlayerButton(
                            label: tr.fullScreen, icon: Icons.fullscreen, onPressed: widget.onFullScreen),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on PortraitWatchScreenState {
  /// Quality and the cap in effect; "Auto", greyed and inert, on a YouTube
  /// channel (player-options).
  Widget _audioButton(Tuner tuner, VoidCallback onAudio) => _PlayerButton(
        key: const ValueKey('portrait-audio'),
        label: audioButtonLabel(tuner),
        icon: Icons.audiotrack,
        onPressed: audioAvailable(tuner)
            ? () {
                widget.onTouch?.call();
                onAudio();
              }
            : null,
      );

  Widget _qualityButton(Tuner tuner, VoidCallback onQuality) => _PlayerButton(
        key: const ValueKey('portrait-quality'),
        label: tr.playerQualityValue(qualityButtonValue(tuner)),
        icon: Icons.high_quality,
        onPressed: qualityAvailable(tuner)
            ? () {
                widget.onTouch?.call();
                onQuality();
              }
            : null,
      );

  /// A YouTube channel (youtube-playback D9): YouTube's player at the full
  /// width with nothing over it (touch reaches YouTube's own controls), and
  /// the channel number, Paused chip and buttons in a row under it.
  Widget _youTubePlayer(GuideTheme g, Tuner tuner) {
    void touch(VoidCallback f) {
      widget.onTouch?.call();
      f();
    }

    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AspectRatio(
        aspectRatio: 16 / 9,
        child: ColoredBox(
          color: Colors.black,
          child: FittedBox(child: SizedBox.fromSize(size: ScreenLayout.tvCanvas, child: widget.picture)),
        ),
      ),
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerEnd,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (widget.numberEntry case final text?) ...[
              ChannelNumberOsd(text: text),
              const SizedBox(width: 12),
            ] else if (tuner.paused) ...[
              const PausedChip(),
              const SizedBox(width: 12),
            ],
            if (widget.onSleep case final onSleep?) ...[
              _PlayerButton(label: tr.sleep, icon: Icons.bedtime, onPressed: () => touch(onSleep)),
              const SizedBox(width: 12),
            ],
            _PlayerButton(label: tr.menu, icon: Icons.settings, onPressed: () => touch(widget.onMenu)),
            if (widget.onCaptions case final onCaptions?) ...[
              const SizedBox(width: 12),
              _PlayerButton(label: captionsButtonLabel(tuner), icon: Icons.closed_caption, onPressed: () => touch(onCaptions)),
            ],
            if (widget.onAudio case final onAudio?) ...[
              const SizedBox(width: 12),
              _audioButton(tuner, onAudio),
            ],
            if (widget.onQuality case final onQuality?) ...[
              const SizedBox(width: 12),
              _qualityButton(tuner, onQuality),
            ],
            const SizedBox(width: 12),
            _PlayerButton(label: tr.fullScreen, icon: Icons.fullscreen, onPressed: widget.onFullScreen),
          ]),
        ),
      ),
    ]);
  }
}

/// A finger-sized button over the player.
class _PlayerButton extends StatelessWidget {
  const _PlayerButton({super.key, required this.label, required this.icon, required this.onPressed});

  final String label;
  final IconData icon;

  /// Null: greyed, and a tap does nothing.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Disabled, it still takes the tap: it isn't a tap on the player.
        onTap: onPressed ?? () {},
        child: Opacity(
          opacity: onPressed == null ? 0.4 : 1,
          child: Container(
          height: 80,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          decoration: BoxDecoration(
            color: g.panel.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(40),
            border: Border.all(color: g.cellBorder, width: 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 40, color: g.text),
              const SizedBox(width: 10),
              Text(label, style: g.display(26, weight: FontWeight.w700)),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

/// What the guide shows for [schedule] at [now], and after it.
({ScheduledProgram now, ScheduledProgram next})? _nowNext(ProgramSchedule? schedule, DateTime now) {
  if (schedule == null) return null;
  final p = schedule.guideProgramAt(now);
  return (now: p, next: schedule.guideProgramAt(p.end));
}

double _progress(ScheduledProgram p, DateTime now) =>
    (p.offsetAt(now).inSeconds / p.duration.inSeconds.clamp(1, 1 << 30)).clamp(0.0, 1.0);

/// The tuned channel: its number, logo and name, what's on and what's next.
class PortraitNowPanel extends StatelessWidget {
  const PortraitNowPanel(
      {super.key,
      required this.channel,
      required this.now,
      required this.inBreak,
      required this.gutter,
      this.schedule,
      this.behind,
      this.watchers = const []});

  final Channel channel;
  final DateTime now;
  final bool inBreak;
  final double gutter;

  /// Friends watching this shared channel (friend-presence).
  final List<ShareProfile> watchers;

  /// The schedule what's on screen comes from (the channel's own if null).
  final ProgramSchedule? schedule;

  /// How far behind the schedule the viewer is, if they are.
  final Duration? behind;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final on = _nowNext(schedule ?? AppScope.read(context).scheduleFor(channel), now);
    final p = on?.now;
    final next = on?.next;
    return Container(
      color: g.panel,
      padding: EdgeInsetsDirectional.fromSTEB(gutter, 20, gutter, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                decoration: BoxDecoration(color: g.accent, borderRadius: BorderRadius.circular(g.radius)),
                // On demand has no number: its icon instead.
                child: Tuner.isOnDemand(channel)
                    ? Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Icon(Icons.video_library, size: 30, color: g.onFocus))
                    : Text('${channel.number}', style: g.display(34, weight: FontWeight.w800, color: g.onFocus)),
              ),
              const SizedBox(width: 16),
              ChannelLogo(icon: channel.icon, size: 48, width: 84, fallbackText: channel.displayName),
              const SizedBox(width: 16),
              Expanded(
                child: ServerText(channel.displayName.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: g.display(26, weight: FontWeight.w700, color: g.accent)),
              ),
              if (channel.isLive) ...[const SizedBox(width: 12), const LiveTag(size: 24)],
              if (watchers.isNotEmpty) ...[const SizedBox(width: 12), FriendAvatarStack(friends: watchers, size: 44)],
              if (behind case final b?) ...[
                const SizedBox(width: 12),
                Text(formatBehind(b), style: g.display(26, weight: FontWeight.w700, color: g.accent)),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (p?.isPremiere ?? false) ...[const NewTag(size: 26), const SizedBox(width: 12)],
              Expanded(
                child: ServerText(p?.title ?? tr.tuning2,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: g.display(40, weight: FontWeight.w800)),
              ),
            ],
          ),
          if (p != null) ...[
            ServerText(
              inBreak
                  ? commercialBreakLabel
                  : [
                      if (p.displayBlockTitle != null) p.displayBlockTitle!.toUpperCase(),
                      p.isMusicHour ? musicHourLine(p, now) : p.subtitle,
                      if (p.endsEarly) endsEarlyLabel,
                    ].joinShown('  ·  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: inBreak ? g.body(24, weight: FontWeight.w600, color: g.accent) : g.body(24, color: g.textDim),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(formatRange(p.start, p.end), style: g.body(22, color: g.textDim)),
                if (p.isOnAt(now) && !p.isOffAir) ...[
                  const SizedBox(width: 16),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: _progress(p, now),
                      minHeight: 8,
                      color: g.accent,
                      backgroundColor: g.cell,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ],
            ),
            if (next != null) ...[
              const SizedBox(height: 8),
              Text(tr.next(formatTime(next.start), next.title),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: g.body(22, color: g.textDim)),
            ],
          ],
        ],
      ),
    );
  }
}

/// One channel in the list: what's on now with its progress, and next.
class _ChannelRow extends StatelessWidget {
  const _ChannelRow({
    super.key,
    required this.channel,
    required this.schedule,
    required this.now,
    required this.tuned,
    required this.gutter,
    required this.onTap,
    required this.onLongPress,
    this.focusNode,
    this.watchers = const [],
  });

  final Channel channel;
  final ProgramSchedule? schedule;

  /// Friends watching this shared channel (friend-presence).
  final List<ShareProfile> watchers;
  final DateTime now;
  final bool tuned;
  final double gutter;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final on = _nowNext(schedule, now);
    final p = on?.now;
    // The program on now in its server's colour (guide-server-colors).
    final tint = p == null ? null : AppScope.of(context).colorOf(channel, p);
    return GestureDetector(
      onLongPress: onLongPress,
      onSecondaryTap: onLongPress,
      child: TvFocusable(
        focusNode: focusNode,
        onPressed: onTap,
        builder: (context, focused) {
          final fg = focused ? g.onFocus : g.text;
          final dim = focused ? g.onFocus : g.textDim;
          return Container(
            margin: const EdgeInsets.only(bottom: 3),
            padding: EdgeInsetsDirectional.fromSTEB(gutter - (tuned ? 8 : 0), 14, gutter, 14),
            decoration: BoxDecoration(
              color: focused ? g.focus : (tuned ? g.cellBorder : tint?.bandIn(g) ?? g.channelColumn),
              border: tuned ? BorderDirectional(start: BorderSide(color: g.accent, width: 8)) : null,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 76,
                  child: Text('${channel.number}',
                      maxLines: 1,
                      style: g.display(34, weight: FontWeight.w800, color: focused ? g.onFocus : g.accent)),
                ),
                ChannelLogo(icon: channel.icon, size: 52, width: 84, fallbackText: channel.displayName),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ServerText(channel.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: g.display(22, weight: FontWeight.w600, color: dim)),
                          ),
                          if (watchers.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            FriendAvatarStack(friends: watchers, size: 30),
                            const SizedBox(width: 8),
                          ],
                          if (tuned) Icon(Icons.volume_up, size: 26, color: focused ? g.onFocus : g.accent),
                        ],
                      ),
                      Row(
                        children: [
                          if (p?.isPremiere ?? false) ...[const NewTag(size: 18), const SizedBox(width: 8)],
                          Expanded(
                            child: ServerText(
                              p == null ? tr.noProgramming : (p.isMusicHour ? musicHourLine(p, now) : p.title),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: g.display(28, weight: FontWeight.w700, color: fg),
                            ),
                          ),
                        ],
                      ),
                      if (p != null && p.isOnAt(now) && !p.isOffAir)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: LinearProgressIndicator(
                            value: _progress(p, now),
                            minHeight: 5,
                            color: focused ? g.onFocus : g.accent,
                            backgroundColor: g.cell,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      if (watchers.isNotEmpty && p != null && p.isOnAt(now))
                        Text(watchingLabel(watchers),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: g.body(22, weight: FontWeight.w700, color: focused ? g.onFocus : g.accent))
                      else if (on?.next case final next?)
                        ServerText('${formatTime(next.start)}  ${next.title}',
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: g.body(22, color: dim)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A channel's schedule for the profile's Guide range (guide-range), with a
/// Watch button (long-press on a row).
/// Pops true for Watch.
class ChannelScheduleSheet extends StatelessWidget {
  const ChannelScheduleSheet({super.key, required this.channel, required this.from});

  final Channel channel;
  final DateTime from;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final layout = ScreenLayout.of(context);
    final app = AppScope.read(context);
    final schedule = app.scheduleFor(channel);
    final programs = schedule?.guideProgramsBetween(from, from.add(app.settings.guideRange)) ?? const [];
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: layout.canvas.height * 0.75),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(layout.gutter, 28, layout.gutter, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ChannelLogo(icon: channel.icon, size: 48, width: 84, fallbackText: channel.displayName),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ServerText('${channel.number}  ${channel.displayName.toUpperCase()}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: g.display(30, weight: FontWeight.w800, color: g.accent)),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TvButton(
                label: tr.watch,
                icon: Icons.play_arrow,
                expand: true,
                autofocus: true,
                onPressed: () => Navigator.pop(context, true),
              ),
              const SizedBox(height: 16),
              Flexible(
                child: programs.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(tr.noProgramming, style: g.display(28, color: g.textDim)),
                      )
                    : ListView(
                        shrinkWrap: true,
                        children: [
                          for (final p in programs)
                            // A program's card opens from its row (on-demand D3).
                            TvFocusable(
                              key: ValueKey('sheet:${p.start.toIso8601String()}'),
                              onPressed: () => Navigator.pop(context, p),
                              builder: (context, focused) => Container(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              foregroundDecoration: focused ? BoxDecoration(border: Border.all(color: g.focus, width: 3)) : null,
                              // Each program in its server's colour (guide-server-colors).
                              padding: EdgeInsets.symmetric(vertical: 6, horizontal: app.guideColorsOn ? 8 : 0),
                              color: app.colorOf(channel, p)?.cellIn(g),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 150,
                                    child: Text(p.isOnAt(from) ? tr.now : formatTime(p.start),
                                        style: g.display(26, weight: FontWeight.w700, color: g.accent)),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            if (p.isPremiere) ...[const NewTag(size: 18), const SizedBox(width: 8)],
                                            Expanded(
                                              child: ServerText(p.title,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: g.display(28, weight: FontWeight.w700)),
                                            ),
                                          ],
                                        ),
                                        ServerText(
                                          [
                                            if (p.displayBlockTitle != null) p.displayBlockTitle!.toUpperCase(),
                                            p.isMusicHour ? tr.music : p.subtitle,
                                          ].joinShown('  ·  '),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: g.body(22, color: g.textDim),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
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
    );
  }
}
