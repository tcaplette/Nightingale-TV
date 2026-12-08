import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show Client;

import 'backup/backup_archive.dart';
import 'channels/channel.dart';
import 'channels/retro.dart';
export 'channels/retro.dart';
import 'channels/channel_generator.dart';
import 'channels/lineup_allocator.dart';
import 'library/watch_history.dart';
import 'channels/show_key_remap.dart';
import 'channels/channel_groups.dart';
import 'channels/channel_groups.dart' as channel_groups show m3uGroupFor;
import 'channels/channel_numbers.dart';
import 'channels/premieres.dart';
import 'channels/program_block.dart';
import 'channels/schedule.dart';
import 'channels/server_colors.dart';
export 'channels/server_colors.dart';
import 'commercials/analysis/analysis_cache.dart';
import 'commercials/analysis/detections.dart';
import 'commercials/analysis/ffmpeg_runner.dart';
import 'commercials/analysis/media_analyzer.dart';
import 'commercials/analysis/server_analysis.dart';
import 'commercials/analysis/stream_proxy.dart';
import 'commercials/break_plan.dart';
import 'commercials/break_sources.dart';
import 'commercials/commercial_catalog.dart';
import 'commercials/commercial_pool.dart';
import 'data/app_storage.dart';
import 'icons/custom_icons.dart';
import 'library/index_builder.dart';
import 'library/library_index.dart';
import 'library/library_merge.dart';
import 'live/live_data.dart';
import 'live/live_download.dart';
import 'live/live_refresher.dart';
import 'live/live_source.dart';
import 'live/live_source_files.dart';
import 'live/live_source_client.dart';
import 'live/live_tv_manager.dart';
import 'platform/memory_pressure.dart';
import 'platform/platform_info.dart';
import 'playback/android_device_profile.dart';
import 'playback/audio_tracks.dart';
import 'playback/caption_size.dart';
import 'playback/caption_style.dart';
import 'playback/hdr_mark.dart';
import 'playback/playback_diagnostics.dart';
import 'server/languages.dart';
import 'server/live_tv.dart';
import 'server/media_server.dart';
import 'server/plex/plex_account.dart';
import 'server/plex/plex_client.dart';
import 'server/plex/plex_connections.dart';
import 'server/server_clients.dart';
import 'server/server_set.dart';
import 'server/smb/smb_gateway.dart';
import 'server/smb/smb_library.dart';
import 'server/smb/smb_profile.dart';
import 'server/smb/smb_server.dart';
import 'server/youtube/youtube_api.dart';
import 'server/youtube/youtube_client_config.dart';
import 'server/youtube/youtube_server.dart';
import 'ui/format.dart';
import 'l10n/tr.dart';
import 'reporting/error_reports.dart';
import 'sharing/channel_recipe.dart';
import 'sharing/recipe_cache.dart';
import 'sharing/recipe_matcher.dart';
import 'reporting/report_breadcrumbs.dart';
import 'reporting/startup_trail.dart';
import 'ondemand/on_demand_history.dart';
import 'ondemand/on_demand_queue.dart';
import 'ondemand/on_demand_schedule.dart';

/// A choice for the maximum streaming bitrate: Original (no [kbps]) or a
/// fixed cap.
typedef BitratePreset = ({String label, int? kbps});

/// A playback decision kept for the session: the conversion's URL template
/// (null: direct play), and whether that conversion keeps the video (a
/// direct stream).
/// A playback decision as kept for the session: the conversion's template
/// (null for direct play), and the item's audio tracks as the server listed
/// them (audio-tracks D2).
typedef Decision = ({Uri? template, bool directStream, List<AudioTrack> audio});

/// A `PlaybackInfo` request's outcome: the decision, or what went wrong.
typedef _Asked = ({Decision? decision, Object? error, StackTrace? stack});

/// "Transcode only if needed": off unless the user turns it on. Per PC, not
/// per profile, since it's about this machine and its network.
class PlaybackSettings {
  /// A fixed [maxKbps] cap, or Original when it's null.
  const PlaybackSettings(
      {this.transcodeIfNeeded = false,
      this.maxKbps,
      this.volumeLeveling = false,
      this.breakNotices = true,
      this.pauseAndRewind = true,
      this.onScreenClock = false,
      this.captions = false,
      this.captionLanguage,
      this.captionSize,
      this.captionStyle,
      this.captionsChosen = false,
      this.audioLanguage,
      this.audioDescription,
      this.reportPlayback = true,
      this.stillWatchingAfter = defaultStillWatching});

  /// A setting never saved: transcoding and leveling off, with Original
  /// chosen; break notices on.
  static const off = PlaybackSettings();

  /// Convert a program when it's over the cap or won't direct-play.
  final bool transcodeIfNeeded;

  /// The fixed cap in kbps, kept while the toggle is off; null is Original
  /// (no limit).
  final int? maxKbps;

  /// Even out loudness between programs and commercials as they play.
  final bool volumeLeveling;

  /// Count down before commercials start and before the program comes back.
  final bool breakNotices;

  /// Pause, skip and restart on generated channels (timeshift).
  final bool pauseAndRewind;

  /// Show the time of day in the corner of the picture.
  final bool onScreenClock;

  /// Captions (subtitles) on, on every program that has them.
  final bool captions;

  /// The language of the caption track picked last (ISO 639-2, `eng`), kept
  /// while captions are off; null until one is picked.
  final String? captionLanguage;

  /// The caption size this profile chose, for everything it watches; null
  /// until it chooses one (see [AppState.captionSize]).
  final CaptionSize? captionSize;

  /// The caption style this profile chose (caption-style D1); null until it
  /// chooses one, when it follows the system's (see [AppState.captionLook]).
  final CaptionStyle? captionStyle;

  /// Whether this profile has turned captions on or off in the app (the
  /// picker, a caption key, the phone remote, the menu); until it has, the
  /// system's Captions switch decides (caption-style D4,
  /// [AppState.captionsOn]).
  final bool captionsChosen;

  /// The language of the audio track picked last (audio-tracks, "Saved
  /// audio preferences"), ISO 639-2; null until one is picked.
  final String? audioLanguage;

  /// Audio description tracks first: true once a described track is
  /// picked, false once a regular one is; null while the profile has never
  /// chosen, when the system's audio description setting decides
  /// ([AppState.audioRule]).
  final bool? audioDescription;

  /// Tell the server what's watched: start, progress and stopped reports,
  /// which change its play counts, watched marks and dashboard. Off sends
  /// none (play-reporting).
  final bool reportPlayback;

  /// How long a channel plays with no input before the app asks whether
  /// anyone is still watching (idle-power); null is Off.
  final Duration? stillWatchingAfter;

  static const defaultStillWatching = Duration(hours: 4);

  /// The still-watching choices, in this order, Off first.
  static List<({String label, Duration? after})> get stillWatchingChoices => [
        (label: tr.stillWatchingOff, after: null),
        (label: tr.afterHours(2), after: const Duration(hours: 2)),
        (label: tr.afterHours(4), after: const Duration(hours: 4)),
        (label: tr.afterHours(8), after: const Duration(hours: 8)),
      ];

  /// In this order, Original first.
  static List<BitratePreset> get presets => [
        (label: tr.bitrateOriginal, kbps: null),
        (label: tr.bitrate40, kbps: 40000),
        (label: tr.bitrate20, kbps: 20000),
        (label: tr.bitrate12, kbps: 12000),
        (label: tr.bitrate8, kbps: 8000),
        (label: tr.bitrate4, kbps: 4000),
      ];

  /// The preset cap at or below [kbps], never below the lowest (4 Mbps).
  static int capAtOrBelow(num kbps) {
    final caps = [for (final p in presets) ?p.kbps];
    return caps.firstWhere((c) => c <= kbps, orElse: () => caps.last);
  }

  BitratePreset get preset => presets.firstWhere((p) => p.kbps == maxKbps);

  /// The cap in effect, in kbps: the chosen cap, or null when off or
  /// Original. Nothing observed during playback lowers it.
  int? capKbps() => transcodeIfNeeded ? maxKbps : null;

  /// Whether playback decisions made under [other] still hold: everything
  /// but [breakNotices], [pauseAndRewind], [onScreenClock], the captions,
  /// [reportPlayback] and [stillWatchingAfter], which change no decision, is
  /// the same. The audio preferences count: a share's file plays directly
  /// or converts by the codec of the track they choose.
  bool decidesLike(PlaybackSettings other) =>
      copyWith(
          breakNotices: other.breakNotices,
          pauseAndRewind: other.pauseAndRewind,
          onScreenClock: other.onScreenClock,
          captions: other.captions,
          captionLanguage: () => other.captionLanguage,
          captionSize: () => other.captionSize,
          captionStyle: () => other.captionStyle,
          captionsChosen: other.captionsChosen,
          reportPlayback: other.reportPlayback,
          stillWatchingAfter: () => other.stillWatchingAfter) ==
      other;

  PlaybackSettings copyWith(
          {bool? transcodeIfNeeded,
          BitratePreset? bitrate,
          bool? volumeLeveling,
          bool? breakNotices,
          bool? pauseAndRewind,
          bool? onScreenClock,
          bool? captions,
          String? Function()? captionLanguage,
          CaptionSize? Function()? captionSize,
          CaptionStyle? Function()? captionStyle,
          bool? captionsChosen,
          String? Function()? audioLanguage,
          bool? Function()? audioDescription,
          bool? reportPlayback,
          Duration? Function()? stillWatchingAfter}) =>
      PlaybackSettings(
        transcodeIfNeeded: transcodeIfNeeded ?? this.transcodeIfNeeded,
        maxKbps: bitrate == null ? maxKbps : bitrate.kbps,
        volumeLeveling: volumeLeveling ?? this.volumeLeveling,
        breakNotices: breakNotices ?? this.breakNotices,
        pauseAndRewind: pauseAndRewind ?? this.pauseAndRewind,
        onScreenClock: onScreenClock ?? this.onScreenClock,
        captions: captions ?? this.captions,
        captionLanguage: captionLanguage == null ? this.captionLanguage : captionLanguage(),
        captionSize: captionSize == null ? this.captionSize : captionSize(),
        captionStyle: captionStyle == null ? this.captionStyle : captionStyle(),
        // Captions turned on or off in the app are the profile's own choice.
        captionsChosen: captionsChosen ?? (captions != null || this.captionsChosen),
        audioLanguage: audioLanguage == null ? this.audioLanguage : audioLanguage(),
        audioDescription: audioDescription == null ? this.audioDescription : audioDescription(),
        reportPlayback: reportPlayback ?? this.reportPlayback,
        stillWatchingAfter: stillWatchingAfter == null ? this.stillWatchingAfter : stillWatchingAfter(),
      );

  Map<String, Object?> toJson() => {
        'transcodeIfNeeded': transcodeIfNeeded,
        'bitrate': maxKbps ?? 'original',
        'volumeLeveling': volumeLeveling,
        'breakNotices': breakNotices,
        'pauseAndRewind': pauseAndRewind,
        'onScreenClock': onScreenClock,
        'captions': captions,
        'captionLanguage': ?captionLanguage,
        'captionSize': ?captionSize?.name,
        'captionStyle': ?captionStyle?.toJson(),
        'captionsChosen': captionsChosen,
        'audioLanguage': ?audioLanguage,
        'audioDescription': ?audioDescription,
        'reportPlayback': reportPlayback,
        'stillWatchingAfterMinutes': stillWatchingAfter?.inMinutes ?? 'off',
      };

  /// A missing or unreadable setting is off with Original chosen. A saved
  /// "auto" (removed) is Original, with the toggle as it was; a saved cap
  /// snaps to the preset at or below it (4 Mbps for anything lower). Saved
  /// before Auto (as `maxBitrateMbps`), the same rules apply. Volume
  /// leveling is off unless saved as on; break notices and pause and rewind
  /// are on unless saved as off; the on-screen clock and captions are off
  /// unless saved as on, with no caption language unless one was saved and
  /// no caption size unless a known one was, and no caption style unless a
  /// known one was. Captions count as chosen when saved so, or, saved before
  /// that was kept, when they were on or had a language (caption-style D4);
  /// playback reports are on unless saved as off. The still-watching time
  /// is 4 hours unless saved as Off or as one of the other choices.
  factory PlaybackSettings.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return off;
    final captions = json['captions'] == true;
    final language = json['captionLanguage'] is String ? json['captionLanguage'] as String : null;
    final size = CaptionSize.fromName(json['captionSize']);
    final style = CaptionStyle.fromJson(json['captionStyle']);
    final chosen = json['captionsChosen'] is bool ? json['captionsChosen'] as bool : captions || language != null;
    final audio = json['audioLanguage'] is String ? json['audioLanguage'] as String : null;
    final described = json['audioDescription'] is bool ? json['audioDescription'] as bool : null;
    final on = json['transcodeIfNeeded'] == true;
    final leveling = json['volumeLeveling'] == true;
    final notices = json['breakNotices'] != false;
    final rewind = json['pauseAndRewind'] != false;
    final clock = json['onScreenClock'] == true;
    final reports = json['reportPlayback'] != false;
    final savedStill = json['stillWatchingAfterMinutes'];
    final still = savedStill == 'off'
        ? null
        : stillWatchingChoices
                .map((c) => c.after)
                .firstWhere((d) => d != null && savedStill is num && d.inMinutes == savedStill, orElse: () => null) ??
            defaultStillWatching;
    final bitrate = json['bitrate'];
    if (bitrate is num) {
      return PlaybackSettings(
          transcodeIfNeeded: on,
          maxKbps: capAtOrBelow(bitrate),
          volumeLeveling: leveling,
          breakNotices: notices,
          pauseAndRewind: rewind,
          onScreenClock: clock,
          captions: captions,
          captionLanguage: language,
          captionSize: size,
          captionStyle: style,
          captionsChosen: chosen,
          audioLanguage: audio,
          audioDescription: described,
          reportPlayback: reports,
          stillWatchingAfter: still);
    }
    if (!json.containsKey('bitrate')) {
      if (json['maxBitrateMbps'] case final num mbps) {
        return PlaybackSettings(
            transcodeIfNeeded: on,
            maxKbps: capAtOrBelow(mbps * 1000),
            volumeLeveling: leveling,
            breakNotices: notices,
            pauseAndRewind: rewind,
            onScreenClock: clock,
            captions: captions,
            captionLanguage: language,
            captionSize: size,
            captionStyle: style,
            captionsChosen: chosen,
            audioLanguage: audio,
            audioDescription: described,
            reportPlayback: reports,
            stillWatchingAfter: still);
      }
    }
    return PlaybackSettings(
        transcodeIfNeeded: on,
        volumeLeveling: leveling,
        breakNotices: notices,
        pauseAndRewind: rewind,
        onScreenClock: clock,
        captions: captions,
        captionLanguage: language,
        captionSize: size,
        captionStyle: style,
        captionsChosen: chosen,
        audioLanguage: audio,
        audioDescription: described,
        reportPlayback: reports,
        stillWatchingAfter: still);
  }

  @override
  bool operator ==(Object other) =>
      other is PlaybackSettings &&
      other.transcodeIfNeeded == transcodeIfNeeded &&
      other.maxKbps == maxKbps &&
      other.volumeLeveling == volumeLeveling &&
      other.breakNotices == breakNotices &&
      other.pauseAndRewind == pauseAndRewind &&
      other.onScreenClock == onScreenClock &&
      other.captions == captions &&
      other.captionLanguage == captionLanguage &&
      other.captionSize == captionSize &&
      other.captionStyle == captionStyle &&
      other.captionsChosen == captionsChosen &&
      other.audioLanguage == audioLanguage &&
      other.audioDescription == audioDescription &&
      other.reportPlayback == reportPlayback &&
      other.stillWatchingAfter == stillWatchingAfter;

  @override
  int get hashCode => Object.hash(
      transcodeIfNeeded, maxKbps, volumeLeveling, breakNotices, pauseAndRewind, onScreenClock, captions, captionLanguage,
      captionSize, captionStyle, captionsChosen, audioLanguage, audioDescription, reportPlayback, stillWatchingAfter);

  @override
  String toString() => 'PlaybackSettings(${transcodeIfNeeded ? 'on' : 'off'}, ${preset.label}, '
      'leveling ${volumeLeveling ? 'on' : 'off'}, notices ${breakNotices ? 'on' : 'off'}, rewind ${pauseAndRewind ? 'on' : 'off'}, '
      'clock ${onScreenClock ? 'on' : 'off'}, captions ${captions ? 'on' : 'off'} ${captionLanguage ?? '-'} ${captionSize?.name ?? '-'} ${captionStyle ?? '-'}${captionsChosen ? '' : ' (system)'}, '
      'audio ${audioLanguage ?? '-'}${audioDescription == true ? ' +AD' : ''}, '
      'reports ${reportPlayback ? 'on' : 'off'}, still watching ${stillWatchingAfter?.inHours ?? 'off'})';
}

/// What the TV is doing, as far as bandwidth goes.
enum PlaybackActivity {
  /// Nothing is streaming (idle, off air, standby, error).
  none,

  /// A stream is opening.
  tuning,

  /// A segment is playing.
  playing,
}

/// The analyzer's download budget while the TV plays, whatever the
/// setting: nothing while a stream opens; while one plays, a quarter of the
/// cap in effect, or with no cap, of the playing file's average bitrate
/// ([fileBitsPerSecond]), paused until that's known. Unlimited otherwise.
Budget analyzerBudget(PlaybackActivity activity, PlaybackSettings playback, {int? fileBitsPerSecond}) {
  switch (activity) {
    case PlaybackActivity.tuning:
      return const Budget.paused();
    case PlaybackActivity.none:
      return const Budget.unlimited();
    case PlaybackActivity.playing:
      final cap = playback.capKbps();
      final rate = cap == null ? fileBitsPerSecond : cap * 1000;
      // A quarter of it, in bytes per second.
      return rate == null ? const Budget.paused() : Budget.limited(rate ~/ 4 ~/ 8);
  }
}

/// How far ahead the TV guide and the portrait schedule sheet go, in whole
/// hours (guide-range).
abstract final class GuideRange {
  static const choices = [3, 5, 8];
  static const defaultHours = 8;

  /// [v] when it's one of [choices], else [defaultHours].
  static int parse(Object? v) => v is int && choices.contains(v) ? v : defaultHours;
}

class AppSettings {
  AppSettings({
    required this.installId,
    this.commercialPlan = BreakPlan.off,
    List<CommercialPool>? commercialPools,
    this.lastChannelId,
    this.playback = PlaybackSettings.off,
    this.migrated = false,
    this.logoMode = LogoMode.nowAndThen,
    this.retro = const RetroSettings(),
    List<ChannelGroup>? groups,
    List<String>? guideTabs,
    Set<String>? hiddenTabs,
    this.guideTab,
    this.premieres = const PremiereSettings(),
    this.lineupVersion = 0,
    this.guideRangeHours = GuideRange.defaultHours,
    Set<String>? removedLineupBlocks,
    Map<String, String>? serverColors,
    this.guideServerColors = true,
    OnDemandHistory? onDemandHistory,
    this.generatedChannelLimit,
    this.musicChannels = true,
    this.lineupRewriteNotice = false,
    this.lineupRewriteBanner = false,
    this.watchHistoryClearedAt,
  })  : serverColors = serverColors ?? {},
        onDemandHistory = onDemandHistory ?? OnDemandHistory(),
        commercialPools = commercialPools ?? [],
        groups = groups ?? [],
        guideTabs = guideTabs ?? [...GuideTabs.defaultOrder],
        hiddenTabs = hiddenTabs ?? {},
        removedLineupBlocks = removedLineupBlocks ?? {};

  /// Random per-install id; Jellyfin's DeviceId.
  final String installId;

  /// The main break plan; channels can have their own. Breaks only happen
  /// once a pool the plan uses has clips.
  BreakPlan commercialPlan;

  /// Where commercials come from.
  List<CommercialPool> commercialPools;
  String? lastChannelId;

  /// Transcode only if needed (off by default).
  PlaybackSettings playback;

  /// Loaded from an older format; save to finish upgrading it.
  final bool migrated;

  /// The main channel logo setting; channels can have their own.
  LogoMode logoMode;

  /// The main retro look and the Custom CRT style; channels can have their
  /// own look.
  RetroSettings retro;

  /// The profile's own channel groups, and the guide's tabs: their order
  /// (built-in ids and group ids), the hidden ones, and the one picked last.
  List<ChannelGroup> groups;
  List<String> guideTabs;
  Set<String> hiddenTabs;
  String? guideTab;

  /// The nightly new episode premiere slot.
  PremiereSettings premieres;

  /// Which one-time lineup cleanups have run: 0 for a lineup made before
  /// show identity, 1 once cleaned up (lineup-dedup D7), 2 once rebuilt for
  /// cable rules (cable-lineup D8), 3 once the genres became the 12 major
  /// ones, 4 once rebuilt for one home per title (lineup-rewrite D10).
  int lineupVersion;

  static const currentLineupVersion = 4;

  /// The Channels setting (lineup-rewrite D6): how many generated channels
  /// the lineup has at most; null is Automatic.
  int? generatedChannelLimit;

  /// The Music channels setting: off, the lineup has no generated music
  /// channels.
  bool musicChannels;

  /// The one-time rebuild notice (lineup-rewrite D10) is still to be shown
  /// on this device's TV screen, and its banner on its web admin.
  bool lineupRewriteNotice;
  bool lineupRewriteBanner;

  /// Clear watch history (lineup-rewrite D7): what the profile's devices
  /// recorded at or before it no longer counts, on every synced device.
  DateTime? watchHistoryClearedAt;

  /// Generated blocks (cable-dayparts) the user deleted, by id: refreshes
  /// don't make them again, until Reset channel lineup.
  Set<String> removedLineupBlocks;

  /// How far ahead the guide goes, one of [GuideRange.choices].
  int guideRangeHours;

  Duration get guideRange => Duration(hours: guideRangeHours);

  /// Guide colours chosen for servers and M3U sources (guide-server-colors),
  /// by server key or `live:<source id>`.
  Map<String, String> serverColors;

  /// Server colours in the guide; on unless turned off.
  bool guideServerColors;

  /// What was watched on demand on this device (on-demand D5).
  OnDemandHistory onDemandHistory;

  /// The pool settings from before break plans became, with an id that's
  /// the same every time the upgrade runs.
  static const legacyPoolId = 'pool-commercials';

  Map<String, Object?> toJson() => {
        'installId': installId,
        'commercialPlan': commercialPlan.toJson(),
        'commercialPools': [for (final p in commercialPools) p.toJson()],
        // Read by versions from before break plans, so a downgrade keeps
        // roughly the same setup.
        'commercialsEnabled': !commercialPlan.isOff,
        'commercialLibraryIds': {
          for (final p in commercialPools)
            for (final r in p.roots)
              if (r.isWholeLibrary) r.itemId,
        }.toList(),
        if (lastChannelId != null) 'lastChannelId': lastChannelId,
        'playback': playback.toJson(),
        'logoMode': logoMode.name,
        'retro': retro.toJson(),
        if (groups.isNotEmpty) 'groups': [for (final g in groups) g.toJson()],
        'guideTabs': guideTabs,
        if (hiddenTabs.isNotEmpty) 'hiddenTabs': hiddenTabs.toList(),
        if (guideTab != null) 'guideTab': guideTab,
        'premieres': premieres.toJson(),
        'lineupVersion': lineupVersion,
        'guideRangeHours': guideRangeHours,
        if (removedLineupBlocks.isNotEmpty) 'removedLineupBlocks': removedLineupBlocks.toList(),
        // Only when chosen, so one-server profiles save what they always did.
        if (serverColors.isNotEmpty) 'serverColors': serverColors,
        if (!guideServerColors) 'guideServerColors': false,
        if (!onDemandHistory.isEmpty) 'onDemandHistory': onDemandHistory.toJson(),
        if (generatedChannelLimit != null) 'generatedChannelLimit': generatedChannelLimit,
        if (!musicChannels) 'musicChannels': false,
        if (lineupRewriteNotice) 'lineupRewriteNotice': true,
        if (lineupRewriteBanner) 'lineupRewriteBanner': true,
        if (watchHistoryClearedAt != null) 'watchHistoryClearedAt': watchHistoryClearedAt!.toUtc().toIso8601String(),
      };

  /// Jellyfin device IDs start with this.
  static const deviceIdPrefix = 'nightingaletv-';

  /// …and started with this before the app was renamed from Retro TV.
  static const legacyDeviceIdPrefix = 'retrotv-';

  /// [id] with the current prefix (unchanged if it already has it).
  static String migrateDeviceId(String id) => id.startsWith(legacyDeviceIdPrefix)
      ? deviceIdPrefix + id.substring(legacyDeviceIdPrefix.length)
      : id;

  factory AppSettings.fromJson(Map<String, Object?> j) {
    // A profile that came by Account has no device id here (it never
    // leaves a device): this device makes its own, and start() saves it.
    final saved = j['installId'];
    final installId = saved is String ? migrateDeviceId(saved) : AppSettings.fresh().installId;
    final lastChannelId = j['lastChannelId'] as String?;
    final playback = PlaybackSettings.fromJson(j['playback']);
    final groups = [
      for (final g in (j['groups'] as List? ?? const []).whereType<Map<String, Object?>>()) ChannelGroup.fromJson(g)
    ];
    AppSettings withExtras(AppSettings s) => s
      ..logoMode = LogoMode.parse(j['logoMode']) ?? LogoMode.nowAndThen
      ..retro = RetroSettings.fromJson(j['retro'])
      ..groups = groups
      ..guideTabs = GuideTabs.normalize((j['guideTabs'] as List?)?.whereType<String>().toList() ?? GuideTabs.defaultOrder, groups)
      ..hiddenTabs = {...?(j['hiddenTabs'] as List?)?.whereType<String>()}
      ..guideTab = j['guideTab'] as String?
      ..premieres = PremiereSettings.fromJson(j['premieres'])
      ..lineupVersion = j['lineupVersion'] as int? ?? 0
      ..guideRangeHours = GuideRange.parse(j['guideRangeHours'])
      ..removedLineupBlocks = {...?(j['removedLineupBlocks'] as List?)?.whereType<String>()}
      ..serverColors = {
        for (final e in ((j['serverColors'] as Map?) ?? const {}).entries)
          if (e.value is String) '${e.key}': e.value as String
      }
      ..guideServerColors = j['guideServerColors'] != false
      ..onDemandHistory = OnDemandHistory.fromJson(j['onDemandHistory'])
      ..generatedChannelLimit = switch (j['generatedChannelLimit']) {
        final int n when n > 0 => n,
        _ => null,
      }
      ..musicChannels = j['musicChannels'] != false
      ..lineupRewriteNotice = j['lineupRewriteNotice'] == true
      ..lineupRewriteBanner = j['lineupRewriteBanner'] == true
      ..watchHistoryClearedAt = switch (j['watchHistoryClearedAt']) {
        final String s => DateTime.tryParse(s)?.toUtc(),
        _ => null,
      };
    if (j['commercialPlan'] case final Map<String, Object?> plan) {
      return withExtras(AppSettings(
        installId: installId,
        commercialPlan: BreakPlan.fromJson(plan),
        commercialPools: [
          for (final p in (j['commercialPools'] as List? ?? const []).cast<Map<String, Object?>>())
            CommercialPool.fromJson(p)
        ],
        lastChannelId: lastChannelId,
        playback: playback,
      ));
    }
    // Saved before break plans: an on/off switch and whole libraries.
    final libraries = (j['commercialLibraryIds'] as List?)?.cast<String>() ?? const [];
    return withExtras(AppSettings(
      installId: installId,
      commercialPlan: j['commercialsEnabled'] == true ? BreakPlan.legacy : BreakPlan.off,
      commercialPools: [
        if (libraries.isNotEmpty)
          CommercialPool(
            id: legacyPoolId,
            name: CommercialPool.defaultName,
            // Labels are filled in from the server on the next library scan.
            roots: [for (final id in libraries) PoolRoot(itemId: id, libraryId: id, label: '')],
          ),
      ],
      lastChannelId: lastChannelId,
      playback: playback,
      migrated: j.containsKey('commercialsEnabled') || j.containsKey('commercialLibraryIds'),
    ));
  }

