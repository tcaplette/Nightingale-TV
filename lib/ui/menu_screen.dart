import 'dart:async';

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../app_version.dart';
import '../server/media_server.dart' show ServerKind;
import '../platform/platform_info.dart';
import '../playback/sleep_timer.dart';
import '../server/server_set.dart';
import '../theme/tv_theme.dart';
import 'format.dart';
import 'menu_entries.dart';
import 'profiles_screen.dart';
import 'sleep_picker.dart';
import 'widgets/adaptive.dart';
import 'widgets/screen_layout.dart';
import 'widgets/settings_rows.dart';
import 'widgets/tv_focus.dart';
import '../l10n/tr.dart';
import 'unlock_screen.dart' show UnlockMenuItem;
import 'widgets/server_text.dart';

/// The menu's Clear watch history row.
const clearWatchHistoryKey = ValueKey('menu-clear-watch-history');

/// The menu's top level (menu-reorganization D1, D2): quick actions, the
/// trial's Unlock rows, the six categories, and Exit on desktop. Each
/// category opens a [MenuCategoryPage]. In landscape a pane beside the rows
/// follows focus (D6); upright the overview is above them.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  /// The row of the quick actions and of Exit.
  static const sleepKey = ValueKey('menu-sleep');
  static const switchProfileKey = ValueKey('menu-switch-profile');

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

/// Whether a page in the menu should focus its first row: always with a
/// D-pad or keyboard; upright on a touch screen, nothing, so it opens at the
/// top.
bool menuFocusFirst(BuildContext context) =>
    !ScreenLayout.of(context).isPortrait || FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

/// The landscape menu's frame: rows in a column on the start side, the
/// context pane beside them (D6). Upright: [top] (the overview), the rows at
/// full width, then [bottom] (a category's details).
Widget menuFrame(BuildContext context, {required List<Widget> rows, Widget? pane, Widget? top, Widget? bottom}) {
  final layout = ScreenLayout.of(context);
  if (layout.isPortrait) {
    return FocusTraversalGroup(
      child: ListView(
        padding: EdgeInsets.symmetric(horizontal: layout.gutter, vertical: 24),
        children: [
          if (top != null) ...[top, const SizedBox(height: 40)],
          ...rows,
          if (bottom != null) ...[const SizedBox(height: 40), bottom],
        ],
      ),
    );
  }
  return Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(100, 20, 100, 20),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 860, child: FocusTraversalGroup(child: ListView(children: rows))),
        const SizedBox(width: 80),
        // Longer languages can need more than one screen's height.
        Expanded(child: SingleChildScrollView(child: pane)),
      ],
    ),
  );
}

/// Rows 12 apart.
List<Widget> spaced(List<Widget> rows) => [
      for (final (i, row) in rows.indexed) ...[if (i > 0) const SizedBox(height: 12), row],
    ];

class _MenuScreenState extends State<MenuScreen> {
  late final MenuLock _lock;

  /// The category whose row has focus, for the pane; null on the rest.
  MenuCategoryId? _focused;

