import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:nightingale_tv/jellyfin/jellyfin_client.dart';
import 'package:nightingale_tv/playback/playback_diagnostics.dart';
import 'package:nightingale_tv/playback/audio_tracks.dart';
import 'package:nightingale_tv/playback/subtitles.dart';
import 'package:nightingale_tv/playback/caption_size.dart';
import 'package:nightingale_tv/playback/caption_style.dart';
import 'package:nightingale_tv/playback/tuner_player.dart';
import 'package:nightingale_tv/playback/video_hole.dart';
import 'package:nightingale_tv/playback/video_look.dart';
import 'package:nightingale_tv/server/media_server.dart';

/// A Jellyfin that decides on bitrate the way the real one does, and logs
/// every call the tuner makes as it's made.
class FakeClient extends JellyfinClient {
  FakeClient(this.log, {super.serverUrl = 'https://jf.example', super.httpClient, super.userId, String accessToken = 't'})
      : super(deviceId: 'dev', deviceName: 'pc', accessToken: accessToken);

  /// Shared with the player, so the order of calls and opens shows.
  final List<String> log;

  /// Source bitrates (bits per second); 25 Mbps unless set.
  final bitrates = <String, int>{};
  final decisions = <({String id, int? maxBitrate, bool force, Map<String, Object?>? profile})>[];

  /// What [playbackDecision] answers for a source that plays directly (unless
  /// it's over the cap or forced): direct play when null, else a
  /// conversion, a direct stream if true.
  final converts = <String, bool>{};
  final stopped = <String>[];
  final reports = <(String kind, PlaybackReport report)>[];

  /// Answers [playbackDecision] only once this completes (when set).
  Completer<void>? holdDecisions;

  /// What [playbackDecision] throws instead of answering (a server that's
  /// down), when set.
  Object? decisionError;

  /// What [transcodeUri] throws instead of answering (Plex asks its server
  /// to start converting there), when set.
  Object? transcodeError;

  @override
  Future<Uri> transcodeUri(Uri template,
      {required String playSessionId, required Duration startAt, SubtitleTrack? burn, AudioTrack? audio}) {
    if (transcodeError case final e?) return Future.error(e);
    transcodeAudio.add(audio);
    return super.transcodeUri(template, playSessionId: playSessionId, startAt: startAt, burn: burn, audio: audio);
  }

  /// The audio track each [transcodeUri] asked for.
  final transcodeAudio = <AudioTrack?>[];

  /// Each item's audio tracks in its decisions (none unless set), and
  /// every request for them alone.
  List<AudioTrack> Function(String itemId) audioFor = (_) => const [];
  final audioRequests = <String>[];

  @override
  Future<List<AudioTrack>> audioTracks(String itemId) async {
    audioRequests.add(itemId);
    log.add('audio:$itemId');
    return audioFor(itemId);
  }

  /// Answers the playback reports only once this completes (when set): a
  /// slow link, where each request takes seconds.
  Completer<void>? holdReports;

  @override
  Future<PlaybackDecision> playbackDecision(String itemId,
      {int? maxBitrate,
      bool forceTranscode = false,
      Duration startAt = Duration.zero,
      Map<String, Object?>? profile}) async {
    decisions.add((id: itemId, maxBitrate: maxBitrate, force: forceTranscode, profile: profile));
    log.add('decide:$itemId');
    await holdDecisions?.future;
    if (decisionError case final e?) throw e;
    final over = maxBitrate != null && (bitrates[itemId] ?? 25000000) > maxBitrate;
    final template = transcodeTemplate('/videos/$itemId/stream.ts?DeviceId=dev&ApiKey=t&MediaSourceId=$itemId');
    final source = bitrates[itemId] ?? 25000000;
    final audio = audioFor(itemId);
    if (forceTranscode || over) {
      return PlaybackDecision.transcode(template, sourceBitrate: source, sourceCodec: 'hevc', audioTracks: audio);
    }
    final converted = converts[itemId];
    if (converted == null) return PlaybackDecision.direct(audioTracks: audio);
    return PlaybackDecision.transcode(template,
        directStream: converted, sourceBitrate: source, sourceCodec: 'hevc', audioTracks: audio);
  }

  /// Each item's subtitle tracks (none unless set), every request for
  /// them, and a hold on the answers (when set).
  List<SubtitleTrack> Function(String itemId) subtitlesFor = (_) => const [];
  final subtitleRequests = <String>[];
  Completer<void>? holdSubtitles;

