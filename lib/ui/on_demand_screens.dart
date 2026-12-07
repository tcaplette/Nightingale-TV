import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_scope.dart';
import '../app_state.dart';
import '../channels/channel.dart';
import '../channels/channel_generator.dart' show decadeName;
import '../channels/schedule.dart';
import '../l10n/generated_names.dart' show displayDecade, displayGenre;
import '../l10n/tr.dart';
import '../library/library_index.dart';
import '../ondemand/on_demand_catalog.dart';
import '../ondemand/on_demand_history.dart';
import '../ondemand/on_demand_offer.dart';
import '../ondemand/on_demand_schedule.dart';
import '../ondemand/show_progress.dart';
import '../playback/tuner.dart';
import '../server/media_server.dart';
import '../theme/tv_theme.dart';
import 'format.dart';
import 'widgets/destination_switch.dart';
import 'widgets/screen_layout.dart';
import 'widgets/side_scroll_row.dart';
import 'widgets/tv_focus.dart';
import 'widgets/server_text.dart';

/// The page an on-demand viewing was started from (on-demand D4): Back from
/// playback shows it again.
sealed class OnDemandRef {
  const OnDemandRef();
}

class ShowRef extends OnDemandRef {
  const ShowRef(this.seriesKey);
  final String seriesKey;
}

class MovieRef extends OnDemandRef {
  const MovieRef(this.itemId);
  final String itemId;
}

/// The page for [item]: its show's, or the movie's.
OnDemandRef refOf(MediaEntry item) =>
    item.kind == MediaKind.episode && item.seriesKey != null ? ShowRef(item.seriesKey!) : MovieRef(item.id);

/// Plays on demand for the pages (the TV screen): it goes back to the
/// picture and plays.
abstract interface class OnDemandHost {
  /// The TV screen showing, if any.
  static OnDemandHost? current;

  /// Plays [start] (and what follows it) from [at], started from [from]'s page.
  Future<void> playOnDemand(MediaEntry start, {Duration at, required OnDemandRef from});

  /// A page shown over on-demand viewing was left with Back: on demand ends
  /// and the channel comes back at its live point.
  Future<void> leaveOnDemandPage();
}

/// Plays [item] from [at] on demand, from [from]'s page.
Future<void> playOnDemandFrom(BuildContext context, MediaEntry item, {Duration at = Duration.zero, OnDemandRef? from}) async {
  final ref = from ?? refOf(item);
  final host = OnDemandHost.current;
  if (host != null) return host.playOnDemand(item, at: at, from: ref);
  // No TV screen (a test, or the app starting): the tuner plays it.
  final app = AppScope.read(context);
  final tuner = AppScope.tunerOf(context);
  Navigator.of(context).popUntil((r) => r.isFirst);
  await tuner.playOnDemand(OnDemandSchedule(items: OnDemandSchedule.itemsFrom(app.library, item), anchor: DateTime.now()), at: at);
}

/// Opens [ref]'s page. [after]: More of this show, for the episode on screen
/// (its main button plays the next one). [overPlayback]: shown over on-demand
/// viewing, so Back ends it.
Future<void> openOnDemandPage(BuildContext context, OnDemandRef ref, {MediaEntry? after, bool overPlayback = false}) {
  final app = AppScope.read(context);
  final Widget page = switch (ref) {
    ShowRef(:final seriesKey) => ShowPage(seriesKey: seriesKey, after: after, overPlayback: overPlayback),
    MovieRef(:final itemId) => MoviePage(itemId: itemId, overPlayback: overPlayback),
  };
  // Kid limits: what the profile's index doesn't hold isn't reachable.
  if (ref is MovieRef && app.library[ref.itemId] == null) return Future.value();
  return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

/// Opens the On Demand screen.
Future<void> openOnDemandScreen(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const OnDemandScreen()));

/// "S3 E6".
String episodeCode(MediaEntry e) => [if (e.season != null) 'S${e.season}', if (e.episode != null) 'E${e.episode}'].join(' ');

/// "S3 E6 Title" for the Next card and lists.
String episodeLine(MediaEntry e) {
  final code = episodeCode(e);
  return code.isEmpty ? e.title : '$code ${e.title}';
}

/// An item's (or a show's) poster from its server, or its name on a plain
/// tile.
class OnDemandPoster extends StatelessWidget {
  const OnDemandPoster({super.key, required this.id, required this.name, required this.width, required this.height});