  @override
  void initState() {
    super.initState();
    _lock = MenuLock(kid: HouseholdScope.read(context).current?.isKid ?? false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lock.menuRoute = ModalRoute.of(context);
  }

  @override
  void dispose() {
    _lock.dispose();
    super.dispose();
  }

  void _focus(MenuCategoryId? id, bool focused) {
    if (focused && _focused != id) setState(() => _focused = id);
  }

  @override
  Widget build(BuildContext context) {
    final household = HouseholdScope.of(context);
    final sleep = AppScope.sleepOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_lock, ?sleep, ?household.sharing?.channels, ?household.unlock]),
      builder: (context, _) => _build(context, sleep),
    );
  }

  Widget _build(BuildContext context, SleepTimer? sleep) {
    final household = HouseholdScope.of(context);
    final categories = menuCategories(context);
    final focusFirst = menuFocusFirst(context);
    void back() => Navigator.of(context).pop();
    var first = focusFirst;
    bool takeFirst() {
      final f = first;
      first = false;
      return f;
    }

    final rows = <Widget>[
      if (sleep != null)
        SettingsRow(
          key: MenuScreen.sleepKey,
          label: tr.sleepTimer,
          icon: Icons.bedtime,
          value: menuSleepValue(sleep),
          autofocus: takeFirst(),
          onFocusChanged: (f) => _focus(null, f),
          // A choice goes back to the TV.
          onPressed: () async {
            if (await showSleepPicker(context, sleep) && context.mounted) back();
          },
        ),
      if (household.profiles.length > 1)
        SettingsRow(
          key: MenuScreen.switchProfileKey,
          label: tr.switchProfile,
          icon: Icons.switch_account,
          autofocus: takeFirst(),
          onFocusChanged: (f) => _focus(null, f),
          onPressed: () {
            Navigator.of(context).popUntil((r) => r.isFirst);
            household.leave();
          },
        ),
    ];
    // The Play version's trial (play-unlock): outside the menu lock, so a
    // grown-up finds it from any profile; buying asks for the PIN there.
    // It takes the first focus only when it shows and nothing comes before it.
    final unlockShown = household.unlock?.value.offersUnlock ?? false;
    final unlock = UnlockMenuItem(autofocus: rows.isEmpty && unlockShown && focusFirst, onFocusChanged: (f) => _focus(null, f));
    if (rows.isEmpty && unlockShown) first = false;
    final categoryRows = [
      for (final category in categories)
        SettingsRow(
          key: category.key,
          label: category.label,
          icon: category.icon,
          chevron: true,
          badge: category.badge,
          locked: category.wholeLocked && _lock.locked,
          autofocus: takeFirst(),
          onFocusChanged: (f) => _focus(category.id, f),
          onPressed: _lock.guard(
            context,
            () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => MenuCategoryPage(id: category.id, lock: _lock))),
            needsPin: category.wholeLocked,
          ),
        ),
    ];
    final exit = PlatformInfo.isDesktop ? exitEntry() : null;
    final all = [
      ...spaced(rows),
      unlock,
      if (rows.isNotEmpty) const SizedBox(height: 12),
      ...spaced(categoryRows),
      if (exit != null) ...[
        const SizedBox(height: 12),
        SettingsRow(
          key: exit.key,
          label: exit.label,
          icon: exit.icon,
          danger: true,
          locked: _lock.locked,
          onFocusChanged: (f) => _focus(null, f),
          onPressed: _lock.guard(context, () => exit.action!(context, _lock)),
        ),
      ],
    ];
    final focusedCategory = categories.where((c) => c.id == _focused).firstOrNull;
    return TvPage(
      title: tr.menu,
      onBack: back,
      child: menuFrame(
        context,
        rows: all,
        pane: MenuPane(category: focusedCategory),
        top: const MenuPane(category: null),
      ),
    );
  }
}

/// The sleep timer's time left, while one is set.
String? menuSleepValue(SleepTimer sleep) {
  if (!sleep.armed) return null;
  final left = sleep.minutesLeft;
  if (sleep.choice.atProgramEnd || left == null) return tr.endOfThisProgram;
  return tr.menuSleepLeft(left);
}

/// A category's page (D1): its rows under their section headings, the
/// destructive ones last, and its pane beside them (after them upright).
class MenuCategoryPage extends StatelessWidget {
  const MenuCategoryPage({super.key, required this.id, required this.lock});

  final MenuCategoryId id;
  final MenuLock lock;

  @override
  Widget build(BuildContext context) {
    final household = HouseholdScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([lock, ?household.sharing?.channels]),
      builder: (context, _) {
        final category = menuCategories(context).where((c) => c.id == id).firstOrNull;
        if (category == null) return const SizedBox.shrink();
        final focusFirst = menuFocusFirst(context);
        Widget row(MenuEntry entry, bool autofocus) {
          if (entry.row case final build?) return build(context, lock);
          return SettingsRow(
            key: entry.key,
            label: entry.label,
            icon: entry.icon,
            value: entry.value,
            chevron: entry.page != null,
            badge: entry.badge,
            danger: entry.danger,
            locked: entry.needsPin && lock.locked,
            autofocus: autofocus,
            onPressed: lock.guard(context, () async {
              if (entry.page case final page?) {
                await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page()));
              } else {
                await entry.action?.call(context, lock);
              }
            }, needsPin: entry.needsPin),
          );
        }