  @override
  Future<List<SubtitleTrack>> subtitleTracks(String itemId) async {
    subtitleRequests.add(itemId);
    log.add('subtitles:$itemId');
    await holdSubtitles?.future;
    return subtitlesFor(itemId);
  }

  /// Transcodes in the source's own times, as Plex's are.
  bool sourceTime = false;

  @override
  bool get transcodeKeepsSourceTime => sourceTime;

  @override
  Future<void> stopTranscode(String playSessionId) async {
    stopped.add(playSessionId);
    log.add('stop:$playSessionId');
  }

  /// Every ping for a transcode job, by its play session.
  final pings = <String>[];

  @override
  Future<void> keepTranscodeAlive(String playSessionId) async {
    pings.add(playSessionId);
    log.add('ping:$playSessionId');
  }

  /// Each item's resume point (none unless set), and every read of one.
  Duration Function(String itemId) resumeFor = (_) => Duration.zero;
  final resumeReads = <String>[];

  /// Fails the resume point reads (when set).
  bool resumeFails = false;

  /// What [showProgress] answers, once [holdProgress] completes (when set).
  final progress = <String, EpisodeProgress>{};
  Completer<void>? holdProgress;

  @override
  Future<Map<String, EpisodeProgress>> showProgress(String seriesId) async {
    await holdProgress?.future;
    return {...progress};
  }

  @override
  Future<Duration> resumePoint(String itemId) async {
    resumeReads.add(itemId);
    log.add('resume:$itemId');
    if (resumeFails) throw ServerException('unreachable');
    return resumeFor(itemId);
  }

  @override
  Future<void> reportPlaybackStart(PlaybackReport report) async {
    reports.add(('start', report));
    log.add('report:start');
    if (holdReports case final hold?) await hold.future;
  }

  @override
  Future<void> reportPlaybackProgress(PlaybackReport report) async {
    reports.add(('progress', report));
    if (holdReports case final hold?) await hold.future;
  }

  @override
  Future<void> reportPlaybackStopped(PlaybackReport report) async {
    reports.add(('stopped', report));
    log.add('report:stopped');
    if (holdReports case final hold?) await hold.future;
  }
}

/// What [FakePlayer.open] does with a URL.
/// [noPicture]: mpv says "playing" but no frame comes (yet).
enum OpenResult { plays, throws, errors, hangs, noPicture }

class FakePlayer implements TunerPlayer {
  FakePlayer(this.log);

  final List<String> log;
  final opens = <({Uri url, Map<String, String> headers, Duration? start, Duration? end, bool exact})>[];

  /// URLs opened as live streams.
  final liveOpens = <Uri>[];
  OpenResult Function(Uri url) onOpen = (_) => OpenResult.plays;

  /// How far before [start] a keyframe join lands.
  Duration keyframeEarly = Duration.zero;

  final _playing = StreamController<bool>.broadcast();
  final _position = StreamController<Duration>.broadcast();
  final _error = StreamController<String>.broadcast();
  final _completed = StreamController<bool>.broadcast();
  bool _isPlaying = false;

  @override
  Stream<bool> get playingStream => _playing.stream;
  @override
  Stream<bool> get bufferingStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => _position.stream;
  @override
  Stream<void> get tracksStream => const Stream.empty();
  @override
  Stream<bool> get completedStream => _completed.stream;
  @override
  Stream<String> get errorStream => _error.stream;
  @override
  Stream<String> get logStream => const Stream.empty();

  @override
  bool get playing => _isPlaying;
  @override
  bool get buffering => false;
  @override
  Duration position = Duration.zero;

  @override
  Future<void> open(Uri url,
      {required Map<String, String> headers,
      Duration? start,
      Duration? end,
      bool exact = true,
      bool live = false,
      SubtitleChoice? subtitles,
      AudioRule audio = const AudioRule()}) async {
    opens.add((url: url, headers: headers, start: start, end: end, exact: exact));
    this.subtitles = subtitles;
    openAudio.add(audio);
    _playAudio(url, audio);
    openSubtitles.add(subtitles);
    if (live) liveOpens.add(url);
    log.add('open:${url.path}');
    queued = null;
    _moved = false;
    _isPlaying = false;
    paused = false;
    position = Duration.zero;
    final landed = (start ?? Duration.zero) - (exact ? Duration.zero : keyframeEarly);
    switch (onOpen(url)) {
      case OpenResult.plays:
        scheduleMicrotask(() {
          _isPlaying = true;
          _playing.add(true);
          showPicture(landed);
        });
      case OpenResult.noPicture:
        scheduleMicrotask(() {
          _isPlaying = true;
          _playing.add(true);
        });
      case OpenResult.throws:
        throw Exception('could not open');
      case OpenResult.errors:
        scheduleMicrotask(() => _error.add('could not open'));
      case OpenResult.hangs:
        break;
    }
  }

