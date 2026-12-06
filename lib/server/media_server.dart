import '../playback/audio_tracks.dart';
export '../playback/audio_tracks.dart' show AudioTrack;
import '../commercials/commercial_pool.dart';
import '../library/library_index.dart';
import 'live_tv.dart';
import '../library/index_builder.dart';

/// The kinds of media server a profile can sign in to.
enum ServerKind {
  jellyfin('Jellyfin'),
  emby('Emby'),
  plex('Plex'),

  /// An SMB share (smb-sources): files with no media server.
  smb('SMB'),

  /// A Google account's picked YouTube subscriptions
  /// (youtube-subscriptions D1), played in YouTube's own player.
  youtube('YouTube');

  const ServerKind(this.label);

  final String label;

  /// Sign-ins and hints saved before server kinds existed are Jellyfin.
  static ServerKind fromJson(Object? name) =>
      values.where((k) => k.name == name).firstOrNull ?? ServerKind.jellyfin;
}

class ServerException implements Exception {
  ServerException(this.message, {this.statusCode, this.answer, this.detail = const {}, this.cause});

  final String message;

  /// What went wrong in the message's own words, when another message
  /// wants to quote it.
  final String? cause;
  final int? statusCode;

  /// The start of the server's answer, for telling causes apart (a busy
  /// tuner, say); never shown as it is.
  final String? answer;

  /// Facts for a report about this failure, as tags (an SMB failure's
  /// `smb`, `status` and `who`); never message text or names.
  final Map<String, String> detail;

  /// The server couldn't be reached at all (no answer, timeout), as opposed
  /// to answering with an error.
  bool get unreachable => statusCode == null;

  @override
  String toString() => message;
}

class ServerSession {
  const ServerSession({
    required this.serverUrl,
    required this.serverName,
    required this.userId,
    required this.userName,
    required this.accessToken,
    required this.deviceId,
    this.serverId,
    this.kind = ServerKind.jellyfin,
    this.accountToken,
    this.relay = false,
    this.clientId,
  });

  final String serverUrl;
  final String serverName;
  final String userId;
  final String userName;

  /// The token for the server itself. On Plex it's the server's token from
  /// the account's resource list, which differs from [accountToken] on
  /// shared servers.
  final String accessToken;
  final String deviceId;

  /// The server's own id, which stays the same if its address changes
  /// (Plex's machine identifier). Sign-ins saved before it was recorded
  /// don't have it yet.
  final String? serverId;
  final ServerKind kind;

  /// Plex only: the plex.tv token of the signed-in (Home) user, to find the
  /// server again when its address changes and to sign out.
  final String? accountToken;

  /// Plex only: [serverUrl] is Plex's relay, which limits quality.
  final bool relay;

  /// YouTube only: the user's own Google client's id (D10); null for the
  /// app's shared client. Its secret is in the secret store with the token.
  final String? clientId;

  /// Jellyfin sign-ins are saved exactly as before server kinds existed.
  Map<String, Object?> toJson() => {
        'serverUrl': serverUrl,
        'serverName': serverName,
        'userId': userId,
        'userName': userName,
        'accessToken': accessToken,
        'deviceId': deviceId,
        if (serverId != null) 'serverId': serverId,
        if (kind != ServerKind.jellyfin) 'kind': kind.name,
        if (accountToken != null) 'accountToken': accountToken,
        if (relay) 'relay': true,
        if (clientId != null) 'clientId': clientId,
      };

  ServerSession _copy(
          {String? serverUrl, String? deviceId, String? serverId, bool? relay, String? accessToken, String? serverName}) =>
      ServerSession(
        serverUrl: serverUrl ?? this.serverUrl,
        serverName: serverName ?? this.serverName,
        userId: userId,
        userName: userName,
        accessToken: accessToken ?? this.accessToken,
        deviceId: deviceId ?? this.deviceId,
        serverId: serverId ?? this.serverId,
        kind: kind,
        accountToken: accountToken,
        relay: relay ?? this.relay,
        clientId: clientId,
      );

  /// The same sign-in, identifying this PC as [id].
  ServerSession withDeviceId(String id) => _copy(deviceId: id);

  /// The same sign-in under another [name] (a share renamed).
  ServerSession withServerName(String name) => _copy(serverName: name);

  /// The same sign-in, knowing the server's [id].
  ServerSession withServerId(String id) => _copy(serverId: id);