  static AppSettings fresh() {
    final rng = Random.secure();
    final id = List.generate(16, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    // A new profile's lineup is made with show identity.
    return AppSettings(installId: '$deviceIdPrefix$id', lineupVersion: currentLineupVersion);
  }
}

enum AppPhase { starting, signedOut, syncing, ready }

/// App-wide state: session, library index, channel lineup.
class AppState extends ChangeNotifier {
  AppState(this.storage,
      {this.maxRatingRank,
      this.runAnalysis = true,
      this._background = false,
      this.exportBusy,
      this.analysisAllowed,
      this.saveUndoPoint,
      bool Function()? sharingLinked,
      String Function()? profileName,
      MemoryPressure? memoryPressure,
      @visibleForTesting this._sessionClient})
      : sharingLinked = sharingLinked ?? _notLinked,
        _profileName = profileName ?? _noName,
        memoryPressure = memoryPressure ?? MemoryPressure.instance,
        icons = CustomIconStore(storage.logosDir) {
    analysisAllowed?.addListener(_onAnalysisAllowed);
    this.memoryPressure.short.addListener(_updateSmbHold);
    _updateSmbHold();
    playbackActivity.addListener(_pushBudget);
    playingBitrate.addListener(_pushBudget);
    playbackBusy.addListener(_updateAnalysisBusy);
    exportBusy?.addListener(_updateAnalysisBusy);
    _syncStaleCheck();
    live.addListener(_onLiveChanged);
  }

  static bool _notLinked() => false;
  static String _noName() => 'Profile';

  /// The profile's name, its shares' history name unless one is chosen.
  final String Function() _profileName;

  // ---- Server colours in the guide (guide-server-colors) --------------------

  /// Every server and M3U source that can colour the guide, in order.
  List<({String key, ServerKind? kind, String name})> get colorSources => [
        for (final s in servers.all) (key: s.key, kind: s.kind, name: s.name),
        if (liveEnabled)
          for (final src in live.sources)
            if (src.kind == LiveSourceKind.m3u) (key: 'live:${src.id}', kind: null, name: src.name),
      ];

  Map<String, ServerColor>? _colors;

  /// Each source's colour.
  Map<String, ServerColor> get serverColors =>
      _colors ??= ServerColor.assign([for (final s in colorSources) (key: s.key, kind: s.kind)], settings.serverColors);

  /// Whether the guide shows server colours: two or more sources, and the
  /// setting on.
  bool get guideColorsOn => settings.guideServerColors && colorSources.length >= 2;

  final _colorOfItem = <String, String?>{};

  /// The key of the source [p] on [ch] plays from: the copy that will play
  /// (multi-server), a music hour's first song's, or a live channel's
  /// source. Null for off-air and empty time.
  String? sourceKeyOf(Channel ch, ScheduledProgram p) {
    if (ch.isLive) {
      final source = ch.live == null ? null : live.sourceById(ch.live!.sourceId);
      if (source == null || p.item == null) return null;
      return source.kind == LiveSourceKind.m3u ? 'live:${source.id}' : _liveServer(source.serverId)?.key;
    }
    final item = p.songs?.firstOrNull?.item ?? p.item;
    if (item == null) return null;
    return _colorOfItem.putIfAbsent(item.id, () => copyToPlay(item)?.key ?? ServerSet.keyOf(item.id));
  }

  /// [p]'s colour on [ch]; null when colours are off or it has none.
  ServerColor? colorOf(Channel ch, ScheduledProgram p) {
    if (!guideColorsOn) return null;
    final key = sourceKeyOf(ch, p);
    return key == null ? null : serverColors[key];
  }

  /// The name of the source with [key].
  String? sourceName(String key) => colorSources.where((s) => s.key == key).firstOrNull?.name;

  /// [key]'s guide colour from now on.
  Future<void> setServerColor(String key, String name) async {
    settings.serverColors = {...settings.serverColors, key: name};
    notifyListeners();
    await _saveSettings();
  }

  Future<void> setGuideServerColors(bool on) async {
    settings.guideServerColors = on;
    notifyListeners();
    await _saveSettings();
  }

  // ---- SMB shares (smb-sources) -------------------------------------------

  /// The profile's shares: settings, passwords and clients.
  late final smb = SmbProfile(storage,
      profileName: _profileName, hold: _smbHold, onFilesReady: _onSmbFiles, onChanged: notifyListeners)
    ..audioRuleOf = () => audioRule();

  /// Reading shares' files holds off while the TV tunes and while asleep.
  final _smbHold = ValueNotifier(false);

  /// Android says memory is short (smb-probe-cache-memory D5).
  final MemoryPressure memoryPressure;

  /// Tests: what background SMB work waits for.
  @visibleForTesting
  ValueListenable<bool> get smbHold => _smbHold;

  /// The profile's YouTube sign-ins: catalogs, daily limit, tokens
  /// (youtube-subscriptions). Tokens share the SMB secret store.
  late final youtube = YouTubeProfile(storage, smb.secrets, picksOf: youTubePicks, onChanged: notifyListeners);

  /// The YouTube channel ids picked on server [key], by channel number.
  List<String> youTubePicks(String key) => [
        for (final c in [..._channels]..sort((a, b) => a.number.compareTo(b.number)))
          if (c.youtube case final ref? when ref.serverKey == key) ref.channelId
      ];

  /// [ch]'s YouTube channel's own title (its catalog's), else the channel's
  /// name.
  String youTubeTitleOf(Channel ch) {
    final ref = ch.youtube;
    if (ref == null) return ch.name;
    return youtube.serverOf(ref.serverKey)?.catalog.channels[ref.channelId]?.title ?? ch.name;
  }

  /// The profile's YouTube channels, by number.
  List<Channel> get youTubeChannels =>
      [for (final c in _channels) if (c.isYouTube) c]..sort((a, b) => a.number.compareTo(b.number));

  /// Whether a saved sign-in of this profile is a share's, so the gateway
  /// starts before any client is made.
  Future<bool> _usesSmb(Object? servers) async {
    if (session?.kind == ServerKind.smb) return true;
    if (servers is! Map<String, Object?>) return false;
    return [
      for (final s in (servers['servers'] as List? ?? const []).whereType<Map<String, Object?>>())
        ServerKind.fromJson((s['session'] as Map?)?['kind'] ?? (s['hint'] as Map?)?['kind'])
    ].contains(ServerKind.smb);
  }

  /// A share's files became ready: the library is built again from the
  /// saved scans, the other servers left alone.
  void _onSmbFiles(SmbServer server, {required bool last}) {
    if (_closed) return;
    final key = servers.all.where((s) => identical(s.client, server)).firstOrNull?.key;
    if (key == null) return;
    _smbRebuild.add(key);
    // A scan under way starts this one when it ends.
    if (_refreshRun == null) unawaited(_rebuildSmb());
  }

  /// Shares waiting to be rebuilt from their saved scan, and those being
  /// rebuilt by the refresh under way (no other server is scanned then).
  final _smbRebuild = <String>{};
  var _rebuildingNow = <String>{};

  Future<void> _rebuildSmb() {
    _rebuildingNow = {..._smbRebuild};
    _smbRebuild.clear();
    return refreshLibrary(background: true);
  }

  /// [key]'s scan is skipped this time: its saved part stands, or (a share
  /// that only needs rebuilding) its saved scan.
  bool _skipsScan(ProfileServer server) {
    if (_rebuildingNow.isEmpty) return false;
    final c = server.client;
    if (_rebuildingNow.contains(server.key) && c is SmbServer) {
      c.rebuildNext();
      return false;
    }
    return true;
  }

  /// [key]'s share: its mapped folders are [mappings] from now on, with a
  /// pool for each Commercials or Bumpers folder no pool has, and the
  /// library refreshes.
  Future<void> setSmbMappings(String key, List<SmbMapping> mappings, {bool refresh = true}) async {
    final server = servers.byKey(key);
    final c = server?.client;
    if (server == null || c is! SmbServer) return;
    c.config.mappings = mappings;
    await smb.saveConfig(c.serverId);
    await _smbPools(server);
    notifyListeners();
    if (refresh) unawaited(refreshLibrary(background: true));
  }

  /// A pool for each of [server]'s Commercials or Bumpers folders that no
  /// pool has yet (a share just added, or its folders changed).
  Future<void> _smbPools(ProfileServer server) async {
    final c = server.client;
    if (c is! SmbServer) return;
    final key = server.key;
    final before = settings.commercialPools;
    for (final m in c.config.mappings.where((m) => m.type.isPool)) {
      final root = ServerSet.globalId(key, smbIdOf('${m.path}/'));
      final kind = m.type == SmbFolderType.bumpers ? PoolKind.bumpers : PoolKind.commercials;
      if (settings.commercialPools.any((p) => p.roots.any((r) => r.itemId == root))) continue;
      final label = '${server.name} › ${m.path.isEmpty ? server.name : m.path.split('/').last}';
      settings.commercialPools = [
        ...settings.commercialPools,
        CommercialPool(
          id: 'pool-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
          name: kind == PoolKind.bumpers
              ? tr.bumpers
              : CommercialPool.nextName(settings.commercialPools.map((p) => p.name)),
          kind: kind,
          roots: [PoolRoot(itemId: root, libraryId: root, label: label)],
        ),
      ];
    }
    if (!identical(before, settings.commercialPools)) await _saveSettings();
  }

  /// Renames server [key] (a share's name is its own to choose).
  Future<void> renameServer(String key, String name) async {
    final server = servers.byKey(key);
    final old = server?.session;
    if (server == null || old == null || name.trim().isEmpty) return;
    server.session = old.withServerName(name.trim());
    final c = server.client;
    // A share's client keeps its sign-in.
    if (c is SmbServer) c.rename(name.trim());
    if (server.isMain) {
      await storage.writeJson(_sessionFile, server.session!.toJson(), private: true);
    } else {
      await _saveServers();
    }
    notifyListeners();
  }

  /// A share's history name and where its history is kept.
  Future<void> setSmbHistory(String key, {String? Function()? name, bool? keepLocal}) async {
    final c = servers.byKey(key)?.client;
    if (c is! SmbServer) return;
    if (name != null) c.config.historyName = name()?.trim().isEmpty ?? true ? null : name()!.trim();
    if (keepLocal != null) c.config.keepLocal = keepLocal;
    await smb.saveConfig(c.serverId);
    notifyListeners();
  }

  /// Forgets what this profile kept of share [client] (it left the profile).
  Future<void> _forgetShare(MediaServer? client) async {
    if (client is! SmbServer) return;
    final id = smbIdOf(client.serverId);
    for (final f in ['smb_scan/$id.json', 'smb_probe/$id.json', 'smb_unplayable/$id.json']) {
      await storage.delete(f);
    }
    await client.history.deleteLocal();
    await smb.removeShare(client.serverId);
  }

  /// Whether this profile is linked to sharing (channel-sharing D2): its
  /// scans then ask every server for provider ids, as multi-server ones do,
  /// so the channels it shares carry them.
  bool Function() sharingLinked;

  // ---- Launch: background requests wait for the first picture --------------

  /// Background requests at launch (a stale library re-scan, one-time
  /// sign-in upgrades) start this long after the first picture…
  @visibleForTesting
  static Duration launchAfterPicture = const Duration(seconds: 10);

  /// …or this long after the lineup is ready if nothing has tuned by then.
  @visibleForTesting
  static Duration launchIdleWait = const Duration(seconds: 15);

  final _afterLaunch = <void Function()>[];
  bool _launchSettled = false;
  bool _launchDue = false;
  bool _launchPicture = false;
  Timer? _launchTimer;

  /// Runs [action] once the launch's tune has its picture (fast-tune spec:
  /// the stream has the network to itself while tuning).
  void _afterLaunchTune(void Function() action) {
    if (_launchSettled) {
      action();
    } else {
      _afterLaunch.add(action);
    }
  }

  /// Runs [action] once the launch's tune has its picture and background
  /// work may start (the automatic backup check waits for it): that is
  /// [launchSettleDelay] after the picture.
  void afterLaunch(void Function() action) => _afterLaunchTune(action);

  static Duration get launchSettleDelay => launchAfterPicture;

  /// Starts counting once the lineup is ready.
  void _armLaunchGate() {
    if (_launchSettled || _launchTimer != null) return;
    _launchTimer = Timer(launchIdleWait, _onLaunchDue);
    playbackActivity.addListener(_onLaunchActivity);
    _onLaunchActivity();
  }

  void _onLaunchDue() {
    _launchDue = true;
    _onLaunchActivity();
  }

  void _onLaunchActivity() {
    final activity = playbackActivity.value;
    if (!_launchDue && !_launchPicture && activity == PlaybackActivity.playing) {
      _launchPicture = true;
      _launchTimer?.cancel();
      _launchTimer = Timer(launchAfterPicture, _onLaunchDue);
    }
    // A tune under way when the time comes still goes first.
    if (_launchDue && activity != PlaybackActivity.tuning) _settleLaunch();
  }

  void _settleLaunch() {
    if (_launchSettled) return;
    _launchSettled = true;
    _launchTimer?.cancel();
    playbackActivity.removeListener(_onLaunchActivity);
    final actions = [..._afterLaunch];
    _afterLaunch.clear();
    if (_closed) return;
    for (final action in actions) {
      action();
    }
  }

  /// Analyze media in the background (off in most tests), while on screen.
  final bool runAnalysis;

  /// Saves the undo point of the household before a big change (reset,
  /// settings upgrade), named by its reason; throws when it can't be saved.
  final Future<void> Function(String reason)? saveUndoPoint;

  /// Builds the client for a saved sign-in at [start] (tests give a fake).
  final MediaServer Function(ServerSession session)? _sessionClient;

  /// True while Live TV export is streaming anything; analysis holds off
  /// meanwhile, as it does while the TV tunes.
  final ValueListenable<bool>? exportBusy;

  /// Server mode's turn to analyze (the household's analysis queue): media
  /// analysis runs while it's true, on screen or not. Null on the TV, where
  /// only the profile on screen analyzes.
  final ValueListenable<bool>? analysisAllowed;

  bool get _analysisAllowedNow => analysisAllowed?.value ?? !_background;

  /// What analysis is doing; [AnalyzerState.idle] when it has nothing to
  /// do or can't run, so the analysis queue can pass the turn on.
  ValueListenable<AnalyzerState> get analysisState => _analysisState;
  final _analysisState = ValueNotifier(AnalyzerState.starting);

  void _syncAnalysisIdle() {
    final analyzer = _analyzer;
    _analysisState.value = switch (phase) {
      _ when _closed || !runAnalysis => AnalyzerState.idle,
      AppPhase.signedOut => AnalyzerState.idle,
      AppPhase.starting || AppPhase.syncing => AnalyzerState.starting,
      AppPhase.ready => analyzer?.state.value ??
          (_store == null || client == null ? AnalyzerState.idle : AnalyzerState.starting),
    };
  }

  @override
  void notifyListeners() {
    _syncAnalysisIdle();
    // A server's state, the Play from order or a colour may have changed.
    _colorOfItem.clear();
    _colors = null;
    super.notifyListeners();
  }

  void _onAnalysisAllowed() {
    if (_analysisAllowedNow) {
      _startAnalysis();
    } else {
      unawaited(_stopAnalysis().then((_) => _syncAnalysisIdle()));
    }
  }

  /// Kept loaded for Live TV export while another profile is on screen: no
  /// analysis (unless [analysisAllowed] says so), and the library is
  /// refreshed on a timer, since nobody opens this profile to trigger it.
  bool get background => _background;
  bool _background;
  Timer? _staleCheck;

  /// Kid profiles only see content rated at most this (see `ratingRank`).
  final int? maxRatingRank;

  static const _sessionFile = 'session.json';
  static const _settingsFile = 'settings.json';
  static const _libraryFile = 'library.json';
  static const _channelsFile = 'channels.json';
  static const _blocksFile = 'blocks.json';

  /// A restored profile's server and user name, until it signs in
  /// (backup-restore D6).
  static const signInHintFile = 'sign_in_hint.json';

  /// Re-scan the library in the background when the cache is older than this.
  static const libraryMaxAge = Duration(hours: 6);

  final AppStorage storage;
  final CustomIconStore icons;

  AppPhase phase = AppPhase.starting;
  String syncStatus = '';
  String? syncError;
  AppSettings get settings => _settings!;
  set settings(AppSettings value) => _settings = value;
  AppSettings? _settings;

  /// The profile's settings are loaded ([start] reads them): a screen built
  /// while it starts waits for them.
  bool get hasSettings => _settings != null;

  /// The profile's servers (multi-server): the main one, whose sign-in is
  /// [session] and [client], and any added ones.
  final servers = ServerSet();

  /// The main server's sign-in (`session.json`).
  ServerSession? get session => servers.main.session;
  set session(ServerSession? s) => servers.main.session = s;

  /// The main server's client.
  MediaServer? get client => servers.main.client;
  set client(MediaServer? c) => servers.main.client = c;

  /// Where a restored profile signed in, for pre-filling sign-in: server URL,
  /// name and id, user id and name. Null otherwise.
  Map<String, Object?>? signInHint;
  LibraryIndex library = LibraryIndex.empty;
  List<Channel> _channels = [];
  List<ProgramBlock> _blocks = [];
  final Map<String, ProgramSchedule?> _schedules = {};

  String get deviceName => PlatformInfo.deviceName;

  /// All channels sorted by number, including hidden ones.
  List<Channel> get allChannels => _channels;

  /// What the guide and channel up/down use.
  List<Channel> get channels => _channels.where((c) => !c.hidden).toList();

  /// Programming blocks, in the order they were created.
  List<ProgramBlock> get blocks => _blocks;

  ProgramSchedule? scheduleFor(Channel c) {
    if (c.isLive) return live.scheduleFor(c);
    // The On Demand export channel plays its queue (on-demand D9).
    if (c.id == OnDemandQueue.channelId) return _onDemandStreaming ?? _onDemandQueue?.scheduleAt(library, DateTime.now());
    final premieres = premierePlan;
    return _schedules.putIfAbsent(c.id, () {
      // Built before: what follows may differ from what aired (timeshift D6).
      if (!_scheduleBuilt.add(c.id)) _scheduleChanged[c.id] = DateTime.now();
      return ChannelSchedule.build(c, library, _blocks, _breakContext(planFor(c), c.effectiveSlotRule), premieres);
    });
  }

  final _scheduleBuilt = <String>{};
  final _scheduleChanged = <String, DateTime>{};

  /// When [channelId]'s schedule was last rebuilt this session: rewinding
  /// stays within the slot on air then.
  DateTime? scheduleChangedAt(String channelId) => _scheduleChanged[channelId];

  /// Records a rebuild at [at] (tests, whose clocks aren't the real time).
  @visibleForTesting
  void debugScheduleChanged(String channelId, DateTime? at) {
    if (at == null) {
      _scheduleChanged.remove(channelId);
    } else {
      _scheduleChanged[channelId] = at;
    }
  }

  // ---- New episode premieres (episode-premieres) ------------------------------

  PremierePlan? _premierePlan;
  bool _premiereStale = true;

  /// Which episodes premiere where; rebuilt (with every schedule) when the
  /// lineup, the library or the premiere settings change.
  PremierePlan? get premierePlan {
    if (_premiereStale) {
      _premiereStale = false;
      _premierePlan = PremierePlan.build(library, channels, settings.premieres);
      _schedules.clear();
    }
    return _premierePlan;
  }

  void _premieresChanged() {
    _premiereStale = true;
    _autoGroups = null;
    _schedules.clear();
  }

  // ---- Channel groups (channel-groups) -------------------------------------------

  AutoGroups? _autoGroups;

  /// Which channels the automatic tabs hold; worked out again when the
  /// lineup, the library or the blocks change.
  AutoGroups get autoGroups => _autoGroups ??= AutoGroups(library, _blocks, kidProfile: maxRatingRank != null);

  /// The guide's tabs, in order, each with its visible channels.
  List<GuideTab> guideTabs() => resolveGuideTabs(
        visible: channels,
        groups: settings.groups,
        order: settings.guideTabs,
        hidden: settings.hiddenTabs,
        auto: autoGroups,
      );

  /// Every tab, hidden and empty ones included (for the Channel groups
  /// screen), in order.
  List<String> get allTabIds => GuideTabs.normalize(settings.guideTabs, settings.groups);

  /// What [tabId] is called.
  String tabName(String tabId) =>
      settings.groups.where((g) => g.id == tabId).firstOrNull?.name ?? GuideTabs.builtinName(tabId) ?? tabId;

  /// The M3U `group-title` for [c] (lineup-export).
  String m3uGroupFor(Channel c, {required String fallback}) =>
      channel_groups.m3uGroupFor(c, groups: settings.groups, order: settings.guideTabs, auto: autoGroups, fallback: fallback);

  /// Remembers the guide's tab.
  Future<void> setGuideTab(String tabId) async {
    if (settings.guideTab == tabId) return;
    settings.guideTab = tabId;
    await _saveSettings();
  }

  /// A new, empty group named [name], placed after Favorites.
  Future<ChannelGroup> createGroup(String name) async {
    final group = ChannelGroup(
      id: 'group:${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
      name: name.trim().isEmpty ? tr.newGroup : name.trim(),
    );
    settings.groups = [...settings.groups, group];
    settings.guideTabs = GuideTabs.normalize(settings.guideTabs, settings.groups);
    await _groupsChanged();
    return group;
  }

  Future<void> renameGroup(ChannelGroup group, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed == group.name) return;
    group.name = trimmed;
    await _groupsChanged();
  }

  Future<void> deleteGroup(ChannelGroup group) async {
    settings.groups = [for (final g in settings.groups) if (g.id != group.id) g];
    settings.guideTabs = GuideTabs.normalize(settings.guideTabs, settings.groups);
    settings.hiddenTabs = {...settings.hiddenTabs}..remove(group.id);
    await _groupsChanged();
  }

  /// Puts [ch] in [group] or takes it out.
  Future<void> setInGroup(ChannelGroup group, Channel ch, bool member) async {
    final ids = [...group.channelIds]..remove(ch.id);
    if (member) ids.add(ch.id);
    group.channelIds = ids;
    await _groupsChanged();
  }

  /// Moves a tab [delta] places; All stays first.
  Future<void> moveTab(String tabId, int delta) async {
    final order = allTabIds;
    final i = order.indexOf(tabId);
    final j = i + delta;
    if (tabId == GuideTabs.all || i < 0 || j < 1 || j >= order.length) return;
    order
      ..removeAt(i)
      ..insert(j, tabId);
    settings.guideTabs = order;
    await _groupsChanged();
  }

  /// Hides a tab from the guide or shows it again; All is always shown.
  Future<void> setTabHidden(String tabId, bool hidden) async {
    if (tabId == GuideTabs.all) return;
    settings.hiddenTabs = {...settings.hiddenTabs};
    hidden ? settings.hiddenTabs.add(tabId) : settings.hiddenTabs.remove(tabId);
    await _groupsChanged();
  }

  Future<void> _groupsChanged() async {
    notifyListeners();
    await _saveSettings();
  }

  /// Changes the premiere slot. Like a block edit, it takes effect at once.
  Future<void> setPremiereSettings(PremiereSettings premieres) async {
    if (premieres == settings.premieres) return;
    settings.premieres = premieres;
    _premieresChanged();
    notifyListeners();
    await _saveSettings();
  }

  /// Whether [ch] can be a show's home channel for premieres.
  Future<void> setChannelPremieres(Channel ch, bool on) async {
    if (on == ch.premieres) return;
    ch.premieres = on;
    _setChannels(_channels);
    await _saveChannels();
  }

  // ---- Live TV sources (live-tv-sources) ---------------------------------------

  /// The profile's Live TV sources and their channels.
  late final live = LiveTvManager(storage, signedIn: (source) {
    final server = _liveServer(source.serverId);
    final c = server?.client, s = server?.session;
    return c == null || s == null || server!.state == ServerState.needsSignIn ? null : (client: c, session: s);
  });

  /// The server a server Live TV source with [serverId] belongs to: the one
  /// with that id, or the main server for a source (or sign-in) that never
  /// recorded one.
  ProfileServer? _liveServer(String? serverId) {
    if (serverId == null) return servers.main;
    return servers.byServerId(serverId) ?? (servers.main.serverId == null ? servers.main : null);
  }

  /// Kid profiles keep their sources saved but get no live channels.
  bool get liveEnabled => maxRatingRank == null;

  /// The lineup has generated channels (live ones don't count: a profile
  /// with an M3U source and no library scan yet still needs its lineup).
  bool get _hasGenerated => _channels.any((c) => !c.isLive);

  /// A fresh generated lineup, numbered around the live channels' numbers,
  /// with its generated blocks replacing the old ones.
  List<Channel> _generated() {
    // A new lineup makes the generated blocks the user deleted again.
    settings.removedLineupBlocks.clear();
    final generator = ChannelGenerator(library,
        planOf: configuredPlanFor,
        channelLimit: settings.generatedChannelLimit,
        musicChannels: settings.musicChannels,
        frozen: _frozenMovies(),
        noEvening: _noEvenings());
    final fresh = generator.generate();
    lineupCapacity = generator.capacity;
    final held = {
      if (liveEnabled)
        for (final s in live.sources)
          for (final c in s.chosen.values) c.number,
    };
    if (fresh.isNotEmpty && held.isNotEmpty) ChannelNumbers.numberSkipping(fresh, held, start: fresh.first.number);
    _applyDayparts(generator.blocks);
    return fresh;
  }

  /// Makes [wanted] the generated blocks (cable-dayparts): one the user
  /// hasn't edited takes its new lineup or movies, starting over only when
  /// they changed; generated blocks not in [wanted] go. The user's blocks
  /// stay, and no generated block is made over one of them on its channel,
  /// nor again once the user deleted it.
  void _applyDayparts(List<ProgramBlock> wanted) {
    final old = {for (final b in _blocks) b.id: b};
    final user = [for (final b in _blocks) if (b.generated == null) b];
    final made = <ProgramBlock>[];
    for (final w in wanted) {
      final before = old[w.id];
      if (before != null && before.generated == null) continue;
      if (settings.removedLineupBlocks.contains(w.id) || user.any((u) => blocksOverlap(u, w))) continue;
      if (before != null && !_contentChanged(before, w)) {
        before.title = w.title;
        made.add(before);
      } else {
        made.add(w);
      }
    }
    _blocks = [...user, ...made];
    _autoGroups = null;
  }

  /// Whether [b] plays something other than [old] does.
  static bool _contentChanged(ProgramBlock old, ProgramBlock b) =>
      old.order != b.order ||
      !_sameJson(old.source.toJson(), b.source.toJson()) ||
      !_sameJson([for (final s in old.lineup) s.toJson()], [for (final s in b.lineup) s.toJson()]);

  /// Every number in the lineup.
  Set<int> get _takenNumbers => {for (final c in _channels) c.number};

  late final _liveRefresher = LiveRefresher(
    sources: () => liveEnabled ? live.sources : const [],
    stateOf: (s) => live.entryFor(s).state,
    refresh: (s, {required channels, required guide}) => refreshLiveSource(s, channels: channels, guide: guide),
  );

  /// Refreshes run for the profile on screen, once the launch's tune has
  /// its picture.
  void _startLiveRefresh() {
    // Nothing to keep fresh without sources; adding one starts it.
    if (!liveEnabled || _background || _closed || phase != AppPhase.ready || live.sources.isEmpty) return;
    _afterLaunchTune(() {
      if (!_background && !_closed) _liveRefresher.start();
    });
  }

  /// Refreshes [source] (see [LiveTvManager.refresh]).
  Future<void> refreshLiveSource(LiveSource source, {bool channels = true, bool guide = true}) async {
    var moved = false;
    final groupsChanged = await live.refresh(source,
        channels: channels,
        guide: guide,
        taken: () => _takenNumbers,
        groups: settings.groups,
        moved: (from, to) {
          // A channel the server gave a new key (live-channel-repair D3):
          // groups, the last channel and the tuner follow it.
          _channelMoved(from, to);
          moved = true;
        });
    if (groupsChanged || moved) await _saveSettings();
  }

  /// "Refresh now" on a source.
  Future<void> refreshLiveNow(LiveSource source) => _liveRefresher.refreshNow(source);

  /// The guide reached [until] on [ch]: a server source fetches on to it.
  void needLiveGuideUntil(Channel ch, DateTime until) {
    final source = ch.live == null ? null : live.sourceById(ch.live!.sourceId);
    if (source != null) unawaited(live.extendGuide(source, until));
  }

  /// The lineup's live channels as the sources have them now.
  void _onLiveChanged() {
    if (_closed) return;
    final before = [for (final c in _channels) if (c.isLive) '${c.id}#${c.number}#${c.hidden}'];
    final after = liveEnabled ? [for (final c in live.lineupChannels()) '${c.id}#${c.number}#${c.hidden}'] : const <String>[];
    if (before.length != after.length || !before.toSet().containsAll(after)) {
      _setChannels(_channels);
    } else {
      notifyListeners();
    }
  }

  /// Adds [source] with the [channels] it was read with, choosing the
  /// default ones (all of a small lineup, none of a big one).
  Future<void> addLiveSource(LiveSource source, List<LiveChannelInfo> channels) async {
    await live.addSource(source, channels);
    final chosen = LiveTvManager.defaultChoice(channels);
    await chooseLiveChannels(source, chosen);
    // Its guide is read even with nothing chosen yet: the picker shows
    // which channels have guide data.
    if (chosen.isEmpty) unawaited(refreshLiveSource(source, channels: false));
    _startLiveRefresh();
  }