        // Consecutive entries with the same heading make a section.
        final sections = <(String?, List<MenuEntry>)>[];
        for (final entry in category.entries) {
          if (sections.isNotEmpty && sections.last.$1 == entry.section) {
            sections.last.$2.add(entry);
          } else {
            sections.add((entry.section, [entry]));
          }
        }
        var first = focusFirst;
        final rows = [
          for (final (i, (title, entries)) in sections.indexed)
            SettingsSection(
              title: title,
              last: i == sections.length - 1,
              children: [
                for (final entry in entries)
                  row(entry, () {
                    final f = first;
                    first = false;
                    return f;
                  }()),
              ],
            ),
        ];
        return TvPage(
          title: category.label,
          onBack: () => Navigator.of(context).pop(),
          child: menuFrame(context, rows: rows, pane: MenuPane(category: category), bottom: MenuPane(category: category)),
        );
      },
    );
  }
}

/// The context pane (D6): about the focused category, or with none the
/// overview of who's watching, the media server and the library.
class MenuPane extends StatelessWidget {
  const MenuPane({super.key, required this.category});

  final MenuCategory? category;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final household = HouseholdScope.of(context);
    final profile = household.current;
    final g = context.guide;
    final session = app.session;
    final category = this.category;
    Text heading(String text) => Text(text, style: g.display(30, weight: FontWeight.w800, color: g.accent));

    final watching = [
      if (profile != null) ...[
        heading(tr.watching),
        const SizedBox(height: 12),
        Row(
          children: [
            ProfileAvatar(profile: profile, size: 72),
            const SizedBox(width: 20),
            Flexible(
              child: ServerText(profile.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: g.display(48, weight: FontWeight.w700)),
            ),
            if (profile.isKid) ...[
              const SizedBox(width: 16),
              Text(profile.rating.label, style: g.body(26, color: g.textDim)),
            ],
          ],
        ),
        const SizedBox(height: 48),
      ],
    ];
    final mediaServer = [
      heading(tr.mediaServer),
      const SizedBox(height: 12),
      if (session != null) ...[
        ServerText(session.userName, style: g.display(48, weight: FontWeight.w700)),
        Text([session.serverName, session.serverUrl].joinShown(' · '), style: g.body(24, color: g.textDim)),
      ],
      const SizedBox(height: 48),
    ];
    final counts = app.servers.multiple ? app.serverCounts() : const <String, ({int episodes, int movies, int songs})>{};
    final library = [
      heading(tr.libraryLabel),
      const SizedBox(height: 12),
      Text(
        [
          tr.countShows(app.library.series.length),
          tr.countEpisodes(app.library.episodes.length),
          tr.countMovies(app.library.movies.length),
          if (app.library.songs.isNotEmpty) tr.countSongs(app.library.songs.length),
          if (app.library.musicVideos.isNotEmpty) tr.countMusicVideos(app.library.musicVideos.length),
        ].joinShown(' · '),
        style: g.body(28),
      ),
      // A line per server (multi-server).
      for (final s in app.servers.multiple ? app.servers.ordered : const <ProfileServer>[])
        Text(
          tr.perServerStats(s.name, [
            // YouTube has channels, not episodes or movies.
            if (s.kind == ServerKind.youtube)
              tr.youTubeChannelCount(app.youTubeChannels.where((c) => c.youtube!.serverKey == s.key).length)
            else ...[
              tr.countEpisodes(counts[s.key]?.episodes ?? 0),
              tr.countMovies(counts[s.key]?.movies ?? 0),
              if ((counts[s.key]?.songs ?? 0) != 0) tr.countSongs(counts[s.key]!.songs),
            ],
            if (s.state != ServerState.ok) s.state.label,
          ].joinShown(' · ')),
          style: g.body(24, color: s.state == ServerState.ok ? g.textDim : g.nowLine),
        ),
      Text(
        app.refreshing
            ? app.syncStatus
            : app.syncError != null
                ? tr.lastRefreshFailed('${app.syncError}')
                : tr.updatedAt(formatDate(app.library.fetchedAt), formatTime(app.library.fetchedAt)),
        style: g.body(24, color: app.refreshing ? g.accent : app.syncError != null ? g.nowLine : g.textDim),
      ),
    ];
    final channels = [
      heading(tr.channels2),
      const SizedBox(height: 12),
      Text(
        [
          tr.countOnTheAir(app.channels.length),
          if (app.allChannels.length > app.channels.length) tr.countHidden(app.allChannels.length - app.channels.length),
          if (app.blocks.isNotEmpty) tr.countProgrammingBlocks(app.blocks.length),
        ].joinShown(' · '),
        style: g.body(28),
      ),
      const SizedBox(height: 48),
      heading(tr.commercials2),
      const SizedBox(height: 12),
      Text(
        [
          app.settings.commercialPlan.mode.label,
          if (app.settings.commercialPools.isEmpty) tr.noPoolsYet else tr.clips3(app.catalog.clipsFor(null).length),
        ].joinShown(' · '),
        style: g.body(28),
      ),
    ];
    final account = household.account;
    final children = switch (category?.id) {
      null => [...watching, ...mediaServer, ...library],
      MenuCategoryId.channels => channels,
      MenuCategoryId.servers => [...mediaServer, ...library],
      MenuCategoryId.profilesAccount => [
          ...watching,
          if (account != null)
            ListenableBuilder(
              listenable: account,
              builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                heading(tr.account.toUpperCase()),
                const SizedBox(height: 12),
                Text(switch (account.email) { final email? => tr.accountSignedInAs(email), null => tr.notSignedIn2 },
                    style: g.body(28)),
              ]),
            ),
        ],
      MenuCategoryId.system => [
          Text(tr.menuVersion(appVersion), style: g.body(28)),
        ],
      MenuCategoryId.pictureSound || MenuCategoryId.otherDevices => const <Widget>[],
    };
    return Column(
      key: ValueKey('menu-pane-${category?.id.name ?? 'overview'}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (category != null) ...[
          Text(category.description, style: g.body(28, color: g.textDim)),
          // What can be added, beside Add a server (servers-menu-default-colour D2).
          if (category.id == MenuCategoryId.servers) ...[
            const SizedBox(height: 16),
            Text(tr.serverKindsHelp, key: const ValueKey('server-kinds-help'), style: g.body(24, color: g.textDim)),
          ],
          if (children.isNotEmpty) const SizedBox(height: 40),
        ],
        ...children,
      ],
    );
  }
}

