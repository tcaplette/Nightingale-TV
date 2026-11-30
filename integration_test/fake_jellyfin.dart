// A tiny Jellyfin for the UI tests: libraries, a folder tree, the items of
// a fake library, and empty answers for everything else. Videos don't
// stream (404), so playback shows "No signal", as with no server at all,
// unless [FakeJellyfin.videos] says what plays.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../test/fixtures.dart';

class FakeJellyfin {
  FakeJellyfin._(this._server, this.items, this.folders);

  /// The id `/System/Info/Public` reports.
  static const serverId = 'fake-server';

  /// Library ids.
  static const tvLibrary = 'tv';
  static const adsLibrary = 'ads';

  /// The folder inside the Commercials library holding [FakeItems.commercials].
  static const reelFolder = 'reels';

  final HttpServer _server;
  final FakeItems items;

  /// Folder-like items per library (the `/Items?IncludeItemTypes=Folder,…`
  /// listing).
  final Map<String, List<Map<String, Object?>>> folders;

  /// Paths asked for, e.g. to check what was scanned.
  final requests = <Uri>[];

  /// Playback reports: the path (`/Sessions/Playing/Stopped`…) and the
  /// JSON sent.
  final reports = <(String, Map<String, Object?>)>[];

  /// Collections: id → the ids of the items in it. One in [tvLibrary]'s
  /// folder listing when given at start; changing it changes what it holds.
  final collections = <String, List<String>>{};

  /// The file an item plays, directly; none by default.
  File? Function(String itemId)? videos;

  /// When true, every request fails (as if the server were down).
  bool down = false;

  /// Every item has subtitles (web player tests): an English SRT track
  /// (index 2) and a PGS one (index 3), served as WebVTT with the sign-in.
  bool subtitles = false;

  /// How long an item's subtitle listing takes (a server probing the file).
  Duration subtitleDelay = Duration.zero;

  /// How long a subtitle file takes (a server pulling a track out of the
  /// whole video file the first time).
  Duration captionDelay = Duration.zero;

  /// The English track, as WebVTT.
  static const englishVtt = 'WEBVTT\n\n00:00:01.000 --> 00:00:03.000\nHello there.\n';

  /// The password `/Users/AuthenticateByName` takes (any user name).
  static const password = 'fake-password';

  /// The token a sign-in gets.
  static const accessToken = 'fake-access-token-0123456789';

  String get url => 'http://127.0.0.1:${_server.port}';

