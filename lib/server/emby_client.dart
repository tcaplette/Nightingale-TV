import 'package:flutter/foundation.dart' show protected, visibleForTesting;

import '../jellyfin/jellyfin_client.dart';
import 'media_server.dart';

/// Emby: the Jellyfin client with Emby's auth headers and per-user routes.
/// Emby has no media segments, so breaks come from chapters and the app's
/// own analysis.
class EmbyClient extends JellyfinClient {
  EmbyClient({
    required super.serverUrl,
    required super.deviceId,
    required super.deviceName,
    super.accessToken,
    super.userId,
    super.httpClient,
  });

  factory EmbyClient.fromSession(ServerSession session, {required String deviceName}) => EmbyClient(
        serverUrl: session.serverUrl,
        deviceId: session.deviceId,
        deviceName: deviceName,
        accessToken: session.accessToken,
        userId: session.userId,
      );

  @override
  ServerKind get kind => ServerKind.emby;

  /// Emby reads the video range condition (hdr-sdr-fallback D2) as
  /// `VideoRange`, not Jellyfin's `VideoRangeType`, with its own names.
  @override
  @protected
  Map<String, Object?> profileForServer(Map<String, Object?> profile) => embyProfile(profile);

  /// [profile] with each `VideoRangeType` condition as Emby's `VideoRange`.
  /// Emby has one "Dolby Vision" range whatever the base layer, so Dolby
  /// Vision is left out: such files are converted, the safe side.
  @visibleForTesting
  static Map<String, Object?> embyProfile(Map<String, Object?> profile) {
    const names = {'SDR': 'SDR', 'HDR10': 'HDR 10', 'HDR10Plus': 'HDR 10+', 'HLG': 'HLG'};
    Map<String, Object?> condition(Map<String, Object?> c) {
      if (c['Property'] != 'VideoRangeType') return c;
      final ranges = {for (final r in '${c['Value']}'.split('|')) ?names[r]};
      return {...c, 'Property': 'VideoRange', 'Value': ranges.join('|')};
    }

    final codecProfiles = profile['CodecProfiles'];
    if (codecProfiles is! List) return profile;
    return {
      ...profile,
      'CodecProfiles': [
        for (final cp in codecProfiles.cast<Map<String, Object?>>())
          {
            ...cp,
            if (cp['Conditions'] case final List conditions)
              'Conditions': [for (final c in conditions.cast<Map<String, Object?>>()) condition(c)],
          },
      ],
    };
  }

  @override
  String get authorizationHeader {
    String q(String v) => v.replaceAll('"', "'");
    return 'Emby Client="${q(JellyfinClient.clientName)}", Device="${q(deviceName)}", '
        'DeviceId="${q(deviceId)}", Version="${JellyfinClient.clientVersion}"';
  }

  @override
  Map<String, String> get authHeaders => {
        'X-Emby-Authorization': authorizationHeader,
        'X-Emby-Token': ?accessToken,
      };

  @override
  Future<void> checkSession() => send('GET', '/Users/$userId');

  @override
  String get userPath => '/Users/$userId';

  @override
  String get viewsPath => '/Users/$userId/Views';
  @override
  Map<String, Object?> get viewsQuery => const {};
  @override
  String get itemsPath => '/Users/$userId/Items';
  @override
  Map<String, Object?> get itemsQuery => const {};

  @override
  Future<ServerInfo> publicInfo() async {
    final info = await super.publicInfo();
    return ServerInfo(url: info.url, name: info.name, version: info.version, id: info.id, kind: ServerKind.emby);
  }

  /// Emby ignores a parent it doesn't know and lists every item, so a root
  /// is asked for on its own: a deleted one answers 404 (gone).
  @override
  Future<Map<String, Object?>?> rootItem(String rootId, {String? fields}) async {
    final item = await getMap('$userPath/Items/$rootId');
    return fields != null && fields.split(',').contains('Etag') ? _withEtag(item) : item;
  }

  @override
  Future<List<MediaSegment>> commercialSegments(String itemId) async => const [];

  /// Emby's sources have their own ids (`mediasource_<item id>`); left out,
  /// Emby uses the first, as the app does on Jellyfin.
  @override
  String? mediaSourceIdOf(String itemId) => null;

  @override
  Map<String, Object?> reportJson(PlaybackReport report) => report.toJson()..remove('MediaSourceId');

  /// Emby's reasons can name only the audio while its URL also limits the
  /// video (`hevc-videobitdepth=8`, `hevc-profile=main`): it then converts
  /// the video at stream time. A copy only when the source's video fits.
  @override
  bool copiesVideo(Uri template, Map<String, Object?> source) =>
      super.copiesVideo(template, source) && videoFits(template, source);

  @visibleForTesting
  static bool videoFits(Uri template, Map<String, Object?> source) {
    final video = (source['MediaStreams'] as List? ?? const [])
        .cast<Map<String, Object?>>()
        .where((m) => m['Type'] == 'Video')
        .firstOrNull;
    if (video == null) return true;
    final q = {for (final e in template.queryParameters.entries) e.key.toLowerCase(): e.value.toLowerCase()};
    final codec = '${video['Codec'] ?? ''}'.toLowerCase();
    final codecs = q['videocodec']?.split(',');
    if (codecs != null && !codecs.contains(codec)) return false;
    final depth = int.tryParse(q['$codec-videobitdepth'] ?? '');
    if (depth != null && ((video['BitDepth'] as num?)?.toInt() ?? 8) > depth) return false;
    final profiles = q['$codec-profile']?.split(RegExp('[,|]'));
    final profile = (video['Profile'] as String?)?.toLowerCase();
    if (profiles != null && profile != null && !profiles.contains(profile)) return false;
    return true;
  }

  /// Items Emby lists without an Etag get one from when the file changed
  /// (and its size, when listed), for the index cache. Emby sends an item's
  /// ProductionYear only when asked, unlike Jellyfin: every query that names
  /// fields asks for it (movies merge across servers on title and year).
  @override
  Future<List<Map<String, Object?>>> allItems(Map<String, Object?> query, {int pageSize = 500}) async {
    final fields = query['Fields'];
    final wantsEtag = fields is String && fields.split(',').contains('Etag');
    final asked = fields is String ? fields.split(',') : const <String>[];
    final extra = [if (wantsEtag) 'DateModified', if (fields is String && !asked.contains('ProductionYear')) 'ProductionYear'];
    final items = await super.allItems(extra.isEmpty ? query : {...query, 'Fields': [...asked, ...extra].join(',')},
        pageSize: pageSize);
    if (!wantsEtag) return items;
    return [for (final item in items) _withEtag(item)];
  }

  static Map<String, Object?> _withEtag(Map<String, Object?> item) => item['Etag'] == null && item['DateModified'] != null
      ? {...item, 'Etag': '${item['DateModified']}|${_size(item) ?? ''}'}
      : item;

  static Object? _size(Map<String, Object?> item) => switch (item['MediaSources']) {
        [final Map<String, Object?> source, ...] => source['Size'],
        _ => item['Size'],
      };
}