  final String id;
  final String name;
  final double width, height;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final client = AppScope.read(context).clientOf(id);
    final placeholder = Container(
      width: width,
      height: height,
      color: g.cell,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12),
      child: ServerText(name, textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: g.display(24, weight: FontWeight.w700)),
    );
    if (client == null) return placeholder;
    return Image.network(
      client.imageUri(id, ImageKind.primary, maxHeight: (height * 1.5).round()).toString(),
      key: ValueKey(id),
      headers: client.authHeaders,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}

// ---- The On Demand screen (on-demand D4) -------------------------------------------

class OnDemandScreen extends StatefulWidget {
  const OnDemandScreen({super.key});

  @override
  State<OnDemandScreen> createState() => _OnDemandScreenState();
}

class _OnDemandScreenState extends State<OnDemandScreen> {
  final _search = TextEditingController();
  OnDemandKind _kind = OnDemandKind.all;
  String? _genre;
  int? _decade;
  late OnDemandCatalog _catalog;
  LibraryIndex? _library;

  /// Each landscape row's sideways scroll, for its pointer arrows.
  final _rowScroll = {for (final k in OnDemandRowKind.values) k: ScrollController()};

  /// Each row's See all: Up from any of the row's tiles goes there first.
  final _seeAllNode = {for (final k in OnDemandRowKind.values) k: FocusNode(debugLabel: 'see all ${k.name}')};

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    for (final c in _rowScroll.values) {
      c.dispose();
    }
    for (final n in _seeAllNode.values) {
      n.dispose();
    }
    super.dispose();
  }

  Future<T?> _pick<T>(String title, List<(T?, String)> options, T? current) async {
    final picked = await showDialog<(T?,)>(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) {
        final g = context.guide;
        return Dialog(
          backgroundColor: g.panel,
          child: Padding(
            padding: EdgeInsets.all(dialogPadding(context, 40)),
            child: SizedBox(
              width: dialogWidth(context, 640, padding: dialogPadding(context, 40)),
              height: 640,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(title, style: g.display(40, weight: FontWeight.w800)),
                const SizedBox(height: 20),
                Expanded(
                  child: ListView(children: [
                    for (final (value, label) in options)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TvToggle(
                          label: label,
                          on: value == current,
                          radio: true,
                          autofocus: value == current,
                          onPressed: () => Navigator.pop(context, (value,)),
                        ),
                      ),
                  ]),
                ),
              ]),
            ),
          ),
        );
      },
    );
    return picked == null ? current : picked.$1;
  }

  Future<void> _pickGenre() async {
    final genre = await _pick<String>(
        tr.genres, [(null, tr.anyGenre), for (final g in _catalog.genres) (g, displayGenre(g))], _genre);
    if (mounted) setState(() => _genre = genre);
  }

  Future<void> _pickDecade() async {
    final decade = await _pick<int>(
        tr.anyDecade, [(null, tr.anyDecade), for (final d in _catalog.decades) (d, displayDecade(decadeName(d)))], _decade);
    if (mounted) setState(() => _decade = decade);
  }

  OnDemandFilters get _filters => (kind: _kind, genre: _genre, decade: _decade, search: _search.text);

  void _seeAll(OnDemandRowKind row) =>
      unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OnDemandGridPage(row: row, filters: _filters))));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (!identical(_library, app.library)) {
      _library = app.library;
      _catalog = OnDemandCatalog(app.library);
    }
    final layout = ScreenLayout.of(context);
    final g = context.guide;
    final filters = _filters;
    final rows = [
      for (final kind in OnDemandRowKind.values) (kind: kind, entries: onDemandRowEntries(app, _catalog, kind, filters)),
    ].where((r) => r.entries.isNotEmpty).toList();
    // The screen's first tile takes focus when it opens.
    final firstRow = rows.firstOrNull?.kind;
    List<Widget> tiles(OnDemandRowKind kind, List<Object> entries) => [
          for (final (i, e) in entries.indexed) onDemandTile(context, _catalog, e, first: i == 0 && kind == firstRow),
        ];
    final filterBar = Wrap(spacing: 16, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (final (kind, label) in [(OnDemandKind.all, tr.all), (OnDemandKind.shows, tr.shows3), (OnDemandKind.movies, tr.movies)])
        TvToggle(label: label, on: _kind == kind, radio: true, onPressed: () => setState(() => _kind = kind)),
      TvButton(label: _genre == null ? tr.anyGenre : displayGenre(_genre!), icon: Icons.theater_comedy, onPressed: _pickGenre),
      TvButton(
          label: _decade == null ? tr.anyDecade : displayDecade(decadeName(_decade!)),
          icon: Icons.calendar_month,
          onPressed: _pickDecade),
      SizedBox(width: layout.isPortrait ? double.infinity : 520, child: TvTextField(controller: _search, label: tr.search, hint: tr.searchTitles)),
    ]);
    final empty = Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Text(_catalog.isEmpty ? tr.nothingOnDemand : tr.nothingMatches, style: g.display(32, color: g.textDim)),
    );
    Widget heading(OnDemandRowKind kind, int count) =>
        Text(onDemandRowHeading(kind, count), style: g.display(34, weight: FontWeight.w800, color: g.accent));
    // Guide is where the screen was opened from (the guide, or the portrait
    // watch screen): choosing it goes back, as Back does.
    void destination(Destination d) {
      if (d == Destination.guide) Navigator.of(context).pop();
    }
    return TvPage(
      title: tr.onDemandTitle,
      onBack: () => Navigator.of(context).pop(),
      heading: DestinationSwitch(selected: Destination.onDemand, focusable: true, onSelect: destination),
      bottom: layout.isPortrait ? DestinationBar(selected: Destination.onDemand, onSelect: destination) : null,
      child: layout.isPortrait
          ? ListView(
              padding: layout.pagePadding(EdgeInsets.zero),
              children: [
                filterBar,
                if (rows.isEmpty) empty,
                for (final (:kind, :entries) in rows) ...[
                  const SizedBox(height: 28),
                  heading(kind, entries.length),
                  const SizedBox(height: 12),
                  for (final t in tiles(kind, entries)) Padding(padding: const EdgeInsets.only(bottom: 12), child: t),
                ],
              ],
            )
          : ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(80, 32, 80, 40),
              children: [
                filterBar,
                if (rows.isEmpty) empty,
                for (final (:kind, :entries) in rows) ...[
                  const SizedBox(height: 28),
                  // See all, when the row's tiles are wider than the row.
                  LayoutBuilder(
                    builder: (context, box) => Row(children: [
                      Expanded(child: heading(kind, entries.length)),
                      if (entries.length * _Tile.step - _Tile.gap > box.maxWidth)
                        TvButton(
                            key: ValueKey('see-all:${kind.name}'),
                            focusNode: _seeAllNode[kind],
                            label: tr.seeAll,
                            icon: Icons.grid_view,
                            onPressed: () => _seeAll(kind)),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  // Up from any tile goes to the row's own See all first,
                  // where it has one: the row scrolls to keep focus in the
                  // middle, so no tile need be under it.
                  Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onKeyEvent: (_, event) {
                      final seeAll = _seeAllNode[kind]!;
                      if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.arrowUp && seeAll.context != null) {
                        seeAll.requestFocus();
                        return KeyEventResult.handled;
                      }
                      return KeyEventResult.ignored;
                    },
                    child: SizedBox(
                    height: _Tile.height + 16,
                    child: SideScrollRow(
                      controller: _rowScroll[kind]!,
                      child: Builder(builder: (context) {
                        final shown = tiles(kind, entries);
                        return ListView.separated(
                          key: ValueKey('row:${kind.name}'),
                          controller: _rowScroll[kind],
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: shown.length,
                          separatorBuilder: (_, _) => const SizedBox(width: _Tile.gap),
                          itemBuilder: (_, i) => shown[i],
                        );
                      }),
                    ),
                  ),
                  ),
                ],
              ],
            ),
    );
  }
}

