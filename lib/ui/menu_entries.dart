import 'dart:async';

import 'package:flutter/material.dart';

import '../app_exit.dart';
import '../app_scope.dart';
import '../app_state.dart' show GuideRange;
import '../backup/backup_archive.dart';
import '../channels/channel.dart';
import '../l10n/tr.dart';
import '../platform/platform_info.dart';
import 'account_screen.dart';
import 'backup_screen.dart';
import 'blocks_screen.dart';
import 'channel_editor_screen.dart';
import 'channel_groups_screen.dart';
import 'commercials_screen.dart';
import 'convert_screens.dart';
import 'error_reports_screen.dart';
import 'format.dart';
import 'language_picker.dart';
import 'licenses_screen.dart';
import 'lineup_settings.dart';
import 'live_sources_screen.dart';
import 'live_tv_export_screen.dart';
import 'login_screen.dart';
import 'menu_screen.dart' show confirm, refreshReport, showMessage;
import 'phone_remote_screen.dart';
import 'playback_screen.dart';
import 'profiles_screen.dart';
import 'retro_look_screen.dart';
import 'servers_screen.dart';
import 'sharing_screen.dart';
import 'widgets/directional_icons.dart';
import 'widgets/settings_rows.dart';

/// The menu's categories (menu-reorganization D2), in order.
enum MenuCategoryId { channels, pictureSound, servers, profilesAccount, otherDevices, system }

/// One entry on a category page (D4): what it's called, what it shows, and
/// what it opens or does. Visibility is decided when the list is built.
class MenuEntry {
  const MenuEntry({
    required this.id,
    required this.label,
    this.icon,
    this.value,
    this.needsPin = false,
    this.danger = false,
    this.badge = 0,
    this.page,
    this.action,
    this.section,
    this.row,
  });

  /// Stable: the row's key is `menu-<id>`.
  final String id;
  final String label;
  final IconData? icon;

  /// The setting's value, shown at the row's end.
  final String? value;

  /// On a kid profile, a grown-up's PIN first (once per menu visit).
  final bool needsPin;
  final bool danger;
  final int badge;

  /// The screen it opens.
  final Widget Function()? page;

  /// What it does, run with the row's context.
  final Future<void> Function(BuildContext context, MenuLock lock)? action;

  /// The heading it's under on its page, if the page has sections.
  final String? section;

  /// Draws a row of its own (Number of channels steps with Left and Right;
  /// Music channels is a switch).
  final Widget Function(BuildContext context, MenuLock lock)? row;

  Key get key => ValueKey('menu-$id');
}

/// A category of the menu: a row on the top level and a page of its own.
class MenuCategory {
  const MenuCategory({
    required this.id,
    required this.label,
    required this.icon,
    required this.description,
    required this.entries,
  });

  final MenuCategoryId id;
  final String label;
  final IconData icon;

  /// One line about what's inside, for the context pane.
  final String description;
  final List<MenuEntry> entries;

  Key get key => ValueKey('menu-category-${id.name}');

  /// Every entry needs the PIN: the whole category asks once, on entry, and
  /// shows one lock (D4). A category with open entries locks only those.
  bool get wholeLocked => entries.every((e) => e.needsPin);

  /// The waiting count shown on its row: its entries' badges.
  int get badge => entries.fold(0, (sum, e) => sum + e.badge);
}

/// The kid-profile lock for one visit to the menu (D5): a grown-up's PIN,
/// once, then nothing asks again until the menu closes.
class MenuLock extends ChangeNotifier {
  MenuLock({required this.kid});

  final bool kid;
  bool _unlocked = false;

  /// The menu's own route, so actions can return to the TV from any page.
  ModalRoute<Object?>? menuRoute;

  /// Settings need the PIN now.
  bool get locked => kid && !_unlocked;

  /// Asks for the PIN if it's needed; true once it's been given.
  Future<bool> unlock(BuildContext context) async {
    if (!locked) return true;
    if (!await grownUpCheck(context, title: tr.parentalControls)) return false;
    _unlocked = true;
    notifyListeners();
    return true;
  }

  /// [action], after the PIN when [needsPin].
  VoidCallback guard(BuildContext context, FutureOr<void> Function() action, {bool needsPin = true}) => () async {
        if (needsPin && !await unlock(context)) return;
        if (!context.mounted) return;
        await action();
      };