  static Future<FakeJellyfin> start(FakeItems items, {Map<String, Map<String, List<String>>> collections = const {}}) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final folders = {
      adsLibrary: [
        {'Id': reelFolder, 'Name': '80s-2000s-commercial-compilation', 'Type': 'Folder', 'ParentId': 'root'},
        {'Id': 'bumpers', 'Name': 'Station bumpers', 'Type': 'Folder', 'ParentId': 'root'},
      ],
      tvLibrary: [
        {'Id': 'tv-root', 'Name': 'tv', 'Type': 'Folder', 'ParentId': 'root'},
        for (final s in items.series) {'Id': s['Id'], 'Name': s['Name'], 'Type': 'Series', 'ParentId': 'tv-root'},
        // name → (id → items).
        for (final c in collections.entries)
          for (final id in c.value.keys) {'Id': id, 'Name': c.key, 'Type': 'BoxSet', 'ParentId': 'tv-root'},
      ],
    };
    final fake = FakeJellyfin._(server, items, folders);
    for (final c in collections.values) {
      fake.collections.addAll(c);
    }
    server.listen(fake._handle);
    return fake;
  }

  Future<void> _handle(HttpRequest request) async {
    requests.add(request.uri);
    final response = request.response;
    void json(Object? body) {
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode(body));
    }

    final q = request.uri.queryParameters;
    final path = request.uri.path;
    if (down) {
      response.statusCode = HttpStatus.serviceUnavailable;
    } else if (path == '/System/Info/Public') {
      json({'ServerName': 'Fake', 'Version': '10.11.11', 'ProductName': 'Jellyfin Server', 'Id': serverId});
    } else if (path == '/Users/AuthenticateByName' && request.method == 'POST') {
      final body = jsonDecode(await utf8.decodeStream(request)) as Map<String, Object?>;
      if (body['Pw'] == password) {
        json({'AccessToken': accessToken, 'User': {'Id': 'u1', 'Name': body['Username']}});
      } else {
        response.statusCode = HttpStatus.unauthorized;
      }
    } else if (subtitles && RegExp(r'^/Users/[^/]+/Items/[^/]+$').hasMatch(path)) {
      final id = path.split('/')[3];
      await Future<void>.delayed(subtitleDelay);
      json({
        'Id': id,
        'MediaSources': [
          {
            'Id': id,
            'MediaStreams': [
              {'Type': 'Video', 'Index': 0},
              {'Type': 'Audio', 'Index': 1},
              {'Type': 'Subtitle', 'Index': 2, 'Codec': 'subrip', 'Language': 'eng', 'IsDefault': true},
              {'Type': 'Subtitle', 'Index': 3, 'Codec': 'PGSSUB', 'Language': 'fre'},
            ],
          },
        ],
      });
    } else if (subtitles && RegExp(r'^/Videos/[^/]+/[^/]+/Subtitles/2/\d+/Stream\.vtt$').hasMatch(path)) {
      final auth = '${request.headers.value('authorization')} ${request.headers.value('x-emby-token')}';
      await Future<void>.delayed(captionDelay);
      if (auth.contains(accessToken)) {
        response.headers.contentType = ContentType('text', 'vtt');
        response.write(englishVtt);
      } else {
        response.statusCode = HttpStatus.unauthorized;
      }
    } else if (path == '/QuickConnect/Enabled') {
      json(false);
    } else if (path == '/Users/Me') {
      json({'Id': 'u1', 'Name': 'tester'});
    } else if (path == '/UserViews') {
      json({
        'Items': [
          {'Id': adsLibrary, 'Name': 'Commercials', 'CollectionType': 'tvshows'},
          {'Id': tvLibrary, 'Name': 'TV Shows', 'CollectionType': 'tvshows'},
        ],
      });
    } else if (path == '/Items') {
      final list = _items(q['ParentId'] ?? '', (q['IncludeItemTypes'] ?? '').split(','));
      // Pages as Jellyfin sends them, so a large library is never one
      // answer (this server runs in the app's process).
      final start = int.tryParse(q['StartIndex'] ?? '') ?? 0;
      final limit = int.tryParse(q['Limit'] ?? '') ?? list.length;
      final page = start >= list.length ? const <Map<String, Object?>>[] : list.sublist(start, min(list.length, start + limit));
      json({'Items': page, 'TotalRecordCount': list.length, 'StartIndex': start});
    } else if (RegExp(r'^/Items/[^/]+/Images/(Logo|Primary)$').hasMatch(path)) {
      // A 1×1 PNG, only for a request with the sign-in.
      final auth = '${request.headers.value('authorization')} ${request.headers.value('x-emby-token')} ${q['api_key']}';
      if (auth.contains(accessToken)) {
        response.headers.contentType = ContentType('image', 'png');
        response.add(base64.decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='));
      } else {
        response.statusCode = HttpStatus.unauthorized;
      }
    } else if (videos != null && path.endsWith('/PlaybackInfo')) {
      final id = path.split('/')[2];
      json({
        'MediaSources': [
          {'Id': id, 'SupportsDirectPlay': true},
        ],
      });
    } else if (RegExp(r'^/Videos/[^/]+/stream$').hasMatch(path) && videos?.call(path.split('/')[2]) != null) {
      return serveFile(request, videos!(path.split('/')[2])!);
    } else if (path.startsWith('/Sessions')) {
      final body = await utf8.decodeStream(request);
      if (body.isNotEmpty) {
        if (jsonDecode(body) case final Map<String, Object?> j) reports.add((path, j));
      }
      response.statusCode = HttpStatus.noContent;
    } else {
      // Media segments (none) and video streams (none).
      response.statusCode = HttpStatus.notFound;
    }
    await response.close();
  }

  /// [_listing]s by parent and types: each worked out once, as the pages
  /// of one listing are asked for one after another.
  final _listings = <String, List<Map<String, Object?>>>{};

  List<Map<String, Object?>> _items(String parent, List<String> types) {
    if (types.contains('Folder')) return folders[parent] ?? const [];
    // Collections change during a test: never kept.
    if (collections.containsKey(parent)) return _listing(parent, types);
    return _listings.putIfAbsent('$parent|${types.join(',')}', () => _listing(parent, types));
  }

  List<Map<String, Object?>> _listing(String parent, List<String> types) {
    if (collections[parent] case final ids?) {
      return [
        for (final i in [...items.episodes, ...items.movies])
          if (ids.contains(i['Id']) && types.contains(i['Type'])) i,
      ];
    }
    final everything = switch (parent) {
      adsLibrary || reelFolder => items.commercials,
      tvLibrary || 'tv-root' => [...items.series, ...items.episodes, ...items.movies],
      _ => const <Map<String, Object?>>[],
    };
    return [for (final i in everything) if (types.contains(i['Type'])) i];
  }

  Future<void> close() => _server.close(force: true);
}

/// [file] as the answer to [request], whole or the range it asks for.
Future<void> serveFile(HttpRequest request, File file) async {
  final response = request.response;
  if (!file.existsSync()) {
    response.statusCode = HttpStatus.notFound;
    return response.close();
  }
  final length = file.lengthSync();
  final range = RegExp(r'bytes=(\d+)-(\d*)').firstMatch(request.headers.value('range') ?? '');
  final from = range == null ? 0 : int.parse(range.group(1)!);
  final to = range == null || range.group(2)!.isEmpty ? length : min(length, int.parse(range.group(2)!) + 1);
  response.headers
    ..contentType = ContentType('video', file.path.endsWith('.ts') ? 'mp2t' : 'mp4')
    ..set('accept-ranges', 'bytes');
  if (range != null) {
    response.statusCode = HttpStatus.partialContent;
    response.headers.set('content-range', 'bytes $from-${to - 1}/$length');
  }
  response.contentLength = to - from;
  try {
    await response.addStream(file.openRead(from, to));
    await response.close();
  } on Object {
    // The player closed the connection.
  }
}