/// The On Demand screen's rows, in order.
enum OnDemandRowKind { continueWatching, shows, movies }

/// The On Demand screen's filters, which a row's grid keeps.
typedef OnDemandFilters = ({OnDemandKind kind, String? genre, int? decade, String search});

/// What [kind]'s row holds with [filters]: [ContinueItem]s for Continue
/// watching (shown only with no filter set), else [OnDemandTitle]s.
List<Object> onDemandRowEntries(AppState app, OnDemandCatalog catalog, OnDemandRowKind kind, OnDemandFilters filters) {
  if (kind == OnDemandRowKind.continueWatching) {
    final filtering =
        filters.kind != OnDemandKind.all || filters.genre != null || filters.decade != null || filters.search.trim().isNotEmpty;
    return filtering ? const [] : app.onDemandHistory.continueWatching(app.library);
  }
  final shown = catalog.filtered(kind: filters.kind, genre: filters.genre, decade: filters.decade, search: filters.search);
  return kind == OnDemandRowKind.shows ? shown.shows : shown.movies;
}

/// "Movies · 45": a row's name and how many titles it holds.
String onDemandRowHeading(OnDemandRowKind kind, int count) => tr.onDemandRowHeading(
    switch (kind) {
      OnDemandRowKind.continueWatching => tr.continueWatching,
      OnDemandRowKind.shows => tr.shows3,
      OnDemandRowKind.movies => tr.movies,
    },
    count);