  /// The same sign-in, reaching the server at [url] ([relay]: Plex's relay),
  /// with the server's current [accessToken].
  ServerSession withServerUrl(String url, {bool relay = false, String? accessToken}) =>
      _copy(serverUrl: url, relay: relay, accessToken: accessToken);

  factory ServerSession.fromJson(Map<String, Object?> json) {
    final kind = ServerKind.fromJson(json['kind']);
    return ServerSession(
      serverUrl: json['serverUrl'] as String,
      serverName: json['serverName'] as String? ?? kind.label,
      userId: json['userId'] as String,
      userName: json['userName'] as String,
      accessToken: json['accessToken'] as String,
      deviceId: json['deviceId'] as String,
      serverId: json['serverId'] as String?,
      kind: kind,
      accountToken: json['accountToken'] as String?,
      relay: json['relay'] == true,
      clientId: json['clientId'] as String?,
    );
  }
}

class ServerInfo {
  const ServerInfo({required this.url, required this.name, required this.version, this.id, this.kind = ServerKind.jellyfin});

  final String url;
  final String name;
  final String version;

  /// Null only for servers too old to report it.
  final String? id;
  final ServerKind kind;
}

/// A stretch of a video, e.g. a Jellyfin media segment.
typedef MediaSegment = ({Duration start, Duration end});

/// A folder in a library, or a video in one, for picking commercial
/// folders and channel sources. Built from the items the server lists to any
/// user (folders, shows, seasons, collections, movies and other videos),
/// never from server file-system paths.
class FolderNode {
  FolderNode({required this.id, required this.name, required this.type, this.index, List<FolderNode>? children})
      : children = children ?? [];

  final String id;
  final String name;

  /// `Folder`, `Series`, `Season` or `BoxSet` (Jellyfin's item types), or
  /// a leaf: `Movie`, or `Video` for any other video (home videos, music
  /// videos, trailers).
  final String type;
  final int? index;
  final List<FolderNode> children;

  /// A movie or another video, not a folder: it's picked, never opened.
  bool get isVideo => type == movieType || type == videoType;

  static const movieType = 'Movie';
  static const videoType = 'Video';

  static const itemTypes = 'Folder,Series,Season,BoxSet,Movie,Video,MusicVideo,Trailer';

  /// Jellyfin's video types other than movies, all shown as [videoType].
  static const _otherVideos = {'Video', 'MusicVideo', 'Trailer'};

  /// What a picker lists of [nodes]: with [programsOnly] (channel and block
  /// sources), the only videos are movies, since nothing else plays as a
  /// program; otherwise everything (commercial pools).
  static List<FolderNode> shown(List<FolderNode> nodes, {required bool programsOnly}) {
    if (!programsOnly) return nodes;
    return [
      for (final n in nodes)
        if (n.type != videoType)
          n.isVideo
              ? n
              : FolderNode(
                  id: n.id,
                  name: n.name,
                  type: n.type,
                  index: n.index,
                  children: shown(n.children, programsOnly: true)),
    ];
  }

  /// Rebuilds the tree from a recursive Jellyfin listing. Each item's
  /// `ParentId` points at its folder (a movie's at the folder above its
  /// own, which Jellyfin and Emby merge into the movie when it holds only
  /// that movie); items whose parent isn't in the
  /// listing are the top level (a library's storage folders). Virtual items
  /// (placeholder seasons for missing episodes) are left out.
  static List<FolderNode> buildTree(List<Map<String, Object?>> items) {
    final real = [for (final i in items) if (i['LocationType'] != 'Virtual') i];
    final nodes = <String, FolderNode>{
      for (final i in real)
        i['Id'] as String: FolderNode(
          id: i['Id'] as String,
          name: (i['Name'] as String?)?.trim() ?? '',
          type: switch (i['Type'] as String?) {
            null => 'Folder',
            final t when _otherVideos.contains(t) => videoType,
            final t => t,
          },
          index: i['IndexNumber'] as int?,
        ),
    };
    final top = <FolderNode>[];
    for (final i in real) {
      final node = nodes[i['Id'] as String]!;
      final parent = nodes[i['ParentId']];
      if (parent != null && parent != node) {
        parent.children.add(node);
      } else {
        top.add(node);
      }
    }
    for (final n in nodes.values) {
      n.children.sort(compare);
    }
    top.sort(compare);
    return top;
  }