/// TV-friendly message with an OK button, for something that didn't work.
/// The title and message after Refresh library: what the scan found, or
/// why it failed.
(String, String) refreshReport(
    String? error, ({int shows, int episodes, int movies, int songs, int channels})? found, String? serverName) {
  if (error != null) return (tr.refreshFailed, error);
  if (found == null) return (tr.libraryRefreshed, tr.yourChannelsAre);
  final parts = [
    if (found.shows > 0) tr.newShows(found.shows),
    if (found.episodes > 0) tr.newEpisodes(found.episodes),
    if (found.movies > 0) tr.newMovies(found.movies),
    if (found.songs > 0) tr.newSongs(found.songs),
    if (found.channels > 0) tr.newChannels(found.channels),
  ];
  if (parts.isEmpty) {
    return (
      tr.nothingNew,
      serverName == null ? tr.yourServerHasNothingNew : tr.serverHasNothingNew(serverName),
    );
  }
  final list = joinNames(parts);
  return (tr.libraryRefreshed, tr.foundNewPrograms(list));
}

Future<void> showMessage(BuildContext context, {required String title, required String message}) => showDialog<void>(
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
              width: dialogWidth(context, 820, padding: dialogPadding(context)),
              child: dialogBody(context, Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: g.display(48, weight: FontWeight.w800)),
                  const SizedBox(height: 16),
                  Text(message, style: g.body(28, color: g.nowLine)),
                  const SizedBox(height: 40),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TvButton(label: tr.ok, autofocus: true, onPressed: () => Navigator.pop(context)),
                  ),
                ],
              )),
            ),
          ),
        );
      },
    );

/// TV-friendly yes/no dialog. Defaults focus to Cancel so OK-mashing is safe.
Future<bool> confirm(BuildContext context,
    {required String title, required String message, required String action}) async {
  final result = await showDialog<bool>(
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
            width: dialogWidth(context, 820, padding: dialogPadding(context)),
            child: dialogBody(context, Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: g.display(48, weight: FontWeight.w800)),
                const SizedBox(height: 16),
                Text(message, style: g.body(28, color: g.textDim)),
                const SizedBox(height: 40),
                ButtonRow(
                  children: [
                    TvButton(label: tr.cancel, autofocus: true, onPressed: () => Navigator.pop(context, false)),
                    TvButton(label: action, danger: true, onPressed: () => Navigator.pop(context, true)),
                  ],
                ),
              ],
            )),
          ),
        ),
      );
    },
  );
  return result ?? false;
}
