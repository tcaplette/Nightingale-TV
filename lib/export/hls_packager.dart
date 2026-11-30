import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../app_state.dart';
import '../channels/channel.dart';
import '../channels/schedule.dart';
import 'export_streams.dart';
import 'ts_splicer.dart';

/// A channel stream as HLS for browsers (docker-web-player D1): one more
/// client of the stream, remuxed by ffmpeg into 2 s MPEG-TS segments with
/// no second encode. The playlist keeps the last 60 s; older segments are
/// deleted, and the folder goes when the packager stops.
///
/// Each segment's program date-time is the schedule time its first frame
/// shows (from the frame's timestamp), so the page can place captions and
/// the seek bar on the schedule's clock.
class HlsPackager {
  HlsPackager({required this.dir, required this.feed, this.start = Process.start, DateTime Function()? clock})
      : clock = clock ?? DateTime.now {
    lastFetch = this.clock();
  }

  /// Where its playlist and segments are written.
  final Directory dir;
  final StreamFeed feed;
  final Future<Process> Function(String executable, List<String> arguments) start;
  final DateTime Function() clock;

  static const segmentSeconds = 2;
  static const listSize = 30;
  static const playlistName = 'index.m3u8';

  /// How long a playlist request waits for the first segment.
  static Duration firstWait = const Duration(seconds: 12);

  /// The remux: copies the stream into the playlist and its segments. The
  /// stream's own timestamps are kept, so a segment's first frame tells its
  /// schedule time.
  static List<String> args(String dir) => [
        '-nostdin',
        '-hide_banner',
        '-loglevel',
        'error',
        '-analyzeduration',
        '500000',
        '-copyts',
        '-f',
        'mpegts',
        '-i',
        'pipe:0',
        '-map',
        '0:v',
        '-map',
        '0:a?',
        '-c',
        'copy',
        '-f',
        'hls',
        '-hls_time',
        '$segmentSeconds',
        '-hls_list_size',
        '$listSize',
        '-hls_flags',
        'delete_segments+independent_segments+temp_file+omit_endlist',
        '-hls_segment_type',
        'mpegts',
        '-start_number',
        '0',
        '-hls_segment_filename',
        '$dir/seg-%d.ts',
        '$dir/$playlistName',
      ];

  Process? _process;
  bool _stopped = false;
  final _done = Completer<void>();

  /// When a browser last asked for its playlist.
  late DateTime lastFetch;

  /// The web viewers on it (their session ids).
  final viewers = <String>{};

  /// Segment start times on the schedule, by segment name.
  final _times = <String, DateTime>{};

  bool get running => !_stopped;

  /// Completes once it has stopped and its folder is gone.
  Future<void> get done => _done.future;

  /// Starts the remux and feeds it the stream; stops by itself when the
  /// stream or the remux ends.
  Future<void> run() async {
    await dir.create(recursive: true);
    final process = _process = await start('ffmpeg', args(dir.path));
    unawaited(process.stderr.transform(const Utf8Decoder(allowMalformed: true)).forEach((e) {
      if (e.trim().isNotEmpty) debugPrint('Browser stream remux: ${e.trim()}');
    }));
    unawaited(process.stdout.drain<void>().then((_) {}, onError: (Object _) {}));
    unawaited(process.exitCode.then((_) => stop()));
    unawaited(feed.attach(process.stdin).whenComplete(stop));
  }

  /// Marks a playlist fetch (keeps it, and its stream, running).
  void touch() => lastFetch = clock();