  /// The first frames, from [at]: the position moves on from where it landed.
  void showPicture(Duration at) {
    _position.add(at);
    _position.add(at + const Duration(milliseconds: 40));
  }

  /// A playback error some time after starting.
  void failNow() => _error.add('stream broke');

  /// A playback error saying [message].
  void debugError(String message) => _error.add(message);

  /// The file ends with nothing queued (before its scheduled end).
  void complete() => _completed.add(true);

  @override
  Future<void> stop() async {
    _isPlaying = false;
    queued = null;
    _moved = false;
    log.add('stop-player');
  }

  /// Paused now, and every [seek]'s position.
  bool paused = false;
  final seeks = <Duration>[];

  /// What [resume] does: throws when set.
  bool failResume = false;

  @override
  Future<void> pause() async {
    paused = true;
    log.add('pause');
  }

  @override
  Future<void> resume() async {
    log.add('resume');
    if (failResume) throw Exception('could not resume');
    paused = false;
  }

  @override
  Future<void> seek(Duration to) async {
    seeks.add(to);
    position = to;
    log.add('seek:${to.inSeconds}');
  }

  // ---- The playlist ------------------------------------------------------------

  /// Every [enqueue], and what's queued now.
  final enqueued = <({Uri url, Map<String, String> headers, Duration? start, Duration? end})>[];
  ({Uri url, Map<String, String> headers, Duration? start, Duration? end})? queued;
  bool _moved = false;
  final _advanced = StreamController<void>.broadcast();

  @override
  Stream<void> get advanced => _advanced.stream;

  @override
  Future<void> enqueue(Uri url,
      {required Map<String, String> headers,
      Duration? start,
      Duration? end,
      SubtitleChoice? subtitles,
      AudioRule audio = const AudioRule()}) async {
    queuedSubtitles = subtitles;
    queuedAudio = audio;
    final item = (url: url, headers: headers, start: start, end: end);
    enqueued.add(item);
    queued = item;
    _moved = false;
    log.add('enqueue:${url.path}');
  }

  @override
  Future<bool> advance() async {
    if (_moved) return true;
    if (queued == null) return false;
    log.add('advance');
    _moveOn();
    return true;
  }

  @override
  Future<void> clearQueue() async {
    if (queued != null) log.add('clear-queue');
    queued = null;
  }

  /// The item playing reached its end: on to the queued one, if any, as
  /// the player does by itself.
  void reachEnd() {
    if (queued == null) return;
    log.add('moved-on');
    _moveOn();
  }

  void _moveOn() {
    final item = queued!;
    queued = null;
    subtitles = queuedSubtitles;
    _playAudio(item.url, queuedAudio);
    _moved = true;
    position = item.start ?? Duration.zero;
    _advanced.add(null);
    if (!holdPicture) scheduleMicrotask(() => showPicture(item.start ?? Duration.zero));
  }

  /// A queued item that moved on shows no picture until [showPicture].
  bool holdPicture = false;

  /// The subtitles on screen now, what each open started with, every
  /// [setSubtitles], and what the queued item shows.
  SubtitleChoice? subtitles;
  final openSubtitles = <SubtitleChoice?>[];
  final subtitleChanges = <SubtitleChoice?>[];
  SubtitleChoice? queuedSubtitles;

  @override
  Future<void> setSubtitles(SubtitleChoice? choice) async {
    if (choice != subtitles) subtitleChanges.add(choice);
    subtitles = choice;
  }

  // ---- Audio tracks (audio-tracks) ----------------------------------------------

  /// The audio tracks the player lists for a URL (none unless set).
  List<AudioTrack> Function(Uri url) audioFor = (_) => const [];

  /// The rule each open started with, every [setAudio], the queued item's
  /// rule, and the URL playing.
  final openAudio = <AudioRule>[];
  final audioChanges = <AudioRule>[];
  AudioRule audioRule = const AudioRule();
  AudioRule queuedAudio = const AudioRule();
  Uri? _audioUrl;

  @override
  final ValueNotifier<List<AudioTrack>> audioTracks = ValueNotifier(const []);

  /// The track playing now.
  AudioTrack? get audioPlaying => audioTracks.value.where((t) => t.selected).firstOrNull;

