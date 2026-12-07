part of '../setup_server.dart';

/// One browser watching a channel (docker-web-player D3): the account and
/// browser session it belongs to, and the packager it's on.
class _WatchSession {
  _WatchSession({
    required this.id,
    required this.profileId,
    required this.accountId,
    required this.cookie,
    required this.channel,
    required this.packager,
    required this.lastFetch,
  });

  final String id;
  final String profileId;
  final String accountId;
  final String? cookie;
  final Channel channel;
  HlsPackager packager;

  /// Bumped each time it moves to another stream: the playlist's path
  /// carries it, so a player never mixes two streams' segments.
  int stream = 0;

  /// How far behind the schedule its stream plays (zero: the shared one).
  Duration behind = Duration.zero;
  DateTime lastFetch;

  /// Items whose captions it may load (ones its `now` answers named).
  final items = <String>{};

  /// On demand (on-demand D8): what it plays, the viewing being reported,
  /// and the viewer's last place (schedule time).
  OnDemandSchedule? onDemand;
  _OnDemandReport? report;
  DateTime? lastAt;

  String get streamName => 's$stream';
}

/// Watching channels in the browser (web-player, admin-api): the channel
/// list, sessions on a channel's HLS stream, moving behind live and back,
/// what's on with its caption tracks, and caption files through the
/// profile's sign-in. Media server tokens and addresses never leave here.
extension _WatchApi on SetupServer {
  List<ApiRoute> get _watchRoutes => [
        ApiRoute('GET', 'profiles/{id}/watch/channels', Access.profile, _watchChannels, revision: Revision.none),
        ApiRoute('POST', 'profiles/{id}/watch/{channel}/session', Access.profile, _watchStart, revision: Revision.none),
        ApiRoute('GET', 'profiles/{id}/watch/{session}/{stream}/index.m3u8', Access.profile, _watchPlaylist,
            revision: Revision.none),
        ApiRoute('GET', 'profiles/{id}/watch/{session}/{stream}/{segment}', Access.profile, _watchSegment,
            revision: Revision.none),
        ApiRoute('POST', 'profiles/{id}/watch/{session}/seek', Access.profile, _watchSeek, revision: Revision.none),
        ApiRoute('GET', 'profiles/{id}/watch/{session}/now', Access.profile, _watchNow, revision: Revision.none),
        ApiRoute('GET', 'profiles/{id}/watch/{session}/captions/{item}/{track}', Access.profile, _watchCaptions,
            revision: Revision.none),
        ApiRoute('DELETE', 'profiles/{id}/watch/{session}', Access.profile, _watchLeave, revision: Revision.none),
        // The page's last word as it closes (sendBeacon): the session's id is
        // the secret, so no header is needed.
        ApiRoute('POST', 'profiles/{id}/watch/{session}/leave', Access.profile, _watchLeave,
            revision: Revision.none, actionHeader: false),
      ];

  /// A session no playlist was fetched for this long has ended.
  static Duration get watchIdle => HlsStreams.idle;

  /// The most sessions one browser keeps (tabs); the oldest goes first.
  static const watchPerBrowser = 8;

  ExportService get _watchExport =>
      household.export ?? (throw ApiError(HttpStatus.serviceUnavailable, tr.channelIsntPlaying));

  /// Every channel of the profile in guide order, each with its kind and
  /// what's on now and next, and the guide's tabs.
  Future<Object?> _watchChannels(ApiRequest r) async {
    final app = await _app(r['id']);
    final now = clock();
    String iso(DateTime t) => t.toUtc().toIso8601String();
    Map<String, Object?> program(ScheduledProgram p) =>
        {'title': p.title, 'detail': p.detail, 'start': iso(p.start), 'end': iso(p.end)};
    return {
      'channels': [
        for (final c in app.channels)
          {
            'id': c.id,
            'number': c.number,
            'name': c.displayName,
            'icon': c.icon.toJson(),
            'kind': c.isYouTube ? 'youtube' : 'stream',
            if (c.isLive) 'live': true,
            if (app.scheduleFor(c) case final schedule?)
              if (_safely(() => schedule.guideProgramAt(now)) case final on?) ...{
                if (!on.isOffAir) 'now': program(on),
                if (_safely(() => schedule.guideProgramAt(on.end)) case final next? when !next.isOffAir) 'next': program(next),
              },
          },
      ],
      'tabs': [
        for (final t in app.guideTabs()) {'id': t.id, 'name': t.name, 'channels': [for (final c in t.channels) c.id]},
      ],
      'notes': _youTubeNotes(app),
    };
  }