  /// Makes [keys] [source]'s chosen channels, then loads their guide.
  Future<void> chooseLiveChannels(LiveSource source, Set<String> keys) async {
    final groupsChanged = await live.choose(source, keys, taken: _takenNumbers, groups: settings.groups);
    if (groupsChanged) await _saveSettings();
    _setChannels(_channels);
    if (keys.isNotEmpty) unawaited(refreshLiveSource(source, channels: false));
  }

  /// Whether the profile's server ([key]: which one, multi-server) has Live
  /// TV this user may watch, and if not why; null when there's no server (or
  /// it can't be asked).
  Future<LiveTvAvailability?> liveTvAvailability({String key = ServerSet.mainKey}) async {
    final tv = servers.byKey(key)?.client?.liveTv;
    if (tv == null) return null;
    try {
      return await tv.availability();
    } on ServerException catch (e) {
      debugPrint('Live TV availability: ${e.message}');
      return null;
    }
  }

  /// Adds the profile's server's ([key]: which one, multi-server) Live TV as
  /// a source, with every channel chosen if it has 150 or fewer. Throws
  /// [LiveSourceException].
  Future<LiveSource> addServerLiveSource({String key = ServerSet.mainKey}) async {
    final s = servers.byKey(key)?.session;
    if (s == null) throw LiveSourceException(tr.notSignedIn2);
    if (servers.multiple && live.serverSourceFor(s.serverId) != null) {
      throw LiveSourceException(tr.liveTvIs(s.serverName));
    }
    final source = LiveSource(
      id: LiveSource.newId(),
      kind: LiveSourceKind.server,
      name: tr.liveTv(s.serverName),
      serverKind: s.kind,
      serverId: s.serverId,
    );
    final reader = live.clientFor(source);
    if (reader == null) throw LiveSourceException(tr.couldntReach(s.serverName));
    final channels = await reader.fetchChannels();
    if (channels.isEmpty) throw LiveSourceException(tr.hasNoLive(s.serverName));
    await addLiveSource(source, channels);
    return source;
  }

  /// Reads the playlist [source] describes (URL or file) and its header's
  /// guide; throws [LiveSourceException] saying why it can't be used.
  Future<List<LiveChannelInfo>> readM3u(LiveSource source) async {
    final playlist = await M3uSource.readPlaylist(source, store: live.store, downloader: live.downloader);
    if ((source.guideUrl == null && source.guideFile == null) || source.guideFromPlaylist) {
      source.guideUrl = playlist.guideUrls.firstOrNull;
      source.guideFromPlaylist = source.guideUrl != null;
    }
    return playlist.channels;
  }

  /// Adds an M3U playlist source once its playlist reads with at least one
  /// channel ([playlist] or [playlistUrl]; the guide is optional, the
  /// playlist header's when none is given). Picked files are copied into
  /// the profile folder. Throws [LiveSourceException], saving nothing.
  Future<LiveSource> addM3uSource({
    required String name,
    String? playlistUrl,
    PickedLiveFile? playlist,
    String? guideUrl,
    PickedLiveFile? guide,
  }) async {
    final id = LiveSource.newId();
    final source = LiveSource(
      id: id,
      kind: LiveSourceKind.m3u,
      name: name.trim().isEmpty ? tr.m3uPlaylist : name.trim(),
      playlistUrl: playlist == null ? _blankToNull(playlistUrl) : null,
      guideUrl: guide == null ? _blankToNull(guideUrl) : null,
    );
    if (playlist != null) source.playlistFile = await live.store.savePicked(playlist, id, 'playlist');
    try {
      if (guide != null) source.guideFile = await live.store.savePicked(guide, id, 'guide');
      final channels = await readM3u(source);
      await addLiveSource(source, channels);
      return source;
    } on Object {
      await live.store.deleteFiles(source);
      rethrow;
    }
  }

  /// Changes an M3U source's name, playlist or guide (each kept when
  /// null), then refreshes it. The playlist must still read. Throws
  /// [LiveSourceException], changing nothing.
  Future<void> editM3uSource(LiveSource source,
      {String? name, String? playlistUrl, PickedLiveFile? playlist, String? guideUrl, PickedLiveFile? guide, bool clearGuide = false}) async {
    final draft = LiveSource(
      id: source.id,
      kind: source.kind,
      name: source.name,
      playlistUrl: playlist != null ? null : (playlistUrl == null ? source.playlistUrl : _blankToNull(playlistUrl)),
      playlistFile: playlist != null || playlistUrl != null ? null : source.playlistFile,
      guideUrl: clearGuide || guide != null ? null : (guideUrl == null ? source.guideUrl : _blankToNull(guideUrl)),
      guideFile: clearGuide || guide != null || guideUrl != null ? null : source.guideFile,
      guideFromPlaylist: !clearGuide && guide == null && guideUrl == null && source.guideFromPlaylist,
    );
    if (playlist != null) {
      draft.playlistFile = await live.store.savePicked(playlist, '${source.id}-new', 'playlist');
    }
    await readM3u(draft);
    if (playlist != null) {
      source.playlistFile = await live.store.savePicked(playlist, source.id, 'playlist');
      await live.store.fileFor(draft.playlistFile!).delete();
    } else {
      source.playlistFile = draft.playlistFile;
    }
    source
      ..name = name?.trim().isNotEmpty == true ? name!.trim() : source.name
      ..playlistUrl = draft.playlistUrl
      ..guideUrl = draft.guideUrl
      ..guideFile = guide != null ? await live.store.savePicked(guide, source.id, 'guide') : draft.guideFile
      ..guideFromPlaylist = draft.guideFromPlaylist;
    await live.save();
    unawaited(refreshLiveNow(source));
  }

  static String? _blankToNull(String? s) => s == null || s.trim().isEmpty ? null : s.trim();

  /// Removes [source] and its channels from the lineup, groups and
  /// favorites.
  Future<void> removeLiveSource(LiveSource source) async {
    if (await live.removeSource(source, settings.groups)) await _saveSettings();
    if (live.sources.isEmpty) _liveRefresher.stop();
    _setChannels(_channels);
  }

  // ---- Commercial breaks ---------------------------------------------------

  /// The clips the pools hold right now (and recently).
  final catalog = CommercialCatalog();

  AnalysisCache? _analysis;
  MediaAnalyzer? _analyzer;

  /// Analysis results for this server, once its id is known.
  AnalysisCache? get analysisCache => _analysis;

  /// With several servers (multi-server D6): each one's results, in its own
  /// cache, by server key (the main one's is [_analysis]).
  final _addedCaches = <String, AnalysisCache>{};
  ServerAnalysis? _serverAnalysis;

  /// Where analysis reads and records: the main server's cache, or every
  /// server's with several.
  AnalysisStore? get _store => servers.multiple ? _serverAnalysis : _analysis;

  /// Opens the added servers' caches and routes analysis through them all,
  /// after a server joined or left (or at start). Analysis restarts on the
  /// new set.
  /// [rebase]: channels whose clips changed are rebased and saved; not at
  /// launch, before the saved lineup is set (it would save an empty one).
  Future<void> _openServerAnalysis({bool rebase = true}) async {
    // YouTube has no breaks to analyse (youtube-subscriptions D7).
    final keep = {
      for (final s in servers.added)
        if (s.serverId != null && s.kind != ServerKind.youtube) s.key,
    };
    for (final key in [..._addedCaches.keys]) {
      if (!keep.contains(key)) await AnalysisCache.release(_addedCaches.remove(key)!);
    }
    for (final server in servers.added) {
      final id = server.serverId;
      if (id == null || server.kind == ServerKind.youtube || _addedCaches.containsKey(server.key)) continue;
      final cache = await AnalysisCache.acquire(storage.analysisDir, id);
      if (_closed) {
        await AnalysisCache.release(cache);
        return;
      }
      _addedCaches[server.key] = cache;
    }
    final before = _serverAnalysis;
    before?.detach();
    before?.removeListener(_onAnalysis);
    _serverAnalysis = servers.multiple
        ? (ServerAnalysis({ServerSet.mainKey: ?_analysis, ..._addedCaches})..addListener(_onAnalysis))
        : null;
    if (_closed) return;
    await _stopAnalysis();
    _updateCatalog(rebase: rebase);
    _startAnalysis();
  }

  /// True while the TV is opening a stream; analysis holds off meanwhile.
  final playbackBusy = ValueNotifier(false);

  /// What analysis holds off for: the TV tuning, or Live TV export streaming.
  late final _analysisBusy = ValueNotifier(_busyNow);

  bool get _busyNow => playbackBusy.value || (exportBusy?.value ?? false);

  void _updateAnalysisBusy() {
    _analysisBusy.value = _busyNow;
    _updateSmbHold();
  }

  /// What background SMB work waits for: tuning, sleep, or the device short
  /// of memory (smb-probe-cache-memory D5).
  void _updateSmbHold() => _smbHold.value = playbackBusy.value || _asleep || memoryPressure.short.value;

  @visibleForTesting
  ValueListenable<bool> get analysisBusy => _analysisBusy;

  /// Moves this profile off screen ([on]) or onto it. Off screen, analysis
  /// stops and the library is kept fresh on a timer.
  Future<void> setBackground(bool on) async {
    if (_closed || on == _background) return;
    _background = on;
    _syncStaleCheck();
    if (on) {
      _liveRefresher.stop();
      if (!_analysisAllowedNow) await _stopAnalysis();
    } else {
      _startAnalysis();
      _startLiveRefresh();
    }
    notifyListeners();
  }

  /// How often a background profile checks whether its library is stale.
  @visibleForTesting
  static Duration staleCheckInterval = const Duration(minutes: 30);

  void _syncStaleCheck() {
    _staleCheck?.cancel();
    _staleCheck = null;
    if (!_background || _closed) return;
    _staleCheck = Timer.periodic(staleCheckInterval, (_) {
      if (phase == AppPhase.ready && DateTime.now().difference(library.fetchedAt) > libraryMaxAge) {
        unawaited(refreshLibrary(background: true, deferrable: true));
      }
    });
  }

  /// What the TV is doing (set by the tuner); with a cap, it sets how fast
  /// the analyzer may download (see [analyzerBudget]).
  final playbackActivity = ValueNotifier(PlaybackActivity.none);

  LoopbackStreamProxy? _proxy;

  /// Volume leveling as set (volume-leveling spec), for the tuner, which
  /// follows it.
  final volumeLeveling = ValueNotifier(false);

  /// The caption size in force: the one this profile saved, else the nearest
  /// to the system's caption size, else Medium (caption-size D3).
  final captionSize = ValueNotifier(CaptionSize.medium);

  /// The caption look in force (caption-style D1): the style this profile
  /// chose, else the system's, else Default.
  final captionLook = ValueNotifier(CaptionLook.standard);

  /// The system's caption font scale as last read; null where there's none.
  double? _systemCaptionScale;

  /// The system's caption style on the nearest options, as last read; null
  /// where there's none (Linux, the web, nothing readable).
  CaptionLook? get systemCaptionLook => _systemCaptionLook;
  CaptionLook? _systemCaptionLook;

  /// The system's Captions switch as last read (Android); false elsewhere.
  @visibleForTesting
  bool systemCaptionsEnabled = false;

  /// The system's caption language as last read, as ISO 639-2 (`spa`); null
  /// where there's none.
  @visibleForTesting
  String? systemCaptionLanguage;

  /// Captions on or off in effect (caption-style D4): the profile's own
  /// choice once it has made one, else the system's Captions switch.
  bool get captionsOn => settings.playback.captionsChosen ? settings.playback.captions : systemCaptionsEnabled;

  /// The caption language preferred in effect: the profile's, else the
  /// system's.
  String? get captionLanguage => settings.playback.captionLanguage ?? systemCaptionLanguage;

  /// The style the controls show selected (caption-style D5): the
  /// profile's choice, else Use system style on Android and Default
  /// elsewhere, where there's no system style to use.
  CaptionPreset get captionPreset {
    final chosen = settings.playback.captionStyle?.preset ?? CaptionPreset.system;
    return chosen == CaptionPreset.system && !PlatformInfo.isAndroid ? CaptionPreset.standard : chosen;
  }

  /// Chooses [preset]; Custom starts from the look in force.
  Future<void> setCaptionPreset(CaptionPreset preset) => setPlayback(settings.playback.copyWith(
      captionStyle: () => preset == CaptionPreset.custom ? captionLook.value.toCustom() : CaptionStyle(preset)));

  /// Changes one Custom part: the style becomes Custom, starting from the
  /// look in force.
  Future<void> setCaptionPart(CaptionLook Function(CaptionLook look) change) =>
      setPlayback(settings.playback.copyWith(captionStyle: () => change(captionLook.value).toCustom()));

  void _updateCaptions() {
    captionSize.value = settings.playback.captionSize ?? CaptionSize.nearestToScale(_systemCaptionScale);
    captionLook.value = CaptionStyle.resolveChosen(settings.playback.captionStyle, _systemCaptionLook);
  }

  /// Reads the system's caption size, style, switch and language, and its
  /// audio description setting, again: at launch, and on returning to the
  /// foreground, since they're changed outside the app.
  Future<void> readSystemCaptions() async {
    final wasOn = captionsOn, wasLanguage = captionLanguage;
    _systemCaptionScale = await PlatformInfo.captionFontScale();
    _systemCaptionLook = CaptionLook.fromSystem(await PlatformInfo.captionStyle());
    systemCaptionsEnabled = await PlatformInfo.captionsEnabled();
    systemCaptionLanguage = normalizeLanguage(await PlatformInfo.captionLocale());
    _updateCaptions();
    systemAudioDescription = await PlatformInfo.audioDescriptionRequested();
    if (captionsOn != wasOn || captionLanguage != wasLanguage) notifyListeners();
  }

  /// The system's audio description setting as last read (Android 13 and
  /// later; false elsewhere).
  @visibleForTesting
  bool systemAudioDescription = false;

  /// The rule this profile's audio tracks are chosen by (audio-tracks D4):
  /// its preferred language, and Audio description as it chose it, or as
  /// the system's setting says while it never has; with [picked], a pick
  /// for the program playing.
  AudioRule audioRule({AudioPick? picked}) => AudioRule(
      preferred: settings.playback.audioLanguage,
      description: settings.playback.audioDescription ?? systemAudioDescription,
      picked: picked);

  /// The playing file's average bitrate in bits per second, once the tuner
  /// knows it (null while it doesn't): with no cap, it sets the analyzer's
  /// budget.
  final playingBitrate = ValueNotifier<int?>(null);

  /// The analyzer's download budget right now.
  Budget get analyzerBudgetNow => _asleep
      ? const Budget.paused()
      : analyzerBudget(playbackActivity.value, settings.playback, fileBitsPerSecond: playingBitrate.value);

  bool _asleep = false;

  /// The sleep timer has the app asleep (sleep-timer spec): background reads
  /// from the server (analysis, index fills) wait too, so nothing keeps the
  /// server busy all night.
  bool get asleep => _asleep;
  set asleep(bool value) {
    if (value == _asleep) return;
    _asleep = value;
    _updateSmbHold();
    _pushBudget();
  }

  // ---- Playback decisions ----------------------------------------------------

  /// Decisions saved by an older version; deleted at start-up.
  static const legacyDecisionsFile = 'playback_decisions.json';

  /// This session's decisions by source and cap (`template` null for direct
  /// play); cleared when the setting changes.
  final _decisions = <(String, int?), Decision>{};

  /// The cap opens and decisions use, in kbps (null for none): the chosen
  /// cap.
  int? get capInEffect => settings.playback.capKbps();

  /// On Android every segment's method is Jellyfin's decision for the
  /// device (android-playback), whatever the setting.
  bool get decidesEverySegment => PlatformInfo.isAndroid;

  /// `PlaybackInfo` requests in flight, by source and cap: a tune, a
  /// prefetch and the launch's early request share one. Shared as an
  /// outcome, never as an error: a future's error only reaches listeners in
  /// its own error zone (tests start the app in another one), so each
  /// caller gets it back as an error in its own.
  final _deciding = <(String, int?), Future<_Asked>>{};

  /// Whether a decision for [source] under [capKbps] is being asked.
  bool deciding(String source, int? capKbps) => _deciding.containsKey((source, capKbps));

  /// The decision for [source] under [capKbps] (null: no cap; `template`
  /// null for direct play): this session's, the request already in flight,
  /// or a new request, kept once Jellyfin answers. Jellyfin decides.
  Future<Decision> decide(String source, int? capKbps, {Duration startAt = Duration.zero}) {
    final saved = savedDecision(source, capKbps);
    if (saved != null) return Future.value(saved);
    final key = (source, capKbps);
    if (_deciding[key] case final inFlight?) return _answer(inFlight);
    // The server the source is on (multi-server); the main one's client
    // as it is.
    final c = servers.clientFor(source);
    if (c == null) return Future.error(StateError(tr.notSignedIn));
    final playback = settings.playback;
    final request = () async {
      try {
        final maxBitrate = capKbps == null ? null : capKbps * 1000;
        // Only Android waits for its profile: elsewhere the request goes at
        // once, as it always has.
        final profile = PlatformInfo.isAndroid ? await deviceProfile(capKbps) : null;
        final decision = await c.playbackDecision(source, maxBitrate: maxBitrate, startAt: startAt, profile: profile);
        var template = decision.transcodeTemplate;
        // On Android a re-encode with no cap asks for what keeps the original
        // picture, not Jellyfin's ceiling.
        if (PlatformInfo.isAndroid && capKbps == null && template != null && !decision.directStream) {
          template = limitConversion(template, sourceBitrate: decision.sourceBitrate, sourceCodec: decision.sourceCodec);
        }
        final kept = (template: template, directStream: decision.directStream, audio: decision.audioTracks);
        // A setting changed meanwhile cleared the decisions; this one
        // was asked under the old one. A quality picked meanwhile changes
        // only the cap, which is part of the key: it's kept for its cap.
        final sameButCap = settings.playback
            .copyWith(transcodeIfNeeded: playback.transcodeIfNeeded, bitrate: playback.preset);
        if (sameButCap.decidesLike(playback)) _decisions[key] = kept;
        return kept;
      } finally {
        _deciding.remove(key);
      }
    }();
    final asked = request.then<_Asked>((d) => (decision: d, error: null, stack: null),
        onError: (Object e, StackTrace s) => (decision: null, error: e, stack: s));
    _deciding[key] = asked;
    return _answer(asked);
  }

  static Future<Decision> _answer(Future<_Asked> asked) async {
    final a = await asked;
    if (a.error case final e?) Error.throwWithStackTrace(e, a.stack!);
    return a.decision!;
  }

  /// At launch, asks the decision for what's on the channel the TV will
  /// tune: the tune then awaits this request instead of starting its own
  /// after the TV screen shows. With a cap in effect for a program part, or
  /// on Android for any segment.
  void _askLaunchDecision() {
    final cap = capInEffect;
    final android = decidesEverySegment;
    final visible = channels;
    final limits = servers.all.any((s) => s.qualityLimit != null);
    if ((cap == null && !android && !limits) || visible.isEmpty) return;
    // As the TV screen picks it.
    final ch = visible.where((c) => c.id == settings.lastChannelId).firstOrNull ?? visible.first;
    // A live channel opens its stream from its source, with no decision.
    if (ch.isLive) return;
    final now = DateTime.now();
    final on = scheduleFor(ch)?.playbackAt(now);
    // The copy that will play (multi-server).
    final item = on?.item == null ? null : copyToPlay(on!.item!)?.item;
    if (on == null || item == null) return;
    final program = !on.isBreak && !on.isCommercial;
    if (!program && !android) return;
    // The cap is only ever for program parts, lowered by the server's limit.
    final segmentCap = program ? capFor(ServerSet.keyOf(item.sourceId), cap) : null;
    if (savedDecision(item.sourceId, segmentCap) != null) return;
    PlaybackDiagnostics.mark('launch decision asked');
    unawaited(decide(item.sourceId, segmentCap, startAt: on.positionAt(now))
        .then((_) {}, onError: (Object e) => debugPrint('Launch playback decision failed: $e')));
  }

  /// This session's decision for [source] under [capKbps] (`template` null
  /// for direct play), or null if there's none.
  Decision? savedDecision(String source, int? capKbps) => _decisions[(source, capKbps)];

  void saveDecision(String source, int? capKbps, Uri? template,
          {bool directStream = false, List<AudioTrack> audio = const []}) =>
      _decisions[(source, capKbps)] = (template: template, directStream: directStream, audio: audio);

  // ---- The device profile (android-playback) ---------------------------------

  Future<DeviceCapabilities?>? _capabilities;

  /// The device profile decisions under [capKbps] send: on Android, built
  /// from what the device decodes (asked once), without passthrough while
  /// volume leveling is on; elsewhere null, for the Linux profile.
  Future<Map<String, Object?>?> deviceProfile(int? capKbps) async {
    if (!PlatformInfo.isAndroid) return null;
    var caps = await (_capabilities ??= _queryCapabilities());
    // A new TV or HDMI mode shows other HDR formats: ask the device again
    // (hdr-sdr-fallback D1).
    if (caps != null) {
      final types = await DeviceCapabilities.displayHdrTypes();
      if (types != null && !setEquals(types, caps.hdrTypes)) {
        forgetDeviceProfile('display HDR formats changed to ${types.isEmpty ? 'none' : types.join(',')}');
        caps = await (_capabilities ??= _queryCapabilities());
      }
    }
    caps ??= DeviceCapabilities.fallback;
    return androidDeviceProfile(caps,
        maxBitrate: capKbps == null ? null : capKbps * 1000, leveling: settings.playback.volumeLeveling);
  }

  /// Forgets the device's capabilities and this session's decisions, so the
  /// next decision asks the device again: its display changed, or its
  /// decoder was seen ignoring the request for SDR (hdr-sdr-fallback D1, D3).
  void forgetDeviceProfile(String why) {
    _capabilities = null;
    _decisions.clear();
    PlaybackDiagnostics.note('DEVICE', 'profile asked again: $why');
  }

  static Future<DeviceCapabilities?> _queryCapabilities() async {
    final asked = await DeviceCapabilities.query();
    // A decoder seen ignoring the request for SDR: the server converts HDR
    // for this device (hdr-sdr-fallback D3).
    final caps = asked != null && HdrMark.instance.marked ? asked.withoutHdrToSdr() : asked;
    // What shares' files are checked against before anything plays.
    SmbServer.deviceProfileNow = androidDeviceProfile(caps ?? DeviceCapabilities.fallback);
    if (PlaybackDiagnostics.enabled) {
      for (final d in caps?.decoders ?? const <String>[]) {
        PlaybackDiagnostics.note('DECODER', d);
      }
      PlaybackDiagnostics.note('DEVICE', '${caps ?? 'unknown: ${DeviceCapabilities.fallback}'}');
      PlaybackDiagnostics.note('DEVICE', 'profile ${jsonEncode(androidDeviceProfile(caps ?? DeviceCapabilities.fallback))}');
    }
    return caps;
  }

  void _pushBudget() => unawaited(_proxy?.setBudget(analyzerBudgetNow));

  /// One ffmpeg for the whole app (so it's looked for once per launch).
  static final ffmpeg = FfmpegRunner();

  static final _noProgress = ValueNotifier(const AnalysisProgress());

  /// Whether media analysis is running (it waits when there's nothing to do).
  bool get analyzing => _analyzer?.running ?? false;

  /// How far media analysis has got.
  ValueListenable<AnalysisProgress> get analysisProgress => _analyzer?.progress ?? _noProgress;

  /// The plan [c] is set to: its own, or the main one.
  /// A YouTube channel's is always Off: no breaks, bumpers or analysis
  /// (youtube-subscriptions D7).
  BreakPlan configuredPlanFor(Channel c) => c.isYouTube ? BreakPlan.off : c.commercialPlan ?? settings.commercialPlan;

  /// The logo setting [c] follows: its own, or the main one.
  LogoMode logoModeFor(Channel c) => c.logoMode ?? settings.logoMode;

  /// The look [c] has: its own settings over the main ones.
  ResolvedRetro retroFor(Channel c) => ResolvedRetro.of(c.retro, settings.retro);

  /// The plan [c] airs with: [configuredPlanFor], or Off while none of the
  /// pools it uses has clips.
  BreakPlan planFor(Channel c) {
    // Live and YouTube channels never get breaks (live-playback,
    // youtube-subscriptions D7).
    if (c.isLive || c.isYouTube) return BreakPlan.off;
    final plan = configuredPlanFor(c);
    return plan.isOff || !hasClipsFor(plan) ? BreakPlan.off : plan;
  }

  /// Whether any pool [plan] draws from has clips.
  bool hasClipsFor(BreakPlan plan) => plan.poolsUsed.any(catalog.hasClips);

  /// Whether [c] gets commercial breaks.
  bool breaksFor(Channel c) => !planFor(c).isOff;

  BreakContext _breakContext(BreakPlan plan, [SlotRule? slotRule]) =>
      BreakContext(plan: plan, clips: catalog, points: _store ?? const ChapterPoints(), slotRule: slotRule);

  /// Every channel's [planFor], to see what a change changes.
  Map<String, BreakPlan> _plans() => {for (final ch in _channels) ch.id: planFor(ch)};

  Channel? channelById(String id) => _channels.where((c) => c.id == id).firstOrNull;

  Future<void> start() async {
    // What the device decodes, for every decision's device profile; asked
    // now so the launch's decision doesn't wait for it.
    if (PlatformInfo.isAndroid) _capabilities ??= _queryCapabilities();
    final settingsJson = await storage.readJson(_settingsFile);
    _onDemandQueue = OnDemandQueue.fromJson(await storage.readJson(_onDemandQueueFile));
    settings = settingsJson is Map<String, Object?>
        ? AppSettings.fromJson(settingsJson)
        : AppSettings.fresh();
    volumeLeveling.value = settings.playback.volumeLeveling;
    await readSystemCaptions();
    final renamed = settingsJson is Map<String, Object?> && settingsJson['installId'] != settings.installId;
    if (settings.migrated) {
      // The old format is kept in a backup first; the upgrade goes ahead
      // even if that fails, since the app can't refuse to start.
      try {
        await saveUndoPoint?.call('before-upgrade');
      } on Object catch (e) {
        debugPrint('No backup before upgrading settings: $e');
      }
    }
    if (settingsJson == null || renamed || settings.migrated) await _saveSettings();
    await _loadWatchHistory();
    PlaybackDiagnostics.mark('settings read');
    StartupTrail.step('settings read');
    // Decisions and a connection measurement saved by an older version.
    unawaited(storage.delete(legacyDecisionsFile).catchError((Object e) {
      debugPrint('Could not delete $legacyDecisionsFile: $e');
    }));

    final sessionJson = await storage.readJson(_sessionFile);
    if (sessionJson is! Map<String, Object?>) {
      final hint = await storage.readJson(signInHintFile);
      signInHint = hint is Map<String, Object?> ? hint : null;
      _setPhase(AppPhase.signedOut);
      return;
    }
    session = ServerSession.fromJson(sessionJson);
    final serversJson = await storage.readJson(ServerSet.file);
    // A share's client serves its files through the gateway, which comes
    // first (smb-sources D3).
    if (await _usesSmb(serversJson)) {
      await smb.load();
      await SmbGateway.ensureStarted();
    }
    client = _sessionClient?.call(session!) ?? clientForSession(session!);
    // Added servers (multi-server); none for most profiles.
    servers.load(serversJson, (s, key) => _sessionClient?.call(s) ?? clientForSession(s, key: key));
    // Passwords no sign-in of this profile uses any more.
    unawaited(smb.secrets.prune({
      for (final s in servers.all)
        if (s.session case final session? when session.kind == ServerKind.smb || session.kind == ServerKind.youtube)
          session.accessToken
    }));
    // A Plex server may have another address now (a phone away from home).
    if (session!.kind == ServerKind.plex) unawaited(reachServerAgain(checkFirst: true));
    // One-time sign-in upgrades; they wait for the launch's picture.
    _afterLaunchTune(() {
      unawaited(_renameDevice());
      unawaited(_recordServerId());
    });

    // The saved index is read and decoded in a worker isolate meanwhile
    // (library-scan-anr D2): a large one would hold up the main thread.
    final libraryRead = IndexBuilder.savedRead(storage.pathOf(_libraryFile));
    final channelsJson = await storage.readJson(_channelsFile);
    PlaybackDiagnostics.mark('channels read');
    StartupTrail.step('channels read');
    // Blocks whenever they're saved: a restored lineup has them without a
    // library index.
    await _loadBlocks();
    await live.load();
    PlaybackDiagnostics.mark('live sources read');
    final read = await libraryRead;
    PlaybackDiagnostics.mark('library read');
    // The path the launch takes (crash-visibility D4): anything but the
    // saved index means the full download first.
    StartupTrail.step('library read', detail: channelsJson is List ? read.path : 'no lineup');
    final saved = read.index;
    if (saved != null && channelsJson is List) {
      // YouTube's videos come from the catalogs, which drop what's 30 days
      // old even without a refresh (youtube-subscriptions D6).
      library = await _withYouTubeCatalogs(saved);
      // A kid's limit may have been tightened since this was saved.
      final limit = maxRatingRank;
      if (limit != null) library = library.restrictedTo(limit);
      // Clips (and so which channels have breaks) must be known before the
      // lineup is, or every launch would shift the guide.
      if (session!.serverId case final id?) await _openAnalysis(id);
      if (servers.multiple) await _openServerAnalysis(rebase: false);
      PlaybackDiagnostics.mark('analysis cache open');
      _updateCatalog(rebase: false);
      _setChannels([for (final c in channelsJson.cast<Map<String, Object?>>()) Channel.fromJson(c)]);
      await _cleanUpLineup();
      // What the library fills, for the Channels setting: at once for a
      // small library, after the launch's picture for one placed off the
      // main isolate.
      if (LineupAllocator.runsInBackground(library)) {
        _afterLaunchTune(() => unawaited(_measureCapacity()));
      } else {
        await _measureCapacity();
      }
      _askLaunchDecision();
      _setPhase(AppPhase.ready);
      PlaybackDiagnostics.mark('ready (channels set)');
      _startAnalysis();
      _startLiveRefresh();
      // Sources with roots this library hasn't resolved (saved before
      // roots, or before a root was added): fetched on their own.
      if (_unresolvedRoots().isNotEmpty) _afterLaunchTune(() => unawaited(resolveRoots()));
      final age = DateTime.now().difference(library.fetchedAt);
      if (age > libraryMaxAge) {
        // It downloads the whole library: after the launch's picture.
        _afterLaunchTune(() {
          PlaybackDiagnostics.mark('library refresh started (cache ${age.inHours} h old)');
          unawaited(refreshLibrary(background: true, deferrable: true));
        });
      }
    } else if (channelsJson is List) {
      // A restored lineup, without its library index: the first scan merges
      // into it, keeping every anchor, so the same shows are on the air
      // (backup-restore D8).
      if (session!.serverId case final id?) await _openAnalysis(id);
      _setChannels([for (final c in channelsJson.cast<Map<String, Object?>>()) Channel.fromJson(c)]);
      _restoredLineup = true;
      await refreshLibrary();
    } else {
      await refreshLibrary();
    }
    _armLaunchGate();
  }