  /// Folders before videos; seasons by number; everything else by name,
  /// numbers in order ("Season 2" before "Season 10").
  static int compare(FolderNode a, FolderNode b) {
    if (a.isVideo != b.isVideo) return a.isVideo ? 1 : -1;
    if (a.type == 'Season' && b.type == 'Season' && a.index != null && b.index != null) {
      final byIndex = a.index!.compareTo(b.index!);
      if (byIndex != 0) return byIndex;
    }
    return naturalCompare(a.name, b.name);
  }

  static int naturalCompare(String a, String b) {
    final re = RegExp(r'(\d+)|(\D+)');
    final x = re.allMatches(a.toLowerCase()).toList(), y = re.allMatches(b.toLowerCase()).toList();
    for (var i = 0; i < x.length && i < y.length; i++) {
      final p = x[i][0]!, q = y[i][0]!;
      final c = x[i][1] != null && y[i][1] != null ? compareDigits(p, q) : p.compareTo(q);
      if (c != 0) return c;
    }
    return x.length.compareTo(y.length);
  }

  /// Two runs of digits by value, at any length and without parsing:
  /// leading zeros aside, the longer run is larger; equal values order the
  /// shorter spelling first ("7" before "07").
  static int compareDigits(String p, String q) {
    final a = p.replaceFirst(RegExp(r'^0+(?=\d)'), ''), b = q.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (a.length != b.length) return a.length.compareTo(b.length);
    final c = a.compareTo(b);
    return c != 0 ? c : p.length.compareTo(q.length);
  }
}

class ServerLibrary {
  const ServerLibrary({required this.id, required this.name, this.collectionType});

  final String id;
  final String name;

  /// In Jellyfin's terms, for every server: `movies`, `tvshows`, `music`,
  /// `homevideos`, `musicvideos`, `mixed` (null), ...
  final String? collectionType;

  bool get isVideo =>
      collectionType == null ||
      const {'movies', 'tvshows', 'homevideos', 'musicvideos', 'mixed'}
          .contains(collectionType);

  /// A library of songs.
  bool get isMusic => collectionType == 'music';

  /// Jellyfin's and Emby's view of the collections: browsed for pools and
  /// sources, never scanned for programs (its items are in other libraries).
  bool get isCollections => collectionType == 'boxsets';
}

/// What [MediaServer.playbackDecision] decided: direct play (from
/// [MediaServer.streamUri]), or a conversion whose URL template is
/// [transcodeTemplate]: a direct stream when it keeps the video
/// ([directStream]), a transcode otherwise.
class PlaybackDecision {
  const PlaybackDecision.direct({this.audioTracks = const []})
      : transcodeTemplate = null,
        directStream = false,
        sourceBitrate = null,
        sourceCodec = null;
  const PlaybackDecision.transcode(Uri this.transcodeTemplate,
      {this.directStream = false, this.sourceBitrate, this.sourceCodec, this.audioTracks = const []});

  final Uri? transcodeTemplate;

  /// The conversion copies the video (remux, or audio only).
  final bool directStream;

  /// The original video's bitrate (bits per second) and codec, as the server
  /// knows them; null when it doesn't.
  final int? sourceBitrate;
  final String? sourceCodec;

  /// The item's audio tracks as the server's answer lists them
  /// (audio-tracks D2), in the file's order; empty when it didn't say.
  final List<AudioTrack> audioTracks;

  bool get transcode => transcodeTemplate != null;
}

/// One subtitle track of an item, as its server lists it (subtitles spec).
class SubtitleTrack {
  const SubtitleTrack({
    required this.id,
    required this.codec,
    this.language,
    this.languageTag,
    this.title,
    this.isDefault = false,
    this.isForced = false,
    this.isExternal = false,
    this.position,
    this.source,
    this.burnsWhenConverting = false,
  });

  /// The server's id for it: the stream index on Jellyfin and Emby, the
  /// stream id on Plex.
  final String id;

  /// Lower case, in the server's words (`subrip`, `srt`, `ass`, `pgssub`…).
  final String codec;

  /// ISO 639-2 (`eng`), null when the server doesn't know it.
  final String? language;

  /// The language as the server wrote it (`zh-Hant`, `zh-TW`, `chi`), which
  /// can say the script or region that [language] loses (cjk-languages D6).
  final String? languageTag;
  final String? title;
  final bool isDefault;
  final bool isForced;

  /// A file beside the video (`Movie.en.srt`), not inside it.
  final bool isExternal;