  /// Closes the menu and whatever is open in it, back to the TV.
  void backToTv(BuildContext context) {
    final route = menuRoute;
    final navigator = Navigator.of(context);
    if (route == null || !route.isActive) {
      navigator.maybePop();
      return;
    }
    navigator.popUntil((r) => r == route);
    navigator.pop();
  }
}

/// Every category with something to show, each with its visible entries in
/// order (D2). A category with no visible entries is left out. The menu, its
/// pages, the lock and the tests all read this one list.
List<MenuCategory> menuCategories(BuildContext context) {
  final app = AppScope.of(context);
  final household = HouseholdScope.of(context);
  final profile = household.current;
  final kid = profile?.isKid ?? false;
  final sharing = household.sharing;

  final categories = [
    MenuCategory(
      id: MenuCategoryId.channels,
      label: tr.channels5,
      icon: Icons.live_tv,
      description: tr.menuAboutChannels,
      entries: [
        MenuEntry(
          id: 'edit-channels',
          label: tr.menuEditChannels,
          icon: DirectionalIcons.formatListNumbered,
          value: tr.menuChannelCount(app.allChannels.length),
          needsPin: true,
          section: tr.lineupSettings,
          page: () => const ChannelEditorScreen(),
        ),
        MenuEntry(
          id: 'channel-limit',
          label: tr.menuNumberOfChannels,
          needsPin: true,
          section: tr.lineupSettings,
          row: (context, lock) => ChannelLimitButton(
            locked: lock.locked,
            guard: (action) => lock.guard(context, action),
          ),
        ),
        MenuEntry(
          id: 'music-channels',
          label: tr.musicChannels,
          needsPin: true,
          section: tr.lineupSettings,
          row: (context, lock) => MusicChannelsButton(
            locked: lock.locked,
            guard: (action) => lock.guard(context, action),
          ),
        ),
        MenuEntry(
          id: 'channel-groups',
          label: tr.channelGroups,
          icon: Icons.tab,
          needsPin: true,
          section: tr.guide2,
          page: () => const ChannelGroupsScreen(),
        ),
        MenuEntry(
          id: 'guide-range',
          label: tr.menuGuideRange,
          icon: Icons.schedule,
          value: tr.hours(app.settings.guideRangeHours),
          needsPin: true,
          section: tr.guide2,
          action: (context, lock) async {
            final picked = await showChoicePicker<int>(
              context,
              title: tr.menuGuideRange,
              help: tr.howFarAhead,
              choices: GuideRange.choices,
              selected: app.settings.guideRangeHours,
              label: (hours) => tr.hours(hours),
              keyOf: (hours) => ValueKey('guide-range-$hours'),
            );
            if (picked != null) await app.setGuideRange(picked.$1);
          },
        ),
        MenuEntry(
          id: 'programming-blocks',
          label: tr.programmingBlocks,
          icon: Icons.event_note,
          needsPin: true,
          section: tr.menuOnAir,
          page: () => const BlocksScreen(),
        ),
        MenuEntry(
          id: 'commercials',
          label: tr.commercials,
          icon: Icons.campaign,
          value: app.settings.commercialPlan.mode.label,
          needsPin: true,
          section: tr.menuOnAir,
          page: () => const CommercialsScreen(),
        ),
        MenuEntry(
          id: 'channel-logo',
          label: tr.channelLogo2,
          icon: Icons.branding_watermark,
          value: app.settings.logoMode.label,
          needsPin: true,
          section: tr.menuOnAir,
          action: (context, lock) async {
            final picked = await showChoicePicker<LogoMode>(
              context,
              title: tr.channelLogo2,
              help: tr.theChannelLogo,
              choices: LogoMode.values,
              selected: app.settings.logoMode,
              label: (mode) => mode.label,
              keyOf: (mode) => ValueKey('logo-mode-${mode.name}'),
            );
            if (picked != null) await app.setMainLogoMode(picked.$1);
          },
        ),
        MenuEntry(
          id: 'reset-lineup',
          label: tr.resetChannelLineup2,
          icon: Icons.restart_alt,
          needsPin: true,
          danger: true,
          action: (context, lock) async {
            final ok = await confirm(context, title: tr.resetChannelLineup, message: tr.rebuildsTheDefault, action: tr.reset);
            if (!ok || !context.mounted) return;
            try {
              await app.resetChannels();
            } on BackupException catch (e) {
              // No backup could be saved first: nothing was reset.
              if (context.mounted) await showMessage(context, title: tr.nothingWasReset, message: e.message);
              return;
            }
            if (context.mounted) lock.backToTv(context);
          },
        ),
      ],
    ),
    MenuCategory(
      id: MenuCategoryId.pictureSound,
      label: tr.menuPictureSound,
      icon: Icons.tune,
      description: tr.menuAboutPictureSound,
      entries: [
        MenuEntry(id: 'playback', label: tr.playback, icon: Icons.high_quality, needsPin: true, page: () => const PlaybackScreen()),
        MenuEntry(id: 'retro-look', label: tr.retroLook, icon: Icons.filter_vintage, needsPin: true, page: () => const RetroLookScreen()),
      ],
    ),
    MenuCategory(
      id: MenuCategoryId.servers,
      label: tr.servers,
      icon: Icons.dns,
      description: tr.menuAboutServers,
      entries: [
        // Adding comes first (servers-menu-default-colour D2). A finished
        // sign-in pops back here, and focus returns to the row.
        MenuEntry(
            id: 'add-server', label: tr.addAServer, icon: Icons.add, needsPin: true, page: () => const LoginScreen(adding: true)),
        MenuEntry(
          id: 'add-youtube',
          label: tr.menuAddYouTube,
          icon: Icons.smart_display,
          needsPin: true,
          // Straight to the YouTube code (D3); Back, a declined sign-in or a
          // build without a client come back here, with the step's error.
          action: (context, lock) async {
            final error = await Navigator.of(context)
                .push<String>(MaterialPageRoute<String>(builder: (_) => const LoginScreen(adding: true, youTube: true)));
            if (error != null && context.mounted) await showMessage(context, title: tr.menuAddYouTube, message: error);
          },
        ),
        MenuEntry(id: 'servers', label: tr.manageServers, icon: Icons.dns, needsPin: true, page: () => const ServersScreen()),
        // Kid profiles have no live channels (live-tv-sources).
        if (!kid)
          MenuEntry(
            id: 'live-tv-sources',
            label: tr.liveTvSources,
            icon: Icons.settings_input_antenna,
            needsPin: true,
            page: () => const LiveSourcesScreen(),
          ),
        MenuEntry(
          id: 'refresh-library',
          label: tr.refreshLibrary,
          icon: Icons.sync,
          value: refreshValue(app.refreshing, app.syncError, app.library.fetchedAt),
          needsPin: true,
          action: (context, lock) async {
            await app.refreshLibrary(background: true);
            if (!context.mounted) return;
            await AppScope.tunerOf(context).retune();
            if (!context.mounted) return;
            final (title, message) = refreshReport(app.syncError, app.lastRefresh, app.session?.serverName);
            await showMessage(context, title: title, message: message);
          },
        ),
      ],
    ),
    MenuCategory(
      id: MenuCategoryId.profilesAccount,
      label: tr.menuProfilesAccount,
      icon: Icons.people,
      description: tr.menuAboutProfilesAccount,
      entries: [
        MenuEntry(id: 'profiles', label: tr.profiles, icon: Icons.people, needsPin: true, page: () => const ProfilesScreen()),
        // The whole household's, behind parental controls (account D6).
        if (household.account != null)
          MenuEntry(id: 'account', label: tr.account, icon: Icons.account_circle, needsPin: true, page: () => const AccountScreen()),
        // Release builds with a sharing backend, adult profiles
        // (share-accounts); the count of shares waiting (channel-sharing).
        if (sharing != null && profile != null && !kid)
          MenuEntry(
            id: 'sharing',
            label: tr.sharing,
            icon: Icons.group,
            badge: sharing.channels.waiting.length,
            page: () => const SharingScreen(),
          ),
        // What the app remembers this profile watched (lineup-rewrite D7).
        MenuEntry(
          id: 'clear-watch-history',
          label: tr.clearWatchHistory,
          icon: Icons.history,
          needsPin: true,
          danger: true,
          action: (context, lock) async {
            final ok = await confirm(context,
                title: tr.clearWatchHistoryQuestion, message: tr.clearWatchHistoryMessage(profile?.name ?? ''), action: tr.clear);
            if (!ok || !context.mounted) return;
            await app.clearWatchHistory();
          },
        ),
      ],
    ),
    MenuCategory(
      id: MenuCategoryId.otherDevices,
      label: tr.menuOtherDevices,
      icon: Icons.devices,
      description: tr.menuAboutOtherDevices,
      entries: [
        if (household.remote != null)
          MenuEntry(id: 'phone-remote', label: tr.phoneRemote, icon: Icons.phone_android, needsPin: true, page: () => const PhoneRemoteScreen()),
        if (household.export != null)
          MenuEntry(id: 'live-tv-export', label: tr.liveTvExport2, icon: Icons.cast_connected, needsPin: true, page: () => const LiveTvExportScreen()),
        // Converting for TVs that can't play a share's file (smb-conversion).
        if (household.convertHelper case final helper?)
          MenuEntry(
            id: 'convert',
            label: tr.convertForOthers,
            icon: Icons.swap_horiz,
            needsPin: true,
            page: () => ConvertForOthersScreen(helper: helper),
          ),
      ],
    ),
    MenuCategory(
      id: MenuCategoryId.system,
      label: tr.menuSystem,
      icon: Icons.settings,
      description: tr.menuAboutSystem,
      entries: [
        // Never behind the PIN: a kid can read the app in their language.
        if (profile != null)
          MenuEntry(
            id: 'language',
            label: tr.languageTitle,
            icon: Icons.language,
            value: switch (profile.language) {
              null => tr.languageAutomatic,
              final language => languageNativeNames[language] ?? language,
            },
            action: (context, lock) => showLanguagePicker(context, profile),
          ),
        if (household.backups != null)
          MenuEntry(id: 'backup', label: tr.backupRestore, icon: Icons.settings_backup_restore, needsPin: true, page: () => const BackupScreen()),
        // A privacy choice, not household setup: never behind the PIN.
        MenuEntry(id: 'error-reports', label: tr.errorReports, icon: Icons.bug_report, page: () => const ErrorReportsScreen()),
        MenuEntry(id: 'licences', label: tr.licencesTitle, icon: Icons.gavel, page: () => const LicensesScreen()),
        MenuEntry(
          id: 'sign-out',
          label: tr.signOut,
          icon: DirectionalIcons.logout,
          needsPin: true,
          danger: true,
          action: (context, lock) async {
            final ok = await confirm(context, title: tr.signOut2, message: tr.yourChannelLineup, action: tr.signOut);
            if (!ok || !context.mounted) return;
            await AppScope.tunerOf(context).stop();
            if (!context.mounted) return;
            Navigator.of(context).popUntil((r) => r.isFirst);
            await app.signOut();
          },
        ),
        // On Android, Home and Back leave the app: Exit is here, not on the
        // top level (android-platform).
        if (PlatformInfo.isAndroid) exitEntry(),
      ],
    ),
  ];
  return [for (final c in categories) if (c.entries.isNotEmpty) c];
}

/// Exit Nightingale TV: last on the desktop's top level, last in System on
/// Android.
MenuEntry exitEntry() => MenuEntry(
      id: 'exit',
      label: tr.exitNightingaleTv,
      icon: Icons.power_settings_new,
      needsPin: true,
      danger: true,
      action: (context, lock) async {
        final tuner = AppScope.tunerOf(context);
        await quitApp(beforeClosing: tuner.stop);
      },
    );

/// Refresh library's value: when the library was last updated, that a
/// refresh is running, or that the last one failed.
String refreshValue(bool refreshing, String? error, DateTime fetchedAt) => refreshing
    ? tr.refreshingLibrary
    : error != null
        ? tr.lastRefreshFailed(error)
        : tr.updatedAt(formatDate(fetchedAt), formatTime(fetchedAt));

/// The entry labelled [label] and its category, for tests and the phone
/// remote's help: where a screen lives in the menu.
(MenuCategory, MenuEntry)? findMenuEntry(BuildContext context, String label) {
  for (final category in menuCategories(context)) {
    for (final entry in category.entries) {
      if (entry.label == label) return (category, entry);
    }
  }
  return null;
}