  /// Brings a lineup made by an older version up to date, once: a lineup
  /// from before show identity gets its show keys rekeyed (lineup-dedup
  /// D7), the old genre channels become the 12 major genres' (genre-decade-
  /// channels D8), and every lineup is rebuilt for one home per title
  /// (lineup-rewrite D10): the allocator places every title with no
  /// current placement, channels it makes again keep their ids, and the
  /// rest hand their number, favorite, groups, hidden state, edits and
  /// blocks to the channel that took most of their titles. The generated
  /// channels are then numbered from 1 in their order, around the numbers
  /// live and user-built channels hold, and the notice is set to show once.
  /// The undo point comes first; without one, it waits for the next launch.
  Future<void> _cleanUpLineup() async {
    final from = settings.lineupVersion;
    if (from >= AppSettings.currentLineupVersion) return;
    if (_channels.any(_generatedLineup)) {
      try {
        await saveUndoPoint?.call(BackupReason.beforeLineupRewrite);
      } on Object catch (e) {
        debugPrint('No backup before rebuilding the lineup; trying again next launch: $e');
        return;
      }
      final previous = library;
      final plansBefore = _plans();
      if (from < 1) library = await IndexBuilder.rekeyed(previous);
      final orphans = from < 3 ? _takeMajorGenres() : const <Channel>[];
      // The channels the rebuild retires go to their takers in the merge.
      await _mergeLibraryIntoChannels(previous, plansBefore, fresh: true);
      for (final ch in orphans) {
        if (_takerOf(ch) case final taker?) {
          _retireInto(ch, taker, nameEdited: false);
        } else if (_carriesUserBlocks(ch)) {
          // Nothing took its titles: it stays for the user's blocks.
          _channels.add(ch);
        }
      }
      final held = {for (final c in _channels) if (!_generatedLineup(c)) c.number};
      ChannelNumbers.numberSkipping(
          [for (final c in _channels) if (_generatedLineup(c)) c]..sort((a, b) => a.number.compareTo(b.number)), held);
      settings
        ..lineupRewriteNotice = true
        ..lineupRewriteBanner = true;
      _setChannels(_channels);
      PlaybackDiagnostics.note('LINEUP', 'rebuilt: ${[for (final c in _channels) '${c.number} ${c.name}'].join(', ')}');
      await storage.writeStream(_libraryFile, library.writeJson, data: library);
      await _saveChannels();
      await _saveBlocks();
    }
    settings.lineupVersion = AppSettings.currentLineupVersion;
    await _saveSettings();
  }

  /// The old genre channels become the 12 major genres' (genre-decade-
  /// channels D8), on the show and movie sides: Action & Adventure becomes
  /// Action (Adventure when Action gets no channel), Sci-Fi & Fantasy
  /// becomes Sci-Fi (or Fantasy), Mystery and Thriller become Thriller &
  /// Mystery. A channel keeps its number, favorite, groups, hidden state
  /// and the settings the user changed, and takes the new genre's name and
  /// icon unless the user changed them; when two become one, the lower
  /// number wins ([_retireInto]). Returns the old channels with no new
  /// channel to become, taken out of the lineup: they retire into the
  /// channel that takes their titles once the lineup is fitted again.
  List<Channel> _takeMajorGenres() {
    const becomes = {
      'Action & Adventure': ['Action', 'Adventure'],
      'Sci-Fi & Fantasy': ['Sci-Fi', 'Fantasy'],
      'Mystery': [thrillerAndMystery],
      'Thriller': [thrillerAndMystery],
    };
    // The names and icons the generator gave them.
    const oldStyle = {
      'Action & Adventure': ('Adventure TV', 'bolt'),
      'Sci-Fi & Fantasy': ('Sci-Fi & Fantasy', 'rocket_launch'),
      'Mystery': ('Mystery TV', 'search'),
      'Thriller': ('Thrill TV', 'visibility'),
    };
    const sides = ['auto:genre:', 'auto:movies:'];
    (String, String)? oldGenre(Channel c) {
      if (!c.auto || c.isLive) return null;
      for (final side in sides) {
        if (!c.id.startsWith(side)) continue;
        final genre = c.id.substring(side.length);
        if (becomes.containsKey(genre)) return (side, genre);
      }
      return null;
    }

    final old = [for (final c in _channels) if (oldGenre(c) != null) c]..sort((a, b) => a.number.compareTo(b.number));
    if (old.isEmpty) return const [];
    final fresh = {for (final c in ChannelGenerator(library).generate()) c.id: c};
    final orphans = <Channel>[];
    for (final ch in old) {
      final (side, genre) = oldGenre(ch)!;
      final movies = side == 'auto:movies:';
      final (oldName, oldIcon) = movies ? ('$genre Movies', oldStyle[genre]!.$2) : oldStyle[genre]!;
      final named = ch.name == oldName || ch.name.startsWith('$oldName (');
      final target = [for (final g in becomes[genre]!) '$side$g'].where(fresh.containsKey).firstOrNull;
      if (target == null) {
        _channels.remove(ch);
        _schedules.remove(ch.id);
        orphans.add(ch);
        continue;
      }
      final made = fresh[target]!;
      if (channelById(target) case final into?) {
        _retireInto(ch, into, nameEdited: !named && into.name == made.name);
        continue;
      }
      final moved = ch.withId(target)..source = made.source;
      if (named) moved.name = made.name;
      if (ch.icon.kind == ChannelIconKind.builtin && ch.icon.value == oldIcon) moved.icon = made.icon;
      _channels[_channels.indexOf(ch)] = moved;
      _schedules.remove(ch.id);
      _channelMoved(ch.id, target);
      for (final part in Daypart.values) {
        if (settings.removedLineupBlocks.remove(ChannelGenerator.daypartId(ch.id, part))) {
          settings.removedLineupBlocks.add(ChannelGenerator.daypartId(target, part));
        }
      }
      PlaybackDiagnostics.note('LINEUP', 'renamed ${ch.number} ${ch.name} (${ch.id}) to ${moved.name} ($target)');
    }
    return orphans;
  }

  // ---- Account (2026-11-29-household-sync design D8) ------------------------------

  /// Account wrote [files] of this profile: the state changes in place,
  /// on the same load paths [start] takes, without a restart. Synced channels
  /// keep the anchors the other device saved, so nothing is rebased and every
  /// device airs the same program. What's playing plays on; the guide shows
  /// the new lineup at once, and the new schedule applies at the next tune.
  Future<void> reloadSynced(Set<String> files) async {
    if (_closed) return;
    var lineup = false;
    // The Channels and Music channels settings as they were here.
    final limitBefore = settings.generatedChannelLimit, musicBefore = settings.musicChannels;
    if (files.contains(_settingsFile)) {
      final json = await storage.readJson(_settingsFile);
      if (json is Map<String, Object?>) {
        final before = settings.playback;
        settings = AppSettings.fromJson(json);
        if (!settings.playback.decidesLike(before)) _decisions.clear();
        volumeLeveling.value = settings.playback.volumeLeveling;
        _updateCaptions();
        _pushBudget();
        lineup = true;
      }
    }
    if (files.contains(_blocksFile)) {
      await _loadBlocks();
      lineup = true;
    }
    // Another device's history: counted, but this device doesn't reorder
    // for it (the device that recorded it does, D8).
    if (files.contains(WatchHistory.fileName) || files.contains(_settingsFile)) await _loadWatchHistory();
    if (files.contains(LiveSourceStore.fileName) && liveEnabled) {
      await live.load();
      lineup = true;
    }
    if (files.contains(ServerSet.file)) {
      servers.load(await storage.readJson(ServerSet.file), (s, key) => _sessionClient?.call(s) ?? clientForSession(s, key: key));
    }
    if (files.contains(SmbProfile.file)) await smb.reload();
    if (files.any((f) => f.startsWith('smb_history/'))) {
      for (final s in servers.all) {
        if (s.client case final SmbServer smbServer) await smbServer.history.reloadHousehold();
      }
    }
    if (files.contains(_channelsFile) || lineup) {
      final json = await storage.readJson(_channelsFile);
      if (phase == AppPhase.ready && json is List) {
        _updateCatalog(rebase: false);
        _schedules.clear();
        _scheduleBuilt.clear();
        _setChannels([for (final c in json.cast<Map<String, Object?>>()) Channel.fromJson(c)]);
      } else if (phase != AppPhase.ready) {
        // Not on the air yet (signed out, or the first scan): the next start
        // or scan reads the files.
        notifyListeners();
      }
    } else {
      notifyListeners();
    }
    // Changed on another device: the lineup follows here the same way (an
    // already fitted lineup stays as it is).
    if (phase == AppPhase.ready &&
        (settings.generatedChannelLimit != limitBefore || settings.musicChannels != musicBefore)) {
      await _refitLineup(
          fresh: _effectiveLimit(settings.generatedChannelLimit) > _effectiveLimit(limitBefore));
    }
  }

  Future<void> _loadBlocks() async {
    final blocksJson = await storage.readJson(_blocksFile);
    if (blocksJson is List) {
      _blocks = [for (final b in blocksJson.cast<Map<String, Object?>>()) ProgramBlock.fromJson(b)];
    }
  }

  /// Sign-ins from before the rename identify this PC to Jellyfin as
  /// "retrotv-…". Switch to the new ID once the server confirms it still
  /// accepts the sign-in that way; if it doesn't (or is unreachable), keep
  /// the old ID and try again next launch, so nobody gets signed out.
  Future<void> _renameDevice() async {
    final old = session;
    if (old == null) return;
    final id = AppSettings.migrateDeviceId(old.deviceId);
    if (id == old.deviceId) return;
    final renamed = old.withDeviceId(id);
    final candidate = clientForSession(renamed);
    try {
      await candidate.checkSession();
    } on ServerException catch (e) {
      debugPrint('Kept the old Jellyfin device ID: ${e.message}');
      candidate.close();
      return;
    }
    final current = session;
    if (current == null || current.accessToken != old.accessToken || current.deviceId != old.deviceId) {
      // Signed out or in again meanwhile.
      candidate.close();
      return;
    }
    final previous = client;
    // Keeps anything recorded meanwhile, such as the server id.
    session = current.withDeviceId(id);
    client = candidate;
    await storage.writeJson(_sessionFile, session!.toJson(), private: true);
    previous?.close();
  }

  /// Saves the server's id with a sign-in that doesn't have it yet (signed
  /// in before it was recorded). Analysis results are kept per server id, so
  /// they survive a change of server address.
  Future<void> _recordServerId() async {
    final old = session;
    final c = client;
    if (old == null || c == null || old.serverId != null) return;
    final String? id;
    try {
      // The public endpoint needs no sign-in, so a client being replaced
      // (device rename) can't fail this.
      final probe = clientFor(c.kind, c.serverUrl);
      try {
        id = (await probe.publicInfo()).id;
      } finally {
        probe.close();
      }
    } on ServerException catch (e) {
      debugPrint('Could not read the server id: ${e.message}');
      return;
    }
    // Signed out, in again, or renamed meanwhile: that path saves its own.
    if (id == null || session?.accessToken != old.accessToken || session?.serverId != null) return;
    session = session!.withServerId(id);
    await storage.writeJson(_sessionFile, session!.toJson(), private: true);
    _onServerId(id);
  }

  /// Called once the server's id is known.
  void _onServerId(String id) => unawaited(() async {
        await _openAnalysis(id);
        if (_closed) return;
        if (servers.multiple) return _openServerAnalysis();
        _updateCatalog();
        _startAnalysis();
      }());

  // ---- Sign in / out ------------------------------------------------------

  /// A client for the [kind] of server at [serverUrl], not signed in yet.
  MediaServer clientFor(ServerKind kind, String serverUrl) =>
      serverClient(kind, serverUrl, deviceId: settings.installId, deviceName: deviceName);

  /// A client for a saved sign-in, of the server [key] (multi-server).
  MediaServer clientForSession(ServerSession session, {String key = ServerSet.mainKey}) {
    if (session.kind == ServerKind.smb) return smb.client(session);
    if (session.kind == ServerKind.youtube) return youtube.client(session, key);
    final client = sessionClient(session, deviceName: deviceName);
    // Plex's part paths come from the loaded library.
    _attach(client, key);
    return client;
  }

  /// Connected through Plex's relay, which limits quality.
  bool get plexRelay => session?.relay == true;

  final _reaching = <String, Future<bool>>{};
  final _reachedAt = <String, DateTime>{};

  /// When the server doesn't answer: a Plex profile looks its server up
  /// again with its Plex account, picks an address by the connection rules
  /// and saves it, without signing out (server-sign-in spec). True when the
  /// address changed. At most once every 30 seconds; other servers have
  /// only the one address. With [checkFirst], the saved address is tried
  /// first, and kept if it answers.
  ///
  /// [key] names the server (multi-server); the main one by default.
  Future<bool> reachServerAgain({bool checkFirst = false, String key = ServerSet.mainKey}) {
    final server = servers.byKey(key);
    final s = server?.session;
    if (server == null || s == null || s.kind != ServerKind.plex || s.accountToken == null || s.serverId == null) {
      return Future.value(false);
    }
    if (_reaching[key] case final inFlight?) return inFlight;
    final last = _reachedAt[key];
    if (last != null && DateTime.now().difference(last) < const Duration(seconds: 30)) return Future.value(false);
    _reachedAt[key] = DateTime.now();
    return _reaching[key] = _rediscoverPlex(server, s, checkFirst: checkFirst).whenComplete(() => _reaching.remove(key));
  }

  Future<bool> _rediscoverPlex(ProfileServer server, ServerSession s, {required bool checkFirst}) async {
    if (checkFirst) {
      final http = Client();
      try {
        if (await answersAt(http, PlexConnection(uri: s.serverUrl, relay: s.relay), s.serverId!)) return false;
      } finally {
        http.close();
      }
    }
    final account = PlexAccount(clientId: s.deviceId, deviceName: deviceName);
    try {
      final found = await rediscover(account, accountToken: s.accountToken!, machineId: s.serverId!);
      if (found.resource == null) {
        // The share was removed: as an expired sign-in.
        await _expireServer(server);
        return false;
      }
      final c = found.connection;
      if (c == null || server.session != s) return false;
      if (c.uri == s.serverUrl && c.relay == s.relay && found.resource!.accessToken == s.accessToken) return false;
      PlaybackDiagnostics.note('PLEX', '${server.isMain ? '' : '${server.key} '}address ${s.serverUrl} → ${c.uri}${c.relay ? ' (relay)' : ''}');
      final moved = s.withServerUrl(c.uri, relay: c.relay, accessToken: found.resource!.accessToken);
      final previous = server.client;
      server
        ..session = moved
        ..client = clientForSession(moved, key: server.key);
      _decisions.clear();
      if (server.isMain) {
        await storage.writeJson(_sessionFile, moved.toJson(), private: true);
      } else {
        await _saveServers();
      }
      previous?.close();
      notifyListeners();
      return true;
    } on ServerException catch (e) {
      if (e.statusCode == 401) await _expireServer(server);
      debugPrint('Could not look the Plex server up again: ${e.message}');
      return false;
    } finally {
      account.close();
    }
  }

  Future<void> _expireSession() async {
    await signOut();
    syncError = tr.yourSessionExpired;
    notifyListeners();
  }

  /// [server]'s sign-in expired: with one server the profile signs out as
  /// before; with several, that server needs signing in again and the
  /// others carry on (multi-server D3).
  Future<void> _expireServer(ProfileServer server) async {
    if (server.isMain && !servers.multiple) return _expireSession();
    if (server.state == ServerState.needsSignIn) return;
    server.state = ServerState.needsSignIn;
    PlaybackDiagnostics.note('SERVER', '${server.key} needs sign-in');
    notifyListeners();
  }

  /// How often servers marked Can't be reached are tried again.
  @visibleForTesting
  static Duration serverPingInterval = const Duration(minutes: 1);

  /// Runs only while a server is marked Can't be reached.
  Timer? _serverPings;

  void _syncServerPings() {
    final any = !_closed && servers.all.any((s) => s.state == ServerState.unreachable);
    if (!any) {
      _serverPings?.cancel();
      _serverPings = null;
    } else {
      _serverPings ??= Timer.periodic(serverPingInterval, (_) => unawaited(pingUnreachable()));
    }
  }

  /// The tuner (or a scan) couldn't reach [server]: its copies are skipped
  /// until it answers a ping again (multi-server D5).
  void _markUnreachable(ProfileServer server) {
    if (server.state != ServerState.ok) return;
    server.state = ServerState.unreachable;
    PlaybackDiagnostics.note('SERVER', '${server.key} unreachable');
    _syncServerPings();
    notifyListeners();
  }

  /// Marks the server with [key] Can't be reached.
  void markUnreachable(String key) {
    if (servers.byKey(key) case final server?) _markUnreachable(server);
  }

  /// Asks every server marked Can't be reached whether it answers again.
  @visibleForTesting
  Future<void> pingUnreachable() async {
    for (final server in servers.all) {
      final c = server.client;
      if (server.state != ServerState.unreachable || c == null) continue;
      var answers = true;
      try {
        // Needs no sign-in, and goes through the client's own connections.
        await c.publicInfo().timeout(const Duration(seconds: 10));
      } on ServerException catch (e) {
        answers = !e.unreachable;
      } on TimeoutException {
        answers = false;
      }
      if (!answers) {
        // Still down; a Plex server may have moved.
        if (server.kind == ServerKind.plex) unawaited(reachServerAgain(key: server.key));
      } else if (server.state == ServerState.unreachable && !_closed) {
        server.state = ServerState.ok;
        PlaybackDiagnostics.note('SERVER', '${server.key} ok');
        notifyListeners();
      }
    }
    _syncServerPings();
  }

  // ---- The profile's servers (multi-server) ---------------------------------

  /// The server already in the profile that [session] signs in to, if any.
  ProfileServer? serverLike(ServerSession session) =>
      servers.byServerId(session.serverId) ??
      // Every YouTube sign-in has YouTube's address: its account id tells
      // them apart.
      (session.kind == ServerKind.youtube
          ? null
          : servers.all.where((s) => s.serverUrl == session.serverUrl && s.kind == session.kind).firstOrNull);

  /// Adds a signed-in server at the end of Play from, and refreshes the
  /// library in the background (D7). Throws [ServerException] when the
  /// profile already has it.
  Future<ProfileServer> addServer(ServerSession newSession, MediaServer newClient, {bool refresh = true}) async {
    if (serverLike(newSession) case final existing?) {
      newClient.close();
      throw ServerException(tr.isAlreadyIn(existing.name));
    }
    // The library so far is the main server's: its part until it's scanned
    // again, so a failing first scan keeps it.
    if (!servers.multiple && !library.isEmpty) {
      await storage.writeStream(_partFile(ServerSet.mainKey), library.writeJson, data: library);
    }
    final server = servers.add(newSession, newClient);
    _attach(newClient, server.key);
    await _saveServers();
    await _smbPools(server);
    PlaybackDiagnostics.note('SERVER', 'added ${server.key} (${newSession.kind.label})');
    ErrorReports.serversChanged();
    await _openServerAnalysis();
    notifyListeners();
    // Only the added server is scanned; the others' items are their last
    // scanned (multi-server-memory D1).
    if (refresh) unawaited(refreshLibrary(background: true, only: server.key));
    return server;
  }

  /// Sign in again to [key] (D7): keeps its key, so its items come back
  /// to the same channels. The main server's sign-in is saved as today's.
  Future<void> signInAgainTo(String key, ServerSession newSession, MediaServer newClient, {bool refresh = true}) async {
    final server = servers.byKey(key);
    if (server == null) throw ServerException(tr.thatServerIs);
    final other = serverLike(newSession);
    if (other != null && other.key != key) {
      newClient.close();
      throw ServerException(tr.isAlreadyIn(other.name));
    }
    final previous = server.client;
    server
      ..session = newSession
      ..client = newClient
      ..hint = null
      ..state = ServerState.ok;
    _attach(newClient, key);
    _decisions.clear();
    if (server.isMain) {
      await storage.writeJson(_sessionFile, newSession.toJson(), private: true);
    } else {
      await _saveServers();
    }
    if (!identical(previous, newClient)) previous?.close();
    _syncServerPings();
    if (!server.isMain) await _openServerAnalysis();
    notifyListeners();
    if (refresh) unawaited(refreshLibrary(background: true, only: server.isMain ? null : key));
  }

  /// Takes the added server [key] out of the profile (D7): signs out of it,
  /// forgets its part and its Live TV source, and refreshes, so its items
  /// leave the channels as items gone from a server do.
  Future<void> removeServer(String key) async {
    final server = servers.byKey(key);
    if (server == null || server.isMain) return;
    final serverId = server.serverId;
    final removed = server.client;
    await _signOutOf(server);
    await _forgetShare(removed);
    servers.remove(key);
    await storage.delete(_partFile(key));
    if (!servers.multiple) await storage.delete(_partFile(ServerSet.mainKey));
    await _saveServers();
    // Its guide colour goes with it (guide-server-colors).
    if (settings.serverColors.containsKey(key)) {
      settings.serverColors = {...settings.serverColors}..remove(key);
      await _saveSettings();
    }
    if (serverId != null) {
      if (live.serverSourceFor(serverId) case final source?) await removeLiveSource(source);
    }
    // Its YouTube channels and videos go with it at once
    // (youtube-subscriptions D12).
    if (library.youtubeVideos.any((v) => ServerSet.keyOf(v.id) == key)) {
      library = library.withYouTubeVideos([for (final v in library.youtubeVideos) if (ServerSet.keyOf(v.id) != key) v]);
      await storage.writeStream(_libraryFile, library.writeJson, data: library);
    }
    if (_channels.any((c) => c.youtube?.serverKey == key)) {
      _channels.removeWhere((c) => c.youtube?.serverKey == key);
      _schedules.clear();
      _setChannels(_channels);
      await _saveChannels();
    }
    _syncServerPings();
    await _openServerAnalysis();
    PlaybackDiagnostics.note('SERVER', 'removed $key');
    notifyListeners();
    await refreshLibrary(background: true);
  }

  /// Moves [key] [delta] places in Play from.
  Future<void> moveServer(String key, int delta) async {
    servers.move(key, delta);
    _decisions.clear();
    await _saveServers();
    notifyListeners();
  }

  /// [key]'s quality limit in kbps (null: same as the profile).
  Future<void> setServerQualityLimit(String key, int? kbps) async {
    final server = servers.byKey(key);
    if (server == null) return;
    server.qualityLimit = kbps == null ? null : kbps * 1000;
    _decisions.clear();
    await _saveServers();
    notifyListeners();
  }

  /// The cap a program part from server [key] plays under, in kbps: the
  /// lower of [cap] (the profile's) and the server's quality limit.
  int? capFor(String key, int? cap) {
    final limit = servers.byKey(key)?.qualityLimitKbps;
    if (limit == null) return cap;
    return cap == null || limit < cap ? limit : cap;
  }

  /// Item counts per server, from the merged library: each copy counts for
  /// its own server. Worked out once per library (multi-server-memory D5):
  /// Menu and Servers ask on every rebuild, and a scan rebuilds them on
  /// every status line.
  Map<String, ({int episodes, int movies, int songs})> serverCounts() {
    if (identical(_countsOf, library)) return _counts;
    serverCountWalks++;
    _countsOf = library;
    return _counts = Map.unmodifiable(_countServers());
  }

  LibraryIndex? _countsOf;
  Map<String, ({int episodes, int movies, int songs})> _counts = const {};

  /// How often [serverCounts] walked the library.
  @visibleForTesting
  int serverCountWalks = 0;

  /// The servers and library error reports carry (multi-server-memory D6):
  /// how many servers of each kind, and how many episodes, movies, songs
  /// and music videos. Counts only, never a name or an address.
  Map<String, int> serversReport() => {
        for (final kind in ServerKind.values) kind.name: servers.all.where((s) => s.kind == kind).length,
        'episodes': library.episodes.length,
        'movies': library.movies.length,
        'songs': library.songs.length,
        'musicVideos': library.musicVideos.length,
      };

  Map<String, ({int episodes, int movies, int songs})> _countServers() {
    final counts = <String, ({int episodes, int movies, int songs})>{};
    void add(String id, MediaKind kind) {
      final key = ServerSet.keyOf(id);
      final c = counts[key] ?? (episodes: 0, movies: 0, songs: 0);
      counts[key] = switch (kind) {
        MediaKind.episode => (episodes: c.episodes + 1, movies: c.movies, songs: c.songs),
        MediaKind.movie => (episodes: c.episodes, movies: c.movies + 1, songs: c.songs),
        _ => (episodes: c.episodes, movies: c.movies, songs: c.songs + 1),
      };
    }

    for (final e in [...library.episodes, ...library.movies, ...library.songs, ...library.musicVideos]) {
      for (final c in e.copies) {
        add(c.id, e.kind);
      }
    }
    return counts;
  }

  /// The client to ask about [id], any id the library holds (see
  /// [ServerSet.clientFor]); null when its server isn't signed in.
  MediaServer? clientOf(String id) => servers.clientFor(id);

  /// Which copy of [entry] plays now (D5): the first in Play from whose
  /// server can be used, else the first copy (which then fails to open as an
  /// unreachable server does). [entry] as that copy, and its client.
  ({MediaEntry item, MediaServer client, String key})? copyToPlay(MediaEntry entry) {
    final copies = servers.copiesOf(entry);
    final copy = copies.firstOrNull ?? entry.copy;
    final client = servers.clientFor(copy.id);
    if (client == null) return null;
    return (item: entry.asCopy(copy), client: client, key: ServerSet.keyOf(copy.id));
  }

  /// Where to read the file of [sourceId] (an entry's source) from: the copy
  /// that plays (multi-server), with its server's headers.
  ({Uri url, Map<String, String> headers}) streamOf(String sourceId) {
    final entry = library[sourceId];
    final pick = entry == null || entry.sourceId != sourceId ? null : copyToPlay(entry);
    final server = pick?.client ?? clientOf(sourceId) ?? client!;
    return (url: server.streamUri(pick?.item.sourceId ?? sourceId), headers: server.authHeaders);
  }

  /// The position among [sourceId]'s audio tracks of the one the export
  /// plays (audio-tracks D7): the profile's choice by [rule], never a
  /// commentary, from the copy that plays. One request to its server (an
  /// SMB share answers from its probe); the first track when it can't say.
  Future<int> exportAudioTrack(String sourceId, AudioRule rule) async {
    final entry = library[sourceId];
    final pick = entry == null || entry.sourceId != sourceId ? null : copyToPlay(entry);
    final server = pick?.client ?? clientOf(sourceId) ?? client;
    if (server == null) return 0;
    try {
      final tracks = await server.audioTracks(pick?.item.sourceId ?? sourceId);
      return AudioRule(preferred: rule.preferred, description: rule.description).choose(tracks)?.position ?? 0;
    } on Object catch (e) {
      debugPrint('Export audio tracks unavailable for $sourceId: $e');
      return 0;
    }
  }

