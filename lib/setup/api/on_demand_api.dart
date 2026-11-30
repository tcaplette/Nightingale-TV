part of '../setup_server.dart';

/// On demand through the API (admin-api, on-demand D8, D9): the profile's
/// catalog under its rating limit, show and movie pages with watch marks,
/// on-demand watch sessions (on the watch endpoints), and the On Demand
/// export channel's queue. A kid profile's state holds only what its limit
/// allows, so anything above it is 404. Media server tokens and addresses
/// never leave here.
extension _OnDemandApi on SetupServer {
  List<ApiRoute> get _onDemandRoutes => [
        ApiRoute('GET', 'profiles/{id}/ondemand', Access.profile, _onDemandCatalog, revision: Revision.none),
        ApiRoute('GET', 'profiles/{id}/ondemand/show', Access.profile, _onDemandShow, revision: Revision.none),
        ApiRoute('GET', 'profiles/{id}/ondemand/item/{item}', Access.profile, _onDemandItem, revision: Revision.none),
        ApiRoute('POST', 'profiles/{id}/ondemand/item/{item}/session', Access.profile, _onDemandStart,
            revision: Revision.none),
        ApiRoute('GET', 'profiles/{id}/ondemand/queue', Access.profile, _onDemandQueueGet, revision: Revision.none),
        ApiRoute('PUT', 'profiles/{id}/ondemand/queue', Access.profile, _onDemandQueuePut, revision: Revision.none),
      ];

  static Map<String, Object?> _titleJson(OnDemandTitle t) => {
        'id': t.id,
        'kind': t.isShow ? 'show' : 'movie',
        'name': t.name,
        'year': ?t.year,
        'genres': [for (final g in t.genres) displayGenre(g)],
        'art': t.artworkId,
      };

  static Map<String, Object?> _itemJson(MediaEntry e) => {
        'id': e.id,
        'kind': e.kind == MediaKind.movie ? 'movie' : 'episode',
        'title': e.title,
        'show': ?e.seriesName,
        'showKey': ?e.seriesKey,
        'season': ?e.season,
        'episode': ?e.episode,
        'year': ?e.year,
        'runtime': e.runtime.inMilliseconds / 1000,
        'overview': ?e.overview,
        'genres': [for (final g in e.genres) displayGenre(g)],
      };

  /// Continue watching, shows and movies (`?kind=all|shows|movies`,
  /// `&genre=`, `&decade=1990`, `&q=`), and the filters' choices.
  Future<Object?> _onDemandCatalog(ApiRequest r) async {
    final app = await _app(r['id']);
    final catalog = OnDemandCatalog(app.library);
    final kind = OnDemandKind.values.where((k) => k.name == r.query['kind']).firstOrNull ?? OnDemandKind.all;
    final genre = r.query['genre'];
    final decade = int.tryParse(r.query['decade'] ?? '');
    final q = r.query['q'] ?? '';
    final shown = catalog.filtered(kind: kind, genre: genre == null || genre.isEmpty ? null : genre, decade: decade, search: q);
    final filtering = kind != OnDemandKind.all || (genre?.isNotEmpty ?? false) || decade != null || q.trim().isNotEmpty;
    return {
      if (!filtering)
        'continue': [
          for (final c in app.onDemandHistory.continueWatching(app.library))
            {..._itemJson(c.item), 'position': c.position.inMilliseconds / 1000, 'art': c.item.kind == MediaKind.episode ? (catalog.byId(c.item.seriesKey ?? '')?.artworkId ?? c.item.id) : c.item.id},
        ],
      'shows': [for (final t in shown.shows) _titleJson(t)],
      'movies': [for (final t in shown.movies) _titleJson(t)],
      'genres': [for (final g in catalog.genres) {'id': g, 'name': displayGenre(g)}],
      'decades': [for (final d in catalog.decades) {'id': d, 'name': displayDecade(decadeName(d))}],
    };
  }

  /// The watch marks for [episodes]: the server's (or share's) with
  /// "Update watch status" on, else this station's on-demand history.
  Future<Map<String, EpisodeProgress>> _onDemandMarks(AppState app, List<MediaEntry> episodes, {String? seriesKey}) async {
    final local = localProgress(app.onDemandHistory, episodes);
    if (!app.settings.playback.reportPlayback) return {...indexProgress(episodes), ...local};
    Map<String, EpisodeProgress> answer = {};
    if (seriesKey != null) {
      answer = await serverShowProgress(app, seriesKey).timeout(const Duration(seconds: 10), onTimeout: () => {});
    } else {
      for (final e in episodes) {
        final pick = app.copyToPlay(e);
        if (pick == null) continue;
        try {
          final resume = await pick.client.resumePoint(pick.item.id).timeout(const Duration(seconds: 10));
          answer[e.id] = (played: e.playCount > 0 && resume == Duration.zero, resume: resume, last: null);
        } on Object catch (err) {
          debugPrint('On demand: resume point of ${e.id} unread: $err');
        }
      }
    }
    return {...indexProgress(episodes), ...answer};
  }