/// [entry]'s tile, a title (it opens its page) or a Continue watching item
/// (it plays from where it was left); the [first] of a screen takes focus.
Widget onDemandTile(BuildContext context, OnDemandCatalog catalog, Object entry, {bool first = false}) {
  switch (entry) {
    case OnDemandTitle t:
      return _Tile(
        key: ValueKey('od:${t.id}'),
        autofocus: first,
        artworkId: t.artworkId,
        title: t.name,
        detail: [if (t.year != null) '${t.year}'].join(),
        onPressed: () => unawaited(openOnDemandPage(context, t.isShow ? ShowRef(t.id) : MovieRef(t.id))),
      );
    case ContinueItem c:
      final item = c.item;
      final episode = item.kind == MediaKind.episode;
      return _Tile(
        key: ValueKey('cw:${item.id}'),
        autofocus: first,
        artworkId: episode ? (catalog.byId(item.seriesKey ?? '')?.artworkId ?? item.id) : item.id,
        title: episode ? item.seriesName ?? item.title : item.title,
        detail: episode ? episodeCode(item) : (c.position > Duration.zero ? tr.minutesLeft((item.runtime - c.position).inMinutes) : ''),
        progress: item.runtime > Duration.zero ? c.position.inMilliseconds / item.runtime.inMilliseconds : 0,
        onPressed: () => unawaited(playOnDemandFrom(context, item, at: c.position)),
      );
  }
  throw ArgumentError.value(entry, 'entry');
}

// ---- A row's grid (on-demand "On Demand grid") ----------------------------------------------

/// Every title of the On Demand screen's [row], with the [filters] it had,
/// in rows that scroll up and down. It follows library changes.
class OnDemandGridPage extends StatefulWidget {
  const OnDemandGridPage({super.key, required this.row, required this.filters});

  final OnDemandRowKind row;
  final OnDemandFilters filters;

  @override
  State<OnDemandGridPage> createState() => _OnDemandGridPageState();
}

class _OnDemandGridPageState extends State<OnDemandGridPage> {
  late OnDemandCatalog _catalog;
  LibraryIndex? _library;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (!identical(_library, app.library)) {
      _library = app.library;
      _catalog = OnDemandCatalog(app.library);
    }
    final layout = ScreenLayout.of(context);
    final entries = onDemandRowEntries(app, _catalog, widget.row, widget.filters);
    Widget tile(int i) => onDemandTile(context, _catalog, entries[i], first: i == 0);
    return TvPage(
      title: onDemandRowHeading(widget.row, entries.length),
      onBack: () => Navigator.of(context).pop(),
      child: layout.isPortrait
          ? ListView.separated(
              padding: layout.pagePadding(EdgeInsets.zero),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, i) => tile(i),
            )
          : LayoutBuilder(builder: (context, box) {
              const padding = EdgeInsetsDirectional.fromSTEB(80, 32, 80, 40);
              final columns = max(1, (box.maxWidth - padding.horizontal + _Tile.gap) ~/ _Tile.step);
              return GridView.builder(
                padding: padding,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisExtent: _Tile.height + 16,
                  crossAxisSpacing: _Tile.gap,
                  mainAxisSpacing: 12,
                ),
                itemCount: entries.length,
                itemBuilder: (_, i) => Align(alignment: AlignmentDirectional.topStart, child: tile(i)),
              );
            }),
    );
  }
}

/// A poster tile with its title under it; in portrait, a list row.
class _Tile extends StatelessWidget {
  const _Tile(
      {super.key,
      required this.artworkId,
      required this.title,
      required this.detail,
      required this.onPressed,
      this.progress = 0,
      this.autofocus = false});

  static const width = 220.0, posterHeight = 330.0, height = posterHeight + 100;

  /// The space between tiles in a row, and a tile's step along it (its
  /// width, its 6-unit padding each side, and the gap).
  static const gap = 20.0, step = width + 12 + gap;

  final String artworkId;
  final String title;
  final String detail;
  final double progress;
  final VoidCallback onPressed;