  /// Every server's libraries (multi-server), in Play from order, with
  /// library ids; named "{server} › {library}" when the profile has more
  /// than one server (D8). A server that can't list them is left out;
  /// throws only when none can.
  Future<List<ServerLibrary>> allLibraries() async {
    if (!servers.multiple) {
      final c = client;
      if (c == null) throw ServerException(tr.notSignedIn);
      return c.libraries();
    }
    final out = <ServerLibrary>[];
    ServerException? failure;
    for (final server in servers.ordered) {
      if (server.client == null || server.state == ServerState.needsSignIn) continue;
      final c = servers.clientFor(ServerSet.globalId(server.key, ''))!;
      try {
        for (final l in await c.libraries()) {
          out.add(ServerLibrary(id: l.id, name: '${server.name} › ${l.name}', collectionType: l.collectionType));
        }
      } on ServerException catch (e) {
        failure ??= e;
        debugPrint('Libraries of ${server.name}: ${e.message}');
      }
    }
    if (out.isEmpty && failure != null) throw failure;
    return out;
  }

  /// [root]'s label as the source editors show it: with one server as
  /// saved; with several, starting with its server's name unless it already
  /// does (D8).
  String rootLabel(PoolRoot root) {
    if (!servers.multiple) return root.label;
    final name = servers.byKey(ServerSet.keyOf(root.itemId))?.name;
    if (name == null || root.label.startsWith('$name › ')) return root.label;
    return '$name › ${root.label}';
  }

  /// Whether [entry] has a usable copy on a server other than [key].
  bool hasOtherCopy(MediaEntry entry, String key) =>
      servers.copiesOf(entry).any((c) => ServerSet.keyOf(c.id) != key);

  /// Whether the server [key] answers now (a request that needs no sign-in).
  Future<bool> serverAnswers(String key) async {
    final c = servers.byKey(key)?.client;
    if (c == null) return false;
    try {
      await c.publicInfo().timeout(const Duration(seconds: 5));
      return true;
    } on ServerException catch (e) {
      return !e.unreachable;
    } on TimeoutException {
      return false;
    }
  }

  /// Plex clients look their part paths up in the library under [key].
  void _attach(MediaServer c, String key) {
    if (c is PlexClient) {
      c.index = () => library;
      c.partPath = (id) => library.copyById(ServerSet.globalId(key, id))?.streamPath;
    }
  }

  /// Ends the sign-in on an added [server], as signing out does; a failed
  /// request still forgets it here.
  Future<void> _signOutOf(ProfileServer server) async {
    try {
      await server.client?.logout();
    } on ServerException catch (e) {
      debugPrint('Sign-out of ${server.name}: ${e.message}');
    }
    server.client?.close();
    server.client = null;
    server.session = null;
  }

  Future<void> _saveServers() async {
    final json = servers.toJson();
    if (json == null) {
      await storage.delete(ServerSet.file);
    } else {
      await storage.writeJson(ServerSet.file, json, private: true);
    }
  }

  Future<void> completeSignIn(ServerSession newSession, MediaServer newClient) async {
    session = newSession;
    client = newClient;
    servers.main.state = ServerState.ok;
    _attach(newClient, ServerSet.mainKey);
    _decisions.clear();
    await storage.writeJson(_sessionFile, newSession.toJson(), private: true);
    // A Plex sign-in knows its server's id from the start; Jellyfin and Emby
    // ones look it up.
    if (newSession.serverId case final id?) {
      _onServerId(id);
    } else {
      await _recordServerId();
    }
    await _adoptRestoredLineup();
    await _smbPools(servers.main);
    await refreshLibrary();
    // As at launch: what waits for the first picture (Live TV refreshes,
    // the device name) starts after it.
    _armLaunchGate();
  }

  /// A restored profile's lineup waits on disk for its sign-in (D8). On the
  /// server the backup came from it's loaded, so the first scan merges into
  /// it; on another server it's deleted, and a fresh lineup is generated.
  /// Settings are kept either way.
  Future<void> _adoptRestoredLineup() async {
    final hint = signInHint ?? await storage.readJson(signInHintFile);
    signInHint = null;
    // Its Live TV sources came back with it (backup-restore): a profile
    // that started signed out never read them, so they're read now, and
    // refresh once the first scan is done.
    if (hint is Map<String, Object?>) await live.load();
    if (_hasGenerated) return;
    final channelsJson = await storage.readJson(_channelsFile);
    final serverId = hint is Map<String, Object?> ? hint['serverId'] : null;
    if (channelsJson is List && serverId != null && serverId == session?.serverId) {
      await _loadBlocks();
      _setChannels([for (final c in channelsJson.cast<Map<String, Object?>>()) Channel.fromJson(c)]);
      _restoredLineup = true;
      // The backup's added servers come back needing sign-in (multi-server
      // D10), keeping their keys so their programs return to the channels.
      servers.load(await storage.readJson(ServerSet.file), (s, key) => clientForSession(s, key: key));
      if (servers.multiple) await _openServerAnalysis();
    } else {
      _blocks = [];
      await storage.delete(_channelsFile);
      await storage.delete(_blocksFile);
      // Their ids belong to the lineup that's gone.
      await storage.delete(ServerSet.file);
    }
    await storage.delete(signInHintFile);
  }

  Future<void> signOut() async {
    await _stopAnalysis();
    // The next sign-in may be to another server, with its own results.
    final cache = _analysis;
    _analysis = null;
    cache?.removeListener(_onAnalysis);
    if (cache != null) await AnalysisCache.release(cache);
    _serverAnalysis
      ?..detach()
      ..removeListener(_onAnalysis);
    _serverAnalysis = null;
    for (final c in _addedCaches.values) {
      await AnalysisCache.release(c);
    }
    _addedCaches.clear();
    // Every server's sign-in ends (multi-server).
    for (final server in servers.added) {
      await _forgetShare(server.client);
      await _signOutOf(server);
      await storage.delete(_partFile(server.key));
    }
    if (servers.multiple) await storage.delete(_partFile(ServerSet.mainKey));
    servers.load(null, (s, key) => clientForSession(s, key: key));
    await storage.delete(ServerSet.file);
    _syncServerPings();
    try {
      await client?.logout();
    } on ServerException {
      // Signing out locally still works if the server is unreachable.
    }
    await _forgetShare(client);
    client?.close();
    client = null;
    session = null;
    servers.main.state = ServerState.ok;
    _decisions.clear();
    library = LibraryIndex.empty;
    _updateCatalog(rebase: false);
    _blocks = [];
    _schedules.clear();
    _setChannels([]);
    for (final f in [_sessionFile, _libraryFile, _channelsFile, _blocksFile]) {
      await storage.delete(f);
    }
    _setPhase(AppPhase.signedOut);
  }

  // ---- Library ------------------------------------------------------------

  bool _refreshing = false;

  /// A library scan is running.
  bool get isRefreshingLibrary => _refreshing;

  /// The lineup was restored from a backup and has no library index yet:
  /// its first scan is like a first sign-in's, and keeps every anchor.
  bool _restoredLineup = false;

  /// A library scan is in progress ([syncStatus] says what it's doing).
  bool get refreshing => _refreshing;

  /// What the last library scan found that the lineup didn't have.
  ({int shows, int episodes, int movies, int songs, int channels})? lastRefresh;

  /// The scan under way; a refresh asked for meanwhile waits for it.
  Future<void>? _refreshRun;

  /// What the scan under way scans: every server ([_runFull]), or only
  /// [_runKeys]' (multi-server-memory D1).
  bool _runFull = true;
  Set<String> _runKeys = const {};

  /// Scans asked for while one ran that it doesn't do (D1): a full refresh,
  /// or added servers' own; they run when it ends, and [_queued] completes
  /// when they have.
  bool _queuedFull = false;
  final _queuedKeys = <String>{};
  Completer<void>? _queued;

  /// A timed or background refresh waiting for memory (D4).
  Future<void>? _deferred;
  VoidCallback? _memoryWait;

  /// Re-scans the servers. New episodes and movies join existing channels
  /// right after what's on air now, without changing it; new genre/show
  /// channels are added. While a scan is running, waits for that one.
  ///
  /// [only]: scan just that added server, and merge it with the others'
  /// last scanned items (multi-server-memory D1); asked for while a scan
  /// that doesn't cover it runs, it runs after that one. [deferrable]: a
  /// timed or background refresh, which waits while Android reports memory
  /// short (D4).
  Future<void> refreshLibrary({bool background = false, String? only, bool deferrable = false}) {
    if (client == null || _closed) return Future.value();
    if (deferrable && memoryPressure.short.value) return _deferred ??= _afterMemoryShort(background);
    if (only != null && (!servers.multiple || servers.byKey(only) == null)) only = null;
    if (_refreshRun case final running?) {
      // The run under way does it, unless servers came or went since it
      // started (a removed server's items would come back with it).
      final same = setEquals(_runKeys, {for (final s in servers.all) s.key});
      if (only == null ? _runFull && same : _runKeys.contains(only)) return running;
      if (only == null) {
        _queuedFull = true;
      } else {
        _queuedKeys.add(only);
      }
      return (_queued ??= Completer<void>()).future;
    }
    return _startRun(background: background, only: only == null ? null : {only});
  }

  /// Completes once the scan under way, and those queued behind it, have
  /// ended (tests: an added server's scan), without asking for another.
  @visibleForTesting
  Future<void> get scansDone async {
    while (_refreshRun != null || _queued != null) {
      await (_queued?.future ?? _refreshRun)?.catchError((Object _) {});
    }
  }

  Future<void> _startRun({required bool background, Set<String>? only}) {
    _runFull = only == null;
    _runKeys = only ?? {for (final s in servers.all) s.key};
    final run = _refreshRun = _refreshLibrary(background: background, keys: _runKeys, targeted: only != null).whenComplete(() {
      _refreshRun = null;
      _rebuildingNow = {};
      _runQueued();
      // Shares' files that became ready meanwhile.
      if (_smbRebuild.isNotEmpty && !_closed) unawaited(_rebuildSmb());
    });
    return run;
  }

  /// The scans asked for during the one that just ended: a full refresh
  /// (which covers any added server), else only the servers it didn't scan.
  void _runQueued() {
    final done = _queued;
    if (done == null) return;
    _queued = null;
    final full = _queuedFull;
    final keys = {for (final k in _queuedKeys) if (servers.byKey(k) != null) k};
    _queuedFull = false;
    _queuedKeys.clear();
    if (_closed || client == null || (!full && keys.isEmpty)) {
      done.complete();
      return;
    }
    _startRun(background: true, only: full || !servers.multiple ? null : keys).then(done.complete, onError: done.completeError);
  }

  /// Waits for memory to be no longer short, with one listener and no
  /// polling, then refreshes (D4). The trail says it waited.
  Future<void> _afterMemoryShort(bool background) {
    ErrorReports.breadcrumb('memory', 'Library refresh waiting: memory short');
    PlaybackDiagnostics.note('SCAN', 'refresh waiting: memory short');
    final ready = Completer<void>();
    void listener() {
      if (memoryPressure.short.value) return;
      memoryPressure.short.removeListener(listener);
      _memoryWait = null;
      ready.complete();
    }

    _memoryWait = listener;
    memoryPressure.short.addListener(listener);
    return ready.future.then((_) {
      _deferred = null;
      return refreshLibrary(background: background);
    });
  }

  Future<void> _refreshLibrary({bool background = false, Set<String> keys = const {}, bool targeted = false}) async {
    final c = client;
    if (c == null || _refreshing) return;
    _refreshing = true;
    syncError = null;
    notifyListeners();
    if (!background || phase != AppPhase.ready) _setPhase(AppPhase.syncing);
    // The whole run in the trail and the session record
    // (show-remap-exit-diagnosis D3).
    final scan = await ErrorReports.startWork(WorkKind.libraryScan, counts: {'servers': servers.all.length});
    var scanFailed = true;
    try {
      LibraryIndex fresh;
      // When this profile could first know each episode (episode-premieres):
      // a profile with no lineup yet is on its first scan.
      final restored = _restoredLineup;
      final availableFrom = !_hasGenerated || restored ? null : library;
      final limit = maxRatingRank;
      // Diagnostics builds: the main thread's lag during the scan.
      final lag = PlaybackDiagnostics.watchLag();
      try {
        if (servers.multiple) {
          // The rating limit and availability are applied by the merge's
          // worker (multi-server-memory D2).
          fresh = await _scanServers(targeted ? keys : {for (final s in servers.all) if (keys.contains(s.key)) s.key},
              targeted: targeted, maxRank: limit, availableFrom: availableFrom);
        } else {
          if (c is SmbServer && _rebuildingNow.contains(ServerSet.mainKey)) c.rebuildNext();
          syncStatus = tr.connectingTo(session?.serverName ?? tr.yourServerLower);
          notifyListeners();
          // The rating limit and availability are applied by the build's
          // worker: nothing the size of the library is copied here.
          final finish = IndexFinish(
              maxRank: limit,
              scanTime: DateTime.now(),
              availability: availableFrom == null ? null : await _availabilityOf(availableFrom));
          // Only the main server's own roots: a removed server's stay in
          // pools and channels (shown as not found), and the main server
          // would refuse their ids.
          bool own(String id) => ServerSet.keyOf(id) == ServerSet.mainKey;
          fresh = await fetchLibraryIndex(c,
              finish: finish,
              pools: [
                for (final p in settings.commercialPools)
                  p.roots.every((r) => own(r.itemId))
                      ? p
                      : CommercialPool(id: p.id, name: p.name, kind: p.kind, roots: [
                          for (final r in p.roots)
                            if (own(r.itemId)) r
                        ])
              ],
              channelRoots: {for (final r in _channelRoots()) if (own(r)) r},
              providerIds: sharingLinked(), onStatus: (s) {
            syncStatus = s;
            notifyListeners();
          }, onLibraries: _labelLibraryRoots);
          // A server was added during the scan: the main server's part is
          // this scan, for the added server's own scan to merge with (D1).
          if (servers.multiple) await storage.writeStream(_partFile(ServerSet.mainKey), fresh.writeJson, data: fresh);
          // A client that builds its index some other way (YouTube).
          if (!finish.applied) {
            if (limit != null) fresh = fresh.restrictedTo(limit);
            fresh = fresh.withAvailability(availableFrom, finish.scanTime!);
          }
        }
      } finally {
        lag?.stop('SCAN');
      }
      syncStatus = tr.buildingChannels;
      notifyListeners();
      final previous = library;
      final plansBefore = _plans();
      final channelsBefore = {for (final ch in _channels) ch.id};
      final showsBefore = {for (final s in previous.series) s.key};
      library = fresh;
      if (restored) {
        // The clips are known before the merge, as at a launch, so no
        // channel is rebased for gaining its breaks: with no previous index
        // every anchor stays as the backup had it.
        _restoredLineup = false;
        _updateCatalog(rebase: false);
      }
      if (_hasGenerated) {
        await _mergeLibraryIntoChannels(previous, plansBefore);
        // Shared copies follow the receiver's library (channel-sharing D7).
        await _rematchSharedCopies();
        // Last-played dates the scan brought move programs back (D9).
        await reorderForWatched([..._channels]);
      } else {
        _schedules.clear();
        _setChannels(_generated());
        settings.lineupVersion = AppSettings.currentLineupVersion;
      }
      // New pool contents may bring clips (or take them away).
      _updateCatalog();
      lastRefresh = (
        shows: fresh.series.where((s) => !showsBefore.contains(s.key)).length,
        episodes: fresh.episodes.where((e) => previous[e.id] == null).length,
        movies: fresh.movies.where((m) => previous[m.id] == null).length,
        songs: [...fresh.songs, ...fresh.musicVideos].where((m) => previous[m.id] == null).length,
        channels: _channels.where((ch) => !channelsBefore.contains(ch.id)).length,
      );
      await storage.writeStream(_libraryFile, library.writeJson, data: library);
      await _saveChannels();
      await _saveBlocks();
      // Groups and the last channel follow merged channels.
      await _saveSettings();
      _setPhase(AppPhase.ready);
      reportServerResult('library', servers.multiple ? null : session?.kind);
      ErrorReports.serversChanged();
      _startAnalysis();
      _startLiveRefresh();
      _analyzer?.poke();
      scanFailed = false;
    } on ServerException catch (e, stack) {
      reportServerResult('library', servers.multiple ? null : session?.kind, e);
      ErrorReports.capture(e, stack, area: 'library');
      syncError = e.message;
      if (e.statusCode == 401 && !servers.multiple) {
        // The token was revoked (e.g. device removed in the dashboard).
        await _expireSession();
      } else if (e.unreachable && await reachServerAgain()) {
        // A Plex server at another address: scan there.
        _refreshAgain = true;
        syncError = null;
      } else {
        // First sync: the sync screen shows the error with a retry button.
        // Background refresh: keep showing the cached lineup.
        notifyListeners();
      }
    } finally {
      await scan.end(failed: scanFailed);
      _refreshing = false;
      notifyListeners();
    }
    if (_refreshAgain && client != null) {
      _refreshAgain = false;
      await _refreshLibrary(background: true, keys: keys, targeted: targeted);
    }
  }

  /// [index] with its YouTube videos as the YouTube servers' catalogs hold
  /// them now.
  Future<LibraryIndex> _withYouTubeCatalogs(LibraryIndex index) async {
    final videos = <MediaEntry>[];
    for (final s in servers.all) {
      if (s.client case final YouTubeServer server) {
        await server.ready;
        videos.addAll(server.part().youtubeVideos);
      }
    }
    if (videos.isEmpty && index.youtubeVideos.isEmpty) return index;
    return index.withYouTubeVideos(videos);
  }

  /// A server's last scanned index (multi-server), as merged.
  static String _partFile(String key) => 'library_parts/$key.json';

  /// Scans [keys]' servers in Play from order, then merges every server's
  /// items (multi-server D3): those just scanned and the others' last
  /// scanned, from their saved parts (multi-server-memory D1). Each scan's
  /// part is saved by the worker that builds it and not kept here; the
  /// merge reads the parts in a worker of its own (D2), and applies
  /// [maxRank] and the episodes' availability from [availableFrom] (null on
  /// a first scan) there too. [targeted]: an added server's own scan, whose
  /// status names only it. A server that fails keeps its last part; throws
  /// only when no server has anything.
  Future<LibraryIndex> _scanServers(Set<String> keys,
      {bool targeted = false, int? maxRank, required LibraryIndex? availableFrom}) async {
    final scan = [for (final s in servers.ordered) if (keys.contains(s.key)) s];
    ServerException? failure;
    for (final (i, server) in scan.indexed) {
      final where = targeted && scan.length == 1 ? server.name : '${server.name} (${i + 1} of ${scan.length})';
      syncStatus = tr.scanning(where);
      notifyListeners();
      void status(String s) {
        syncStatus = '$where: $s';
        notifyListeners();
      }

      if (server.client != null && server.state != ServerState.needsSignIn && !_skipsScan(server)) {
        for (var attempt = 0; attempt < 2; attempt++) {
          try {
            await _scanServer(server, status);
            break;
          } on ServerException catch (e, stack) {
            failure ??= e;
            debugPrint('Could not scan ${server.name}: ${e.message}');
            reportServerResult('library', server.kind, e);
            ErrorReports.capture(e, stack, area: 'library');
            if (e.statusCode == 401) {
              await _expireServer(server);
              break;
            }
            // A Plex server at another address: scan there.
            if (e.unreachable && attempt == 0 && await reachServerAgain(key: server.key)) continue;
            if (e.unreachable) _markUnreachable(server);
            break;
          } on PartWriteFailed catch (e, stack) {
            // Its previous part stands, as for a server that's down.
            debugPrint('Could not save ${server.name}\'s library part: ${e.error}');
            ErrorReports.capture(e, stack, area: 'library');
            break;
          }
        }
      }
      // Removed during its scan: the part the worker wrote goes too.
      if (servers.byKey(server.key) == null) await storage.delete(_partFile(server.key));
      if (_closed) break;
    }
    // Every server's items in Play from order. A YouTube server's part is
    // its catalog, never a saved copy that could hold what YouTube's rules
    // have deleted; a server never scanned has no part and adds nothing.
    final parts = <Object>[];
    for (final server in servers.ordered) {
      if (server.client case final YouTubeServer yt) {
        await yt.ready;
        parts.add(yt.part());
      } else {
        parts.add(storage.pathOf(_partFile(server.key)));
      }
    }
    final merged = await IndexBuilder.merge(parts,
        kept: _hasGenerated ? await _keptIdsOf(library) : null,
        maxRank: maxRank,
        scanTime: DateTime.now(),
        availability: availableFrom == null ? null : await _availabilityOf(availableFrom));
    if (merged == null) throw failure ?? ServerException(tr.noneOfYour);
    return merged;
  }

  /// [library]'s episodes' availability for a worker, gathered a batch at a
  /// time so the main isolate keeps drawing and taking input meanwhile.
  static Future<Availability> _availabilityOf(LibraryIndex library) async {
    final ids = <String>[], times = <DateTime>[];
    final episodes = library.episodes;
    for (var i = 0; i < episodes.length; i++) {
      if (episodes[i].availableAt case final at?) {
        ids.add(episodes[i].id);
        times.add(at);
      }
      if (i % _batch == _batch - 1) await Future<void>.delayed(Duration.zero);
    }
    return (ids: ids, times: times);
  }

  /// The ids the merge keeps ([keptIds]) as a list for its worker, gathered
  /// a batch at a time.
  static Future<List<String>> _keptIdsOf(LibraryIndex library) async {
    final ids = <String>[];
    var n = 0;
    for (final list in [library.episodes, library.movies, library.songs, library.musicVideos]) {
      for (final e in list) {
        ids.add(e.id);
        if (++n % _batch == 0) await Future<void>.delayed(Duration.zero);
      }
    }
    return ids;
  }

  static const _batch = 5000;

  /// Scans [server]; the build's worker saves its index under its global
  /// ids as its part (multi-server-memory D2). Throws [PartWriteFailed]
  /// when the part couldn't be saved.
  Future<void> _scanServer(ProfileServer server, void Function(String) onStatus) async {
    final key = server.key;
    bool mine(String id) => ServerSet.keyOf(id) == key;
    final pools = [
      for (final p in settings.commercialPools)
        CommercialPool(id: p.id, name: p.name, kind: p.kind, roots: [
          for (final r in p.roots)
            if (mine(r.itemId))
              PoolRoot(itemId: ServerSet.rawId(r.itemId), libraryId: ServerSet.rawId(r.libraryId), label: r.label)
        ])
    ];
    // YouTube's catalog is its own saved copy.
    final finish = server.kind == ServerKind.youtube
        ? null
        : IndexFinish(partPath: storage.pathOf(_partFile(key)), key: server.isMain ? null : key);
    final index = await fetchLibraryIndex(server.client!,
        pools: pools,
        channelRoots: {for (final r in _channelRoots()) if (mine(r)) ServerSet.rawId(r)},
        providerIds: true,
        onStatus: onStatus,
        onLibraries: (libraries) => _labelLibraryRoots(libraries, key: key),
        finish: finish);
    if (server.state != ServerState.ok) {
      server.state = ServerState.ok;
      PlaybackDiagnostics.note('SERVER', '${server.key} ok');
      _syncServerPings();
    }
    if (finish == null || finish.written) return;
    if (finish.writeError case final error?) throw PartWriteFailed(error);
    // A client that builds its index some other way: saved here, streamed.
    final part = server.isMain ? index : index.withServerKey((id) => ServerSet.globalId(key, id));
    try {
      await storage.writeStream(_partFile(key), part.writeJson, data: part);
    } on Object catch (e) {
      throw PartWriteFailed('${e.runtimeType}: $e');
    }
  }

  /// Names whole-library pool folders after their library (upgrades from
  /// before pools don't know the names, and libraries can be renamed).
  /// [key]: the server the libraries are on (multi-server).
  void _labelLibraryRoots(List<ServerLibrary> libraries, {String key = ServerSet.mainKey}) {
    final names = {for (final l in libraries) ServerSet.globalId(key, l.id): l.name};
    var changed = false;
    for (final pool in settings.commercialPools) {
      final roots = [...pool.roots];
      for (final (i, r) in roots.indexed) {
        final name = names[r.itemId];
        if (r.isWholeLibrary && name != null && name != r.label) {
          roots[i] = r.withLabel(name);
          changed = true;
        }
      }
      pool.roots = roots;
    }
    if (changed) unawaited(_saveSettings());
  }

  /// The roots of every channel's and block's source.
  Set<String> _channelRoots() => {
        for (final c in _channels)
          if (!c.isLive) for (final r in c.source.roots) r.itemId,
        for (final b in _blocks)
          for (final r in b.source.roots) r.itemId,
      };

  Set<String> _unresolvedRoots([Iterable<PoolRoot>? roots]) => {
        for (final r in roots?.map((r) => r.itemId) ?? _channelRoots())
          // A root that was missing may be back, or filled since.
          if (!library.roots.contains(r) || library.missingRoots.contains(r)) r,
      };

  /// Whether [root] was looked for on the server and isn't there (or holds
  /// nothing to play): the source editors mark it "Not found on the server".
  bool rootMissing(PoolRoot root) =>
      library.missingRoots.contains(root.itemId) ||
      // A server no longer in the profile: never asked, and not there.
      servers.byKey(ServerSet.keyOf(root.itemId)) == null;

  /// Fetches [roots] (every source root the library hasn't resolved, when
  /// null) on their own, without a full scan, and merges what's under them
  /// into the library and the channels using them (custom-channels D3).
  /// When they hold episodes or movies the library doesn't have yet, the
  /// library is scanned once first, so those play too.
  Future<void> resolveRoots([Iterable<PoolRoot>? roots]) async {
    final wanted = _unresolvedRoots(roots);
    if (client == null || wanted.isEmpty) return;
    // Each server's roots through its own client (multi-server D3).
    final byKey = <String, Set<String>>{};
    for (final r in wanted) {
      byKey.putIfAbsent(ServerSet.keyOf(r), () => {}).add(ServerSet.rawId(r));
    }
    final found = <String, Set<String>>{};
    final missing = <String>{};
    for (final MapEntry(:key, value: raw) in byKey.entries) {
      final server = servers.byKey(key);
      final c = server?.client;
      String global(String id) => ServerSet.globalId(key, id);
      if (server == null) {
        // The server was removed: its roots hold nothing now.
        for (final r in raw) {
          found[global(r)] = {};
          missing.add(global(r));
        }
        continue;
      }
      if (c == null || !server.usable) continue;
      try {
        final result = await fetchRoots(c, raw);
        result.found.forEach((root, ids) => found[global(root)] = {for (final id in ids) global(id)});
        missing.addAll(result.missing.map(global));
      } on ServerException catch (e) {
        debugPrint('Could not fetch channel sources from ${server.name}: ${e.message}');
      }
    }
    if (_closed || found.isEmpty) return;
    // Programs added to the server since the last scan aren't in the index,
    // and would be left out of the playlist: one scan brings them in first
    // (jellyfin-folder-browse D5). Pool clips count as known.
    if (found.values.any((ids) => ids.any((id) => library[library.primaryIdOf(id)] == null))) {
      await refreshLibrary(background: true);
      if (_closed) return;
    }
    final result = (found: found, missing: missing);
    final previous = library;
    final plansBefore = _plans();
    library = library.withRoots(result.found, missing: result.missing);
    await _mergeLibraryIntoChannels(previous, plansBefore);
    await storage.writeStream(_libraryFile, library.writeJson, data: library);
    await _saveChannels();
    await _saveBlocks();
    await _saveSettings();
  }

  /// Fits the lineup to the library after a scan, a settings change or
  /// the one-time rebuild: saved show keys follow merged shows, the
  /// allocator gives every title one home (lineup-rewrite D2), keeping the
  /// current homes (D4) unless [fresh], and playlists follow their sources
  /// with what's on the air kept in place. Returns the channels retired.
  Future<List<Channel>> _mergeLibraryIntoChannels(LibraryIndex previous, Map<String, BreakPlan> plansBefore,
          {bool fresh = false}) =>
      // In the trail and the session record (show-remap-exit-diagnosis D3).
      ErrorReports.work(WorkKind.channelRebuild, () => _mergeLibrary(previous, plansBefore, fresh: fresh), counts: {
        'episodes': library.episodes.length,
        'movies': library.movies.length,
        'channels': _channels.length,
      });

