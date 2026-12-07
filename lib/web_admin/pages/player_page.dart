import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../channels/channel.dart';
import '../../l10n/tr.dart';
import '../../playback/caption_size.dart';
import '../../playback/caption_style.dart';
import '../api_client.dart';
import '../app.dart';
import '../browser.dart';
import '../video_element.dart';
import '../widgets/channel_icon.dart';
import 'watch_page.dart';
import '../../ui/widgets/server_text.dart';
import '../../ui/logical_keys.dart';

/// A channel of the Watch list, as `watch/channels` gives it.
typedef WatchChannel = Map<String, Object?>;

/// A channel opened from Watch or the Guide (web-player): the profile's
/// channel list, then YouTube's player for a YouTube channel and the web
/// player for every other.
class WatchChannelPage extends StatefulWidget {
  const WatchChannelPage({super.key, required this.profileId, required this.channelId, this.from = 'watch'});
  final String profileId;
  final String channelId;

  /// The page it was opened from (`watch` or `guide`), where Back goes.
  final String from;

  @override
  State<WatchChannelPage> createState() => _WatchChannelPageState();
}

class _WatchChannelPageState extends State<WatchChannelPage> {
  /// The last list, by profile: a channel change doesn't wait for it again.
  static final _lists = <String, Map<String, Object?>>{};

  Map<String, Object?>? _list;
  String? _error;

  @override
  void initState() {
    super.initState();
    _list = _lists[widget.profileId];
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final list = (await context.api.get('profiles/${widget.profileId}/watch/channels'))! as Map<String, Object?>;
      _lists[widget.profileId] = list;
      if (mounted) setState(() => _list = list);
    } on ApiException catch (e) {
      if (mounted && _list == null) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    if (list == null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Text(_error!, style: const TextStyle(color: Colors.white)),
        ),
      );
    }
    final channels = (list['channels'] as List).cast<WatchChannel>();
    final channel = channels.where((c) => c['id'] == widget.channelId).firstOrNull;
    if (channel != null && channel['kind'] == 'youtube') {
      return WatchPlayerPage(profileId: widget.profileId, channelId: widget.channelId, from: widget.from);
    }
    return PlayerPage(profileId: widget.profileId, channels: channels, channelId: widget.channelId, from: widget.from);
  }
}

/// Where a session's stream is: its playlist and the rewind window.
class _Stream {
  _Stream(Map<String, Object?> j, this.clockOffset)
      : playlist = j['playlist'] as String,
        behind = Duration(milliseconds: (((j['behind'] as num?) ?? 0) * 1000).round()),
        earliest = DateTime.parse(j['earliest'] as String),
        timeshift = j['timeshift'] != false,
        onDemand = j['onDemand'] == true;
  final String playlist;

  /// An on-demand viewing (on-demand D8): its own stream, no live point.
  final bool onDemand;

  /// How far behind the schedule the stream itself plays (zero: shared).
  final Duration behind;
  final DateTime earliest;
  final bool timeshift;

  /// The server's clock less the browser's.
  final Duration clockOffset;

  bool get own => onDemand || behind > Duration.zero;
}

/// One caption cue, on the item's own timeline.
@visibleForTesting
class VttCue {
  const VttCue(this.start, this.end, this.text);
  final Duration start, end;
  final String text;
}

/// The web player (docker-web-player D4): a non-YouTube channel in the
/// whole window, from its live point, with pause, skip, Restart and Live
/// within the TV's rewind window, captions, volume, full screen, channel
/// up and down and the channel strip. Keyboard, mouse and touch.
class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.profileId, required this.channels, required this.channelId, this.from = 'watch'})
      : onDemand = null;

  /// [item] on demand from [at] seconds (on-demand D8); Back goes to [back],
  /// the page it was opened from.
  const PlayerPage.onDemand({super.key, required this.profileId, required ({String item, double at, String back}) this.onDemand})
      : channels = const [],
        channelId = '',
        from = 'ondemand';
  final String profileId;
  final List<WatchChannel> channels;
  final String channelId;
  final String from;
  final ({String item, double at, String back})? onDemand;

  /// The controls hide this long after the last input.
  static const hideAfter = Duration(seconds: 4);

  /// Paused this long, the player stops loading: the stream may stop, and
  /// playing again opens the paused point anew.
  static const longPause = Duration(seconds: 50);

  /// The browser's clock (tests use their fake one).
  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  /// How long a seek that needs a new stream waits for another press:
  /// presses in quick succession (Forward 30 ×4, by key or by clicks about
  /// half a second apart) add up to one new stream at the last target, not
  /// one per press. A new stream takes seconds to start anyway.
  static Duration seekSettle = const Duration(seconds: 1);

  @override
  State<PlayerPage> createState() => PlayerPageState();
}

@visibleForTesting
class PlayerPageState extends State<PlayerPage> {
  late final ApiClient _api = context.api;
  final VideoElement _video = VideoElement.create();
  final _keys = FocusNode(debugLabel: 'player');
  final _subscriptions = <StreamSubscription<Object?>>[];
  Timer? _tick;
  Timer? _hide;
  Timer? _pauseTimer;
  Timer? _noticeTimer;

  /// A stream that loads but never starts (a browser's media stack can stall
  /// on its first segments) is loaded again once, then it fails as usual.
  static const startLimit = Duration(seconds: 15);
  Timer? _startWatch;
  bool _startRetried = false;

  String? _session;
  _Stream? _stream;
  int _opening = 0;
  bool _left = false;

  /// A message instead of the picture, with Try again and Back.
  String? _error;

  /// A short line over the picture.
  String? _notice;
  bool _busy = true;
  bool _controls = true;
  bool _strip = false;
  bool _captionsMenu = false;
  int _stripFocus = 0;
  int _menuFocus = 0;

  /// Segments failed in a row; the channel is reopened once.
  int _segmentErrors = 0;
  bool _reopened = false;

  /// Moving to another stream (a seek, Live): the server stops the old one
  /// at once, so its segments failing until the new one loads mean nothing.
  bool _switching = false;

  /// The browser's lag behind the schedule at live: the segments being made
  /// and the player's buffer. Measured from the picture on every tick while
  /// it plays the shared stream at its live point; a pause there holds it
  /// until the viewer is back at live.
  Duration _liveLag = const Duration(seconds: 8);
  bool _lagHeld = false;

  /// While paused: when, and the schedule time held.
  DateTime? _pausedAt;
  DateTime? _pausedPoint;
  bool _suspended = false;