  /// Focused when the screen opens (D-pad), as the first tile.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final portrait = ScreenLayout.of(context).isPortrait;
    return TvFocusable(
      autofocus: autofocus,
      onPressed: onPressed,
      builder: (context, focused) {
        final poster = Stack(children: [
          OnDemandPoster(id: artworkId, name: title, width: portrait ? 96 : width, height: portrait ? 144 : posterHeight),
          if (progress > 0)
            PositionedDirectional(
                start: 0,
                end: 0,
                bottom: 0,
                // The track dark, so a few minutes in doesn't read as the whole.
                child: LinearProgressIndicator(
                    value: progress.clamp(0, 1), minHeight: 8, color: g.accent, backgroundColor: Colors.black.withValues(alpha: 0.7))),
        ]);
        final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(title, maxLines: portrait ? 2 : 1, overflow: TextOverflow.ellipsis, style: g.display(26, weight: FontWeight.w700, color: focused ? g.onFocus : g.text)),
          if (detail.isNotEmpty)
            ServerText(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: g.body(22, color: focused ? g.onFocus : g.textDim)),
        ]);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: portrait ? null : width + 12,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: focused ? g.focus : Colors.transparent,
            borderRadius: BorderRadius.circular(g.radius),
            border: Border.all(color: focused ? Colors.white : Colors.transparent, width: 3),
          ),
          child: portrait
              ? Row(children: [ClipRRect(borderRadius: BorderRadius.circular(g.radius), child: poster), const SizedBox(width: 20), Expanded(child: text)])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ClipRRect(borderRadius: BorderRadius.circular(g.radius), child: poster),
                  const SizedBox(height: 8),
                  text,
                ]),
        );
      },
    );
  }
}

// ---- Watch status for a page (on-demand D5) -------------------------------------------

/// [episodes]' marks as the page shows them: the index's play counts at
/// once, then the server's (or share's) answer while "Update watch status" is
/// on, else this device's history. This device's own recent viewings count
/// over an answer that may not have them yet.
class _Marks extends ChangeNotifier {
  _Marks(this.app, this.episodes, {this.seriesKey}) {
    progress = {...indexProgress(episodes), ..._local(all: !app.settings.playback.reportPlayback)};
    if (app.settings.playback.reportPlayback) unawaited(_load());
  }

  final AppState app;
  final List<MediaEntry> episodes;
  final String? seriesKey;
  Map<String, EpisodeProgress> progress = {};
  bool disposed = false;

  /// This device's history: all of it, or what it saw in the last 6 hours.
  Map<String, EpisodeProgress> _local({required bool all}) {
    final recent = DateTime.now().subtract(const Duration(hours: 6));
    final h = app.onDemandHistory;
    return {
      for (final e in localProgress(h, episodes).entries)
        if (all || h.markOf(e.key)!.at.isAfter(recent)) e.key: e.value,
    };
  }

  Future<void> _load() async {
    Map<String, EpisodeProgress> answer;
    if (seriesKey case final key?) {
      answer = await serverShowProgress(app, key);
    } else {
      answer = {};
      for (final e in episodes) {
        final pick = app.copyToPlay(e);
        if (pick == null) continue;
        try {
          final resume = await pick.client.resumePoint(pick.item.id).timeout(const Duration(seconds: 10));
          answer[e.id] = (played: e.playCount > 0 && resume == Duration.zero, resume: resume, last: null);
        } on Object catch (err) {
          debugPrint('Resume point of ${e.id} unread: $err');
        }
      }
    }
    if (disposed) return;
    progress = {...indexProgress(episodes), ...answer, ..._local(all: false)};
    notifyListeners();
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}

/// The Back of a page: over on-demand viewing it ends that viewing.
void _pageBack(BuildContext context, bool overPlayback) {
  if (overPlayback && OnDemandHost.current != null) {
    unawaited(OnDemandHost.current!.leaveOnDemandPage());
  } else {
    Navigator.of(context).pop();
  }
}

/// Resume or Play from the start, for an item with a resume point.
Future<void> _resumeOrStart(BuildContext context, MediaEntry item, Duration resume, OnDemandRef from) async {
  final choice = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black87,
    builder: (context) {
      final g = context.guide;
      return Dialog(
        backgroundColor: g.panel,
        child: Padding(
          padding: EdgeInsets.all(dialogPadding(context)),
          child: SizedBox(
            width: dialogWidth(context, 760, padding: dialogPadding(context)),
            child: dialogBody(
                context,
                Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ServerText(item.kind == MediaKind.episode ? episodeLine(item) : item.title,
                      style: g.display(40, weight: FontWeight.w800), maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 32),
                  TvButton(
                      label: '${tr.resume} · ${formatClockSpan(resume)}',
                      icon: Icons.play_arrow,
                      expand: true,
                      autofocus: true,
                      onPressed: () => Navigator.pop(context, true)),
                  const SizedBox(height: 18),
                  TvButton(label: tr.playFromTheStart, icon: Icons.replay, expand: true, onPressed: () => Navigator.pop(context, false)),
                ])),
          ),
        ),
      );
    },
  );
  if (choice == null || !context.mounted) return;
  await playOnDemandFrom(context, item, at: choice ? resume : Duration.zero, from: from);
}

// ---- The show page --------------------------------------------------------------------