  Future<List<Channel>> _mergeLibrary(LibraryIndex previous, Map<String, BreakPlan> plansBefore, {required bool fresh}) async {
    final now = DateTime.now();
    // Saved show keys follow the shows the scan merged; a show's second
    // channel merges into its first (lineup-dedup D3, D6).
    final renamed = _remapShowKeys(previous);
    final existingIds = {for (final c in _channels) c.id};
    // Nothing moves when the scan found nothing at all.
    final allocation = library.isEmpty ? null : await _allocate(fresh: fresh);
    final made = {for (final a in allocation?.channels ?? const <AllocatedChannel>[]) a.id: a};
    final retired = <Channel>[];
    final today = DateTime(now.year, now.month, now.day);
    // Generated channels take their new members (D4); what each channel's
    // source plays now, and the channels the allocator didn't make, retire.
    final playlists = <Channel, List<String>>{};
    for (final ch in _channels) {
      if (ch.isLive) continue;
      // Block-only channels, and shared copies whose programs come from
      // their recipe (re-matched after the scan, channel-sharing D7).
      if (ch.blockOnly || _fromRecipe(ch)) {
        _schedules.remove(ch.id);
        continue;
      }
      if (ch.youtube case final ref?) {
        _mergeYouTube(ch, ref, previous, plansBefore, now);
        continue;
      }
      if (allocation != null && _generatedLineup(ch)) {
        if (made[ch.id] case final a?) ch.source = ChannelGenerator.sourceFor(a);
      }
      final playlist = buildPlaylist(library, ch.source, ch.order, seed: ch.seed);
      if (allocation != null && _retires(ch, playlist, made)) {
        retired.add(ch);
      } else {
        playlists[ch] = playlist;
      }
    }
    // What the generator no longer makes goes, its schedule and premiere
    // home with it (D5).
    for (final ch in retired) {
      _channels.remove(ch);
      PlaybackDiagnostics.note('LINEUP', 'retired ${ch.number} ${ch.name} (${ch.id})');
    }
    // Channels the library fills now, after the highest generated one.
    final added = <Channel>[];
    for (final a in allocation?.channels ?? const <AllocatedChannel>[]) {
      if (existingIds.contains(a.id) || channelById(a.id) != null) continue;
      final c = ChannelGenerator.channelFor(library, a, number: ChannelNumbers.nextGenerated(_channels), anchor: today);
      if (c.playlist.isEmpty) continue;
      _channels.add(c);
      added.add(c);
      PlaybackDiagnostics.note('LINEUP', 'added ${c.number} ${c.name} (${c.id})');
    }
    // The genre channels' dayparts follow their titles (cable-dayparts D6),
    // their Evening blocks holding the movies placed in them; decided first,
    // since a Daytime lineup's shows leave the regular loop.
    _applyDayparts(ChannelGenerator.dayparts(library, _channels,
        anchor: today, planOf: configuredPlanFor, evenings: allocation?.evenings ?? _evenings()));
    for (final c in added) {
      c.playlist = _withoutDaytime(c, c.playlist);
    }
    for (final MapEntry(key: ch, value: playlist) in playlists.entries) {
      final wanted = _withoutDaytime(ch, playlist);
      // What's new airs from the next program on.
      final onAir = ChannelSchedule.build(
              ch, previous, const [], _breakContext(plansBefore[ch.id] ?? planFor(ch), ch.effectiveSlotRule))
          ?.programAt(now)
          .item
          ?.id;
      // A channel follows its source: what left it (a collection's removed
      // episode, a show moved to another channel) goes too, on any channel
      // but the user's music channels, which keep their fixed sample.
      var merged = _mergedPlaylist(ch.playlist, wanted,
          onlyFresh: !ch.isMusic || ch.source.exact,
          previous: previous,
          after: onAir == null ? null : _currentId(onAir, previous));
      if (ch.isMusic && merged.length > maxMusicPlaylist) {
        // Keep the channel's fixed sample, in the order it airs.
        final sample = wanted.toSet();
        merged = [for (final id in merged) if (sample.contains(id)) id];
      }
      _rebase(ch, merged, now, previous: previous, planBefore: plansBefore[ch.id]);
    }
    for (final b in _blocks) {
      b.playlist = _mergedPlaylist(b.playlist, blockPlaylist(b),
          onlyFresh: !b.hasLineup && (b.source.roots.isNotEmpty || b.source.ratingFloor != null), previous: previous);
    }
    _schedules.clear();
    // A retired channel hands its favorite, groups, edits and blocks to the
    // channel that took most of its titles (D4).
    for (final ch in retired) {
      if (_takerOf(ch) case final taker?) _retireInto(ch, taker, nameEdited: false);
    }
    ChannelGenerator.nameApart(library, [for (final c in _channels) if (c.auto && !c.isLive) c],
        keep: existingIds.difference(renamed));
    _setChannels(_channels);
    return retired;
  }

  /// [playlist] for [ch]'s regular loop: without its Daytime lineup's shows
  /// (see [ChannelGenerator.withoutDaytime]).
  List<String> _withoutDaytime(Channel ch, List<String> playlist) => ChannelGenerator.withoutDaytime(
      library, playlist, _blocks.where((b) => b.id == ChannelGenerator.daypartId(ch.id, Daypart.daytime)).firstOrNull);

  /// The generated channel that took most of retired [ch]'s titles, in its
  /// regular loop or its blocks: a home channel before All Shows or Movie
  /// Channel; null when none did.
  Channel? _takerOf(Channel ch) {
    // Its loop and its members: a Daytime lineup's shows aren't in its loop.
    final mine = {
      ...ch.playlist,
      if (ch.source.exact) ...[
        for (final k in ch.source.seriesKeys) ...?library.episodesBySeries[k]?.map((e) => e.id),
        ...ch.source.items,
      ],
    };
    Channel? best;
    var most = 0;
    bool catchAll(Channel c) => c.id == 'auto:all-shows' || c.id == 'auto:movies';
    for (final c in [..._channels.where((c) => !catchAll(c)), ..._channels.where(catchAll)]) {
      if (!c.auto || c.isLive) continue;
      final airs = {
        ...c.playlist,
        for (final b in _blocks)
          if (b.channelId == c.id) ...b.playlist,
      };
      final shared = mine.where(airs.contains).length;
      if (shared > most) (best, most) = (c, shared);
    }
    return best;
  }

  /// Whether a refresh retires generated [ch]: the allocator didn't make
  /// it ([made] has no entry for it), or it plays nothing ([fresh] is
  /// empty). Hidden channels too; a channel carrying the user's blocks
  /// stays.
  bool _retires(Channel ch, List<String> fresh, Map<String, AllocatedChannel> made) {
    if (!_generatedLineup(ch) || _carriesUserBlocks(ch)) return false;
    return !made.containsKey(ch.id) || fresh.isEmpty;
  }

  /// Whether [ch] is a generated channel of the lineup, whose titles the
  /// allocator places: not live, block-only, YouTube or a shared copy.
  bool _generatedLineup(Channel ch) =>
      ch.auto && !ch.isLive && !ch.blockOnly && ch.youtube == null && !ch.isSharedCopy && ch.id.startsWith('auto:');

  /// Whether the user's own blocks air on [ch].
  bool _carriesUserBlocks(Channel ch) => _blocks.any((b) => b.channelId == ch.id && b.generated == null);

  /// Each generated Evening block's movies, by channel id, as saved.
  Map<String, List<String>> _evenings() => {
        for (final b in _blocks)
          if (b.generated == Daypart.evening && b.source.exact) b.channelId: b.source.items,
      };

  /// Where the allocator places every title now (lineup-rewrite D2):
  /// keeping the current homes, read from the generated channels' and
  /// Evening blocks' members (D4), unless [fresh]. Movies the user's
  /// edited Evening blocks play stay there (D5). Updates [lineupCapacity].
  Future<LineupAllocation> _allocate({bool fresh = false}) async {
    const none = <String>[];
    final current = <String, LineupMembers>{
      if (!fresh) ...{
        for (final c in _channels)
          if (_generatedLineup(c))
            c.id: c.source.exact ? (shows: c.source.seriesKeys, items: c.source.items) : (shows: none, items: none),
        for (final b in _blocks)
          if (b.generated == Daypart.evening) b.id: (shows: none, items: b.source.exact ? b.source.items : none),
      },
    };
    final allocation = await LineupAllocator(library,
            limit: settings.generatedChannelLimit,
            music: settings.musicChannels,
            current: current,
            frozen: _frozenMovies(),
            pinned: {for (final c in _channels) if (!fresh && _generatedLineup(c) && _carriesUserBlocks(c)) c.id},
            noEvening: _noEvenings())
        .allocateInBackground();
    lineupCapacity = allocation.capacity;
    return allocation;
  }

  /// Genre channels whose generated Evening block can't be made
  /// (cable-dayparts): the user deleted it, or a block of theirs holds its
  /// id or its hours. Movies aren't placed in it.
  Set<String> _noEvenings() {
    final evening = ChannelGenerator.daypartId('', Daypart.evening);
    final user = [for (final b in _blocks) if (b.generated == null) b];
    return {
      for (final id in settings.removedLineupBlocks)
        if (id.startsWith(evening)) id.substring(evening.length),
      for (final b in user)
        if (b.id.startsWith(evening)) b.id.substring(evening.length),
      for (final c in _channels)
        if (ChannelGenerator.isGenreChannel(c) && user.any((b) => b.channelId == c.id))
          if (user.any((b) => b.channelId == c.id && blocksOverlap(b, _eveningWindow(c.id)))) c.id,
    };
  }

  /// The hours [channelId]'s generated Evening block would air.
  static ProgramBlock _eveningWindow(String channelId) => ProgramBlock(
      id: ChannelGenerator.daypartId(channelId, Daypart.evening),
      title: '',
      channelId: channelId,
      days: const {1, 2, 3, 4, 5, 6, 7},
      startMinute: ChannelGenerator.eveningStart,
      endMinute: ChannelGenerator.eveningEnd,
      source: const ChannelSource(),
      order: PlaybackOrder.random,
      playlist: const [],
      anchor: DateTime(2026));

  /// The movies of the user's edited Evening blocks that are on (D5).
  Set<String> _frozenMovies() => {
        for (final b in _blocks)
          if (b.generated == null && b.enabled && b.id.startsWith(ChannelGenerator.daypartId('', Daypart.evening)))
            ...b.playlist,
      };

  /// How many generated channels the library fills with no limit, at most
  /// 150 (lineup-rewrite D2), as the last lineup change found; 0 until one.
  int lineupCapacity = 0;

  static const _showPrefix = 'auto:show:';

  /// Channels retired into another, by id: where the remote's last channel
  /// goes now (lineup-dedup D6).
  final _movedChannels = <String, String>{};

  /// The id channel [id] has now: its own, or the channel it was merged
  /// into.
  String currentChannelId(String id) {
    var current = id;
    for (var i = 0; i < 8 && _movedChannels.containsKey(current); i++) {
      current = _movedChannels[current]!;
    }
    return current;
  }

  /// Rewrites saved show keys for [library] (lineup-dedup D3): sources,
  /// block lineups and show channels' ids. A show channel whose id another
  /// channel already has retires into it (D6). Show channels with the name
  /// the generator gave them take their show's name now; returns their ids.
  Set<String> _remapShowKeys(LibraryIndex previous) {
    bool isShow(Channel c) => c.auto && !c.isLive && c.id.startsWith(_showPrefix);
    // Each show channel's show name before the scan; a channel named that,
    // or the generator's "Name (kind)" for it, has the generator's name.
    final showName = {
      for (final c in _channels)
        if (isShow(c)) c.id: previous.seriesByKey[c.source.seriesKeys.firstOrNull]?.name,
    };
    bool generated(Channel c) => switch (showName[c.id]) {
          final name? => c.name == name || c.name.startsWith('$name ('),
          null => false,
        };
    final generatedName = {for (final c in _channels) if (isShow(c)) c.id: generated(c)};
    final renames = ShowKeyRemap(library, previous: previous).apply(_channels, _blocks);
    for (final MapEntry(key: from, value: to) in renames.entries) {
      final a = channelById(from);
      if (a == null) continue;
      final b = channelById(to);
      final aGenerated = generatedName.remove(from) ?? true;
      if (b == null) {
        _channels[_channels.indexOf(a)] = a.withId(to);
        _channelMoved(from, to);
        generatedName[to] = aGenerated;
        showName[to] = showName.remove(from);
        continue;
      }
      final bGenerated = generatedName[to] ?? true;
      _retireInto(a, b, nameEdited: !aGenerated && bGenerated);
      generatedName[to] = aGenerated && bGenerated;
    }
    final renamed = <String>{};
    for (final c in _channels.where(isShow)) {
      final show = library.seriesByKey[c.source.seriesKeys.firstOrNull];
      // "Name (kind)" stays: the generator named it apart from another.
      if (show == null || !(generatedName[c.id] ?? false) || c.name != showName[c.id] || c.name == show.name) continue;
      c.name = show.name;
      renamed.add(c.id);
    }
    return renamed;
  }

  /// Retires show channel [a] into [b], the other channel of its show
  /// (lineup-dedup D6): [b] takes [a]'s favorite and groups, stays hidden
  /// only if both were, takes [a]'s name ([nameEdited]), icon, logo, retro
  /// look and break plan where the user changed [a]'s and not [b]'s, and
  /// the lower number. Its playlist and schedule are [b]'s, rebased by the
  /// refresh.
  void _retireInto(Channel a, Channel b, {required bool nameEdited}) {
    bool iconEdited(Channel c) =>
        c.icon.kind != ChannelIconKind.jellyfin &&
        !(c.icon.kind == ChannelIconKind.builtin && c.icon.value == 'live_tv');
    b.favorite = a.favorite || b.favorite;
    b.hidden = a.hidden && b.hidden;
    if (nameEdited) b.name = a.name;
    if (iconEdited(a) && !iconEdited(b)) b.icon = a.icon;
    b.logoMode ??= a.logoMode;
    if (b.retro.followsMain) b.retro = a.retro;
    b.commercialPlan ??= a.commercialPlan;
    b.number = min(a.number, b.number);
    _channels.remove(a);
    _schedules.remove(a.id);
    _channelMoved(a.id, b.id);
    PlaybackDiagnostics.note('LINEUP', 'merged ${a.name} (${a.id}) into ${b.number} ${b.name} (${b.id})');
  }

  /// Points what refers to channel [from] at [to]: groups, the last
  /// channel, blocks and the remote's last channel.
  void _channelMoved(String from, String to) {
    for (final g in settings.groups) {
      final ids = g.channelIds;
      if (!ids.contains(from)) continue;
      g.channelIds = ids.contains(to) ? [for (final id in ids) if (id != from) id] : [for (final id in ids) id == from ? to : id];
    }
    if (settings.lastChannelId == from) settings.lastChannelId = to;
    for (final b in _blocks) {
      if (b.channelId == from) b.channelId = to;
    }
    _movedChannels[from] = to;
  }

  /// [ref]'s videos in the library, newest first (youtube-subscriptions D7).
  List<String> youTubePlaylist(YouTubeRef ref) {
    final series = ref.seriesKey;
    // Refused by the player since the last refresh: never back on the air.
    final refused = youtube.serverOf(ref.serverKey)?.catalog.refused ?? const <String>{};
    final videos = [
      for (final e in library.youtubeVideos)
        if (e.seriesKey == series && ServerSet.keyOf(e.id) == ref.serverKey && !refused.contains(ServerSet.rawId(e.id))) e
    ]..sort((a, b) => (b.added ?? DateTime(0)).compareTo(a.added ?? DateTime(0)));
    return [for (final e in videos) e.id];
  }

  /// A YouTube channel after a refresh (D7): videos gone from its catalog
  /// leave, and the new ones air as one newest-first run right after the
  /// program on air, which keeps its place.
  void _mergeYouTube(Channel ch, YouTubeRef ref, LibraryIndex previous, Map<String, BreakPlan> plansBefore, DateTime now) {
    final fresh = youTubePlaylist(ref);
    final onAir = ChannelSchedule.build(ch, previous, const [], _breakContext(BreakPlan.off))?.programAt(now).item?.id;
    _rebase(ch, mergeYouTubePlaylist(ch.playlist, fresh, onAir: onAir), now, previous: previous, planBefore: BreakPlan.off);
  }

  /// [playlist] with what's not in [fresh] gone and [fresh]'s new videos
  /// (newest first) right after [onAir], or first when nothing is on air.
  @visibleForTesting
  static List<String> mergeYouTubePlaylist(List<String> playlist, List<String> fresh, {String? onAir}) {
    final wanted = fresh.toSet();
    final known = playlist.toSet();
    final kept = [for (final id in playlist) if (wanted.contains(id)) id];
    final added = [for (final id in fresh) if (!known.contains(id)) id];
    final at = onAir == null ? -1 : kept.indexOf(onAir);
    return [...kept.sublist(0, at + 1), ...added, ...kept.sublist(at + 1)];
  }

  /// [itemId] won't play on YouTube channel [ch] (youtube-playback): it
  /// leaves the playlist now, and the next video starts now from its
  /// beginning. [refused] (removed, private, not embeddable): its catalog
  /// leaves it out from the next refresh.
  Future<void> skipYouTubeVideo(Channel ch, String itemId, {required bool refused, DateTime? now}) async {
    final i = ch.playlist.indexOf(itemId);
    if (i < 0) return;
    ch.playlist = [...ch.playlist.sublist(i + 1), ...ch.playlist.sublist(0, i)];
    ch.anchor = now ?? DateTime.now();
    _schedules.remove(ch.id);
    _setChannels(_channels);
    await _saveChannels();
    if (refused && ch.youtube != null) await youtube.serverOf(ch.youtube!.serverKey)?.refuse(itemId);
    PlaybackDiagnostics.note('YOUTUBE', 'skipped $itemId on ${ch.number}${refused ? ' (refused)' : ''}');
  }

  /// Keeps [playlist]'s order, dropping items gone from the library (with
  /// [onlyFresh], also those no longer in [fresh]) and adding the new ones
  /// from [fresh]: spread out from just [after] (the program on air), so
  /// they start airing now, or at the end without it.
  List<String> _mergedPlaylist(List<String> playlist, List<String> fresh,
      {bool onlyFresh = false, LibraryIndex? previous, String? after}) {
    // An item whose copy is now another's alternate (multi-server: a mirror
    // removed, or a server added) keeps its place under the entry's id.
    final listed = playlist.toSet(), moved = <String>{};
    final current = [
      for (final id in playlist)
        if (_currentId(id, previous) case final p when p == id || (!listed.contains(p) && moved.add(p))) p,
    ];
    final known = current.toSet();
    final wanted = onlyFresh ? fresh.toSet() : null;
    final kept = [
      for (final id in current)
        if (library[id] != null && (wanted?.contains(id) ?? true)) id,
    ];
    final added = [
      for (final id in fresh)
        if (!known.contains(id)) id,
    ];
    final at = after == null ? -1 : kept.indexOf(after);
    if (added.isEmpty || at < 0) return [...kept, ...added];
    return spliceNew(kept, added, at + 1);
  }

  /// The id the library holds [id]'s title under now (multi-server): its own,
  /// or the entry holding one of its copies (from [previous], the index it
  /// was in) when a server joined or left.
  String _currentId(String id, LibraryIndex? previous) {
    if (library[id] != null) return id;
    final primary = library.primaryIdOf(id);
    if (library[primary] != null) return primary;
    for (final c in previous?[id]?.copies ?? const <MediaCopy>[]) {
      final other = library.primaryIdOf(c.id);
      if (library[other] != null) return other;
    }
    return id;
  }

  /// Replaces [ch]'s playlist while keeping the current program on air at
  /// the same position, so editing a channel never makes it "jump".
  ///
  /// [previous] is the library [ch]'s current schedule was built against,
  /// when the library itself is being replaced; [planBefore] and
  /// [ruleBefore] are the plan and slot rule it aired with, when that is
  /// what's changing.
  ///
  /// The program on air keeps its position in the show (or, during a
  /// break, its slot keeps its start). Then the anchor moves to the slot
  /// length's or the plan's clock boundary, if there is one, so later slots
  /// line up on the clock; that moves the slot by at most half a boundary.
  ///
  /// Returns whether the program on air is still on the air.
  bool _rebase(Channel ch, List<String> playlist, DateTime now,
      {LibraryIndex? previous, BreakPlan? planBefore, ({SlotRule? rule})? ruleBefore}) {
    final oldSchedule = ChannelSchedule.build(ch, previous ?? library, const [],
        _breakContext(planBefore ?? planFor(ch), ruleBefore == null ? ch.effectiveSlotRule : ruleBefore.rule));
    ch.playlist = playlist;
    _schedules.remove(ch.id);
    if (oldSchedule == null) return false;
    final slot = oldSchedule.programAt(now);
    final item = slot.item;
    if (item == null) return false;
    final playing = oldSchedule.playbackAt(now);
    // In a show part: keep the position in the show. In a break: keep the
    // slot's start.
    final position = playing.isBreak ? null : playing.positionAt(now);

    final plan = planFor(ch);
    final rule = ch.effectiveSlotRule;
    final fresh = ChannelSchedule.build(ch, library, const [], _breakContext(plan, rule));
    final loop = fresh?.loop;
    final index = loop?.indexOf(item.id) ?? loop?.indexOf(_currentId(item.id, previous));
    if (fresh == null || loop == null || index == null) return false;
    var layoutStart = slot.layoutStart;
    if (position != null) {
      // The layout's break points depend on its start, which is what's
      // being worked out: settle it in a few rounds.
      layoutStart = now.subtract(position);
      for (var round = 0; round < 3; round++) {
        final next = now.subtract(fresh.slotOffsetOf(item, position, layoutStart));
        if (next == layoutStart) break;
        layoutStart = next;
      }
    }
    final offset = loop.offsetOf(index);
    var anchor = layoutStart.subtract(offset);
    ch.slotCarry = null;
    final carried = rule == null ? null : _carryOver(fresh, ch, item, index, layoutStart, now, rule);
    if (carried != null) {
      ch.slotCarry = carried;
      // The loop goes on from the next program, on the clock.
      final after = (index + 1) % ch.playlist.where((id) => library[id] != null).length;
      ch.anchor = carried.end.subtract(loop.offsetOf(after));
      if (after == 0) ch.anchor = carried.end;
      _schedules.remove(ch.id);
      return true;
    }
    final grid = rule?.length ?? plan.alignment;
    if (grid != null) {
      // The nearest boundary, unless that would take the program off the
      // air; then the other one.
      final slot = fresh.slotPlanFor(item, ruled: true).slotLength;
      bool keepsOnAir(DateTime a) {
        final into = now.difference(a.add(offset));
        return !into.isNegative && into < slot;
      }

      final (nearest, other) = _boundaries(anchor, grid);
      anchor = keepsOnAir(nearest) || !keepsOnAir(other) ? nearest : other;
    }
    ch.anchor = anchor;
    return true;
  }

  /// When [item]'s slot from [layoutStart] isn't on [rule]'s clock: its own
  /// slot, so it keeps its position, up to a boundary. That's the first one
  /// its program and breaks fit before; Truncate cuts at the first after
  /// [now].
  static SlotCarry? _carryOver(ChannelSchedule schedule, Channel ch, MediaEntry item, int index, DateTime layoutStart,
      DateTime now, SlotRule rule) {
    final (a, b) = _boundaries(layoutStart, rule.length);
    if (layoutStart == a || layoutStart == b) return null;
    DateTime nextAfter(DateTime t) {
      final (x, y) = _boundaries(t, rule.length);
      final later = x.isAfter(y) ? x : y;
      return x.isAfter(t) && x.isBefore(later) ? x : later;
    }

    final plain = schedule.slotPlanFor(item);
    final filled = layoutStart.add(plain.slotLength - plain.tail);
    var end = filled;
    final (x, y) = _boundaries(filled, rule.length);
    if (filled != x && filled != y) end = nextAfter(filled);
    if (rule.tail == TailMode.truncate) {
      final cut = nextAfter(now);
      if (cut.isBefore(end)) end = cut;
    }
    return SlotCarry(itemId: item.id, start: layoutStart, end: end);
  }

  /// The multiples of [grid] (15, 30, 60, 90 or 120 minutes from local
  /// midnight) on either side of [t], nearest first.
  static (DateTime, DateTime) _boundaries(DateTime t, Duration grid) {
    final minutes = grid.inMinutes;
    final minute = (t.hour * 60 + t.minute) ~/ minutes * minutes;
    final floor = DateTime(t.year, t.month, t.day, minute ~/ 60, minute % 60);
    final ceil = floor.add(grid);
    return t.difference(floor) <= ceil.difference(t) ? (floor, ceil) : (ceil, floor);
  }

  // ---- Channel editing ----------------------------------------------------

  Future<void> updateChannel(Channel ch,
      {String? name,
      ChannelIcon? icon,
      bool? hidden,
      bool? favorite,
      int? number,
      PlaybackOrder? order}) async {
    if (name != null && name.trim().isNotEmpty) ch.name = name.trim();
    if (icon != null) ch.icon = icon;
    if (hidden != null) ch.hidden = hidden;
    if (favorite != null) ch.favorite = favorite;
    if (number != null) _renumber(ch, number);
    if (order != null && order != ch.order && !ch.blockOnly) {
      ch.order = order;
      _rebase(ch, _replaylist(ch), DateTime.now());
      _contentEdited(ch);
    }
    _setChannels(_channels);
    await _saveChannels();
  }

  // ---- Custom channels (custom-channels) -------------------------------------

  /// The name a new custom channel gets when none is given.
  static String get customChannelName => tr.myChannel;

  /// A channel of [source] (collections, folders, shows, seasons, genres
  /// and movies) in [order], with the next free number, on the air at once.
  /// Throws [StateError] when nothing is picked or nothing matches.
  Future<Channel> createCustomChannel(String name, ChannelSource source,
      {PlaybackOrder order = PlaybackOrder.random}) async {
    if (source.isMusic || !source.hasPicks) throw StateError(tr.chooseSomethingFor);
    await resolveRoots(source.roots);
    final now = DateTime.now();
    final id = 'user:${now.microsecondsSinceEpoch.toRadixString(36)}';
    final playlist = buildPlaylist(library, source, order, seed: stableHash(id));
    if (playlist.isEmpty) throw StateError(tr.nothingInThe);
    final ch = Channel(
      id: id,
      number: ChannelNumbers.nextGenerated(_channels),
      name: name.trim().isEmpty ? customChannelName : name.trim(),
      icon: const ChannelIcon.builtin('live_tv'),
      source: source,
      order: order,
      playlist: playlist,
      // Like a generated lineup, it "started" at midnight: tuning in joins
      // a program under way.
      anchor: DateTime(now.year, now.month, now.day),
      auto: false,
    );
    _setChannels([..._channels, ch]);
    await _saveChannels();
    return ch;
  }

  /// The most YouTube channels a profile can have on servers that use
  /// Nightingale TV's Google client, counted across all of them
  /// (youtube-shared-client D6). Its daily allowance is shared by every
  /// user; a server with the user's own client has no limit.
  static const youTubeSharedLimit = 5;

  /// Whether YouTube server [key] signs in with the user's own Google client
  /// (also when it waits for a sign-in that will ask for it). In server
  /// mode every one does (docker-youtube).
  bool youTubeOwnClient(String key) {
    if (GoogleClient.ownOnly) return true;
    final server = servers.byKey(key);
    return server?.session?.clientId != null || server?.hint?['ownClient'] == true;
  }

  /// The profile's channels on servers that use Nightingale TV's client,
  /// leaving out server [except]'s.
  int youTubeSharedCount({String? except}) => _channels
      .where((c) => c.isYouTube && c.youtube!.serverKey != except && !youTubeOwnClient(c.youtube!.serverKey))
      .length;

  /// Whether YouTube server [key] can move to Nightingale TV's client: its
  /// channels and the other shared ones stay within [youTubeSharedLimit].
  bool youTubeFitsSharedClient(String key) =>
      youTubeSharedCount(except: key) + _channels.where((c) => c.youtube?.serverKey == key).length <= youTubeSharedLimit;