  void _playAudio(Uri url, AudioRule rule) {
    _audioUrl = url;
    audioRule = rule;
    final tracks = audioFor(url);
    final chosen = rule.choose(tracks);
    audioTracks.value = [for (final t in tracks) t.copyWith(selected: identical(t, chosen))];
  }

  /// Lists [audioFor]'s tracks for what's playing again, as a stream that
  /// gains tracks does (or the URL last opened when none is known).
  void publishAudio() => _playAudio(_audioUrl ?? opens.lastOrNull?.url ?? Uri(), audioRule);

  @override
  Future<void> setAudio(AudioRule rule) async {
    audioChanges.add(rule);
    log.add('set-audio');
    if (_audioUrl case final url?) _playAudio(url, rule);
  }

  /// Every [setVolumeLeveling], in order.
  final leveling = <bool>[];

  @override
  Future<void> setVolumeLeveling(bool on) async => leveling.add(on);

  /// Every [setCaptionSize], in order.
  final captionSizes = <CaptionSize>[];

  @override
  Future<void> setCaptionSize(CaptionSize size) async => captionSizes.add(size);

  /// Every [setCaptionLook], in order.
  final captionLooks = <CaptionLook>[];

  @override
  Future<void> setCaptionLook(CaptionLook look) async => captionLooks.add(look);

  /// Every [setVolume], in order.
  final volumes = <double>[];

  /// The volume last set.
  double get volume => volumes.isEmpty ? 1 : volumes.last;

  @override
  Future<void> setVolume(double volume) async => volumes.add(volume);

  /// Every [setSpeed], in order.
  final speeds = <double>[];

  @override
  Future<void> setSpeed(double speed) async => speeds.add(speed);

  @override
  Future<void> dispose() async {}

  @override
  Widget buildVideo({BoxFit fit = BoxFit.contain}) {
    lastFit = fit;
    if (!onVideoLayer) return const SizedBox.expand();
    return ListenableBuilder(
      listenable: Listenable.merge([videoSize, hasPicture]),
      builder: (context, _) =>
          VideoHole(video: videoSize.value, fit: fit, open: hasPicture.value, holes: holes),
    );
  }

  /// On the video layer: the picture, and each place the layer was given.
  final videoSize = ValueNotifier<Size?>(const Size(1920, 1080));
  final hasPicture = ValueNotifier(true);
  final places = <Rect>[];
  late final holes = VideoHoles((_, picture) {
    places.add(picture);
    return true;
  });

  /// Whether it plays as Android's player does, on a system layer.
  @override
  bool onVideoLayer = false;

  @override
  final ValueNotifier<bool> videoLookApplied = ValueNotifier(true);

  /// Every [setVideoLook], in order.
  final looks = <(VideoLook, bool)>[];

  @override
  void setVideoLook(VideoLook look, {bool drawn = true}) {
    if (looks.isEmpty || looks.last != (look, drawn)) looks.add((look, drawn));
  }

  @override
  Widget buildCaptions() => const SizedBox.expand(key: ValueKey('captions'));

  /// How the picture last asked for the video to fit.
  BoxFit? lastFit;

  @override
  Future<double?> debugPosition() async => position.inMilliseconds / 1000;
  @override
  Future<FrameCounts> debugFrames() async => (dropped: 0, decoderDropped: 0, delayed: 0, mistimed: 0);
  @override
  Future<List<String>> debugLive() async => const [];
  @override
  Future<List<String>> debugStall() async => const [];
  @override
  Future<String?> debugStream() async => null;
  @override
  Future<Duration?> debugFrameGap(Duration window) async => null;

  /// What [bufferedSeconds] says (as the player would right now), and how often
  /// it was read.
  double? buffered;
  int bufferedReads = 0;

  @override
  Future<double?> bufferedSeconds() async {
    bufferedReads++;
    return buffered;
  }

  /// The open file's average bitrate (bits per second).
  int? fileBitrate;

  @override
  Future<int?> averageBitrate() async => fileBitrate;
}

/// The Audio Test clip's tracks (make_media.sh), as a player lists them.
final audioTestTracks = [
  AudioTrack(position: 0, serverId: '1', language: 'eng', title: 'Main', channels: 2, isDefault: true),
  AudioTrack(position: 1, serverId: '2', language: 'eng', title: "Director's commentary", channels: 2, isCommentary: true),
  AudioTrack(position: 2, serverId: '3', language: 'spa', channels: 2),
  AudioTrack(position: 3, serverId: '4', language: 'eng', title: 'Audio Description', channels: 2),
];