  static T? _safely<T>(T Function() f) {
    try {
      return f();
    } on Object {
      return null;
    }
  }

  /// Starts or joins channel `{channel}`'s stream at live: 503 with reason
  /// `streams` when every stream is in use, 404 for a channel not in the
  /// lineup.
  Future<Object?> _watchStart(ApiRequest r) async {
    final id = r['id'];
    final app = await _app(id, library: true);
    final channel = app.channels.where((c) => c.id == r['channel']).firstOrNull ??
        (throw ApiError(HttpStatus.notFound, tr.noSuchChannel));
    if (channel.isYouTube) throw ApiError(HttpStatus.badRequest, tr.noSuchChannel);
    final export = _watchExport;
    final HlsPackager packager;
    try {
      packager = await export.hls.shared(app, id, channel);
    } on StreamsFullException {
      throw ApiError(HttpStatus.serviceUnavailable, tr.allStreamsInUse, {'reason': 'streams'});
    } on Object catch (e) {
      debugPrint('Web player: channel ${channel.number} didn\'t start: $e');
      throw ApiError(HttpStatus.serviceUnavailable, tr.channelIsntPlaying, {'reason': 'failed'});
    }
    final now = clock();
    final s = _WatchSession(
      id: HlsStreams.newId(),
      profileId: id,
      accountId: r.account!.id,
      cookie: r.session,
      channel: channel,
      packager: packager,
      lastFetch: now,
    );
    packager
      ..viewers.add(s.id)
      ..touch();
    // One browser's oldest sessions give way (tabs left open).
    final mine = [for (final w in _watching.values) if (w.cookie == s.cookie && w.accountId == s.accountId) w];
    for (final old in mine.take((mine.length - watchPerBrowser + 1).clamp(0, mine.length))) {
      await _watchEnd(old);
    }
    _watching[s.id] = s;
    _watchReaper ??= Timer.periodic(const Duration(seconds: 2), (_) => unawaited(_watchReap()));
    return {'session': s.id, ..._watchState(app, s, now)};
  }

  /// What a session plays: its playlist's path, how far behind it is, and
  /// the rewind window.
  /// On demand there's no live point: `onDemand` is set, and a seek goes to
  /// any place in the item (`{"at": schedule time}`).
  Map<String, Object?> _watchState(AppState app, _WatchSession s, DateTime now) => {
        'playlist': '/api/v1/profiles/${s.profileId}/watch/${s.id}/${s.streamName}/index.m3u8',
        'behind': s.behind.inMilliseconds / 1000,
        'earliest': (s.onDemand?.anchor ?? _watchEarliest(app, s.channel, now)).toUtc().toIso8601String(),
        'now': now.toUtc().toIso8601String(),
        'timeshift': _watchCanShift(s.channel),
        if (s.onDemand != null) 'onDemand': true,
      };

  /// Live channels play as they come (live-timeshift isn't here).
  static bool _watchCanShift(Channel c) => !c.isLive;

  /// The earliest point a viewer may go back to (timeshift): the earlier of
  /// 30 minutes ago and the start of the program on now, never before the
  /// schedule last changed, and at most 4 hours back.
  DateTime _watchEarliest(AppState app, Channel c, DateTime now) {
    final schedule = app.scheduleFor(c);
    if (schedule == null || !_watchCanShift(c)) return now;
    var earliest = now.subtract(Tuner.rewindWindow);
    final onAir = schedule.programAt(now);
    if (onAir.start.isBefore(earliest)) earliest = onAir.start;
    if (app.scheduleChangedAt(c.id) case final changed?) {
      final start = schedule.programAt(changed).start;
      final floor = start.isAfter(onAir.start) ? onAir.start : start;
      if (earliest.isBefore(floor)) earliest = floor;
    }
    final cap = now.subtract(Tuner.maxBehind);
    return earliest.isBefore(cap) ? cap : earliest;
  }

  /// The session in the path: 404 when it has ended, 403 when it's another
  /// account's or another browser's, or in another profile.
  _WatchSession _watchSessionOf(ApiRequest r) {
    final s = _watching[r['session']] ?? (throw ApiError(HttpStatus.notFound, tr.channelIsntPlaying));
    if (s.accountId != r.account?.id || s.cookie != r.session || s.profileId != r['id']) {
      throw ApiError(HttpStatus.forbidden, SetupServer.notYoursText);
    }
    return s;
  }