  /// The playlist, with each segment's program date-time; waits up to
  /// [firstWait] for the first segment. Null when there's none.
  Future<String?> playlist() async {
    touch();
    final file = File('${dir.path}/$playlistName');
    final end = clock().add(firstWait);
    while (!_stopped) {
      final text = await _read(file);
      if (text != null && text.contains('#EXTINF')) return _dated(text);
      if (!clock().isBefore(end)) return null;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return null;
  }

  static Future<String?> _read(File f) async {
    try {
      return await f.readAsString();
    } on FileSystemException {
      return null;
    }
  }

  /// [text] with `#EXT-X-PROGRAM-DATE-TIME` before every segment.
  Future<String> _dated(String text) async {
    final lines = const LineSplitter().convert(text);
    final out = <String>[];
    // A segment whose time can't be read follows the one before it.
    DateTime? previousEnd;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.startsWith('#EXT-X-PROGRAM-DATE-TIME')) continue;
      if (line.startsWith('#EXTINF:') && i + 1 < lines.length && !lines[i + 1].startsWith('#')) {
        final name = lines[i + 1].trim();
        final seconds = double.tryParse(line.substring(8).split(',').first) ?? segmentSeconds.toDouble();
        final at = await _timeOf(name) ?? previousEnd;
        if (at != null) {
          out.add('#EXT-X-PROGRAM-DATE-TIME:${formatProgramDateTime(at)}');
          previousEnd = at.add(Duration(microseconds: (seconds * 1e6).round()));
        }
      }
      out.add(line);
    }
    // Names gone from the list are gone from disk too.
    final listed = {for (final l in lines) if (l.endsWith('.ts')) l.trim()};
    _times.removeWhere((name, _) => !listed.contains(name));
    return '${out.join('\n')}\n';
  }

  /// The schedule time of segment [name]'s first frame.
  Future<DateTime?> _timeOf(String name) async {
    if (_times[name] case final t?) return t;
    final f = segment(name);
    if (f == null) return null;
    RandomAccessFile? raf;
    try {
      raf = await f.open();
      // A segment starts with its tables and a keyframe: the first frame's
      // timestamp is near the front.
      for (var size = 64 << 10; size <= 2 << 20; size *= 4) {
        await raf.setPosition(0);
        final bytes = await raf.read(size);
        final usable = bytes.length - bytes.length % TsSplicer.packetSize;
        final pts = TsSplicer.firstVideoPts(Uint8List.sublistView(bytes, 0, usable));
        if (pts != null) {
          final t = feed.scheduleTimeOf(pts);
          if (t != null) _times[name] = t;
          return t;
        }
        if (bytes.length < size) break;
      }
    } on FileSystemException {
      // Deleted meanwhile.
    } finally {
      await raf?.close();
    }
    return null;
  }

  /// Segment [name] (`seg-12.ts`), if it's one of this packager's and is
  /// still on disk.
  File? segment(String name) {
    if (!RegExp(r'^seg-\d+\.ts$').hasMatch(name)) return null;
    final f = File('${dir.path}/$name');
    return f.existsSync() ? f : null;
  }

  /// Stops the remux, leaves the stream and deletes the folder.
  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    final process = _process;
    if (process != null) {
      try {
        await process.stdin.close();
      } on Object {
        // Already gone.
      }
      process.kill(ProcessSignal.sigterm);
      try {
        await process.exitCode.timeout(const Duration(seconds: 2));
      } on TimeoutException {
        process.kill(ProcessSignal.sigkill);
        await process.exitCode.timeout(const Duration(seconds: 1), onTimeout: () => -1);
      }
    }
    await deleteFolder(dir);
    if (!_done.isCompleted) _done.complete();
  }

  /// Deletes [d] and, when they're left empty, its parents up to the
  /// packagers' root.
  static Future<void> deleteFolder(Directory d) async {
    try {
      if (await d.exists()) await d.delete(recursive: true);
      // The channel's and the profile's folders, when nothing else is in them.
      for (var p = d.parent, i = 0; i < 2; p = p.parent, i++) {
        if (await p.exists() && await p.list().isEmpty) await p.delete();
      }
    } on FileSystemException {
      // In use by another packager, or gone already.
    }
  }

  /// `2026-11-26T20:15:02.345Z`: milliseconds, as every browser reads it.
  static String formatProgramDateTime(DateTime t) {
    final u = t.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${u.year.toString().padLeft(4, '0')}-${two(u.month)}-${two(u.day)}T${two(u.hour)}:${two(u.minute)}:'
        '${two(u.second)}.${u.millisecond.toString().padLeft(3, '0')}Z';
  }
}

/// [ExportStreams.feed]'s shape.
typedef FeedOpener = Future<StreamFeed> Function(AppState app, String profileId, Channel channel,
    {Duration behind, String? viewer, ProgramSchedule? schedule});

/// The browser streams of every channel (web-player): one shared packager
/// per channel of a profile for viewers at live, and one of their own for
/// viewers behind it. A packager no browser has fetched from for [idle]
/// stops, and so does one whose last viewer leaves.
class HlsStreams {
  HlsStreams({required this.open, required this.root, this.start = Process.start, this.clock = DateTime.now});

  /// Joins a channel's stream, or starts one of a viewer's own
  /// ([ExportStreams.feed]).
  final FeedOpener open;

  /// Everything is under here (`<cache>/hls`), cleared on start.
  final Directory root;
  final Future<Process> Function(String executable, List<String> arguments) start;
  final DateTime Function() clock;