  /// Inside the file: its place among the file's subtitle tracks (0 for the
  /// first), which is the order players list them in. Null when external.
  final int? position;

  /// What the server's subtitle requests name besides the item: the media
  /// source on Jellyfin and Emby, the part on Plex.
  final String? source;

  /// Converting, the server has to draw it into the picture: image tracks
  /// (PGS, VobSub, DVB), and on Plex any track inside the file, which Plex
  /// can't hand out on its own.
  final bool burnsWhenConverting;

  static const _imageCodecs = {
    'pgs', 'pgssub', 'hdmv_pgs_subtitle', 'dvdsub', 'dvd_subtitle', 'vobsub', 'dvbsub', 'dvb_subtitle', 'xsub'
  };

  /// A picture track (PGS, VobSub, DVB), which can't be loaded on its own.
  bool get isImage => isImageCodec(codec);

  static bool isImageCodec(String codec) => _imageCodecs.contains(codec);

  /// The file format a text track loads as: `ass`, `vtt` or `srt`.
  String get textFormat => switch (codec) {
        'ass' || 'ssa' => 'ass',
        'vtt' || 'webvtt' => 'vtt',
        _ => 'srt',
      };

  @override
  bool operator ==(Object other) =>
      other is SubtitleTrack &&
      other.id == id &&
      other.codec == codec &&
      other.language == language &&
      other.languageTag == languageTag &&
      other.title == title &&
      other.isDefault == isDefault &&
      other.isForced == isForced &&
      other.isExternal == isExternal &&
      other.position == position &&
      other.source == source;

  @override
  int get hashCode => Object.hash(id, codec, language, languageTag, title, isDefault, isForced, isExternal, position, source);

  @override
  String toString() => 'SubtitleTrack($id $codec ${language ?? '-'}${title == null ? '' : ' "$title"'}'
      '${isDefault ? ' default' : ''}${isForced ? ' forced' : ''}${isExternal ? ' external' : ' #$position'})';
}

enum PlayMethod {
  directPlay('DirectPlay'),
  directStream('DirectStream'),
  transcode('Transcode');

  const PlayMethod(this.json);

  final String json;
}

class PlaybackReport {
  const PlaybackReport({
    required this.itemId,
    required this.playSessionId,
    required this.position,
    this.isPaused = false,
    this.playMethod = PlayMethod.directPlay,
    this.runtime,
  });

  final String itemId;
  final String playSessionId;
  final Duration position;
  final bool isPaused;
  final PlayMethod playMethod;

  /// The item's length, for servers whose reports carry it (Plex).
  final Duration? runtime;

  Map<String, Object?> toJson() => {
        'ItemId': itemId,
        'MediaSourceId': itemId,
        'PlaySessionId': playSessionId,
        'PositionTicks': position.inMicroseconds * 10,
        'IsPaused': isPaused,
        'CanSeek': false,
        'PlayMethod': playMethod.json,
      };
}

/// Artwork the app shows.
enum ImageKind {
  /// Posters and thumbnails.
  primary,

  /// A show's or channel's clear logo.
  logo,
}

/// One episode's watch status on its server (on-demand D5): watched, its
/// resume point, and when it was last played (null when the server doesn't
/// say).
typedef EpisodeProgress = ({bool played, Duration resume, DateTime? last});

/// A Jellyfin, Emby or Plex server, signed in or not: what the app asks of
/// it. Every client keeps the same rules for when it's asked and what a
/// failure means (media-servers spec).
abstract interface class MediaServer {
  ServerKind get kind;
  String get serverUrl;

  /// This profile's device id (Plex's client identifier).
  String get deviceId;

  /// Headers every request to the server carries, media included.
  Map<String, String> get authHeaders;

  /// The server's name, version and id, from a request that needs no
  /// sign-in. Throws [ServerException] when no server of this kind answers.
  Future<ServerInfo> publicInfo();

  /// Throws [ServerException] (401) if the sign-in is no longer valid.
  Future<void> checkSession();

  /// Ends the sign-in on the server.
  Future<void> logout();

  Future<List<ServerLibrary>> libraries();