  /// A seek waiting for its picture, and the seek bar's drag.
  DateTime? _seekTarget;
  DateTime? _seekStarted;
  double? _drag;

  /// What's on at the viewing point (`now`), and when it was asked.
  Map<String, Object?>? _now;
  DateTime? _nowAsked;
  bool _askingNow = false;

  /// Captions: the language chosen (null: off), the track and its cues.
  String? _captionLanguage;
  bool _captionsChosen = false;
  String? _cuesKey;
  List<VttCue> _cues = const [];

  @override
  void initState() {
    super.initState();
    final v = double.tryParse(readStored('ntv.player.volume') ?? '');
    if (v != null) _video.volume = v;
    _video.muted = readStored('ntv.player.muted') == '1';
    _subscriptions
      ..add(_video.events.listen(_onVideo))
      ..add(_video.escapes.listen((_) => _escape()))
      ..add(_video.touches.listen(_onTouch));
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) => _onTick());
    _showControls();
    unawaited(_open());
  }

  @override
  void dispose() {
    _tick?.cancel();
    _hide?.cancel();
    _pauseTimer?.cancel();
    _noticeTimer?.cancel();
    _tapTimer?.cancel();
    _startWatch?.cancel();
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    _leaveSession();
    _video.dispose();
    _keys.dispose();
    super.dispose();
  }

  WatchChannel get _channel =>
      widget.channels.where((c) => c['id'] == widget.channelId).firstOrNull ?? {'id': widget.channelId, 'number': '', 'name': ''};

  String get _base => 'profiles/${widget.profileId}/watch';

  // ---- The session --------------------------------------------------------------

  Future<void> _open() async {
    final run = ++_opening;
    _leaveSession();
    setState(() {
      _error = null;
      _busy = true;
      _stream = null;
      _now = null;
    });
    try {
      final asked = PlayerPage.now();
      final od = widget.onDemand;
      // On demand, a reopen starts where the viewer was.
      final at = od == null ? null : (_resumeAt ?? od.at);
      final j = (od == null
          ? await _api.post('$_base/${Uri.encodeComponent(widget.channelId)}/session')
          : await _api.post('profiles/${widget.profileId}/ondemand/item/${Uri.encodeComponent(od.item)}/session', {'at': at}))!
          as Map<String, Object?>;
      if (!mounted || run != _opening) return;
      _session = j['session'] as String;
      _video.leaveOnClose(_api.href('$_base/$_session/leave'));
      await _play(_Stream(j, _offset(j, asked)));
    } on ApiException catch (e) {
      if (!mounted || run != _opening) return;
      setState(() {
        _busy = false;
        _error = e.reason == 'streams' ? tr.allStreamsInUse : tr.channelIsntPlaying;
      });
    }
  }

  static Duration _offset(Map<String, Object?> j, DateTime asked) {
    final server = DateTime.tryParse(j['now'] as String? ?? '');
    if (server == null) return Duration.zero;
    final mid = asked.add(PlayerPage.now().difference(asked) ~/ 2);
    return server.difference(mid);
  }

  Future<void> _play(_Stream s) async {
    _stream = s;
    _segmentErrors = 0;
    _switching = false;
    _suspended = false;
    _lagHeld = false;
    _watchStart(s);
    final ok = await _video.load(s.playlist);
    if (!mounted) return;
    if (!ok) {
      _startWatch?.cancel();
      setState(() {
        _busy = false;
        _error = tr.channelIsntPlaying;
      });
      return;
    }
    await _video.play();
    if (mounted) setState(() {});
  }

  void _watchStart(_Stream s) {
    _startWatch?.cancel();
    _startWatch = Timer(startLimit, () {
      if (!mounted || _stream?.playlist != s.playlist || _error != null || _pausedAt != null) return;
      if (!_startRetried) {
        _startRetried = true;
        _watchStart(s);
        unawaited(_video.load(s.playlist).then((ok) => ok ? _video.play() : null));
        return;
      }
      _startRetried = false;
      _failed();
    });
  }

  void _leaveSession() {
    final s = _session;
    _session = null;
    _video.leaveOnClose(null);
    if (s != null) unawaited(_api.delete('$_base/$s').then((_) {}, onError: (Object _) {}));
  }

  DateTime _serverNow() => PlayerPage.now().toUtc().add(_stream?.clockOffset ?? Duration.zero);

  /// The schedule time on screen.
  DateTime? get _position => _video.dateAt(_video.currentTime);

  /// How far behind live the viewer is.
  Duration get _behind {
    final p = _pausedPoint ?? _position;
    if (p == null) return _stream?.behind ?? Duration.zero;
    final d = _serverNow().difference(p) - _liveLag;
    return d.isNegative ? Duration.zero : d;
  }

  bool get _atLive => _stream?.own != true && _behind < const Duration(seconds: 10);

  void _onVideo(VideoEvent e) {
    if (!mounted) return;
    switch (e) {
      case VideoPlaying():
        _startWatch?.cancel();
        _startRetried = false;
        _segmentErrors = 0;
        setState(() => _busy = _seekTarget != null);
        _streamStarted();
      case VideoWaiting():
        setState(() => _busy = true);
      case VideoSegmentError():
        if (!_switching && ++_segmentErrors >= 3) _failed();
      case VideoFailed():
        if (!_switching) _failed();
    }
  }

  /// On demand: the item and place to open again at (a reopen after a
  /// failure starts where the viewer was).
  double? _resumeAt;

  /// Segments keep failing: the channel opens again once, then gives up.
  void _failed() {
    if (widget.onDemand != null) {
      final item = _now?['item'] as Map?;
      final program = _now?['program'] as Map?;
      final p = _position;
      final start = DateTime.tryParse(program?['start'] as String? ?? '');
      if (item != null && item['id'] == widget.onDemand!.item && p != null && start != null) {
        _resumeAt = p.difference(start).inMilliseconds / 1000;
      }
    }
    _segmentErrors = 0;
    if (!_reopened) {
      _reopened = true;
      unawaited(_open());
      return;
    }
    _opening++;
    _startWatch?.cancel();
    _leaveSession();
    _video.pause();
    setState(() {
      _busy = false;
      _error = tr.channelIsntPlaying;
    });
  }

  void _tryAgain() {
    _reopened = false;
    unawaited(_open());
  }

  // ---- Timeshift (D2) -------------------------------------------------------------

  /// Moves the picture to schedule time [target], within the rewind window:
  /// a plain seek inside a stream of the viewer's own, else the server
  /// starts one there (or goes back to live).
  Future<void> _seekTo(DateTime target, {bool reload = false}) async {
    final s = _stream;
    final session = _session;
    if (s == null || session == null) return;
    if (s.onDemand) return _seekOnDemand(target, reload: reload);
    final now = _serverNow();
    if (target.isBefore(s.earliest)) target = s.earliest;
    if (target.isAfter(now)) target = now;
    if (!s.timeshift || now.difference(target) - _liveLag <= const Duration(seconds: 3)) return _goLive();
    // While a new stream starts, the one on screen is going: a seek in it
    // would be lost.
    if (_queueSeek(target)) return;
    final here = _position;
    final range = _video.seekable;
    if (!reload && s.own && here != null && range != null) {
      final from = _video.dateAt(range.start)?.add(const Duration(seconds: 1));
      final to = _video.dateAt(range.end - 6);
      if (from != null && to != null && !target.isBefore(from) && !target.isAfter(to)) {
        _video.currentTime = _video.currentTime + target.difference(here).inMilliseconds / 1000;
        if (_video.paused && _pausedAt == null) unawaited(_video.play());
        setState(() {});
        return;
      }
    }
    setState(() {
      _busy = true;
      _seekTarget = target;
      _seekStarted = PlayerPage.now();
    });
    // Leaving this stream: its failures from here don't count.
    _switching = true;
    if (!await _settled(session)) return;
    _streamStarting = true;
    try {
      final asked = PlayerPage.now();
      final j = (await _api.post('$_base/$session/seek', {'behind': _serverNow().difference(target).inMilliseconds / 1000}))!
          as Map<String, Object?>;
      if (!mounted || session != _session) return;
      final next = _Stream(j, _offset(j, asked));
      if (j['full'] == true) {
        _flash(tr.allStreamsWatchingLive);
        _seekFailed();
        _seekTarget = null;
        if (next.playlist != s.playlist || reload) {
          await _play(next);
        } else {
          _switching = false;
          _jumpToEdge();
        }
        return;
      }
      await _play(next);
    } on ApiException catch (e) {
      _switching = false;
      _seekFailed();
      if (!mounted) return;
      _seekTarget = null;
      if (e.status == 404) {
        unawaited(_open());
      } else {
        _flash(e.message);
        setState(() => _busy = false);
      }
    }
  }

  /// The item on demand, from its start to its end (schedule times).
  ({DateTime start, DateTime end})? get _item {
    final program = _now?['program'] as Map?;
    final start = DateTime.tryParse(program?['start'] as String? ?? '');
    final end = DateTime.tryParse(program?['end'] as String? ?? '');
    return start == null || end == null ? null : (start: start, end: end);
  }

  int _seekAsks = 0;

  /// A new stream asked of the server hasn't played yet: seeks meanwhile
  /// only move the target, and the last one goes once it plays, so presses
  /// at any pace make one more stream at most.
  bool _streamStarting = false;
  DateTime? _queuedSeek;

  /// While a new stream starts, [target] waits for it (true).
  bool _queueSeek(DateTime target) {
    if (!_streamStarting) return false;
    setState(() {
      _queuedSeek = target;
      _seekTarget = target;
    });
    return true;
  }

  /// The stream asked for plays: a seek queued meanwhile goes now.
  void _streamStarted() {
    if (!_streamStarting || _switching) return;
    _streamStarting = false;
    final queued = _queuedSeek;
    _queuedSeek = null;
    if (queued != null) unawaited(_seekTo(queued));
  }

  void _seekFailed() {
    _streamStarting = false;
    _queuedSeek = null;
  }

  /// False when a later seek (or another session) came within
  /// [PlayerPage.seekSettle]: that one asks the server instead.
  Future<bool> _settled(String session) async {
    final mine = ++_seekAsks;
    await Future<void>.delayed(PlayerPage.seekSettle);
    return mounted && mine == _seekAsks && session == _session;
  }

  /// On demand (D8): anywhere in the item. Inside what the playlist holds
  /// it's a plain seek; further away the server starts the stream again
  /// there, and the target shows at once with the spinner.
  Future<void> _seekOnDemand(DateTime target, {bool reload = false}) async {
    final session = _session;
    if (session == null) return;
    if (_item case final item?) {
      final last = item.end.subtract(const Duration(seconds: 2));
      if (target.isBefore(item.start)) target = item.start;
      if (target.isAfter(last)) target = last;
    }
    // While a new stream starts, the one on screen is going: a seek in it
    // would be lost.
    if (_queueSeek(target)) return;
    final here = _position;
    final range = _video.seekable;
    if (!reload && here != null && range != null) {
      final from = _video.dateAt(range.start)?.add(const Duration(seconds: 1));
      final to = _video.dateAt(range.end - 2);
      if (from != null && to != null && !target.isBefore(from) && !target.isAfter(to)) {
        _video.currentTime = _video.currentTime + target.difference(here).inMilliseconds / 1000;
        if (_video.paused && _pausedAt == null) unawaited(_video.play());
        setState(() {});
        return;
      }
    }
    setState(() {
      _busy = true;
      _seekTarget = target;
      _seekStarted = PlayerPage.now();
    });
    // Leaving this stream: its failures from here don't count.
    _switching = true;
    if (!await _settled(session)) return;
    _streamStarting = true;
    try {
      final asked = PlayerPage.now();
      final j = (await _api.post('$_base/$session/seek', {'at': target.toUtc().toIso8601String()}))! as Map<String, Object?>;
      if (!mounted || session != _session) return;
      await _play(_Stream(j, _offset(j, asked)));
    } on ApiException catch (e) {
      _switching = false;
      _seekFailed();
      if (!mounted) return;
      _seekTarget = null;
      if (e.status == 404) {
        unawaited(_open());
      } else {
        _flash(e.status == 503 && e.reason == 'streams' ? tr.allStreamsInUse : e.message);
        setState(() => _busy = false);
      }
    }
  }

  /// Back to what's on now: the channel's shared stream, at its live point.
  Future<void> _goLive() async {
    final s = _stream;
    final session = _session;
    if (s == null || session == null) return;
    // Live wins over a seek still waiting for a stream.
    _queuedSeek = null;
    _seekTarget = null;
    _pausedAt = null;
    _pausedPoint = null;
    _pauseTimer?.cancel();
    if (!s.own && !_suspended) {
      _jumpToEdge();
      _lagHeld = false;
      unawaited(_video.play());
      setState(() {});
      return;
    }
    setState(() => _busy = true);
    _switching = true;
    try {
      final asked = PlayerPage.now();
      final j = (await _api.post('$_base/$session/seek', {'live': true}))! as Map<String, Object?>;
      if (!mounted || session != _session) return;
      await _play(_Stream(j, _offset(j, asked)));
    } on ApiException catch (e) {
      _switching = false;
      if (!mounted) return;
      if (e.status == 404) {
        unawaited(_open());
      } else {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  void _jumpToEdge() {
    final range = _video.seekable;
    if (range != null) _video.currentTime = (range.end - 6).clamp(range.start, range.end);
  }

  void _skip(Duration by) {
    final from = _seekTarget ?? _pausedPoint ?? _position;
    if (from == null || _stream?.timeshift != true) return;
    _resumeState();
    unawaited(_seekTo(from.add(by)));
  }

  void _restart() {
    final restart = DateTime.tryParse((_now?['program'] as Map?)?['restart'] as String? ?? '');
    if (restart == null || _stream?.timeshift != true) return;
    _resumeState();
    unawaited(_seekTo(restart));
  }

  void _measureLag() {
    final p = _position;
    if (_stream?.own != false || _lagHeld || _pausedAt != null || _video.paused || _busy || p == null) return;
    final lag = _serverNow().difference(p);
    if (lag > const Duration(seconds: 1) && lag < const Duration(seconds: 40)) _liveLag = lag;
  }

  /// A seek ends a pause.
  void _resumeState() {
    _pausedAt = null;
    _pausedPoint = null;
    _pauseTimer?.cancel();
  }

  void _togglePlay() {
    if (_stream == null) return;
    if (_pausedAt case final at?) {
      final point = _pausedPoint;
      final long = _suspended || PlayerPage.now().difference(at) > PlayerPage.longPause;
      _resumeState();
      if (long && point != null && _stream?.timeshift == true) {
        unawaited(_seekTo(point, reload: true));
      } else if (long) {
        unawaited(_goLive());
      } else {
        unawaited(_video.play());
      }
    } else {
      _pausedPoint = _position;
      _pausedAt = PlayerPage.now();
      // Paused at live: the lag is exactly what it is now, so playing on
      // shows the time paused; after this it's behind live, not a new lag.
      final p = _pausedPoint;
      if (_stream?.own == false && !_lagHeld && p != null) {
        final lag = _serverNow().difference(p);
        if (lag > Duration.zero && lag < const Duration(seconds: 40)) _liveLag = lag;
      }
      _lagHeld = true;
      _video.pause();
      _pauseTimer = Timer(PlayerPage.longPause, () {
        if (_pausedAt == null) return;
        _suspended = true;
        _video.suspend();
      });
    }
    setState(() {});
    _showControls();
  }

  // ---- Channels ----------------------------------------------------------------

  void _changeChannel(int by) {
    if (widget.onDemand != null) return;
    final list = widget.channels;
    if (list.isEmpty) return;
    final i = list.indexWhere((c) => c['id'] == widget.channelId);
    _openChannel(list[((i < 0 ? 0 : i) + by) % list.length]);
  }

  void _openChannel(WatchChannel c) {
    if (c['id'] == widget.channelId) {
      setState(() => _strip = false);
      return;
    }
    // The stream is left at once; the browser's back still goes to the page
    // the player was opened from.
    _opening++;
    _leaveSession();
    final to = '/profiles/${widget.profileId}/watch/${Uri.encodeComponent('${c['id']}')}?from=${widget.from}';
    Router.neglect(context, () => context.go(to));
    SystemNavigator.routeInformationUpdated(uri: Uri.parse(to), replace: true);
  }

  void _back() {
    if (_left || !mounted) return;
    _left = true;
    _opening++;
    _leaveSession();
    if (widget.onDemand case final od?) {
      context.go(od.back);
      return;
    }
    context.go('/profiles/${widget.profileId}/${widget.from == 'guide' ? 'guide' : 'watch'}');
  }

  void _escape() {
    if (_strip || _captionsMenu) {
      setState(() {
        _strip = false;
        _captionsMenu = false;
      });
      return;
    }
    _back();
  }

  // ---- Captions (D5) ---------------------------------------------------------------

  List<Map<String, Object?>> get _tracks => ((_now?['tracks'] as List?) ?? const []).cast<Map<String, Object?>>();

  /// The track shown for [language] in what's on now.
  Map<String, Object?>? _trackFor(String? language) => language == null
      ? null
      : _tracks.where((t) => t['text'] == true && (t['language'] ?? 'id:${t['id']}') == language).firstOrNull;

  void _chooseCaptions(Map<String, Object?>? track) {
    _captionsChosen = true;
    setState(() {
      // A track with no language is known by its id.
      _captionLanguage = track == null ? null : (track['language'] ?? 'id:${track['id']}') as String;
      _captionsMenu = false;
    });
    unawaited(_loadCues());
  }

  Future<void> _loadCues() async {
    final piece = _now?['piece'] as Map?;
    final item = piece?['item'] as String?;
    final track = _trackFor(_captionLanguage);
    final key = item == null || track == null ? null : '$item/${track['id']}';
    if (key == _cuesKey) return;
    _cuesKey = key;
    _cues = const [];
    if (key == null) return;
    final path = '$_base/$_session/captions/${Uri.encodeComponent(item!)}/${track!['id']}.vtt';
    String? text;
    // The server may fail a slow first extraction; asked again a few times.
    for (var tries = 0; tries < 3; tries++) {
      if (tries > 0) await Future<void>.delayed(const Duration(seconds: 5));
      if (!mounted || key != _cuesKey) return;
      text = await _api.text(path);
      if (!mounted || key != _cuesKey) return;
      if (text != null) break;
    }
    setState(() => _cues = parseVtt(text ?? ''));
  }

  /// [vtt]'s cues, tags left out.
  static List<VttCue> parseVtt(String vtt) {
    final cues = <VttCue>[];
    final time = RegExp(r'((?:\d+:)?\d{1,2}:\d{2}[.,]\d{3})\s+-->\s+((?:\d+:)?\d{1,2}:\d{2}[.,]\d{3})');
    Duration parse(String s) {
      final parts = s.replaceAll(',', '.').split(':');
      final sec = double.parse(parts.last);
      final min = int.parse(parts[parts.length - 2]);
      final hour = parts.length > 2 ? int.parse(parts[0]) : 0;
      return Duration(milliseconds: ((hour * 3600 + min * 60) * 1000 + sec * 1000).round());
    }

    final blocks = vtt.replaceAll('\r', '').split(RegExp(r'\n\s*\n'));
    for (final b in blocks) {
      final lines = b.split('\n');
      final at = lines.indexWhere(time.hasMatch);
      if (at < 0) continue;
      final m = time.firstMatch(lines[at])!;
      final text = lines.skip(at + 1).join('\n').replaceAll(RegExp(r'<[^>]*>'), '').replaceAll('&amp;', '&')
          .replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&nbsp;', ' ').trim();
      if (text.isNotEmpty) cues.add(VttCue(parse(m[1]!), parse(m[2]!), text));
    }
    return cues;
  }

  /// The caption on screen now.
  String? get _caption {
    final piece = _now?['piece'] as Map?;
    final p = _pausedPoint ?? _position;
    if (_cues.isEmpty || piece == null || p == null || piece['item'] == null) return null;
    final start = DateTime.parse(piece['start'] as String);
    final end = DateTime.parse(piece['end'] as String);
    if (p.isBefore(start) || !p.isBefore(end)) return null;
    final from = Duration(milliseconds: (((piece['itemFrom'] as num?) ?? 0) * 1000).round());
    final t = from + p.difference(start);
    final on = [for (final c in _cues) if (c.start <= t && t < c.end) c.text];
    return on.isEmpty ? null : on.join('\n');
  }

  /// Asks what's on at the viewing point when it has moved past what was
  /// known, or every 20 s.
  void _maybeAskNow() {
    final session = _session;
    final p = _position;
    if (session == null || p == null || _askingNow) return;
    final piece = _now?['piece'] as Map?;
    final start = DateTime.tryParse(piece?['start'] as String? ?? '');
    final end = DateTime.tryParse(piece?['end'] as String? ?? '');
    // Tracks the server is still looking up are asked for again soon.
    // On demand the ask carries the viewer's place, every 10 s (D8).
    final every = _now?['tracksPending'] == true
        ? const Duration(seconds: 3)
        : (widget.onDemand != null ? const Duration(seconds: 10) : const Duration(seconds: 20));
    final stale = _nowAsked == null || PlayerPage.now().difference(_nowAsked!) > every;
    if (!stale && start != null && end != null && !p.isBefore(start) && p.isBefore(end)) return;
    _askingNow = true;
    _nowAsked = PlayerPage.now();
    unawaited(_api.get('$_base/$session/now', {'at': p.toUtc().toIso8601String()}).then((j) {
      if (!mounted || session != _session) return;
      final now = j! as Map<String, Object?>;
      // The last item played to its end: back to its page.
      if (now['ended'] == true && widget.onDemand != null) {
        _back();
        return;
      }
      final previous = _captionLanguage;
      setState(() {
        _now = now;
        final s = _stream;
        if (s != null && now['earliest'] is String && !s.onDemand) {
          _stream = _Stream({
            'playlist': s.playlist,
            'behind': s.behind.inMilliseconds / 1000,
            'earliest': now['earliest'],
            'timeshift': s.timeshift,
          }, s.clockOffset);
        }
        // The choice carries on when the new program has the language.
        if (previous != null && _trackFor(previous) == null && _tracks.isNotEmpty) _captionLanguage = null;
        if (previous == null && !_captionsChosen) _captionLanguage = null;
      });
      unawaited(_loadCues());
    }, onError: (Object _) {}).whenComplete(() => _askingNow = false));
  }

  void _onTick() {
    if (!mounted || _error != null) return;
    _measureLag();
    final target = _seekTarget;
    if (target != null) {
      final p = _position;
      final waited = PlayerPage.now().difference(_seekStarted ?? PlayerPage.now());
      if ((p != null && !p.isBefore(target.subtract(const Duration(seconds: 1)))) || waited > const Duration(seconds: 15)) {
        if (waited > const Duration(seconds: 15)) _seekFailed();
        _seekTarget = null;
        _busy = _video.paused && _pausedAt == null;
      }
    }
    _maybeAskNow();
    _nextNotice();
    setState(() {});
  }

  /// On demand, over an episode's last 10 seconds: "Next: S1 E4 Title".
  void _nextNotice() {
    final next = _now?['next'] as Map?;
    final item = _item, p = _position;
    if (widget.onDemand == null || next == null || item == null || p == null || _pausedAt != null) return;
    final left = item.end.difference(p);
    if (left > const Duration(seconds: 10) || left.isNegative) return;
    final code = [if (next['season'] != null) 'S${next['season']}', if (next['episode'] != null) 'E${next['episode']}'].join(' ');
    final text = tr.nextUpOnDemand([if (code.isNotEmpty) code, next['title']].join(' '));
    if (_notice != text) _flash(text);
  }

  // ---- Input --------------------------------------------------------------------

  void _showControls() {
    _hide?.cancel();
    if (!_controls) setState(() => _controls = true);
    _hide = Timer(PlayerPage.hideAfter, () {
      if (mounted && !_strip && !_captionsMenu) setState(() => _controls = false);
    });
  }

  void _flash(String text) {
    _noticeTimer?.cancel();
    setState(() => _notice = text);
    _noticeTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _notice = null);
    });
  }

  void _setMuted(bool m) {
    _video.muted = m;
    writeStored('ntv.player.muted', m ? '1' : null);
    setState(() {});
  }

  void _setVolume(double v) {
    _video.volume = v;
    if (v > 0 && _video.muted) _video.muted = false;
    writeStored('ntv.player.volume', v.toStringAsFixed(2));
    writeStored('ntv.player.muted', _video.muted ? '1' : null);
    setState(() {});
  }

  List<Object?> get _menuItems => [null, ..._tracks];

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    _showControls();
    if (_strip) {
      final n = widget.channels.length;
      // Logical: the strip's next channel, on the left in a right-to-left
      // page (D4).
      final step = logicalKey(k, Directionality.of(context));
      if (step == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.arrowDown) {
        setState(() => _stripFocus = (_stripFocus + 1) % n);
      } else if (step == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.arrowUp) {
        setState(() => _stripFocus = (_stripFocus - 1 + n) % n);
      } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter || k == LogicalKeyboardKey.space) {
        _openChannel(widget.channels[_stripFocus]);
      } else if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyG) {
        setState(() => _strip = false);
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    if (_captionsMenu) {
      final items = _menuItems;
      if (k == LogicalKeyboardKey.arrowDown) {
        setState(() => _menuFocus = (_menuFocus + 1) % items.length);
      } else if (k == LogicalKeyboardKey.arrowUp) {
        setState(() => _menuFocus = (_menuFocus - 1 + items.length) % items.length);
      } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter || k == LogicalKeyboardKey.space) {
        final item = items[_menuFocus] as Map<String, Object?>?;
        if (item == null || item['text'] == true) _chooseCaptions(item);
      } else if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyC) {
        setState(() => _captionsMenu = false);
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.keyK) {
      _togglePlay();
    // Media: Left always rewinds; the control bar stays left to right (D3).
    } else if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyJ) {
      _skip(const Duration(seconds: -10));
    } else if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.keyL) {
      _skip(const Duration(seconds: 30));
    } else if (k == LogicalKeyboardKey.home) {
      _restart();
    } else if (k == LogicalKeyboardKey.end) {
      if (widget.onDemand == null) unawaited(_goLive());
    } else if (k == LogicalKeyboardKey.pageUp) {
      _changeChannel(1);
    } else if (k == LogicalKeyboardKey.pageDown) {
      _changeChannel(-1);
    } else if (k == LogicalKeyboardKey.keyG) {
      if (widget.onDemand == null) _openStrip();
    } else if (k == LogicalKeyboardKey.keyC) {
      _openCaptions();
    } else if (k == LogicalKeyboardKey.keyM) {
      _setMuted(!_video.muted);
    } else if (k == LogicalKeyboardKey.keyF) {
      unawaited(_video.toggleFullScreen().then((_) => mounted ? setState(() {}) : null));
    } else if (k == LogicalKeyboardKey.escape) {
      _escape();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _openStrip() {
    final i = widget.channels.indexWhere((c) => c['id'] == widget.channelId);
    setState(() {
      _captionsMenu = false;
      _strip = true;
      _stripFocus = i < 0 ? 0 : i;
    });
    _showControls();
  }

  /// The captions list, on the track shown, or with captions off on the
  /// profile's caption language (else the first the browser can show).
  void _openCaptions() {
    final texts = [for (final t in _tracks) if (t['text'] == true) t];
    final want = _captionLanguage ??
        (texts.where((t) => t['language'] == _now?['captionLanguage']).firstOrNull ?? texts.firstOrNull)?['language'];
    final i = _tracks.indexWhere((t) => t['text'] == true && t['language'] == want);
    setState(() {
      _strip = false;
      _captionsMenu = !_captionsMenu;
      _menuFocus = i < 0 ? 0 : i + 1;
    });
    _showControls();
  }

  /// The picture's area, and the control bar's, the captions list's and the
  /// channel strip's (theirs, not the picture's), for finger taps.
  final _pictureKey = GlobalKey();
  final _barKey = GlobalKey();
  final _menuKey = GlobalKey();
  final _stripKey = GlobalKey();

  /// A click on the picture plays or pauses.
  void _onPictureClick() {
    _keys.requestFocus();
    if (_closeMenus()) return;
    _togglePlay();
  }

  bool _closeMenus() {
    if (!_strip && !_captionsMenu) return false;
    setState(() {
      _strip = false;
      _captionsMenu = false;
    });
    return true;
  }

  Rect? _rectOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// The first finger tap of a possible double tap, and its timer.
  Offset? _tapAt;
  Timer? _tapTimer;

  /// Whether the controls showed as the finger went down (before anything
  /// on the page handled the touch).
  bool _shownAtDown = false;

  /// A finger tap anywhere on the page: on the picture (not on the bar, a
  /// menu or the strip) a tap shows or hides the controls, and a double tap
  /// on the left or right third skips back or forward.
  void _onTouch(({Offset at, bool down}) touch) {
    if (touch.down) {
      _shownAtDown = _controls;
      return;
    }
    final at = touch.at;
    final picture = _rectOf(_pictureKey);
    if (picture == null || !picture.contains(at) || _error != null) return;
    final bar = _shownAtDown ? _rectOf(_barKey) : null;
    if (bar != null && bar.contains(at)) return;
    for (final key in [_menuKey, _stripKey]) {
      if (_rectOf(key)?.contains(at) ?? false) return;
    }
    if (_strip || _captionsMenu) {
      _closeMenus();
      return;
    }
    final first = _tapAt;
    if (first != null && (first - at).distance < 60) {
      _tapTimer?.cancel();
      _tapAt = null;
      final third = (at.dx - picture.left) / picture.width;
      if (third < 1 / 3) {
        _skip(const Duration(seconds: -10));
      } else if (third > 2 / 3) {
        _skip(const Duration(seconds: 30));
      }
      _showControls();
      return;
    }
    _tapAt = at;
    _tapTimer?.cancel();
    // What the tap meant is decided by what was showing when it landed (the
    // same touch may show them meanwhile).
    final shown = _shownAtDown;
    _tapTimer = Timer(kDoubleTapTimeout, () {
      _tapAt = null;
      if (!mounted) return;
      if (shown) {
        _hide?.cancel();
        setState(() => _controls = false);
      } else {
        _showControls();
      }
    });
  }

  // ---- Layout -------------------------------------------------------------------

  static String _clock(Duration d) {
    final s = d.inSeconds;
    String two(int n) => n.toString().padLeft(2, '0');
    return s >= 3600 ? '${s ~/ 3600}:${two(s ~/ 60 % 60)}:${two(s % 60)}' : '${s ~/ 60}:${two(s % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _keys,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(children: [
            _topBar(context),
            Expanded(child: LayoutBuilder(builder: (context, size) => _picture(context, size))),
          ]),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = widget.onDemand == null ? _channel : {'id': '', 'number': '', 'name': tr.onDemandTitle};
    final program = _now?['program'] as Map? ?? c['now'] as Map?;
    final onDemand = widget.onDemand != null;
    const white = Colors.white;
    return Listener(
      onPointerDown: (_) => _keys.requestFocus(),
      child: Material(
        color: const Color(0xFF0F2263),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(children: [
            IconButton(
              key: const ValueKey('player-back'),
              tooltip: tr.back,
              color: white,
              icon: const Icon(Icons.arrow_back),
              onPressed: _back,
            ),
            if (c['icon'] case final Map icon when !onDemand)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChannelIconView(
                  icon: ChannelIcon.fromJson(icon.cast<String, Object?>()),
                  profileId: widget.profileId,
                  channelId: '${c['id']}',
                  size: 32,
                  fallbackText: '${c['name']}',
                ),
              ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                ServerText(onDemand ? '${c['name']}' : '${c['number']}  ${c['name']}',
                    key: const ValueKey('player-channel'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium?.copyWith(color: white, fontWeight: FontWeight.w700)),
                if (program != null)
                  ServerText(
                    [program['title'], if ((program['detail'] as String?)?.isNotEmpty == true) program['detail']].joinShown(' · '),
                    key: const ValueKey('player-program'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium?.copyWith(color: Colors.white70),
                  ),
              ]),
            ),
            if (!onDemand) ...[
              IconButton(
                  tooltip: tr.channelDown, color: white, icon: const Icon(Icons.keyboard_arrow_down), onPressed: () => _changeChannel(-1)),
              IconButton(
                  tooltip: tr.channelUp, color: white, icon: const Icon(Icons.keyboard_arrow_up), onPressed: () => _changeChannel(1)),
              IconButton(
                  tooltip: tr.channels5,
                  color: white,
                  icon: const Icon(Icons.view_list),
                  onPressed: () => _strip ? setState(() => _strip = false) : _openStrip()),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _picture(BuildContext context, BoxConstraints size) {
    // The picture's box: 16:9, as the export sends it.
    final w = size.maxWidth, h = size.maxHeight;
    final pw = w / h > 16 / 9 ? h * 16 / 9 : w;
    final ph = pw * 9 / 16;
    final rect = Rect.fromLTWH((w - pw) / 2, (h - ph) / 2, pw, ph);
    final caption = _captionLanguage == null ? null : _caption;
    // The profile's size and style (web-player "Captions in the browser"),
    // drawn by the TV's renderer, shrinking with the picture as on the TV
    // but never below 12 px.
    final captionSize = CaptionSize.fromName(_now?['captionSize']) ?? CaptionSize.medium;
    final look = CaptionLook.fromJson(_now?['captionStyle']) ?? CaptionLook.standard;
    final boxScale = max(captionBoxScale(rect.size), 12 / captionSize.px);
    return MouseRegion(
      onHover: (_) => _showControls(),
      child: Stack(children: [
        Positioned.fromRect(rect: rect, child: _video.view()),
        if (caption != null)
          Positioned(  // physical: the caption sits in the video picture's own rect
            left: rect.left + rect.width * 0.08,
            right: w - rect.right + rect.width * 0.08,
            bottom: h - rect.bottom + rect.height * (_controls ? 0.22 : 0.07),
            child: Center(
              child: CaptionText(caption.split('\n'),
                  key: const ValueKey('player-caption'), look: look, size: captionSize, boxScale: boxScale),
            ),
          ),
        // Mouse clicks on the picture land here; finger taps come from the
        // page itself (_onTouch). Pointer input only: the bar's buttons are
        // what keyboards and screen readers use.
        Positioned.fill(
          child: ExcludeSemantics(
            child: GestureDetector(
              key: _pictureKey,
              behavior: HitTestBehavior.opaque,
              supportedDevices: const {PointerDeviceKind.mouse, PointerDeviceKind.trackpad},
              onTap: _onPictureClick,
            ),
          ),
        ),
        if (_busy && _error == null) const Center(child: CircularProgressIndicator(color: Colors.white)),
        if (_error case final message?) Center(child: _errorPanel(context, message)),
        if (_notice case final notice?)
          PositionedDirectional(
            top: 12,
            start: 16,
            end: 16,
            child: Center(
              child: Container(
                key: const ValueKey('player-notice'),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: const Color(0xE0202020), borderRadius: BorderRadius.circular(8)),
                // Read out by screen readers as it comes up.
                child: Semantics(
                    container: true,
                    liveRegion: true,
                    child: Text(notice, style: const TextStyle(color: Colors.white, fontSize: 15))),
              ),
            ),
          ),
        if (_error == null)
          PositionedDirectional(
            start: 0,
            end: 0,
            bottom: 0,
            // Hidden controls take no input and aren't read out; using one
            // keeps them up.
            child: IgnorePointer(
              ignoring: !_controls,
              child: ExcludeSemantics(
                excluding: !_controls,
                child: Listener(
                  key: _barKey,
                  onPointerDown: (_) => _showControls(),
                  child: AnimatedOpacity(
                    opacity: _controls ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: _controlBar(context, w),
                  ),
                ),
              ),
            ),
          ),
        if (_captionsMenu) Positioned(right: 12, bottom: 120, child: KeyedSubtree(key: _menuKey, child: _captionsPanel(context))),  // physical: over the control bar's Captions button; the bar stays left to right
        if (_strip) PositionedDirectional(start: 0, end: 0, bottom: 0, child: KeyedSubtree(key: _stripKey, child: _channelStrip(context))),
      ]),
    );
  }

  Widget _errorPanel(BuildContext context, String message) => Container(
        key: const ValueKey('player-error'),
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: const Color(0xF0202020), borderRadius: BorderRadius.circular(12)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 18)),
          const SizedBox(height: 16),
          Wrap(spacing: 12, runSpacing: 8, alignment: WrapAlignment.center, children: [
            FilledButton(onPressed: _tryAgain, child: Text(tr.tryAgain)),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
              onPressed: _back,
              child: Text(tr.back),
            ),
          ]),
        ]),
      );

  Widget _controlBar(BuildContext context, double width) {
    final s = _stream;
    final now = _serverNow();
    // On demand the seek bar covers the whole item, with no live point (D8).
    final item = s?.onDemand == true ? _item : null;
    final onDemand = s?.onDemand == true;
    final earliest = item?.start ?? s?.earliest ?? now;
    final end = item?.end ?? now;
    final span = end.difference(earliest).inMilliseconds / 1000;
    final p = _seekTarget ?? _pausedPoint ?? _position;
    final at = p == null
        ? (onDemand ? 0.0 : span)
        : ((onDemand ? p : p.add(_liveLag)).difference(earliest).inMilliseconds / 1000).clamp(0.0, span <= 0 ? 0.0 : span);
    final behind = _behind;
    final live = !onDemand && _atLive && _seekTarget == null;
    final shift = s?.timeshift == true;
    final playing = _pausedAt == null;
    const white = Colors.white;
    final ui = Directionality.of(context);
    // A phone: smaller buttons, and Live beside the seek bar.
    final narrow = width < 560;
    Widget icon(String tip, IconData i, VoidCallback? on, {Key? key}) => IconButton(
        key: key,
        tooltip: tip,
        color: white,
        disabledColor: Colors.white38,
        visualDensity: narrow ? VisualDensity.compact : null,
        icon: Icon(i),
        onPressed: on);
    final liveButton = Tooltip(
      message: tr.live2,
      child: TextButton.icon(
        key: const ValueKey('player-live'),
        style: TextButton.styleFrom(foregroundColor: white, visualDensity: narrow ? VisualDensity.compact : null),
        onPressed: live ? null : () => unawaited(_goLive()),
        icon: Icon(Icons.circle, size: 10, color: live ? const Color(0xFFE53935) : Colors.white54),
        label: Text(live ? tr.live : '-${_clock(behind)}',
            textDirection: ui,
            style: const TextStyle(color: white, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
      ),
    );
    // Media transport stays left to right in every language, its text in
    // the page's direction (arabic-language D3).
    // physical: media transport stays left to right
    return Directionality(textDirection: TextDirection.ltr, child: Container(
      padding: const EdgeInsets.fromLTRB(8, 24, 8, 4),  // physical: the player's control bar stays left to right (arabic-language D3)
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xC0000000)]),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          if (narrow && !onDemand) liveButton,
          if (onDemand)
            Text(_clock(Duration(milliseconds: (at * 1000).round())),
                key: const ValueKey('player-elapsed'), style: const TextStyle(color: white, fontFeatures: [FontFeature.tabularFigures()])),
          Expanded(
            child: Semantics(
              label: tr.seekBar,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                    activeTrackColor: const Color(0xFFFFD23F),
                    thumbColor: const Color(0xFFFFD23F),
                    inactiveTrackColor: Colors.white30,
                    trackHeight: 3),
                child: Slider(
                  key: const ValueKey('player-seek'),
                  value: (_drag ?? at).clamp(0.0, span <= 0 ? 0.0 : span),
                  max: span <= 0 ? 1 : span,
                  onChanged: !shift || span <= 0 ? null : (v) => setState(() => _drag = v),
                  onChangeEnd: !shift || span <= 0
                      ? null
                      : (v) {
                          _drag = null;
                          _resumeState();
                          final target = earliest.add(Duration(milliseconds: (v * 1000).round()));
                          unawaited(_seekTo(onDemand ? target : target.subtract(_liveLag)));
                        },
                ),
              ),
            ),
          ),
        ]),
        Row(children: [
          icon(playing ? tr.pause : tr.play, playing ? Icons.pause : Icons.play_arrow, _togglePlay, key: const ValueKey('player-play')),
          icon(tr.back10, Icons.replay_10, shift ? () => _skip(const Duration(seconds: -10)) : null),
          icon(tr.forward30, Icons.forward_30, shift ? () => _skip(const Duration(seconds: 30)) : null),
          icon(tr.restart, Icons.skip_previous, shift && (_now?['program'] as Map?)?['restart'] != null ? _restart : null),
          if (!narrow && !onDemand) liveButton,
          if (onDemand)
            Text('-${_clock(Duration(milliseconds: ((span - at) * 1000).round()))}',
                key: const ValueKey('player-left'),
                style: const TextStyle(color: white, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
          const Spacer(),
          icon(tr.captions, _captionLanguage == null ? Icons.closed_caption_off : Icons.closed_caption, _openCaptions,
              key: const ValueKey('player-captions')),
          icon(_video.muted ? tr.unmute : tr.mute, _video.muted || _video.volume == 0 ? Icons.volume_off : Icons.volume_up,
              () => _setMuted(!_video.muted)),
          if (width >= 600)
            SizedBox(
              width: 100,
              child: Semantics(
                label: tr.volume,
                child: Slider(
                  value: _video.muted ? 0 : _video.volume,
                  onChanged: _setVolume,
                  activeColor: white,
                  inactiveColor: Colors.white30,
                ),
              ),
            ),
          icon(_video.fullScreen ? tr.exitFullScreen : tr.fullScreen, _video.fullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
              () => unawaited(_video.toggleFullScreen().then((_) => mounted ? setState(() {}) : null))),
        ]),
      ]),
    ));
  }

  Widget _captionsPanel(BuildContext context) {
    final items = _menuItems;
    return Material(
      key: const ValueKey('player-captions-menu'),
      color: const Color(0xF0202020),
      borderRadius: BorderRadius.circular(10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320, maxHeight: 360),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, item) in items.indexed)
              () {
                final t = item as Map<String, Object?>?;
                final usable = t == null || t['text'] == true;
                final chosen = t == null ? _captionLanguage == null : (usable && identical(_trackFor(_captionLanguage), t));
                return ListTile(
                  dense: true,
                  selected: i == _menuFocus,
                  selectedTileColor: Colors.white12,
                  enabled: usable,
                  leading: Icon(chosen ? Icons.check : null, color: Colors.white),
                  title: ServerText(t == null ? tr.off : '${t['label']}', style: TextStyle(color: usable ? Colors.white : Colors.white54)),
                  subtitle: usable ? null : Text(tr.notAvailableInBrowser, style: const TextStyle(color: Colors.white54)),
                  onTap: usable ? () => _chooseCaptions(t) : null,
                );
              }(),
          ]),
        ),
      ),
    );
  }

  Widget _channelStrip(BuildContext context) {
    final list = widget.channels;
    return Container(
      key: const ValueKey('player-strip'),
      height: 150,
      color: const Color(0xF0101828),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(12),
        itemCount: list.length,
        controller: ScrollController(initialScrollOffset: (_stripFocus * 232.0 - 200).clamp(0, double.infinity)),
        itemBuilder: (context, i) {
          final c = list[i];
          final focused = i == _stripFocus;
          final current = c['id'] == widget.channelId;
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Material(
              color: focused ? const Color(0xFF0F2263) : const Color(0xFF1E2636),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: focused ? const Color(0xFFFFD23F) : Colors.transparent, width: 2),
              ),
              child: InkWell(
                key: ValueKey('strip-${c['id']}'),
                borderRadius: BorderRadius.circular(10),
                onTap: () => _openChannel(c),
                child: SizedBox(
                  width: 220,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ServerText('${c['number']}  ${c['name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white, fontWeight: current ? FontWeight.w800 : FontWeight.w600)),
                      const SizedBox(height: 6),
                      if (c['now'] case final Map now)
                        Text(tr.nowPlaying('${now['title']}'),
                            maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                      if (c['next'] case final Map next)
                        Text(tr.upNext('${next['title']}'),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 13)),
                    ]),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