  static Map<String, Object?> _markJson(EpisodeProgress? p) =>
      {if (p?.played ?? false) 'watched': true, if (p != null && !p.played && p.resume > Duration.zero) 'position': p.resume.inMilliseconds / 1000};

  /// Show `?key=`: its seasons and episodes in order with their marks, and
  /// the main button's episode (`main`: Play next or Resume).
  Future<Object?> _onDemandShow(ApiRequest r) async {
    final app = await _app(r['id'], library: true);
    final key = r.query['key'] ?? '';
    final title = OnDemandCatalog(app.library).byId(key);
    if (title == null || !title.isShow) throw ApiError(HttpStatus.notFound);
    final marks = await _onDemandMarks(app, title.episodes, seriesKey: key);
    final main = nextToPlay(title.episodes, marks);
    return {
      ..._titleJson(title),
      'overview': ?title.overview,
      'episodes': [for (final e in title.episodes) {..._itemJson(e), ..._markJson(marks[e.id])}],
      if (main != null) 'main': {'id': main.episode.id, 'position': main.resume.inMilliseconds / 1000},
      ..._onDemandExport(app, r['id']),
    };
  }

  /// A movie (or an episode): its details and resume point.
  Future<Object?> _onDemandItem(ApiRequest r) async {
    final app = await _app(r['id'], library: true);
    final item = app.library[r['item']];
    if (!playableOnDemand(item)) throw ApiError(HttpStatus.notFound);
    final marks = await _onDemandMarks(app, [item!]);
    return {..._itemJson(item), ..._markJson(marks[item.id]), ..._onDemandExport(app, r['id'])};
  }

  /// Whether Play on Live TV is offered, and the On Demand channel's number.
  Map<String, Object?> _onDemandExport(AppState app, String profileId) => {
        'exported': household.export?.settings.isExported(profileId) ?? false,
        'channelNumber': app.onDemandExportChannel(app.channels).number,
      };

  /// Starts an on-demand watch session for `{item}` from `{"at": seconds}`:
  /// the session, playlist and segment endpoints are the channel ones. 404
  /// for anything the profile doesn't hold (its rating limit); 503 with
  /// reason `streams` when every stream is in use.
  Future<Object?> _onDemandStart(ApiRequest r) async {
    final id = r['id'];
    final app = await _app(id, library: true);
    final item = app.library[r['item']];
    if (!playableOnDemand(item)) throw ApiError(HttpStatus.notFound);
    final body = await r.body();
    final at = switch (body['at']) {
      final num n when n.isFinite && n >= 0 => Duration(milliseconds: (n * 1000).round()),
      _ => Duration.zero,
    };
    final now = clock();
    final schedule = OnDemandSchedule(items: OnDemandSchedule.itemsFrom(app.library, item!), anchor: now.subtract(at));
    final sessionId = HlsStreams.newId();
    final channel = _onDemandChannel(sessionId);
    final HlsPackager packager;
    try {
      packager = await _watchExport.hls.own(app, id, channel, Duration.zero, sessionId, schedule: schedule);
    } on StreamsFullException {
      throw ApiError(HttpStatus.serviceUnavailable, tr.allStreamsInUse, {'reason': 'streams'});
    } on Object catch (e) {
      debugPrint('Web player: on demand ${item.id} didn\'t start: $e');
      throw ApiError(HttpStatus.serviceUnavailable, tr.channelIsntPlaying, {'reason': 'failed'});
    }
    final s = _WatchSession(
      id: sessionId,
      profileId: id,
      accountId: r.account!.id,
      cookie: r.session,
      channel: channel,
      packager: packager,
      lastFetch: now,
    )..onDemand = schedule;
    final mine = [for (final w in _watching.values) if (w.cookie == s.cookie && w.accountId == s.accountId) w];
    for (final old in mine.take((mine.length - _WatchApi.watchPerBrowser + 1).clamp(0, mine.length))) {
      await _watchEnd(old);
    }
    _watching[s.id] = s;
    _watchReaper ??= Timer.periodic(const Duration(seconds: 2), (_) => unawaited(_watchReap()));
    _onDemandReached(app, s, now);
    return {'session': s.id, ..._watchState(app, s, now)};
  }

  /// The channel an on-demand session's stream runs as (never in a lineup).
  static Channel _onDemandChannel(String session) => Channel(
        id: '${Tuner.onDemandChannelId}-$session',
        number: 0,
        name: tr.onDemand,
        icon: const ChannelIcon.builtin('movie'),
        source: const ChannelSource(includeEpisodes: false),
        order: PlaybackOrder.cyclic,
        playlist: const [],
        anchor: DateTime.fromMillisecondsSinceEpoch(0),
        auto: false,
        logoMode: LogoMode.off,
        premieres: false,
      );