  /// The whole index of the user's video and music libraries (see
  /// `fetchLibraryIndex`), with the programs under each of [channelRoots]
  /// (channel and block source roots) recorded. With [providerIds], titles'
  /// TVDB, TMDB and IMDb ids are asked for too (multi-server). With
  /// [finish], the worker that builds the index also saves it as a server's
  /// library part (multi-server-memory D2) and marks it written.
  Future<LibraryIndex> fetchLibraryIndex(
      {List<CommercialPool> pools = const [],
      Set<String> channelRoots = const {},
      bool providerIds = false,
      void Function(String status)? onStatus,
      void Function(List<ServerLibrary> libraries)? onLibraries,
      IndexFinish? finish});

  /// The ids of the videos under root [rootId] (a library, folder, show,
  /// season or collection), recursively; nothing else of them.
  Future<List<String>> idsUnder(String rootId);

  /// The folders inside library [libraryId], as a tree.
  Future<List<FolderNode>> folderTree(String libraryId);

  /// The commercial stretches the server knows in [itemId], in order; none
  /// when it has no such feature.
  Future<List<MediaSegment>> commercialSegments(String itemId);

  /// The original file of [sourceId], for direct play and analysis.
  Uri streamUri(String sourceId);

  /// A cheap request that keeps connections to the server open.
  Uri get pingUri;

  /// Whether [itemId] can be direct-played under [maxBitrate] (bits per
  /// second; null for no limit) on a device described by [profile] (a
  /// Jellyfin-style device profile; the Linux one when null). With
  /// [forceTranscode], direct play and stream copy are ruled out.
  Future<PlaybackDecision> playbackDecision(String itemId,
      {int? maxBitrate, bool forceTranscode = false, Duration startAt = Duration.zero, Map<String, Object?>? profile});

  /// One transcode job's URL: [template] joined at [startAt], under its own
  /// [playSessionId]. Plex asks for the job's decision first. [burn]: a
  /// subtitle track the server draws into the picture (one whose
  /// [SubtitleTrack.burnsWhenConverting]); none asks for no subtitles.
  /// [audio]: the audio track converted (audio-tracks D5), one of the
  /// decision's [PlaybackDecision.audioTracks]; null for the server's
  /// own choice.
  Future<Uri> transcodeUri(Uri template,
      {required String playSessionId, required Duration startAt, SubtitleTrack? burn, AudioTrack? audio});

  /// The audio tracks of [itemId] in the file's order, from one item
  /// request (the Live TV export's input, audio-tracks D7); none when the
  /// server can't say.
  Future<List<AudioTrack>> audioTracks(String itemId);

  /// The subtitle tracks of [itemId], embedded and external, in the
  /// server's order (one item request).
  Future<List<SubtitleTrack>> subtitleTracks(String itemId);

  /// Where text track [track] of [itemId] loads from on its own, as
  /// [format] (`srt`, `vtt` or `ass`; null for the track's own), its cues
  /// timed from [startAt] in the item (a conversion that restarts its
  /// timeline where it joined). Null when the server can't serve it on its
  /// own (an image track, or a Plex track inside the file). Auth goes in
  /// [authHeaders], never in the URL.
  Uri? subtitleUri(String itemId, SubtitleTrack track, {Duration startAt = Duration.zero, String? format});

  /// Stops the transcode job [playSessionId] started by this device.
  Future<void> stopTranscode(String playSessionId);

  /// Keeps the transcode job [playSessionId] running without reporting
  /// playback: nothing is recorded for the user, and the dashboard isn't
  /// told (play-reporting, sent while reports are off).
  Future<void> keepTranscodeAlive(String playSessionId);

  /// Where [itemId] resumes for the signed-in user (its resume point, from
  /// any client); zero when it has none.
  Future<Duration> resumePoint(String itemId);

  /// Each episode of show [seriesId] (by episode id) as the signed-in user
  /// has watched it (on-demand D5): played, its resume point, and when it
  /// was last played. Episodes the server says nothing about are left out.
  Future<Map<String, EpisodeProgress>> showProgress(String seriesId);

  /// Whether a transcode's stream keeps the source's own times (Plex's HLS
  /// playlists cover the whole item, and the player starts at the join
  /// point), rather than starting at 0 where it joined (Jellyfin and Emby).
  bool get transcodeKeepsSourceTime;

  Uri imageUri(String itemId, ImageKind kind, {int? maxHeight, String? tag});

  Future<void> reportPlaybackStart(PlaybackReport report);
  Future<void> reportPlaybackProgress(PlaybackReport report);
  Future<void> reportPlaybackStopped(PlaybackReport report);

  /// The server's Live TV (live-tv-sources); null for a server without the
  /// capability.
  LiveTv? get liveTv;

  void close();
}