  /// Makes server [key]'s picks [picks] (the picker's Done): a channel for
  /// each new pick, numbered as a new custom channel, named and badged as
  /// its YouTube channel; the channels of picks left out go. On Nightingale
  /// TV's client, throws [StateError] when a new pick would take the
  /// profile above [youTubeSharedLimit]; a profile already above it from
  /// before keeps its channels. Its videos come with the scan that follows.
  Future<void> setYouTubePicks(String key, List<YouTubeSubscription> picks, {bool refresh = true}) async {
    final wanted = {for (final p in picks) p.channelId};
    final have = {for (final c in _channels) if (c.youtube?.serverKey == key) c.youtube!.channelId};
    if (!youTubeOwnClient(key) &&
        wanted.difference(have).isNotEmpty &&
        youTubeSharedCount(except: key) + wanted.length > youTubeSharedLimit) {
      throw StateError(tr.youTubeSharedLimit(youTubeSharedLimit));
    }
    final gone = have.difference(wanted);
    _channels.removeWhere((c) => c.youtube?.serverKey == key && gone.contains(c.youtube!.channelId));
    final now = DateTime.now();
    for (final p in picks) {
      if (have.contains(p.channelId)) continue;
      final ref = YouTubeRef(serverKey: key, channelId: p.channelId);
      _channels.add(Channel.youTube(
        ref: ref,
        number: ChannelNumbers.nextGenerated(_channels),
        name: p.title,
        icon: p.avatarUrl == null
            ? const ChannelIcon.builtin('tv')
            : ChannelIcon(kind: ChannelIconKind.remote, value: p.avatarUrl!),
        playlist: youTubePlaylist(ref),
        // Like a new custom channel, it "started" at midnight.
        anchor: DateTime(now.year, now.month, now.day),
      ));
    }
    _schedules.clear();
    _setChannels(_channels);
    await _saveChannels();
    PlaybackDiagnostics.note('YOUTUBE', 'picks $key: ${wanted.length} (+${wanted.difference(have).length} -${gone.length})');
    notifyListeners();
    if (refresh) {
      // A scan under way read the picks before these: another follows it,
      // so the new channels get their videos now, not hours later.
      final running = _refreshRun;
      unawaited(running == null
          ? refreshLibrary(background: true)
          : running.then((_) {}, onError: (Object _) {}).then((_) => refreshLibrary(background: true)));
    }
  }

  /// Changes what custom channel [ch] plays. The program on the air stays
  /// on at the same point when it's still in [source]; otherwise the new
  /// playlist starts now.
  Future<void> setChannelSource(Channel ch, ChannelSource source, {DateTime? now}) async {
    if (!ch.isCustom) throw StateError(tr.onlyChannelsYouAdded);
    if (source.isMusic || !source.hasPicks) throw StateError(tr.chooseSomethingFor);
    await resolveRoots(source.roots);
    final playlist = buildPlaylist(library, source, ch.order, seed: ch.seed);
    if (playlist.isEmpty) throw StateError(tr.nothingInThe);
    final at = now ?? DateTime.now();
    ch.source = source;
    if (!_rebase(ch, playlist, at)) ch.anchor = at;
    _contentEdited(ch);
    _setChannels(_channels);
    await _saveChannels();
  }

  /// Whether [ch] can be reshuffled: a shuffled or least watched first
  /// channel that plays programs.
  bool canReshuffle(Channel ch) =>
      ch.playsPrograms && (ch.order == PlaybackOrder.random || ch.order == PlaybackOrder.weighted);

  /// Rebuilds [ch]'s order with a new seed (and, for Least watched first,
  /// today's play counts), keeping the program on the air.
  Future<void> reshuffleChannel(Channel ch, {DateTime? now}) async {
    if (!canReshuffle(ch)) throw StateError(tr.onlyShuffledChannels);
    ch.generation++;
    _rebase(ch, _replaylist(ch), now ?? DateTime.now());
    _contentEdited(ch);
    _setChannels(_channels);
    await _saveChannels();
  }

  /// Sets [ch]'s slot length and tail mode (null: off), keeping the program
  /// on the air in place as a break plan change does.
  Future<void> setSlotRule(Channel ch, SlotRule? rule, {DateTime? now}) async {
    if (!ch.playsPrograms) throw StateError(tr.thisChannelDoesnt);
    if (rule == ch.slotRule) return;
    final before = ch.slotRule;
    ch.slotRule = rule;
    _rebase(ch, ch.playlist, now ?? DateTime.now(), ruleBefore: (rule: before));
    _setChannels(_channels);
    await _saveChannels();
    // An offline image no channel uses any more goes.
    final old = before?.offlineImage;
    if (old != null && !_channels.any((c) => c.slotRule?.offlineImage == old)) await icons.delete(old);
  }

  /// Moves [ch] to [number]; a channel already there swaps into [ch]'s slot.
  void _renumber(Channel ch, int number) {
    if (number < 1 || number == ch.number) return;
    for (final other in _channels) {
      if (other != ch && other.number == number) other.number = ch.number;
    }
    ch.number = number;
  }

  /// Discards all channel edits and regenerates the default lineup.
  /// Channels the user added (custom, block and music channels) are kept
  /// with their settings, moved after the generated ones.
  ///
  /// The undo point is saved first; if it can't be, nothing is reset and
  /// the error is thrown.
  Future<void> resetChannels() async {
    await saveUndoPoint?.call('before-reset');
    _schedules.clear();
    final fresh = _generated();
    for (final c in _channels.where((c) => !c.auto && !c.isLive)) {
      c.number = ChannelNumbers.nextGenerated([...fresh, ..._channels.where((c) => c.isLive)]);
      fresh.add(c);
    }
    _setChannels(fresh);
    await _saveChannels();
    await _saveBlocks();
    settings.lineupVersion = AppSettings.currentLineupVersion;
    await _saveSettings();
  }

  // ---- Channels and Music channels (lineup-rewrite D6) -----------------------

  /// The generated channels of the lineup.
  int get generatedChannelCount => _channels.where(_generatedLineup).length;

  /// The fewest generated channels the Channels setting allows: the
  /// profile's mix channels, one for each side of the library with titles
  /// (All Shows, Movie Channel, and with Music channels on, Music Videos and
  /// Music Radio), which hold everything once every other channel retires.
  int get minChannelLimit => max(
      1,
      [
        library.episodes.isNotEmpty,
        library.movies.isNotEmpty,
        settings.musicChannels && library.musicVideos.isNotEmpty,
        settings.musicChannels && library.songs.isNotEmpty,
      ].where((side) => side).length);

  /// The most the Channels setting allows: what the library fills, and no
  /// fewer than the lineup has now.
  int get maxChannelLimit =>
      max(minChannelLimit, min(LineupAllocator.maxCapacity, max(lineupCapacity, generatedChannelCount)));

  /// The Channels limit in force: the setting, or Automatic's.
  static int _effectiveLimit(int? limit) => min(limit ?? LineupAllocator.automaticLimit, LineupAllocator.maxCapacity);

  /// Sets the Channels setting: null is Automatic, a number is kept between
  /// [minChannelLimit] and [maxChannelLimit]. The lineup is fitted at once,
  /// without a scan: a lower limit retires the smallest channels and keeps
  /// every other home; a higher one places titles as a fresh lineup would,
  /// so the channels a lower limit retired come back (D6).
  Future<void> setChannelLimit(int? limit) async {
    final wanted = limit?.clamp(minChannelLimit, maxChannelLimit);
    if (wanted == settings.generatedChannelLimit) return;
    final raised = _effectiveLimit(wanted) > _effectiveLimit(settings.generatedChannelLimit);
    settings.generatedChannelLimit = wanted;
    await _refitLineup(fresh: raised);
  }

  /// Turns the Music channels setting on or off: off retires the generated
  /// music channels at once, on adds the ones the library fills after the
  /// highest generated channel. Music channels the user built stay.
  Future<void> setMusicChannels(bool on) async {
    if (on == settings.musicChannels) return;
    settings.musicChannels = on;
    await _refitLineup(fresh: false);
  }

  /// Fits the generated lineup to the settings without a scan, through the
  /// refresh's retire, add and rebase path, then saves.
  Future<void> _refitLineup({required bool fresh}) async {
    if (_hasGenerated && !library.isEmpty) {
      await _mergeLibraryIntoChannels(library, _plans(), fresh: fresh);
      await _saveChannels();
      await _saveBlocks();
    } else {
      await _measureCapacity();
    }
    await _saveSettings();
    notifyListeners();
  }

  /// Works out [lineupCapacity] for the settings' screens, off the main
  /// isolate for a big library.
  Future<void> _measureCapacity() async {
    if (library.isEmpty || _closed) return;
    final allocation = await LineupAllocator(library,
            music: settings.musicChannels, frozen: _frozenMovies(), noEvening: _noEvenings())
        .allocateInBackground();
    if (_closed) return;
    lineupCapacity = allocation.capacity;
    notifyListeners();
  }

  /// The rebuild notice was seen on the TV ([web] false) or the web admin
  /// (lineup-rewrite D10): it doesn't show there again on this device.
  Future<void> dismissLineupRewriteNotice({bool web = false}) async {
    if (web ? !settings.lineupRewriteBanner : !settings.lineupRewriteNotice) return;
    if (web) {
      settings.lineupRewriteBanner = false;
    } else {
      settings.lineupRewriteNotice = false;
    }
    notifyListeners();
    await _saveSettings();
  }

  // ---- Channel logo (channel-logo) -------------------------------------------

  /// Sets the main logo setting, for every channel that follows it. The TV
  /// and Live TV export use it at once.
  Future<void> setMainLogoMode(LogoMode mode) async {
    if (mode == settings.logoMode) return;
    settings.logoMode = mode;
    notifyListeners();
    await _saveSettings();
  }

  /// Gives [ch] its own logo setting; null follows the main one again.
  Future<void> setChannelLogoMode(Channel ch, LogoMode? mode) async {
    if (mode == ch.logoMode) return;
    ch.logoMode = mode;
    notifyListeners();
    await _saveChannels();
  }

  /// Sets how far ahead the guide goes (guide-range). Nothing re-tunes.
  Future<void> setGuideRange(int hours) async {
    if (hours == settings.guideRangeHours || !GuideRange.choices.contains(hours)) return;
    settings.guideRangeHours = hours;
    notifyListeners();
    await _saveSettings();
  }

  // ---- Retro look (retro-presentation) -----------------------------------------

  /// Sets the main retro look and Custom style. Every channel on them shows
  /// it at once.
  Future<void> setMainRetro(RetroSettings retro) async {
    settings.retro = retro;
    notifyListeners();
    await _saveSettings();
  }

  /// Gives [ch] its own retro look; what's null follows the main setting.
  Future<void> setChannelRetro(Channel ch, ChannelRetro retro) async {
    if (retro == ch.retro) return;
    ch.retro = retro;
    notifyListeners();
    await _saveChannels();
  }

  // ---- The On Demand export channel (on-demand D9) -----------------------------------

  static const _onDemandQueueFile = 'on_demand_queue.json';
  OnDemandQueue? _onDemandQueue;

  /// The queue as its stream plays it, anchored when the stream started.
  OnDemandSchedule? _onDemandStreaming;

  /// What Play on Live TV queued last, at the position reached.
  OnDemandQueue? get onDemandQueue => _onDemandQueue;

  /// The export lineup's On Demand channel, numbered among [lineup].
  Channel onDemandExportChannel(Iterable<Channel> lineup) =>
      OnDemandQueue.channelFor(lineup, name: tr.onDemandChannelName);

  /// Queues [start] (and what follows it) on the On Demand channel. Only
  /// what this profile's index holds (a kid profile's limit); null
  /// otherwise. A stream on now moves to it at its next segment.
  Future<OnDemandQueue?> queueOnDemand(MediaEntry start) async {
    final entry = library[start.id];
    if (entry == null || (entry.kind != MediaKind.episode && entry.kind != MediaKind.movie)) return null;
    final queue = _onDemandQueue = OnDemandQueue.from(library, entry);
    if (_onDemandStreaming != null) _onDemandStreaming = queue.scheduleAt(library, DateTime.now());
    notifyListeners();
    await storage.writeJson(_onDemandQueueFile, queue.toJson());
    return queue;
  }

  /// Its stream starts: the queue plays from its position at [now] (when
  /// the picture is expected, after the tuning card).
  void startOnDemandExport(DateTime now) => _onDemandStreaming = _onDemandQueue?.scheduleAt(library, now);

  /// Its stream stopped at [now]: the position reached is kept for the next
  /// tune.
  Future<void> stopOnDemandExport(DateTime now) async {
    final playing = _onDemandStreaming;
    _onDemandStreaming = null;
    if (playing == null) return;
    _onDemandQueue = OnDemandQueue.reached(playing, now);
    notifyListeners();
    await storage.writeJson(_onDemandQueueFile, _onDemandQueue?.toJson() ?? const <String, Object?>{});
  }

  /// This profile's on-demand history on this device (on-demand D5).
  OnDemandHistory get onDemandHistory => settings.onDemandHistory;

  // ---- Watch history (lineup-rewrite D7, D8) ---------------------------------

  /// What this profile watched on its devices.
  late final watchHistory = WatchHistory(storage);

  /// Reads the device history, without what Clear watch history removed
  /// (pruned, and saved, when anything was).
  Future<void> _loadWatchHistory() async {
    await watchHistory.load();
    watchHistory.clearedAt = settings.watchHistoryClearedAt;
    if (watchHistory.prune()) await watchHistory.save();
  }

  /// When [item] was last watched: on this profile's devices, or on its
  /// server or share.
  DateTime? lastWatchedOf(MediaEntry item) => lastWatched(watchHistory, item);

  /// [item] played past 90% (on a channel or on demand): an episode or a
  /// movie is recorded as watched now, whatever "Update watch status" is, and
  /// its channels reorder (D9) once the records settle. Songs, music videos,
  /// commercials and bumpers aren't recorded.
  Future<void> recordWatched(MediaEntry item, DateTime at) async {
    if (item.kind != MediaKind.episode && item.kind != MediaKind.movie) return;
    // The entry the library knows, not the copy playing (multi-server).
    final entry = library[library.primaryIdOf(item.id)] ?? item;
    if (!watchHistory.record(entry, at)) return;
    _watchedSinceReorder.add(entry.id);
    _scheduleReorder();
    await watchHistory.save();
  }

  // ---- Reordering for watched programs (lineup-rewrite D9) --------------------

  /// How long after a program is recorded as watched its channels reorder:
  /// records within it give one reorder.
  @visibleForTesting
  static Duration reorderDelay = const Duration(minutes: 5);

  /// The guide holds this far ahead: a reorder changes nothing sooner.
  static const reorderHold = Duration(hours: 6);

  /// Items recorded as watched since the last reorder.
  final _watchedSinceReorder = <String>{};

  /// How many reorders records have started (tests).
  @visibleForTesting
  int debugReorders = 0;
  Timer? _reorderTimer;

  void _scheduleReorder() {
    _reorderTimer ??= Timer(reorderDelay, () {
      _reorderTimer = null;
      unawaited(_reorderWatched());
    });
  }

  /// Reorders the channels whose rotation holds what was recorded since the
  /// last reorder.
  Future<void> _reorderWatched() async {
    if (_closed || _watchedSinceReorder.isEmpty) return;
    debugReorders++;
    final ids = {..._watchedSinceReorder};
    _watchedSinceReorder.clear();
    bool holds(Iterable<String> playlist) => playlist.any(ids.contains);
    await reorderForWatched([
      for (final c in _channels)
        if (holds(c.playlist) || _blocks.any((b) => b.channelId == c.id && holds(b.playlist))) c,
    ]);
  }

  /// Whether watched programs reorder [ch] (D9): not Live TV, YouTube, a
  /// friend's shared channel or a music channel.
  bool _reorders(Channel ch) => !ch.isLive && ch.youtube == null && !ch.isSharedCopy && !ch.isMusic;

  /// Moves recently watched programs to the back of [channels]' rotations
  /// and their blocks' (D9), from the first program boundary at or after
  /// [reorderHold] from [now]: nothing sooner changes. Saves what changed.
  Future<void> reorderForWatched(Iterable<Channel> channels, {DateTime? now}) async {
    final at = now ?? DateTime.now();
    var loops = false, blocks = false;
    for (final ch in channels) {
      if (!_reorders(ch)) continue;
      if (_reorderLoop(ch, at)) loops = true;
      for (final b in _blocks.where((b) => b.channelId == ch.id)) {
        if (_reorderBlock(ch, b, at)) blocks = true;
      }
    }
    if (!loops && !blocks) return;
    _schedules.clear();
    if (loops) {
      _setChannels(_channels);
      await _saveChannels();
    }
    if (blocks) await _saveBlocks();
    notifyListeners();
  }

  /// "Recently" watched, for a rotation [rotation] long: within it, and
  /// never less than 7 days.
  bool Function(MediaEntry e) _recent(DateTime now, Duration rotation) {
    final window = rotation > const Duration(days: 7) ? rotation : const Duration(days: 7);
    return (e) {
      final last = lastWatchedOf(e);
      return last != null && now.difference(last) < window;
    };
  }

  /// [rest] with its recently watched programs moved back: on an
  /// airing-order channel each show keeps its places in [rest], filled with
  /// its other episodes in order and then its recent ones; otherwise every
  /// recent program goes after the others. Recent ones go oldest-watched
  /// first. Null when nothing in [rest] is recent.
  List<MediaEntry>? _watchedLast(List<MediaEntry> rest, bool airingOrder, bool Function(MediaEntry e) recent) {
    if (!rest.any(recent)) return null;
    int byWatched(MediaEntry a, MediaEntry b) => lastWatchedOf(a)!.compareTo(lastWatchedOf(b)!);
    List<MediaEntry> partition(List<MediaEntry> items) =>
        [...items.where((e) => !recent(e)), ...items.where(recent).toList()..sort(byWatched)];
    if (!airingOrder) return partition(rest);
    final places = <String, List<int>>{};
    for (final (i, e) in rest.indexed) {
      places.putIfAbsent(e.seriesKey ?? '', () => []).add(i);
    }
    final out = [...rest];
    for (final at in places.values) {
      final filled = partition([for (final i in at) rest[i]]);
      for (final (k, i) in at.indexed) {
        out[i] = filled[k];
      }
    }
    return out;
  }

  /// Reorders [ch]'s regular loop: the rotation from the program on the air,
  /// up to the first boundary at or after the hold, stays; the rest has its
  /// recently watched programs moved back. Returns whether it changed.
  bool _reorderLoop(Channel ch, DateTime now) {
    final loop = ChannelSchedule.build(ch, library, const [], _breakContext(planFor(ch), ch.effectiveSlotRule))?.loop;
    if (loop == null || loop.length < 2) return false;
    final n = loop.length;
    final onAir = loop.slotAt(now);
    final hold = now.add(reorderHold);
    // A rotation shorter than the hold: nothing after it to move.
    if (hold.difference(onAir.program.start) >= loop.loopLength) return false;
    final atHold = loop.slotAt(hold);
    final boundary = atHold.program.start == hold ? atHold.index : (atHold.index + 1) % n;
    final kept = (boundary - onAir.index) % n;
    if (kept == 0) return false;
    final rotation = [for (var i = 0; i < n; i++) loop.itemAt((onAir.index + i) % n)];
    final rest = _watchedLast(rotation.sublist(kept), ch.order == PlaybackOrder.cyclic, _recent(now, loop.loopLength));
    if (rest == null) return false;
    final playlist = [for (final e in [...rotation.sublist(0, kept), ...rest]) e.id];
    if (_sameJson(playlist, [for (final e in rotation) e.id])) return false;
    return _rebase(ch, playlist, now);
  }

  /// Reorders block [b] the same way, from its first airing that starts at
  /// or after the hold (D9): it starts again from its airing on now (or
  /// next), with what airs before the hold unchanged. A Daytime lineup
  /// keeps its show order: each show's recent episodes go to the end of its
  /// turn. Returns whether it changed.
  bool _reorderBlock(Channel ch, ProgramBlock b, DateTime now) {
    final schedule = ChannelSchedule.build(ch, library, [b], _breakContext(planFor(ch), ch.effectiveSlotRule));
    final block = schedule?.blocks.where((s) => s.block.id == b.id).firstOrNull;
    if (block == null) return false;
    final hold = now.add(reorderHold);
    final airings = block.airingsBetween(now, hold.add(const Duration(days: 8)));
    final first = airings.where((a) => a.end.isAfter(now)).firstOrNull;
    final after = airings.where((a) => !a.start.isBefore(hold)).firstOrNull;
    if (first == null || after == null) return false;
    final from = block.cursorAt(first), to = block.cursorAt(after);
    // What the airings before the hold show, a program the block's end cut
    // off included (it airs in full next time, and stays where it is).
    final shown = {
      for (final a in airings)
        if (!a.start.isBefore(first.start) && a.start.isBefore(after.start))
          for (final p in block.programsIn(a)) ?p.item?.id,
    };
    // The time a rotation takes in this block, for "recent": its items'
    // runtimes added up.
    Duration length(Iterable<MediaEntry> items) => items.fold(Duration.zero, (t, e) => t + e.runtime);
    List<MediaEntry>? reordered(List<MediaEntry> items, int start, int end, bool airingOrder) {
      final n = items.length;
      if (n < 2) return null;
      final rotation = [for (var i = 0; i < n; i++) items[(start + i) % n]];
      var kept = end - start;
      for (final (i, e) in rotation.indexed) {
        if (shown.contains(e.id) && i >= kept) kept = i + 1;
      }
      if (kept >= n) return null;
      final rest = _watchedLast(rotation.sublist(kept), airingOrder, _recent(now, length(items)));
      return rest == null ? null : [...rotation.sublist(0, kept), ...rest];
    }

    final List<String> playlist;
    if (b.hasLineup) {
      final shows = block.showEpisodes;
      var changed = false;
      final next = <MediaEntry>[];
      for (final (i, episodes) in shows.indexed) {
        final r = reordered(episodes, from[i], to[i], true);
        if (r != null) changed = true;
        next.addAll(r ?? [for (var k = 0; k < episodes.length; k++) episodes[(from[i] + k) % episodes.length]]);
      }
      if (!changed) return false;
      playlist = [for (final e in next) e.id];
    } else {
      final r = reordered(block.items, from.single, to.single, false);
      if (r == null) return false;
      playlist = [for (final e in r) e.id];
    }
    b
      ..playlist = playlist
      ..anchor = DateTime(first.start.year, first.start.month, first.start.day);
    return true;
  }

  /// Clear watch history: the history this profile's devices keep is gone,
  /// on every synced device (a synced setting); server and share dates
  /// still count.
  Future<void> clearWatchHistory() async {
    final now = DateTime.now().toUtc();
    settings.watchHistoryClearedAt = now;
    watchHistory.clearedAt = now;
    watchHistory.prune();
    await watchHistory.save();
    await _saveSettings();
    notifyListeners();
  }

  /// Writes the on-demand history (with the rest of the settings).
  Future<void> saveOnDemandHistory() => _saveSettings();

  Future<void> setLastChannel(Channel ch) async {
    if (settings.lastChannelId == ch.id) return;
    settings.lastChannelId = ch.id;
    await _saveSettings();
  }

  // ---- Playback ----------------------------------------------------------

  /// Changes the Playback settings. What's playing plays on; the tuner
  /// uses the new setting from the next segment it opens. The analyzer's
  /// budget follows right away. This session's decisions are cleared.
  /// Volume leveling goes to the tuner at once: mpv levels what's playing;
  /// on Android, where the device profile changes with it, the tuner
  /// re-tunes.
  Future<void> setPlayback(PlaybackSettings playback) async {
    if (playback == settings.playback) return;
    if (!playback.decidesLike(settings.playback)) _decisions.clear();
    settings.playback = playback;
    volumeLeveling.value = playback.volumeLeveling;
    _updateCaptions();
    _pushBudget();
    notifyListeners();
    await _saveSettings();
  }

  /// A quality picked in the player (player-options): saves [preset] as the
  /// Maximum streaming bitrate; an Mbps preset also turns "Transcode only if
  /// needed" on, since the cap only applies with it. Original leaves the
  /// toggle as it is. This session's decisions are kept: they're asked per
  /// cap, so the new cap asks its own. What's playing plays on until the
  /// tuner applies it ([Tuner.applyQuality]).
  Future<void> setQuality(BitratePreset preset) async {
    final playback = settings.playback.copyWith(
        bitrate: preset, transcodeIfNeeded: preset.kbps == null ? null : true);
    if (playback == settings.playback) return;
    settings.playback = playback;
    _pushBudget();
    notifyListeners();
    await _saveSettings();
  }

  // ---- Commercials -------------------------------------------------------

  /// Sets the main break plan, for every channel that follows it, keeping
  /// what's on air in place.
  ///
  /// [now] is the moment to keep in place (tests pass other times).
  Future<void> setGlobalPlan(BreakPlan plan, {DateTime? now}) async {
    if (plan == settings.commercialPlan) return;
    await ErrorReports.work(WorkKind.breakPlanChange, () async {
      final before = _plans();
      settings.commercialPlan = plan;
      _rebaseForPlans(before, now ?? DateTime.now());
      _analyzer?.poke();
      await _saveSettings();
      await _saveChannels();
    }, counts: {'channels': _channels.length});
  }

  /// Gives [ch] its own plan; null follows the main one again.
  Future<void> setChannelPlan(Channel ch, BreakPlan? plan, {DateTime? now}) =>
      ErrorReports.work(WorkKind.breakPlanChange, () async {
        final before = {ch.id: planFor(ch)};
        ch.commercialPlan = plan;
        _rebaseForPlans(before, now ?? DateTime.now());
        _analyzer?.poke();
        await _saveChannels();
      }, counts: {'channels': _channels.length});

  /// Rebases each channel whose plan (as aired) differs from [before].
  void _rebaseForPlans(Map<String, BreakPlan> before, DateTime now) {
    for (final ch in _channels) {
      final was = before[ch.id];
      if (was == null) continue;
      if (was != planFor(ch) && !ch.blockOnly) _rebase(ch, ch.playlist, now, planBefore: was);
      _schedules.remove(ch.id);
    }
    notifyListeners();
  }

  /// Rebuilds the clips from the library and analysis. When that changes
  /// whether a channel's pools have clips, the channel is rebased; and
  /// schedules are rebuilt, so later breaks use the new clips (breaks
  /// already under way keep theirs).
  void _updateCatalog({bool rebase = true}) {
    final before = _plans();
    final version = catalog.version;
    _rebuildCatalog();
    if (catalog.version == version) return;
    if (rebase) {
      _rebaseForPlans(before, DateTime.now());
      // The rebased anchors and the results behind them are saved together,
      // so a restart right now sees the same lineup.
      unawaited(_saveChannels());
      unawaited(_analysis?.flush());
    }
    _schedules.clear();
    notifyListeners();
  }

  Future<void> _openAnalysis(String serverId) async {
    if (_analysis != null) return;
    final cache = await AnalysisCache.acquire(storage.analysisDir, serverId);
    if (_closed || _analysis != null) {
      await AnalysisCache.release(cache);
      return;
    }
    _analysis = cache..addListener(_onAnalysis);
  }

  /// New analysis results: new clips, and break points for later slots.
  void _onAnalysis() {
    final version = catalog.version;
    _updateCatalog();
    if (catalog.version == version) {
      // Only break points changed; slots under way keep theirs.
      _schedules.clear();
      notifyListeners();
    }
  }

  void _startAnalysis() {
    final cache = _store;
    final c = client;
    if (!runAnalysis || !_analysisAllowedNow || _closed || _analyzer != null || cache == null || c == null || phase != AppPhase.ready) {
      return;
    }
    // The analyzer only ever reads the static stream (direct-play spec),
    // each item from its own server (multi-server).
    final proxy = _proxy = LoopbackStreamProxy(
        upstream: (id) => _analysisServer(id).streamUri(id),
        headers: () => client!.authHeaders,
        headersFor: (id) => _analysisServer(id).authHeaders)
      ..budget = analyzerBudgetNow;
    _analyzer = MediaAnalyzer(
      cache: cache,
      scanner: ffmpeg,
      proxy: proxy,
      segments: (id) async => [for (final s in await _analysisServer(id).commercialSegments(id)) Span(s.start, s.end)],
      work: _analysisWork,
      busy: _analysisBusy,
    )..start();
    _analyzer!.state.addListener(_syncAnalysisIdle);
    notifyListeners();
  }

  /// The proxy the analyzer reads through (tests check its upstream).
  @visibleForTesting
  LoopbackStreamProxy? get analyzerProxy => _proxy;

  /// What the analyzer is doing, for playback diagnostics.
  Future<({String job, String budget, int proxyBytes})> analyzerDebugState() async {
    final proxy = _proxy;
    return (
      job: _analyzer == null ? 'not running' : (_analyzer!.progress.value.current ?? 'idle'),
      budget: '${proxy?.budget ?? 'no proxy'}',
      proxyBytes: proxy == null ? 0 : await proxy.bytesServed(),
    );
  }

  Future<void> _stopAnalysis() async {
    final analyzer = _analyzer;
    _analyzer = null;
    _proxy = null;
    analyzer?.state.removeListener(_syncAnalysisIdle);
    await analyzer?.stop();
  }

  ({DateTime at, Set<String> ids})? _soon;

  /// Reels to split, and programs that need break points: every program on
  /// a channel whose plan has mid-rolls, airing in the next 24 hours first.
  /// The server the analyzer reads [id] from: its own. An item of another
  /// server never goes to the main one, which doesn't know its id
  /// (multi-server); while its server is away it waits ([_analysisWork]).
  MediaServer _analysisServer(String id) {
    final own = clientOf(id);
    if (own != null) return own;
    if (ServerSet.keyOf(id) == ServerSet.mainKey) return client!;
    throw StateError('the server of $id is not connected');
  }