  /// The session's playlist, with program date-times; keeps it watching.
  Future<Object?> _watchPlaylist(ApiRequest r) async {
    final s = _watchSessionOf(r);
    if (r['stream'] != s.streamName) throw ApiError(HttpStatus.notFound);
    s.lastFetch = clock();
    if (_borrowed.containsKey(s.profileId)) _borrowed[s.profileId] = clock();
    final text = await s.packager.playlist();
    if (text == null) throw ApiError(HttpStatus.serviceUnavailable, tr.channelIsntPlaying, {'reason': 'failed'});
    r.response.headers
      ..set(HttpHeaders.contentTypeHeader, 'application/vnd.apple.mpegurl')
      ..set(HttpHeaders.cacheControlHeader, 'no-cache');
    r.response.write(text);
    return ApiRequest.handled;
  }

  /// One of the session's segments.
  Future<Object?> _watchSegment(ApiRequest r) async {
    final s = _watchSessionOf(r);
    if (r['stream'] != s.streamName) throw ApiError(HttpStatus.notFound);
    final file = s.packager.segment(r['segment']) ?? (throw ApiError(HttpStatus.notFound));
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } on FileSystemException {
      throw ApiError(HttpStatus.notFound);
    }
    r.response.headers
      ..set(HttpHeaders.contentTypeHeader, 'video/mp2t')
      ..set(HttpHeaders.cacheControlHeader, 'max-age=60')
      ..contentLength = bytes.length;
    r.response.add(bytes);
    return ApiRequest.handled;
  }

  /// `{"behind": seconds}`: the session moves to a stream of its own that
  /// shows that point once it starts, within the rewind window;
  /// `{"live": true}` (or nothing behind): back to the shared stream. With
  /// every stream in use it stays on (or goes back to) the shared stream,
  /// and the answer says `full`.
  Future<Object?> _watchSeek(ApiRequest r) async {
    final s = _watchSessionOf(r);
    final body = await r.body();
    if (s.onDemand != null) return _onDemandSeek(r, s, body);
    final app = await _app(s.profileId, library: true);
    final export = _watchExport;
    final now = clock();
    final asked = switch (body['behind']) {
      final num n when n.isFinite => Duration(milliseconds: (n * 1000).round()),
      null => Duration.zero,
      _ => throw ApiError(HttpStatus.badRequest, tr.shouldBeANumber('behind')),
    };
    final window = now.difference(_watchEarliest(app, s.channel, now));
    var behind = body.boolean('live') == true || asked <= Duration.zero ? Duration.zero : asked;
    if (behind > window) behind = window;
    var full = false;
    final old = s.packager;
    if (behind > Duration.zero) {
      // The new stream shows the asked point once it has started: what
      // plays then is that much later on the clock.
      final shift = behind + export.streams.expectedStartup(s.profileId);
      try {
        s.packager = await export.hls.own(app, s.profileId, s.channel, shift, s.id);
        s.behind = shift;
      } on StreamsFullException {
        full = true;
        behind = Duration.zero;
      }
    }
    if (behind == Duration.zero) {
      if (!identical(old, s.packager) || old.feed.own || !old.running) {
        // Off its own stream first: that frees its place in the limit.
        if (old.feed.own) await export.hls.leave(old, s.id);
        try {
          s.packager = await export.hls.shared(app, s.profileId, s.channel);
        } on StreamsFullException {
          throw ApiError(HttpStatus.serviceUnavailable, tr.allStreamsInUse, {'reason': 'streams'});
        }
      }
      s.behind = Duration.zero;
    }
    if (!identical(old, s.packager)) {
      s.packager
        ..viewers.add(s.id)
        ..touch();
      if (!old.feed.own) await export.hls.leave(old, s.id);
      s.stream++;
    }
    s.lastFetch = now;
    return {..._watchState(app, s, now), if (full) 'full': true};
  }

  /// What's on at the session's viewing point `?at=` (the schedule time
  /// the page shows; now less its behind without one): the program, the
  /// piece of it playing with its place in the item, and its caption
  /// tracks.
  Future<Object?> _watchNow(ApiRequest r) async {
    final s = _watchSessionOf(r);
    final app = await _app(s.profileId);
    final now = clock();
    final asked = DateTime.tryParse(r.query['at'] ?? '')?.toLocal();
    final at = asked ?? now.subtract(s.behind);
    final od = s.onDemand;
    final ProgramSchedule? schedule = od ?? app.scheduleFor(s.channel);
    // On demand, the page's place is the viewer's position (D8).
    if (od != null && asked != null) _onDemandReached(app, s, asked);
    String iso(DateTime t) => t.toUtc().toIso8601String();
    final answer = <String, Object?>{..._watchState(app, s, now), 'at': iso(at)};
    if (schedule == null) return answer;
    final slot = _safely(() => schedule.guideProgramAt(at));
    final piece = _safely(() => schedule.playbackAt(at));
    final whole = _safely(() => schedule.programAt(at));
    if (od != null) {
      final p = od.positionAt(at);
      if (p == null) {
        answer['ended'] = true;
      } else {
        final item = od.items[p.index];
        final next = od.after(item);
        answer['item'] = _OnDemandApi._itemJson(item);
        if (next != null) answer['next'] = _OnDemandApi._itemJson(next);
      }
    }
    if (slot != null && !slot.isOffAir) {
      answer['program'] = {
        'title': slot.title,
        'detail': slot.detail,
        'start': iso(slot.start),
        'end': iso(slot.end),
        if (whole != null && whole.item != null && _watchCanShift(s.channel))
          'restart': iso(switch (schedule) { final ChannelSchedule c => c.firstPictureOf(whole), _ => whole.start }),
      };
    }
    if (piece == null) return answer;
    final item = piece.item;
    // Captions are for programs: never breaks, bumpers, songs or live TV.
    final captioned = item != null && piece.role == null && !piece.isLive && item.kind != MediaKind.song &&
        item.kind != MediaKind.commercial;
    answer['piece'] = {
      'start': iso(piece.start),
      'end': iso(piece.end),
      if (captioned) ...{'item': item.sourceId, 'itemFrom': piece.itemFrom.inMilliseconds / 1000},
    };
    if (captioned) {
      s.items.add(item.sourceId);
      // A first look at an item can take the server a while (it may probe
      // the file): the answer doesn't wait, and the page asks again.
      final tracks = await _watchTracksOf(app, item.sourceId, wait: const Duration(seconds: 3));
      if (tracks == null) answer['tracksPending'] = true;
      answer['tracks'] = [
        for (final t in tracks ?? const <SubtitleTrack>[])
          {
            'id': t.id,
            'language': ?t.language,
            'label': subtitleLabel(t),
            'text': _watchServes(app, item.sourceId, t),
            if (t.isDefault) 'default': true,
            if (t.isForced) 'forced': true,
          },
      ];
      answer['captionLanguage'] = app.captionLanguage;
      answer['captionSize'] = app.captionSize.value.name;
      answer['captionStyle'] = CaptionStyle.lookJson(app.settings.playback.captionStyle);
    }
    return answer;
  }

  /// [item]'s subtitle tracks, asked of its server once (a request in
  /// flight is shared). Null when they haven't come within [wait]; the
  /// request goes on.
  Future<List<SubtitleTrack>?> _watchTracksOf(AppState app, String item, {Duration wait = const Duration(seconds: 60)}) {
    if (_watchTracks[item] case final known?) return Future.value(known);
    final client = app.servers.clientFor(item);
    if (client == null) return Future.value(const []);
    final asking = _watchAsking[item] ??= () async {
      try {
        final list = await client.subtitleTracks(item).timeout(const Duration(seconds: 60));
        if (_watchTracks.length > 200) _watchTracks.remove(_watchTracks.keys.first);
        return _watchTracks[item] = list;
      } on Object catch (e) {
        debugPrint('Web player: no caption tracks for $item: $e');
        return const <SubtitleTrack>[];
      } finally {
        unawaited(_watchAsking.remove(item));
      }
    }();
    return asking.then<List<SubtitleTrack>?>((l) => l).timeout(wait, onTimeout: () => null);
  }

  /// Whether the browser can have [t]: a text track the server hands out
  /// on its own.
  static bool _watchServes(AppState app, String item, SubtitleTrack t) =>
      !t.isImage && app.servers.clientFor(item)?.subtitleUri(item, t, format: 'vtt') != null;

  /// Caption track `{track}` (`3.vtt`) of `{item}` as WebVTT, read through
  /// the profile's sign-in: 404 for an image track or one the server can't
  /// hand out on its own.
  Future<Object?> _watchCaptions(ApiRequest r) async {
    final s = _watchSessionOf(r);
    final item = r['item'];
    if (!s.items.contains(item)) throw ApiError(HttpStatus.notFound);
    final trackId = r['track'].endsWith('.vtt') ? r['track'].substring(0, r['track'].length - 4) : r['track'];
    final key = '$item/$trackId';
    var vtt = _watchVtt[key];
    if (vtt == null) {
      final app = await _app(s.profileId, library: true);
      final track = (await _watchTracksOf(app, item) ?? const <SubtitleTrack>[]).where((t) => t.id == trackId).firstOrNull ??
          (throw ApiError(HttpStatus.notFound));
      final client = app.servers.clientFor(item) ?? (throw ApiError(HttpStatus.notFound));
      final uri = track.isImage ? null : client.subtitleUri(item, track, format: 'vtt');
      if (uri == null) throw ApiError(HttpStatus.notFound);
      // A track inside the video file is pulled out of the whole file by
      // the media server the first time, which can take a minute or more:
      // one request at a time per track, shared by every viewer.
      vtt = await (_watchVttAsking[key] ??= () async {
        try {
          final got = await http.get(uri, headers: client.authHeaders).timeout(const Duration(minutes: 3));
          if (got.statusCode != 200) throw HttpException('HTTP ${got.statusCode}');
          final text = await _toWebVtt(got.bodyBytes);
          if (_watchVtt.length > 20) _watchVtt.remove(_watchVtt.keys.first);
          return _watchVtt[key] = text;
        } on Object catch (e) {
          debugPrint('Web player: caption track $trackId of $item failed: $e');
          throw ApiError(HttpStatus.badGateway, tr.couldntDoThat);
        } finally {
          unawaited(_watchVttAsking.remove(key));
        }
      }());
    }
    r.response.headers
      ..set(HttpHeaders.contentTypeHeader, 'text/vtt; charset=utf-8')
      ..set(HttpHeaders.cacheControlHeader, 'max-age=3600');
    r.response.add(utf8.encode(vtt));
    return ApiRequest.handled;
  }

  /// [bytes] (a subtitle file) as WebVTT: as it is when it already is,
  /// else converted by ffmpeg (SRT, ASS).
  static Future<String> _toWebVtt(Uint8List bytes) async {
    final text = utf8.decode(bytes, allowMalformed: true);
    if (text.trimLeft().replaceFirst('﻿', '').startsWith('WEBVTT')) return text;
    final p = await Process.start('ffmpeg', ['-nostdin', '-hide_banner', '-loglevel', 'error', '-i', 'pipe:0', '-f', 'webvtt', 'pipe:1']);
    final out = p.stdout.fold<BytesBuilder>(BytesBuilder(), (b, d) => b..add(d));
    unawaited(p.stderr.drain<void>());
    p.stdin.add(bytes);
    await p.stdin.close();
    final code = await p.exitCode.timeout(const Duration(seconds: 20), onTimeout: () {
      p.kill(ProcessSignal.sigkill);
      return -1;
    });
    if (code != 0) throw ApiError(HttpStatus.badGateway, tr.couldntDoThat);
    return utf8.decode((await out).takeBytes(), allowMalformed: true);
  }

  /// Leaves the session (Back, another page, or the page closing).
  Future<Object?> _watchLeave(ApiRequest r) async {
    final s = _watching[r['session']];
    if (s == null) return {'left': true};
    _watchSessionOf(r);
    await _watchEnd(s);
    return {'left': true};
  }

  Future<void> _watchEnd(_WatchSession s) async {
    if (!identical(_watching[s.id], s)) return;
    _watching.remove(s.id);
    // An on-demand viewing is reported where it was left.
    if (s.report case final report?) {
      try {
        _onDemandStopped(await _app(s.profileId), s, report.position);
      } on Object catch (e) {
        debugPrint('On demand: no stopped report: $e');
      }
    }
    final export = household.export;
    if (export != null) {
      await export.hls.leave(s.packager, s.id);
    } else {
      await s.packager.stop();
    }
  }

  /// Ends sessions whose playlist nobody has fetched for [watchIdle].
  Future<void> _watchReap() async {
    final now = clock();
    for (final s in [..._watching.values]) {
      if (now.difference(s.lastFetch) > watchIdle) {
        await _watchEnd(s);
      }
    }
    if (_watching.isEmpty) {
      _watchReaper?.cancel();
      _watchReaper = null;
    }
  }

  Future<void> _endWatching() async {
    _watchReaper?.cancel();
    _watchReaper = null;
    for (final s in [..._watching.values]) {
      await _watchEnd(s);
    }
  }
}
