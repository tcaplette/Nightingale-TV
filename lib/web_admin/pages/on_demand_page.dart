import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/tr.dart';
import '../api_client.dart';
import '../app.dart';
import '../widgets/common.dart';
import '../../ui/widgets/server_text.dart';

/// "S3 E6", from an item's JSON.
String _code(Map item) => [if (item['season'] != null) 'S${item['season']}', if (item['episode'] != null) 'E${item['episode']}'].join(' ');

String _clock(num seconds) {
  final s = seconds.round();
  String two(int n) => n.toString().padLeft(2, '0');
  return s >= 3600 ? '${s ~/ 3600}:${two(s ~/ 60 % 60)}:${two(s % 60)}' : '${s ~/ 60}:${two(s % 60)}';
}

/// Where the web player opens [item] from [at] seconds, Back returning to
/// [back] (on-demand D8).
String onDemandPlayPath(String profileId, String item, {num at = 0, required String back}) =>
    '/profiles/$profileId/ondemand/play/${Uri.encodeComponent(item)}?at=$at&back=${Uri.encodeQueryComponent(back)}';

/// A poster from the profile's server, through the API.
class _Poster extends StatelessWidget {
  const _Poster({required this.profileId, required this.id, required this.name, this.width = 140});
  final String profileId;
  final String id;
  final String name;
  final double width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = Container(
      width: width,
      height: width * 1.5,
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: ServerText(name, textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        context.api.href('profiles/$profileId/art/${Uri.encodeComponent(id)}', {'kind': 'primary', 'h': '${(width * 3).round()}'}),
        width: width,
        height: width * 1.5,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}

/// On Demand (web-admin, on-demand D8): Continue watching, Shows and
/// Movies with filters and search, under the profile's rating limit.
/// Keyboard, mouse and touch.
class OnDemandPage extends StatefulWidget {
  const OnDemandPage({super.key, required this.profileId});
  final String profileId;

  @override
  State<OnDemandPage> createState() => _OnDemandPageState();
}

class _OnDemandPageState extends State<OnDemandPage> {
  late final ApiClient _api = context.api;
  final _search = TextEditingController();
  Timer? _typing;
  Map<String, Object?>? _data;
  String? _error;
  String _kind = 'all';
  String? _genre;
  int? _decade;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = (await _api.get('profiles/${widget.profileId}/ondemand', {
        'kind': _kind,
        'genre': ?_genre,
        if (_decade != null) 'decade': '$_decade',
        if (_search.text.trim().isNotEmpty) 'q': _search.text.trim(),
      }))! as Map<String, Object?>;
      if (mounted) setState(() => _data = d);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _set(VoidCallback change) {
    setState(change);
    unawaited(_load());
  }

  String get _here => '/profiles/${widget.profileId}/ondemand';

  Widget _tile(Map t, {VoidCallback? onTap, String? detail, double? progress}) => SizedBox(
        width: 150,
        child: InkWell(
          key: ValueKey('od-${t['id']}'),
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Stack(children: [
                _Poster(profileId: widget.profileId, id: '${t['art']}', name: '${t['show'] ?? t['name'] ?? t['title']}'),
                if (progress != null)
                  PositionedDirectional(
                      start: 0,
                      end: 0,
                      bottom: 0,
                      child: LinearProgressIndicator(value: progress.clamp(0, 1), backgroundColor: Colors.black.withValues(alpha: 0.7))),
              ]),
              const SizedBox(height: 6),
              ServerText('${t['show'] ?? t['name'] ?? t['title']}', maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              if (detail != null && detail.isNotEmpty) ServerText(detail, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ),
      );

  Widget _row(String title, List<Widget> tiles) => Section(title: title, children: [
        Wrap(spacing: 8, runSpacing: 8, children: tiles),
      ]);

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final genres = (d?['genres'] as List? ?? const []).cast<Map>();
    final decades = (d?['decades'] as List? ?? const []).cast<Map>();
    final cw = (d?['continue'] as List? ?? const []).cast<Map>();
    final shows = (d?['shows'] as List? ?? const []).cast<Map>();
    final movies = (d?['movies'] as List? ?? const []).cast<Map>();
    return PageBody(title: tr.onDemandTitle, children: [
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (final (k, label) in [('all', tr.all), ('shows', tr.shows3), ('movies', tr.movies)])
          ChoiceChip(
              key: ValueKey('od-kind-$k'), label: Text(label), selected: _kind == k, onSelected: (_) => _set(() => _kind = k)),
        DropdownButton<String?>(
          key: const ValueKey('od-genre'),
          value: _genre,
          hint: Text(tr.anyGenre),
          items: [
            DropdownMenuItem(value: null, child: Text(tr.anyGenre)),
            for (final g in genres) DropdownMenuItem(value: '${g['id']}', child: ServerText('${g['name']}')),
          ],
          onChanged: (v) => _set(() => _genre = v),
        ),
        DropdownButton<int?>(
          key: const ValueKey('od-decade'),
          value: _decade,
          hint: Text(tr.anyDecade),
          items: [
            DropdownMenuItem(value: null, child: Text(tr.anyDecade)),
            for (final y in decades) DropdownMenuItem(value: y['id'] as int, child: ServerText('${y['name']}')),
          ],
          onChanged: (v) => _set(() => _decade = v),
        ),
        SizedBox(
          width: 280,
          child: TextField(
            key: const ValueKey('od-search'),
            controller: _search,
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr.searchTitles, isDense: true),
            onChanged: (_) {
              _typing?.cancel();
              _typing = Timer(const Duration(milliseconds: 300), () => unawaited(_load()));
            },
          ),
        ),
      ]),
      const SizedBox(height: 16),
      if (d == null)
        if (_error == null) const Center(child: CircularProgressIndicator()) else ErrorText(_error)
      else ...[
        if (cw.isNotEmpty)
          _row(tr.continueWatching, [
            for (final c in cw)
              _tile(c,
                  detail: c['kind'] == 'episode' ? _code(c) : null,
                  progress: (c['position'] as num) / ((c['runtime'] as num?) ?? 1),
                  onTap: () => context.go(onDemandPlayPath(widget.profileId, '${c['id']}', at: c['position'] as num, back: _here))),
          ]),
        if (shows.isNotEmpty)
          _row(tr.shows3, [
            for (final t in shows)
              _tile(t,
                  detail: '${t['year'] ?? ''}',
                  onTap: () => context.go('$_here/show?key=${Uri.encodeQueryComponent('${t['id']}')}')),
          ]),
        if (movies.isNotEmpty)
          _row(tr.movies, [
            for (final t in movies)
              _tile(t, detail: '${t['year'] ?? ''}', onTap: () => context.go('$_here/item/${Uri.encodeComponent('${t['id']}')}')),
          ]),
        if (cw.isEmpty && shows.isEmpty && movies.isEmpty) Section(children: [Text(tr.nothingMatches)]),
      ],
    ]);
  }
}