class ShowPage extends StatefulWidget {
  const ShowPage({super.key, required this.seriesKey, this.after, this.overPlayback = false});

  final String seriesKey;

  /// More of this show: the episode on screen, so the main button plays the
  /// one after it.
  final MediaEntry? after;
  final bool overPlayback;

  @override
  State<ShowPage> createState() => _ShowPageState();
}

class _ShowPageState extends State<ShowPage> {
  late final AppState _app = AppScope.read(context);
  late final List<MediaEntry> _episodes = OnDemandSchedule.showEpisodes(_app.library, widget.seriesKey);
  late final SeriesEntry? _series = _app.library.series.where((s) => s.key == widget.seriesKey).firstOrNull;
  late final _marks = _Marks(_app, _episodes, seriesKey: widget.seriesKey)..addListener(_changed);
  int? _season;

  /// The viewer picked a season tab: the tabs no longer follow the main
  /// button.
  bool _seasonPicked = false;

  /// The main button's episode. The first marks are the index's play
  /// counts, which don't say when; the server's (or share's) answer says
  /// which episode was watched most recently, so it's worked out again then.
  ({MediaEntry episode, Duration resume})? _main;

  ({MediaEntry episode, Duration resume})? _next() =>
      nextToPlay(_episodes, _marks.progress, after: widget.after) ??
      (widget.after == null ? null : nextToPlay(_episodes, _marks.progress));

  void _changed() => setState(() {
        _main = _next();
        if (!_seasonPicked) _season = _main?.episode.season ?? _season;
      });

  @override
  void dispose() {
    _marks.dispose();
    super.dispose();
  }

  Duration _resumeOf(MediaEntry e) {
    final p = _marks.progress[e.id];
    return p == null || p.played ? Duration.zero : p.resume;
  }

  List<int?> get _seasons {
    final seasons = {for (final e in _episodes) e.season}.toList();
    // Specials last.
    seasons.sort((a, b) => (a == 0 ? 1 << 20 : a ?? 1 << 21).compareTo(b == 0 ? 1 << 20 : b ?? 1 << 21));
    return seasons;
  }

  void _play(MediaEntry e) {
    final resume = _resumeOf(e);
    if (resume > Duration.zero) {
      unawaited(_resumeOrStart(context, e, resume, ShowRef(widget.seriesKey)));
    } else {
      unawaited(playOnDemandFrom(context, e, from: ShowRef(widget.seriesKey)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final layout = ScreenLayout.of(context);
    final name = _series?.name ?? _episodes.firstOrNull?.seriesName ?? '';
    _main ??= _next();
    final main = _main;
    final seasons = _seasons;
    _season ??= main?.episode.season ?? seasons.firstOrNull;
    final shown = [for (final e in _episodes) if (e.season == _season) e];
    final mainButton = main == null
        ? TvButton(label: tr.allWatched, icon: Icons.check, autofocus: true, onPressed: () => _play(_episodes.first))
        : TvButton(
            label: main.resume > Duration.zero
                ? tr.resumeCode(episodeCode(main.episode))
                : tr.playNextCode(episodeCode(main.episode)),
            icon: Icons.play_arrow,
            autofocus: true,
            onPressed: () => unawaited(playOnDemandFrom(context, main.episode, at: main.resume, from: ShowRef(widget.seriesKey))),
          );
    final header = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(g.radius),
        child: OnDemandPoster(
            id: _series?.id ?? _episodes.first.id, name: name, width: layout.isPortrait ? 160 : 240, height: layout.isPortrait ? 240 : 360),
      ),
      const SizedBox(width: 36),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ServerText(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: g.display(52, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text([if (_series?.year != null) '${_series!.year}', ...?_series?.genres.map(displayGenre)].joinShown(' · '),
              style: g.body(26, weight: FontWeight.w600, color: g.accent)),
          const SizedBox(height: 12),
          ServerText(_episodes.map((e) => e.overview).nonNulls.firstOrNull ?? '',
              maxLines: 3, overflow: TextOverflow.ellipsis, style: g.body(25, color: g.textDim)),
          const SizedBox(height: 20),
          Wrap(spacing: 20, runSpacing: 16, children: [
            mainButton,
            if (main != null && PlayOnLiveTv.offered(context)) PlayOnLiveTv(item: main.episode),
          ]),
        ]),
      ),
    ]);
    final tabs = Wrap(spacing: 14, runSpacing: 14, children: [
      for (final s in seasons)
        TvToggle(
          label: s == 0 ? tr.specials : tr.seasonNumber(s ?? 1),
          on: s == _season,
          radio: true,
          onPressed: () => setState(() {
            _season = s;
            _seasonPicked = true;
          }),
        ),
    ]);
    return TvPage(
      title: name,
      onBack: () => _pageBack(context, widget.overPlayback),
      child: ListView(
        padding: layout.pagePadding(const EdgeInsetsDirectional.fromSTEB(80, 32, 80, 40)),
        children: [
          header,
          const SizedBox(height: 32),
          if (seasons.length > 1) ...[tabs, const SizedBox(height: 20)],
          for (final e in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _EpisodeRow(episode: e, progress: _marks.progress[e.id], onPressed: () => _play(e)),
            ),
        ],
      ),
    );
  }
}

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({required this.episode, required this.progress, required this.onPressed});

  final MediaEntry episode;
  final EpisodeProgress? progress;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final p = progress;
    final part = p != null && !p.played && p.resume > Duration.zero && episode.runtime > Duration.zero
        ? p.resume.inMilliseconds / episode.runtime.inMilliseconds
        : null;
    return TvFocusable(
      key: ValueKey('ep:${episode.id}'),
      onPressed: onPressed,
      builder: (context, focused) {
        final fg = focused ? g.onFocus : g.text;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(
            color: focused ? g.focus : g.cell,
            borderRadius: BorderRadius.circular(g.radius),
            border: Border.all(color: focused ? Colors.white : g.cellBorder, width: 2),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              SizedBox(
                  width: 90,
                  child: Text(episode.episode == null ? '' : 'E${episode.episode}',
                      style: g.display(28, weight: FontWeight.w800, color: focused ? g.onFocus : g.accent))),
              Expanded(
                child: ServerText(episode.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: g.display(28, weight: FontWeight.w600, color: fg)),
              ),
              const SizedBox(width: 16),
              Text(formatClockSpan(episode.runtime), style: g.body(24, color: focused ? g.onFocus : g.textDim)),
              const SizedBox(width: 16),
              if (p?.played ?? false)
                Semantics(label: tr.watched, child: Icon(Icons.check_circle, size: 32, color: focused ? g.onFocus : g.accent))
              else
                const SizedBox(width: 32),
            ]),
            if (part != null) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                  value: part.clamp(0, 1),
                  minHeight: 6,
                  color: focused ? g.onFocus : g.accent,
                  backgroundColor: (focused ? g.onFocus : g.accent).withValues(alpha: 0.25)),
            ],
          ]),
        );
      },
    );
  }
}