  /// A viewer counts as watching while its playlist was fetched this
  /// recently.
  static Duration idle = const Duration(seconds: 15);

  final _shared = <(String, String), HlsPackager>{};
  final _starting = <(String, String), Future<HlsPackager>>{};
  final _own = <String, HlsPackager>{};
  Timer? _reaper;

  /// Packagers made: each gets a folder of its own, so one still being
  /// deleted never takes its successor's files.
  int _made = 0;

  /// Running packagers (tests and the diagnostics).
  Iterable<HlsPackager> get running => [..._shared.values, ..._own.values];

  /// Deletes what an earlier run left (on start).
  Future<void> clear() async {
    try {
      if (await root.exists()) await root.delete(recursive: true);
    } on FileSystemException catch (e) {
      debugPrint('Browser streams: couldn\'t clear ${root.path}: $e');
    }
  }

  /// The shared packager of [channel], started (with its stream) when
  /// needed; throws [StreamsFullException] when every stream is in use.
  Future<HlsPackager> shared(AppState app, String profileId, Channel channel) async {
    final key = (profileId, channel.id);
    if (_shared[key] case final p? when p.running) return p;
    return _starting[key] ??= () async {
      try {
        final feed = await open(app, profileId, channel);
        final p = HlsPackager(
            dir: Directory('${root.path}/${_safe(profileId)}/${_safe(channel.id)}/live-${_made++}'),
            feed: feed,
            start: start,
            clock: clock);
        _shared[key] = p;
        unawaited(p.done.then((_) {
          if (identical(_shared[key], p)) _shared.remove(key);
        }));
        await p.run();
        _watch();
        return p;
      } finally {
        unawaited(_starting.remove(key));
      }
    }();
  }

  /// A packager of [viewer]'s own, [behind] the schedule; throws
  /// [StreamsFullException] when every stream is in use. Any earlier one of
  /// the viewer's stops first.
  /// With [schedule], the stream plays it rather than the channel's (an
  /// on-demand viewing, on-demand D8).
  Future<HlsPackager> own(AppState app, String profileId, Channel channel, Duration behind, String viewer,
      {ProgramSchedule? schedule}) async {
    // One at a time per viewer: seeks in quick succession each stop the
    // stream before them, instead of two opening at once and the first
    // running on unseen, holding a stream (on-demand-browse).
    final before = _owning[viewer];
    final mine = Completer<void>();
    _owning[viewer] = mine.future;
    try {
      await before;
      return await _ownNow(app, profileId, channel, behind, viewer, schedule: schedule);
    } finally {
      mine.complete();
      if (identical(_owning[viewer], mine.future)) _owning.remove(viewer);
    }
  }

  /// A viewer's [own] call under way, which the next one waits for.
  final _owning = <String, Future<void>>{};

  Future<HlsPackager> _ownNow(AppState app, String profileId, Channel channel, Duration behind, String viewer,
      {ProgramSchedule? schedule}) async {
    await _own.remove(viewer)?.stop();
    final feed = await open(app, profileId, channel, behind: behind, viewer: viewer, schedule: schedule);
    final p = HlsPackager(
        dir: Directory('${root.path}/${_safe(profileId)}/${_safe(channel.id)}/${_safe(viewer)}-${_made++}'),
        feed: feed,
        start: start,
        clock: clock)
      ..viewers.add(viewer);
    _own[viewer] = p;
    unawaited(p.done.then((_) {
      if (identical(_own[viewer], p)) _own.remove(viewer);
    }));
    await p.run();
    _watch();
    return p;
  }

  /// [viewer] no longer watches [p]: it stops when nobody else does.
  Future<void> leave(HlsPackager p, String viewer) async {
    p.viewers.remove(viewer);
    if (p.viewers.isEmpty) await p.stop();
  }

  /// Stops them all (export stopping).
  Future<void> stopAll() async {
    _reaper?.cancel();
    _reaper = null;
    await Future.wait([for (final p in running) p.stop()]);
  }

  void _watch() {
    _reaper ??= Timer.periodic(const Duration(seconds: 1), (_) {
      final now = clock();
      for (final p in running) {
        if (now.difference(p.lastFetch) > idle) unawaited(p.stop());
      }
      if (running.isEmpty) {
        _reaper?.cancel();
        _reaper = null;
      }
    });
  }

  /// [s] as one folder name.
  static String _safe(String s) => s.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_').replaceAll(RegExp(r'^\.+'), '_');

  /// A new random id (viewer sessions).
  static String newId() {
    final rng = Random.secure();
    return List.generate(16, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }
}