  /// A seek on demand (`{"at": schedule time}`): the session's stream starts
  /// again with the target playing now.
  Future<Object?> _onDemandSeek(ApiRequest r, _WatchSession s, Map<String, Object?> body) async {
    final app = await _app(s.profileId, library: true);
    final od = s.onDemand!;
    final now = clock();
    final target = DateTime.tryParse('${body['at']}')?.toLocal() ?? (throw ApiError(HttpStatus.badRequest, tr.shouldBeANumber('at')));
    _onDemandReached(app, s, s.lastAt ?? now);
    final at = od.positionAt(target) ?? (index: od.items.length - 1, position: od.items.last.runtime - const Duration(seconds: 5));
    // The new stream shows the target once it has started.
    final startup = _watchExport.streams.expectedStartup(s.profileId);
    final moved = od.movedTo(at.index, at.position, now.add(startup));
    final old = s.packager;
    try {
      s.packager = await _watchExport.hls.own(app, s.profileId, s.channel, Duration.zero, s.id, schedule: moved);
    } on StreamsFullException {
      throw ApiError(HttpStatus.serviceUnavailable, tr.allStreamsInUse, {'reason': 'streams'});
    }
    s.onDemand = moved;
    if (!identical(old, s.packager)) s.stream++;
    s.lastFetch = now;
    return _watchState(app, s, now);
  }

  /// The viewer's place on demand is [at] (schedule time): reported to the
  /// media server under "Update watch status" (play-reporting), and kept in
  /// this station's on-demand history whatever the setting.
  void _onDemandReached(AppState app, _WatchSession s, DateTime at) {
    final od = s.onDemand;
    if (od == null) return;
    s.lastAt = at;
    final p = od.positionAt(at);
    final item = p == null ? null : od.items[p.index];
    final report = s.report;
    if (report != null && report.item.id != item?.id) {
      // Moved on: the one before played to its end, or was left there.
      final ended = item != null && od.items.indexWhere((e) => e.id == report.item.id) < p!.index;
      _onDemandStopped(app, s, ended ? report.item.runtime : report.position);
    }
    if (item == null || p == null) return;
    app.onDemandHistory.record(item, p.position, clock());
    final r = s.report ??= _OnDemandReport(item, app.copyToPlay(item), app.settings.playback.reportPlayback);
    r.position = p.position;
    final copy = r.copy;
    if (!r.reports || copy == null) return;
    final sent = PlaybackReport(itemId: copy.item.id, playSessionId: s.id, position: p.position, runtime: item.runtime);
    if (!r.started) {
      r.started = true;
      unawaited(_quietly(() => copy.client.reportPlaybackStart(sent)));
    } else {
      unawaited(_quietly(() => copy.client.reportPlaybackProgress(sent)));
    }
  }

  /// The viewing of the session's item ends at [position].
  void _onDemandStopped(AppState app, _WatchSession s, Duration position) {
    final r = s.report;
    s.report = null;
    if (r == null) return;
    app.onDemandHistory.record(r.item, position, clock());
    unawaited(app.saveOnDemandHistory());
    final copy = r.copy;
    if (!r.reports || !r.started || copy == null) return;
    unawaited(_quietly(() => copy.client.reportPlaybackStopped(
        PlaybackReport(itemId: copy.item.id, playSessionId: s.id, position: position, runtime: r.item.runtime))));
  }

  static Future<void> _quietly(Future<void> Function() f) async {
    try {
      await f();
    } on Object catch (e) {
      debugPrint('On demand report failed: $e');
    }
  }

  /// What's queued on the On Demand channel, its number, and whether the
  /// profile is exported.
  Future<Object?> _onDemandQueueGet(ApiRequest r) async {
    final app = await _app(r['id'], library: true);
    final q = app.onDemandQueue;
    final first = q == null ? null : app.library[q.itemIds.first];
    return {
      ..._onDemandExport(app, r['id']),
      if (first != null) 'queued': {..._itemJson(first), 'position': q!.position.inMilliseconds / 1000},
      'note': tr.onDemandSameQueue,
    };
  }

  /// `{"item": id}`: queues it (a show from that episode, or a movie) on
  /// the On Demand channel. 404 above the profile's rating limit.
  Future<Object?> _onDemandQueuePut(ApiRequest r) async {
    final app = await _app(r['id'], library: true);
    final body = await r.body();
    final item = app.library['${body['item']}'];
    if (!playableOnDemand(item)) throw ApiError(HttpStatus.notFound);
    await app.queueOnDemand(item!);
    final number = app.onDemandExportChannel(app.channels).number;
    return {..._onDemandExport(app, r['id']), 'queued': _itemJson(item), 'message': tr.queuedOnDemandChannel(number)};
  }
}

/// One on-demand viewing reported for a browser session.
class _OnDemandReport {
  _OnDemandReport(this.item, this.copy, this.reports);
  final MediaEntry item;

  /// The copy that plays, and its server (multi-server).
  final ({MediaEntry item, MediaServer client, String key})? copy;

  /// "Update watch status" was on when it started.
  final bool reports;
  bool started = false;
  Duration position = Duration.zero;
}