// ---- The movie page --------------------------------------------------------------------

class MoviePage extends StatefulWidget {
  const MoviePage({super.key, required this.itemId, this.overPlayback = false});

  final String itemId;
  final bool overPlayback;

  @override
  State<MoviePage> createState() => _MoviePageState();
}

class _MoviePageState extends State<MoviePage> {
  late final AppState _app = AppScope.read(context);
  late final MediaEntry _movie = _app.library[widget.itemId]!;
  late final _marks = _Marks(_app, [_movie])..addListener(() => setState(() {}));

  @override
  void dispose() {
    _marks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final layout = ScreenLayout.of(context);
    final p = _marks.progress[_movie.id];
    final resume = p == null || p.played ? Duration.zero : p.resume;
    final ref = MovieRef(_movie.id);
    return TvPage(
      title: _movie.title,
      onBack: () => _pageBack(context, widget.overPlayback),
      child: ListView(
        padding: layout.pagePadding(const EdgeInsetsDirectional.fromSTEB(80, 40, 80, 40)),
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(g.radius),
              child: OnDemandPoster(
                  id: _movie.id, name: _movie.title, width: layout.isPortrait ? 200 : 320, height: layout.isPortrait ? 300 : 480),
            ),
            const SizedBox(width: 40),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ServerText(_movie.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: g.display(56, weight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text([if (_movie.year != null) '${_movie.year}', ..._movie.genres.map(displayGenre), formatClockSpan(_movie.runtime)].joinShown(' · '),
                    style: g.body(26, weight: FontWeight.w600, color: g.accent)),
                const SizedBox(height: 16),
                ServerText(_movie.overview ?? '', maxLines: 6, overflow: TextOverflow.ellipsis, style: g.body(26, color: g.textDim)),
                const SizedBox(height: 28),
                Wrap(spacing: 20, runSpacing: 16, children: [
                  TvButton(
                    label: resume > Duration.zero ? '${tr.resume} · ${formatClockSpan(resume)}' : tr.play,
                    icon: Icons.play_arrow,
                    autofocus: true,
                    onPressed: () => unawaited(playOnDemandFrom(context, _movie, at: resume, from: ref)),
                  ),
                  if (resume > Duration.zero)
                    TvButton(
                        label: tr.playFromTheStart,
                        icon: Icons.replay,
                        onPressed: () => unawaited(playOnDemandFrom(context, _movie, from: ref))),
                  if (PlayOnLiveTv.offered(context)) PlayOnLiveTv(item: _movie),
                ]),
              ]),
            ),
          ]),
        ],
      ),
    );
  }
}