  AnalysisWork _analysisWork() {
    final pools = {for (final p in settings.commercialPools) p.id};
    // Only what a connected server holds: the rest waits for its server.
    bool reachable(String id) => ServerSet.keyOf(id) == ServerSet.mainKey || clientOf(id) != null;
    final reels = [
      for (final c in library.commercials)
        if (c.runtime > LibraryIndex.maxClip && c.poolIds.any(pools.contains) && reachable(c.id)) c,
    ];
    final counts = <String, Set<int>>{};
    for (final ch in _channels) {
      final plan = configuredPlanFor(ch);
      if (plan.isOff) continue;
      final ids = [
        ...ch.playlist,
        for (final b in _blocks)
          if (b.channelId == ch.id) ...b.playlist,
      ];
      for (final id in ids) {
        final item = library[id];
        // Music never breaks inside an item: nothing to analyze.
        if (item == null || item.kind == MediaKind.commercial || item.isMusic || !reachable(id)) continue;
        final mids = resolve(plan, item.runtime).midCount;
        if (mids > 0) counts.putIfAbsent(id, () => {}).add(mids);
      }
    }
    final now = DateTime.now();
    var soon = _soon;
    if (soon == null || now.difference(soon.at) > const Duration(minutes: 10)) {
      final ids = <String>{};
      for (final ch in channels) {
        for (final p in scheduleFor(ch)?.programsBetween(now, now.add(const Duration(hours: 24))) ?? const []) {
          if (p.item case final item?) ids.add(item.id);
        }
      }
      _soon = soon = (at: now, ids: ids);
    }
    return AnalysisWork(
      reels: reels,
      programs: [
        for (final e in counts.entries) ProgramNeed(library[e.key]!, e.value, soon: soon.ids.contains(e.key)),
      ],
    );
  }

  bool _closed = false;

  /// Stops background work (analysis) and saves what's pending. The app
  /// can't be used afterwards; a profile switch makes a new one.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    analysisAllowed?.removeListener(_onAnalysisAllowed);
    _staleCheck?.cancel();
    _launchTimer?.cancel();
    _reorderTimer?.cancel();
    _serverPings?.cancel();
    playbackActivity.removeListener(_onLaunchActivity);
    playbackBusy.removeListener(_updateAnalysisBusy);
    exportBusy?.removeListener(_updateAnalysisBusy);
    memoryPressure.short.removeListener(_updateSmbHold);
    if (_memoryWait case final wait?) memoryPressure.short.removeListener(wait);
    await _stopAnalysis();
    _syncAnalysisIdle();
    _analysis?.removeListener(_onAnalysis);
    if (_analysis case final cache?) await AnalysisCache.release(cache);
    _serverAnalysis?.detach();
    for (final cache in _addedCaches.values) {
      await AnalysisCache.release(cache);
    }
    _addedCaches.clear();
    _liveRefresher.stop();
    live.removeListener(_onLiveChanged);
    live.dispose();
    for (final server in servers.all) {
      server.client?.close();
    }
    // A share's last writes, and the YouTube count's, land before the
    // profile's files are let go.
    await smb.settled();
    await youtube.settle();
  }

  // ---- Commercial pools ----------------------------------------------------

  CommercialPool? poolById(String id) => settings.commercialPools.where((p) => p.id == id).firstOrNull;

  /// Adds an empty pool named "Commercials" (numbered if that's taken).
  Future<CommercialPool> createPool() async {
    final pool = CommercialPool(
      id: 'pool-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
      name: CommercialPool.nextName(settings.commercialPools.map((p) => p.name)),
    );
    settings.commercialPools = [...settings.commercialPools, pool];
    notifyListeners();
    await _saveSettings();
    return pool;
  }

  Future<void> renamePool(CommercialPool pool, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed == pool.name) return;
    pool.name = trimmed;
    notifyListeners();
    await _saveSettings();
  }

  /// Removes [pool]. Plans that drew a role from it use all pools instead,
  /// and its videos rejoin the regular channels on the re-scan.
  Future<void> deletePool(CommercialPool pool) async {
    final before = _plans();
    settings.commercialPools = [for (final p in settings.commercialPools) if (p.id != pool.id) p];
    _dropPoolFromPlans(pool);
    // Its clips are gone right away; the re-scan returns its videos to
    // the channels.
    final version = catalog.version;
    _rebuildCatalog();
    if (catalog.version != version) _schedules.clear();
    _rebaseForPlans(before, DateTime.now());
    await _saveSettings();
    await _saveChannels();
    _refreshForPools();
  }

  /// Marks [pool] as commercials or bumpers. Plans that picked it for what
  /// it no longer holds use all pools (or all bumper pools) instead, as do
  /// channels' filler. Its folders are the same, so there's no re-scan.
  Future<void> setPoolKind(CommercialPool pool, PoolKind kind) async {
    if (pool.kind == kind) return;
    final before = _plans();
    pool.kind = kind;
    _dropPoolFromPlans(pool);
    for (final ch in _channels) {
      if (ch.slotRule case final rule? when rule.poolId == pool.id) {
        ch.slotRule = rule.copyWith(poolId: () => null);
      }
    }
    _rebuildCatalog();
    _schedules.clear();
    _rebaseForPlans(before, DateTime.now());
    _analyzer?.poke();
    await _saveSettings();
    await _saveChannels();
  }

  void _dropPoolFromPlans(CommercialPool pool) {
    BreakPlan without(BreakPlan plan) => plan.withRoles(plan.roles.withoutPool(pool.id));
    settings.commercialPlan = without(settings.commercialPlan);
    for (final ch in _channels) {
      if (ch.commercialPlan case final plan?) ch.commercialPlan = without(plan);
    }
  }

  void _rebuildCatalog() => catalog.update(library.commercials, _store, settings.commercialPools.map((p) => p.id),
      bumperPools: [for (final p in settings.commercialPools) if (p.kind == PoolKind.bumpers) p.id]);

  /// Sets the folders [pool] draws from, then re-scans so their videos
  /// leave the regular channels and fill breaks instead.
  Future<void> setPoolRoots(CommercialPool pool, List<PoolRoot> roots) async {
    pool.roots = [...roots];
    notifyListeners();
    await _saveSettings();
    _refreshForPools();
  }

  /// Pool contents changed: re-scan in the background, or right after the
  /// scan already running.
  void _refreshForPools() {
    if (_refreshing) {
      _refreshAgain = true;
    } else {
      unawaited(refreshLibrary(background: true));
    }
  }

  bool _refreshAgain = false;

  /// Removes a custom logo file, switching channels that used it back to a
  /// default icon.
  Future<void> deleteCustomIcon(String name) async {
    var changed = false;
    for (final ch in _channels) {
      if (ch.icon.kind == ChannelIconKind.custom && ch.icon.value == name) {
        ch.icon = const ChannelIcon.builtin('live_tv');
        changed = true;
      }
    }
    // An offline image in use stays.
    if (_channels.any((c) => c.slotRule?.offlineImage == name)) {
      if (changed) await _saveChannels();
      notifyListeners();
      return;
    }
    await icons.delete(name);
    if (changed) await _saveChannels();
    notifyListeners();
  }

  // ---- Programming blocks -------------------------------------------------

  /// A new, unsaved block with sensible defaults: Saturday 7 AM to noon.
  ProgramBlock newBlock() {
    final today = DateTime.now();
    return ProgramBlock(
      id: 'block:${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
      title: '',
      channelId: channels.firstOrNull?.id ?? '',
      days: {DateTime.saturday},
      startMinute: 7 * 60,
      endMinute: 12 * 60,
      source: const ChannelSource(includeEpisodes: false),
      order: PlaybackOrder.cyclic,
      playlist: const [],
      anchor: DateTime(today.year, today.month, today.day),
    );
  }

  /// The block [block] would collide with on its channel, if any.
  ProgramBlock? blockConflict(ProgramBlock block) => _blocks
      .where((b) => b.id != block.id && b.enabled && block.enabled)
      .where((b) => blocksOverlap(b, block))
      .firstOrNull;

  /// Why [draft] can't be saved, if it can't: the blocks editor's rules,
  /// for the TV and the web admin. [newChannel]: it gets a new channel on
  /// save; [lineupMode]: it plays a lineup of shows rather than a mix.
  String? blockProblem(ProgramBlock draft, {bool newChannel = false, bool lineupMode = false}) {
    if (draft.title.trim().isEmpty) return tr.giveTheBlock;
    if (draft.days.isEmpty) return tr.pickAtLeast;
    if (draft.startMinute == draft.endMinute) return tr.theBlockHas;
    if (!newChannel && channelById(draft.channelId) == null) return tr.chooseAChannel;
    if (!newChannel && channelById(draft.channelId)!.isYouTube) return tr.youTubeNoBlocks;
    if (lineupMode && !draft.hasLineup) return tr.addAShow;
    if (blockPlaylist(draft).isEmpty) {
      if (lineupMode) return tr.theLineupsShows;
      final floor = draft.source.ratingFloor;
      // Something matches, just nothing rated high enough (late-night-drift D7).
      if (floor != null &&
          buildPlaylist(library, draft.source.copyWith(ratingFloor: () => null), draft.order, seed: 0).isNotEmpty) {
        return tr.nothingInThis(floor.shortLabel);
      }
      return tr.chooseSomeShows;
    }
    if (!newChannel) {
      final clash = blockConflict(draft);
      if (clash != null) return tr.thisOverlapsOn(clash.title, describeBlock(clash));
    }
    return null;
  }

  /// Resolves what [block] plays, so editors can show it: its mix, or its
  /// lineup's shows, each show's episodes in airing order.
  List<String> blockPlaylist(ProgramBlock block) => block.hasLineup
      ? [
          for (final key in {for (final s in block.lineup) s.seriesKey})
            for (final e in library.episodesBySeries[key] ?? const <MediaEntry>[]) e.id,
        ]
      : buildPlaylist(library, block.source, block.order, seed: stableHash(block.id));

  /// Whether saving [block] restarts its lineup: new blocks, and blocks
  /// whose content changed.
  bool blockRestarts(ProgramBlock block) {
    final old = _blocks.where((b) => b.id == block.id).firstOrNull;
    return old == null || _contentChanged(old, block);
  }

  /// What [block]'s next airing (or the one on now) would play once saved,
  /// on [channelId]'s schedule, or on a new block-only channel when null.
  ({Airing airing, List<ScheduledProgram> programs})? previewBlock(ProgramBlock block, String? channelId) {
    final draft = block.copy()..enabled = true;
    if (blockRestarts(block)) {
      final today = DateTime.now();
      draft.playlist = blockPlaylist(draft);
      draft.anchor = DateTime(today.year, today.month, today.day);
    }
    final channel = (channelId == null ? null : channelById(channelId)) ??
        Channel(
          id: '',
          number: 0,
          name: '',
          icon: const ChannelIcon.builtin('live_tv'),
          source: const ChannelSource(),
          order: PlaybackOrder.cyclic,
          playlist: const [],
          anchor: draft.anchor,
          blockOnly: true,
        );
    draft.channelId = channel.id;
    final schedule = ChannelSchedule.build(channel, library, [draft], _breakContext(planFor(channel)));
    final blocks = schedule?.blocks.where((b) => b.block.id == draft.id);
    if (blocks == null || blocks.isEmpty) return null;
    final now = DateTime.now();
    final airing = blocks.first.airingsBetween(now, now.add(const Duration(days: 400))).firstOrNull;
    if (airing == null) return null;
    return (airing: airing, programs: blocks.first.programsIn(airing));
  }

  /// Adds or replaces [block]. When its content changed, the lineup starts
  /// over from its first program today.
  Future<void> saveBlock(ProgramBlock block) async {
    // New roots are fetched first, so the block fills now.
    await resolveRoots(block.source.roots);
    final existing = _blocks.indexWhere((b) => b.id == block.id);
    // Any edit makes a generated block the user's (cable-dayparts D6).
    if (existing >= 0 && block.generated != null && !_sameJson(_blocks[existing].toJson(), block.toJson())) {
      block.generated = null;
    }
    if (blockRestarts(block)) {
      final today = DateTime.now();
      block.playlist = blockPlaylist(block);
      block.anchor = DateTime(today.year, today.month, today.day);
    }
    // A shared copy's blocks are its programming (channel-sharing).
    if (existing >= 0 && _blocks[existing].channelId != block.channelId) {
      if (channelById(_blocks[existing].channelId) case final was?) _contentEdited(was);
    }
    if (channelById(block.channelId) case final ch? when existing < 0 || !_sameJson(_blocks[existing].toJson(), block.toJson())) {
      if (_contentEdited(ch)) await _saveChannels();
    }
    if (existing < 0) {
      _blocks = [..._blocks, block];
    } else {
      _blocks = [..._blocks]..[existing] = block;
    }
    final loopChanged = _daytimeChanged(block.id, block.channelId);
    _autoGroups = null;
    _schedules.clear();
    notifyListeners();
    await _saveBlocks();
    if (loopChanged) await _saveChannels();
  }

  /// After a Daytime block was saved or deleted: its generated channel's
  /// regular loop leaves out the lineup's shows (or takes them back), the
  /// program on the air kept. Returns whether the loop changed.
  bool _daytimeChanged(String blockId, String channelId) {
    if (blockId != ChannelGenerator.daypartId(channelId, Daypart.daytime)) return false;
    final ch = channelById(channelId);
    if (ch == null || !_generatedLineup(ch)) return false;
    final playlist = _withoutDaytime(ch, buildPlaylist(library, ch.source, ch.order, seed: ch.seed));
    if (_sameJson(playlist, ch.playlist)) return false;
    if (!_rebase(ch, playlist, DateTime.now())) ch.anchor = DateTime.now();
    _setChannels(_channels);
    return true;
  }

  Future<void> deleteBlock(ProgramBlock block) async {
    final generated = _blocks.any((b) => b.id == block.id && b.generated != null);
    if (channelById(block.channelId) case final ch?) {
      if (_contentEdited(ch)) await _saveChannels();
    }
    _blocks = _blocks.where((b) => b.id != block.id).toList();
    final loopChanged = _daytimeChanged(block.id, block.channelId);
    _autoGroups = null;
    _schedules.clear();
    notifyListeners();
    await _saveBlocks();
    if (loopChanged) await _saveChannels();
    if (generated) {
      settings.removedLineupBlocks.add(block.id);
      await _saveSettings();
    }
  }

  /// A new channel that only airs programming blocks, with the next free
  /// number.
  Future<Channel> createBlockChannel(String name) async {
    final now = DateTime.now();
    final ch = Channel(
      id: 'user:${now.microsecondsSinceEpoch.toRadixString(36)}',
      number: ChannelNumbers.nextGenerated(_channels),
      name: name.trim().isEmpty ? tr.blockChannel : name.trim(),
      icon: const ChannelIcon.builtin('live_tv'),
      source: const ChannelSource(),
      order: PlaybackOrder.cyclic,
      playlist: const [],
      anchor: DateTime(now.year, now.month, now.day),
      auto: false,
      blockOnly: true,
    );
    _setChannels([..._channels, ch]);
    await _saveChannels();
    return ch;
  }

  /// A music channel of [source]'s songs or music videos, shuffled, with
  /// the next free number. Throws [StateError] when nothing matches.
  Future<Channel> createMusicChannel(String name, ChannelSource source) async {
    if (!source.isMusic) throw StateError(tr.chooseSongsOr);
    final now = DateTime.now();
    final id = 'user:${now.microsecondsSinceEpoch.toRadixString(36)}';
    final playlist = buildPlaylist(library, source, PlaybackOrder.random, seed: stableHash(id));
    if (playlist.isEmpty) throw StateError(tr.nothingInThe);
    final ch = Channel(
      id: id,
      number: ChannelNumbers.nextGenerated(_channels),
      name: name.trim().isEmpty ? tr.music : name.trim(),
      icon: ChannelIcon.builtin(source.includeMusicVideos ? 'music_video' : 'music_note'),
      source: source,
      order: PlaybackOrder.random,
      playlist: playlist,
      anchor: now,
      auto: false,
    );
    _setChannels([..._channels, ch]);
    await _saveChannels();
    return ch;
  }

  /// Removes a channel the user added (a custom, block or music channel), with its
  /// blocks and group places. Generated and live channels can only be
  /// hidden.
  Future<void> deleteUserChannel(Channel ch) async {
    if (ch.auto || ch.isLive) throw StateError(tr.onlyChannelsYou);
    _blocks = _blocks.where((b) => b.channelId != ch.id).toList();
    for (final g in settings.groups) {
      g.channelIds = [for (final id in g.channelIds) if (id != ch.id) id];
    }
    _autoGroups = null;
    _schedules.clear();
    _setChannels([for (final c in _channels) if (c.id != ch.id) c]);
    await _saveChannels();
    await _saveBlocks();
    await _saveSettings();
  }

  static bool _sameJson(Object? a, Object? b) => a.toString() == b.toString();


  // ---- Shared channels (channel-sharing) --------------------------------------

  /// The receivers' recipe cache, outside backups (D5).
  late final recipeCache = RecipeCache(storage);

  /// Why [ch] can't be shared, or null when it can.
  String? shareProblem(Channel ch) {
    if (ch.isLive) return tr.sharingLiveCantShare;
    if (ch.isYouTube) return tr.youTubeCantBeShared;
    if (ch.isMusic) return tr.sharingMusicCantShare;
    // A channel of nothing but home videos has nothing to send.
    final ids = [...ch.playlist, for (final b in _blocks) if (b.channelId == ch.id) ...b.playlist];
    if (ids.isNotEmpty && ids.every((id) => library[id]?.isHome ?? false)) return tr.smbHomeCantShare;
    return null;
  }

  /// [ch] as a recipe, from this profile's library.
  ChannelRecipe recipeOf(Channel ch, {String station = ''}) =>
      ChannelRecipe.fromChannel(ch, _blocks, library, station: station);

  /// [recipe] matched against this profile's library (all its servers).
  Future<RecipeMatch> matchRecipe(ChannelRecipe recipe) => RecipeMatcher.run(recipe, library);

  /// A copy whose programs come from its recipe rather than a source.
  bool _fromRecipe(Channel ch) => ch.isSharedCopy && !ch.source.hasPicks;

  /// [ch]'s playlist rebuilt in its order: from its source, or for a copy
  /// whose programs come from its recipe, its own programs reordered.
  List<String> _replaylist(Channel ch) => _fromRecipe(ch)
      ? orderItems(library, ch.playlist, ch.order, seed: ch.seed)
      : _withoutDaytime(ch, buildPlaylist(library, ch.source, ch.order, seed: ch.seed));

  /// What to say once a content edit has taken [ch] off its sender's
  /// changes; null when it isn't a copy that follows them.
  String? shareStopNotice(Channel ch) {
    final link = ch.share;
    if (link == null || !link.followsRecipe) return null;
    return tr.sharingStopsFollowing(link.ownerName ?? '');
  }

  /// The receiver changed [ch]'s programs or blocks: a copy no longer
  /// follows its sender (D7). True when that changed something.
  bool _contentEdited(Channel ch) {
    final link = ch.share;
    if (link == null || !link.isCopy || link.edited) return false;
    ch.share = link.copyWith(edited: true, keepUpdated: false);
    PlaybackDiagnostics.note('SHARE', 'copy ${ch.number} edited: no longer updated');
    return true;
  }

  /// The shared copies, and channels this profile shares.
  List<Channel> get sharedCopies => [for (final c in _channels) if (c.isSharedCopy) c];
  List<Channel> get sharedOut => [for (final c in _channels) if (c.share?.role == ShareRole.out) c];

  /// The copy of shared channel [sharedId], if this profile has one.
  Channel? copyOf(String sharedId) => _channels.where((c) => c.isSharedCopy && c.share!.id == sharedId).firstOrNull;

  /// Sets [ch]'s share link (null: none) and saves.
  Future<void> setShareLink(Channel ch, ShareLink? link) async {
    ch.share = link;
    _setChannels(_channels);
    await _saveChannels();
  }

  /// Turns a copy's Keep updated on or off. Turned back on after the
  /// receiver's own edits, the copy follows its recipe again: rebuilt from
  /// it now, keeping the program on the air, and newer versions on connect.
  Future<void> setKeepUpdated(Channel ch, bool on, {DateTime? now}) async {
    final link = ch.share;
    if (link == null || !link.isCopy) return;
    if (!on || link.ended || !link.edited) {
      await setShareLink(ch, link.copyWith(keepUpdated: on && !link.ended));
      return;
    }
    ch.source = const ChannelSource(includeEpisodes: false);
    ch.share = link.copyWith(keepUpdated: true, edited: false);
    final recipe = await recipeCache.get(link.id);
    if (recipe != null) _applyRecipe(ch, recipe, await matchRecipe(recipe), version: link.version, now: now);
    _setChannels(_channels);
    await _saveChannels();
    await _saveBlocks();
  }

  /// Adds a copy of [recipe] (shared as [link]) to the lineup: the next free
  /// number after the profile's channels, on the air at once. Its recipe is
  /// cached for re-matching. Throws [StateError] when nothing matches.
  Future<Channel> addSharedCopy(ChannelRecipe recipe, Map<String, Object?> recipeJson, ShareLink link,
      {RecipeMatch? match}) async {
    final m = match ?? await matchRecipe(recipe);
    if (m.none) throw StateError(tr.sharingNoneMatch);
    final now = DateTime.now();
    final id = 'user:${now.microsecondsSinceEpoch.toRadixString(36)}';
    final number = ChannelNumbers.nextGenerated(_channels);
    final ch = Channel(
      id: id,
      number: number,
      name: recipe.name.isEmpty ? tr.myChannel : recipe.name,
      // A server image becomes the default number badge.
      icon: recipe.icon ?? ChannelIcon(kind: ChannelIconKind.badge, value: '$number', color: 0xFF2E5AAC),
      source: const ChannelSource(includeEpisodes: false),
      order: recipe.order,
      playlist: m.playlist,
      // The sender's anchor: with the same library, the same guide.
      anchor: recipe.anchor,
      auto: false,
      blockOnly: recipe.blockOnly,
      commercialPlan: recipe.breaks,
      logoMode: recipe.logoMode,
      retro: recipe.retro,
      slotRule: recipe.slot,
      share: link.copyWith(matched: m.matched, total: m.total),
    );
    await recipeCache.put(link.id, recipeJson);
    _blocks = [..._blocks, ..._copyBlocks(ch, recipe, m)];
    _autoGroups = null;
    _schedules.clear();
    _setChannels([..._channels, ch]);
    await _saveChannels();
    await _saveBlocks();
    PlaybackDiagnostics.note('SHARE', 'added ${ch.number} ${ch.name}: matched ${m.matched} of ${m.total}');
    return ch;
  }

  List<ProgramBlock> _copyBlocks(Channel ch, ChannelRecipe recipe, RecipeMatch m) => [
        for (final (i, b) in recipe.blocks.indexed)
          ProgramBlock(
            id: 'block:${ch.id}#$i',
            title: b.title,
            channelId: ch.id,
            days: b.days,
            startMinute: b.startMinute,
            endMinute: b.endMinute,
            seasonStart: b.seasonStart,
            seasonEnd: b.seasonEnd,
            source: const ChannelSource(includeEpisodes: false),
            order: b.order,
            lineup: m.blockLineups[i],
            playlist: m.blockPlaylists[i],
            anchor: b.anchor,
            enabled: b.enabled,
          ),
      ];

  /// Rebuilds copy [ch] from [recipe] (a newer version with [version], or
  /// its cached recipe after a scan) through the edit path that keeps the
  /// program on the air (D7). The receiver's name, number and icon are kept.
  Future<void> applySharedRecipe(Channel ch, ChannelRecipe recipe,
      {Map<String, Object?>? recipeJson, int? version, RecipeMatch? match, DateTime? now}) async {
    if (_applyRecipe(ch, recipe, match ?? await matchRecipe(recipe), version: version, now: now)) {
      _setChannels(_channels);
      await _saveChannels();
      await _saveBlocks();
    }
    if (recipeJson != null) await recipeCache.put(ch.share!.id, recipeJson);
  }

  /// Returns whether anything changed.
  bool _applyRecipe(Channel ch, ChannelRecipe recipe, RecipeMatch m, {int? version, DateTime? now}) {
    final link = ch.share;
    if (link == null || !link.followsRecipe) return false;
    final at = now ?? DateTime.now();
    final planBefore = planFor(ch);
    final ruleBefore = ch.effectiveSlotRule;
    var changed = false;
    if (version != null) {
      // A new version brings the sender's settings, not their name or icon.
      changed = ch.order != recipe.order ||
          ch.blockOnly != recipe.blockOnly ||
          ch.commercialPlan != recipe.breaks ||
          ch.logoMode != recipe.logoMode ||
          ch.slotRule != recipe.slot ||
          !_sameJson(ch.retro.toJson(), recipe.retro.toJson());
      ch
        ..order = recipe.order
        ..blockOnly = recipe.blockOnly
        ..commercialPlan = recipe.breaks
        ..logoMode = recipe.logoMode
        ..retro = recipe.retro
        ..slotRule = recipe.slot;
    }
    final playlistChanged = !listEquals(ch.playlist, m.playlist);
    if (playlistChanged || changed) {
      if (!_rebase(ch, m.playlist, at, planBefore: planBefore, ruleBefore: (rule: ruleBefore))) ch.anchor = at;
      changed = true;
    }
    final wanted = _copyBlocks(ch, recipe, m);
    final mine = [for (final b in _blocks) if (b.channelId == ch.id) b];
    final sameBlocks = mine.length == wanted.length &&
        [for (final (i, b) in mine.indexed) _sameJson(b.toJson(), wanted[i].toJson())].every((same) => same);
    if (!sameBlocks) {
      _blocks = [for (final b in _blocks) if (b.channelId != ch.id) b, ...wanted];
      _autoGroups = null;
      changed = true;
    }
    final next = link.copyWith(version: version ?? link.version, matched: m.matched, total: m.total);
    if (next.version != link.version || next.matched != link.matched || next.total != link.total) changed = true;
    ch.share = next;
    if (changed) {
      _schedules.remove(ch.id);
      PlaybackDiagnostics.note('SHARE',
          'copy ${ch.number} ${version == null ? 're-matched' : 'updated to v$version'}: ${m.matched} of ${m.total}');
    }
    return changed;
  }

  /// Matches every copy that follows its recipe again (after a scan).
  Future<void> _rematchSharedCopies() async {
    var changed = false;
    for (final ch in sharedCopies) {
      if (!ch.share!.followsRecipe) continue;
      final recipe = await recipeCache.get(ch.share!.id);
      if (recipe == null) continue;
      if (_applyRecipe(ch, recipe, await matchRecipe(recipe))) changed = true;
    }
    if (changed) {
      _setChannels(_channels);
      await _saveBlocks();
    }
  }

  /// Marks copy [ch]'s share ended: kept on the lineup, "No longer updated".
  Future<void> endShare(Channel ch) async {
    final link = ch.share;
    if (link == null || !link.isCopy || link.ended) return;
    await setShareLink(ch, link.copyWith(ended: true, keepUpdated: false));
  }

  // ---- Persistence --------------------------------------------------------

  void _setChannels(List<Channel> list) {
    // Edits to live channels are theirs before they're rebuilt; they're
    // saved with the lineup.
    if (liveEnabled) live.takeEdits(list.where((c) => c.isLive));
    _channels = [
      for (final c in list)
        if (!c.isLive) c,
      if (liveEnabled) ...live.lineupChannels(),
    ]..sort((a, b) => a.number.compareTo(b.number));
    // Which channel is each show's premiere home may have changed.
    _premieresChanged();
    notifyListeners();
  }

  void _setPhase(AppPhase p) {
    phase = p;
    // The launch's screen (crash-visibility D4); the trail stops taking
    // steps once the launch is done.
    final step = switch (p) {
      AppPhase.starting => null,
      AppPhase.signedOut => 'signed out',
      AppPhase.syncing => 'syncing',
      AppPhase.ready => 'ready',
    };
    if (step != null) StartupTrail.step(step);
    notifyListeners();
  }

  /// Generated channels go to `channels.json` as always; live channels'
  /// settings to their sources (live-tv-sources D1).
  Future<void> _saveChannels() async {
    await storage.writeJson(_channelsFile, [for (final c in _channels) if (!c.isLive) c.toJson()]);
    if (_channels.any((c) => c.isLive)) await live.saveFrom(_channels.where((c) => c.isLive));
  }

  Future<void> _saveBlocks() =>
      storage.writeJson(_blocksFile, [for (final b in _blocks) b.toJson()]);

  Future<void> _saveSettings() => storage.writeJson(_settingsFile, settings.toJson());
}

/// A server's library part couldn't be saved (multi-server-memory D2): that
/// server's scan fails, and its previous part stands.
class PartWriteFailed implements Exception {
  const PartWriteFailed(this.error);

  /// The write's exception, as text (it may come from a worker isolate).
  final String error;

  @override
  String toString() => 'Library part not saved: $error';
}