/// Play on Live TV, while the profile is exported: queues it on the On
/// Demand channel and says where, and that the queue is shared.
class _PlayOnLiveTv extends StatefulWidget {
  const _PlayOnLiveTv({required this.profileId, required this.item});
  final String profileId;
  final String item;

  @override
  State<_PlayOnLiveTv> createState() => _PlayOnLiveTvState();
}

class _PlayOnLiveTvState extends State<_PlayOnLiveTv> {
  String? _done;

  Future<void> _queue() async {
    final r = await attempt(context, () => context.api.put('profiles/${widget.profileId}/ondemand/queue', {'item': widget.item}));
    if (r is Map && mounted) setState(() => _done = '${r['message']}');
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        OutlinedButton.icon(
            key: const ValueKey('od-live-tv'), onPressed: _queue, icon: const Icon(Icons.live_tv), label: Text(tr.playOnLiveTv)),
        if (_done case final done?) ...[
          const SizedBox(height: 6),
          Text(done, key: const ValueKey('od-queued'), style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(tr.onDemandSameQueue),
        ],
      ]);
}

/// A show's page: seasons, episodes with watched and part-watched marks,
/// and Play next or Resume.
class OnDemandShowPage extends StatefulWidget {
  const OnDemandShowPage({super.key, required this.profileId, required this.showKey});
  final String profileId;
  final String showKey;

  @override
  State<OnDemandShowPage> createState() => _OnDemandShowPageState();
}

class _OnDemandShowPageState extends State<OnDemandShowPage> {
  int? _season;

  String get _here => '/profiles/${widget.profileId}/ondemand/show?key=${Uri.encodeQueryComponent(widget.showKey)}';

  void _play(Map e, num at) => context.go(onDemandPlayPath(widget.profileId, '${e['id']}', at: at, back: _here));