// ---- Play on Live TV (lineup-export, on-demand D9) -------------------------------------------

/// Queues [item] (a show from that episode, or a movie) on the profile's On
/// Demand export channel: offered while the profile is exported (the
/// desktop app). Says where it went, and that everyone shares the queue.
class PlayOnLiveTv extends StatefulWidget {
  const PlayOnLiveTv({super.key, required this.item});

  final MediaEntry item;

  /// Whether the profile on screen is exported.
  static bool offered(BuildContext context) {
    final household = HouseholdScope.of(context);
    final id = household.current?.id;
    return id != null && (household.export?.settings.isExported(id) ?? false);
  }

  @override
  State<PlayOnLiveTv> createState() => _PlayOnLiveTvState();
}

class _PlayOnLiveTvState extends State<PlayOnLiveTv> {
  String? _done;

  Future<void> _queue() async {
    final app = AppScope.read(context);
    final queue = await app.queueOnDemand(widget.item);
    if (!mounted || queue == null) return;
    setState(() => _done = tr.queuedOnDemandChannel(app.onDemandExportChannel(app.channels).number));
  }

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      TvButton(key: const ValueKey('play-on-live-tv'), label: tr.playOnLiveTv, icon: Icons.live_tv, onPressed: _queue),
      if (_done case final done?) ...[
        const SizedBox(height: 10),
        Text(done, style: g.body(24, weight: FontWeight.w700, color: g.accent)),
        Text(tr.onDemandSameQueue, style: g.body(22, color: g.textDim)),
      ],
    ]);
  }
}

// ---- The guide's program card (on-demand D3) ------------------------------------------------

/// [program] on [channel]'s card: Watch channel, and for a library episode or
/// movie, Play this episode (Play movie) and More of this show. Live,
/// YouTube and music programs get only Watch channel.
Future<void> showProgramCard(BuildContext context,
    {required Channel channel, required ScheduledProgram program, required VoidCallback onWatchChannel, bool inParty = false}) async {
  final app = AppScope.read(context);
  final item = program.isMusicHour ? null : program.item;
  // What the profile's index holds (kid limits), and not in a party.
  final onDemand = !inParty && !channel.isLive && !channel.isYouTube && playableOnDemand(item) && app.library[item!.id] != null;
  final action = await showDialog<String>(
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
            width: dialogWidth(context, 1100, padding: dialogPadding(context)),
            child: dialogBody(
              context,
              Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ServerText(program.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: g.display(52, weight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                  [
                    if (!program.isMusicHour && program.item != null) program.subtitle,
                    formatRange(program.start, program.end),
                    '${channel.number} ${channel.displayName}',
                  ].joinShown('    '),
                  style: g.body(28, weight: FontWeight.w600, color: g.accent),
                ),
                const SizedBox(height: 16),
                if (item?.overview case final overview? when overview.isNotEmpty)
                  Text(overview, maxLines: 5, overflow: TextOverflow.ellipsis, style: g.body(26, color: g.textDim)),
                const SizedBox(height: 32),
                // One under another, at full width: they fit in every
                // language, and Down moves through them.
                TvButton(
                    label: tr.watchChannel, icon: Icons.tv, expand: true, autofocus: true, onPressed: () => Navigator.pop(context, 'watch')),
                if (onDemand) ...[
                  const SizedBox(height: 18),
                  TvButton(
                      label: item.kind == MediaKind.movie ? tr.playMovie : tr.playThisEpisode,
                      icon: Icons.play_arrow,
                      expand: true,
                      onPressed: () => Navigator.pop(context, 'play')),
                  if (item.kind == MediaKind.episode) ...[
                    const SizedBox(height: 18),
                    TvButton(
                        label: tr.moreOfThisShow,
                        icon: Icons.video_library,
                        expand: true,
                        onPressed: () => Navigator.pop(context, 'more')),
                  ],
                ],
              ]),
            ),
          ),
        ),
      );
    },
  );
  if (!context.mounted) return;
  switch (action) {
    case 'watch':
      onWatchChannel();
    case 'play':
      await playOnDemandFrom(context, app.library[item!.id]!);
    case 'more':
      await openOnDemandPage(context, refOf(app.library[item!.id]!));
  }
}

/// The tuner is on demand on [tuner]: the item on screen.
MediaEntry? onDemandItemOf(Tuner tuner) => tuner.onDemand ? tuner.segment?.item : null;