  Future<void> _choose(Map e) async {
    final at = e['position'] as num?;
    if (at == null) return _play(e, 0);
    final resume = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: ServerText('${_code(e)} ${e['title']}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr.playFromTheStart)),
          FilledButton(autofocus: true, onPressed: () => Navigator.pop(context, true), child: Text('${tr.resume} · ${_clock(at)}')),
        ],
      ),
    );
    if (resume != null && mounted) _play(e, resume ? at : 0);
  }

  @override
  Widget build(BuildContext context) => DataView<Map>(
        load: () async =>
            (await context.api.get('profiles/${widget.profileId}/ondemand/show', {'key': widget.showKey}))! as Map,
        builder: (context, show, _) {
          final episodes = (show['episodes'] as List).cast<Map>();
          final seasons = {for (final e in episodes) e['season'] as int?}.toList();
          final main = show['main'] as Map?;
          final mainEp = main == null ? null : episodes.where((e) => e['id'] == main['id']).firstOrNull;
          final season = _season ?? mainEp?['season'] as int? ?? seasons.firstOrNull;
          return PageBody(title: '${show['name']}', actions: [
            OutlinedButton.icon(
                onPressed: () => context.go('/profiles/${widget.profileId}/ondemand'),
                icon: const Icon(Icons.arrow_back),
                label: Text(tr.back)),
          ], children: [
            Wrap(spacing: 20, runSpacing: 12, children: [
              _Poster(profileId: widget.profileId, id: '${show['art']}', name: '${show['name']}', width: 160),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text([if (show['year'] != null) '${show['year']}', ...(show['genres'] as List).cast<String>()].joinShown(' · ')),
                  const SizedBox(height: 8),
                  if (show['overview'] != null) ServerText('${show['overview']}', maxLines: 5, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    if (mainEp != null)
                      FilledButton.icon(
                        key: const ValueKey('od-main'),
                        autofocus: true,
                        icon: const Icon(Icons.play_arrow),
                        onPressed: () => _play(mainEp, main['position'] as num? ?? 0),
                        label: Text(((main!['position'] as num?) ?? 0) > 0 ? tr.resumeCode(_code(mainEp)) : tr.playNextCode(_code(mainEp))),
                      ),
                    if (mainEp != null && show['exported'] == true) _PlayOnLiveTv(profileId: widget.profileId, item: '${mainEp['id']}'),
                  ]),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            if (seasons.length > 1)
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in seasons)
                  ChoiceChip(
                      label: Text(s == 0 ? tr.specials : tr.seasonNumber(s ?? 1)),
                      selected: s == season,
                      onSelected: (_) => setState(() => _season = s)),
              ]),
            const SizedBox(height: 8),
            Section(children: [
              for (final e in episodes)
                if (e['season'] == season)
                  ListTile(
                    key: ValueKey('od-ep-${e['id']}'),
                    contentPadding: EdgeInsets.zero,
                    leading: Text(e['episode'] == null ? '' : 'E${e['episode']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    title: ServerText('${e['title']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: e['position'] == null
                        ? Text(_clock(e['runtime'] as num))
                        : LinearProgressIndicator(value: ((e['position'] as num) / (e['runtime'] as num)).clamp(0, 1).toDouble()),
                    trailing: e['watched'] == true ? Tooltip(message: tr.watched, child: const Icon(Icons.check_circle)) : null,
                    onTap: () => unawaited(_choose(e)),
                  ),
            ]),
          ]);
        },
      );
}

/// A movie's page: Play or Resume, and Play from the start.
class OnDemandMoviePage extends StatelessWidget {
  const OnDemandMoviePage({super.key, required this.profileId, required this.itemId});
  final String profileId;
  final String itemId;

  @override
  Widget build(BuildContext context) => DataView<Map>(
        load: () async => (await context.api.get('profiles/$profileId/ondemand/item/${Uri.encodeComponent(itemId)}'))! as Map,
        builder: (context, m, _) {
          final at = m['position'] as num?;
          final here = '/profiles/$profileId/ondemand/item/${Uri.encodeComponent(itemId)}';
          return PageBody(title: '${m['title']}', actions: [
            OutlinedButton.icon(
                onPressed: () => context.go('/profiles/$profileId/ondemand'), icon: const Icon(Icons.arrow_back), label: Text(tr.back)),
          ], children: [
            Wrap(spacing: 20, runSpacing: 12, children: [
              _Poster(profileId: profileId, id: itemId, name: '${m['title']}', width: 180),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text([if (m['year'] != null) '${m['year']}', ...(m['genres'] as List).cast<String>(), _clock(m['runtime'] as num)].joinShown(' · ')),
                  const SizedBox(height: 8),
                  if (m['overview'] != null) ServerText('${m['overview']}'),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    FilledButton.icon(
                      key: const ValueKey('od-play'),
                      autofocus: true,
                      icon: const Icon(Icons.play_arrow),
                      onPressed: () => context.go(onDemandPlayPath(profileId, itemId, at: at ?? 0, back: here)),
                      label: Text(at == null ? tr.play : '${tr.resume} · ${_clock(at)}'),
                    ),
                    if (at != null)
                      OutlinedButton.icon(
                        key: const ValueKey('od-start'),
                        icon: const Icon(Icons.replay),
                        onPressed: () => context.go(onDemandPlayPath(profileId, itemId, back: here)),
                        label: Text(tr.playFromTheStart),
                      ),
                    if (m['exported'] == true) _PlayOnLiveTv(profileId: profileId, item: itemId),
                  ]),
                ]),
              ),
            ]),
          ]);
        },
      );
}
