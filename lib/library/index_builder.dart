import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/app_storage.dart';
import '../data/json_scan.dart';
import '../playback/playback_diagnostics.dart';
import '../server/plex/plex_library.dart';
import '../server/server_set.dart';
import 'library_index.dart';
import 'library_merge.dart';

/// Builds library indexes in a worker isolate (library-scan-anr D2): a
/// scan's index, a saved index read and re-keyed, and an index re-keyed. On
/// Android the main isolate is the main thread, and a large library on a
/// slow TV would otherwise freeze it past Android's ANR limit.
///
/// Handing the work over must not freeze it either: a message is copied on
/// the isolate that sends it, all at once. So a scan's items go to the
/// worker a chunk at a time, with the main isolate free to draw and take
/// input between chunks; a saved index goes as its file's path, and the
/// worker reads and decodes it. The worker hands the index back with
/// [Isolate.exit], which doesn't copy it. Every build is a static function,
/// so nothing but its plain-data input reaches the worker (never a client,
/// a connection or the app state). The build's diagnostics lines
/// ([LibraryIndex.scanNotes]) are written here, on the main isolate, where
/// [PlaybackDiagnostics] works.
abstract final class IndexBuilder {
  /// Builds in the background (off in widget tests, whose fake clock
  /// doesn't wait for isolates).
  @visibleForTesting
  static bool useIsolate = true;

  /// Items per message to the worker: small enough that copying one takes
  /// a few milliseconds on a slow TV.
  @visibleForTesting
  static int chunk = 1000;

  /// [LibraryIndex.fromJellyfinItems] (Jellyfin and Emby scans). With
  /// [handOver], the item lists are emptied once the worker has them.
  static Future<LibraryIndex> jellyfin({
    required List<Map<String, Object?>> seriesItems,
    required List<Map<String, Object?>> episodeItems,
    required List<Map<String, Object?>> movieItems,
    List<Map<String, Object?>> commercialItems = const [],
    List<Map<String, Object?>> songItems = const [],
    List<Map<String, Object?>> musicVideoItems = const [],
    Map<String, List<String>> poolsByItem = const {},
    ScanRoots? roots,
    IndexFinish? finish,
    bool handOver = false,
  }) =>
      _built(
          _inWorker('jellyfin index', {
            'series': seriesItems,
            'episodes': episodeItems,
            'movies': movieItems,
            'commercials': commercialItems,
            'songs': songItems,
            'musicVideos': musicVideoItems,
            'pools': [for (final e in poolsByItem.entries) [e.key, e.value]],
            ..._extras(roots, finish),
          }, _buildJellyfin, handOver: handOver),
          finish);

  static Future<_Built> _buildJellyfin(Map<String, List<Object?>> l) => _finish(
      LibraryIndex.fromJellyfinItems(
        seriesItems: _maps(l['series']),
        episodeItems: _maps(l['episodes']),
        movieItems: _maps(l['movies']),
        commercialItems: _maps(l['commercials']),
        songItems: _maps(l['songs']),
        musicVideoItems: _maps(l['musicVideos']),
        poolsByItem: _pools(l['pools']),
      ),
      l);

  /// [libraryIndexFromPlex] (Plex scans). With [handOver], the item lists
  /// are emptied once the worker has them.
  static Future<LibraryIndex> plex({
    List<Map<String, Object?>> shows = const [],
    List<Map<String, Object?>> episodes = const [],
    List<Map<String, Object?>> movies = const [],
    List<Map<String, Object?>> commercials = const [],
    List<Map<String, Object?>> tracks = const [],
    List<Map<String, Object?>> musicVideos = const [],
    Map<String, List<String>> poolsByItem = const {},
    ScanRoots? roots,
    IndexFinish? finish,
    bool handOver = false,
  }) =>
      _built(
          _inWorker('plex index', {
            'shows': shows,
            'episodes': episodes,
            'movies': movies,
            'commercials': commercials,
            'tracks': tracks,
            'musicVideos': musicVideos,
            'pools': [for (final e in poolsByItem.entries) [e.key, e.value]],
            ..._extras(roots, finish),
          }, _buildPlex, handOver: handOver),
          finish);

  static Future<_Built> _buildPlex(Map<String, List<Object?>> l) => _finish(
      libraryIndexFromPlex(
        shows: _maps(l['shows']),
        episodes: _maps(l['episodes']),
        movies: _maps(l['movies']),
        commercials: _maps(l['commercials']),
        tracks: _maps(l['tracks']),
        musicVideos: _maps(l['musicVideos']),
        poolsByItem: _pools(l['pools']),
      ),
      l);

  /// What a build takes besides the scan's items: the channel roots found
  /// (applied with [LibraryIndex.withRoots]) and how it's finished.
  static Map<String, List<Object?>> _extras(ScanRoots? roots, IndexFinish? finish) => {
        if (roots != null) ...{
          'rootsGiven': const [true],
          'roots': [for (final e in roots.found.entries) [e.key, e.value.toList()]],
          'missing': roots.missing.toList(),
        },
        if (finish != null) ...{
          if (finish.partPath case final path?) 'target': [path, finish.key],
          ..._limits(finish.maxRank, finish.scanTime, finish.availability),
        },
      };

  /// The rating limit and availability, as lists for the worker.
  static Map<String, List<Object?>> _limits(int? maxRank, DateTime? scanTime, Availability? availability) => {
        'maxRank': ?maxRank == null ? null : [maxRank],
        'scanTime': ?scanTime == null ? null : [scanTime],
        if (availability != null) 'availabilityGiven': const [true],
        if (availability != null) 'availabilityIds': availability.ids,
        if (availability != null) 'availabilityTimes': availability.times,
      };

  /// [index] restricted to the rating limit and with its episodes'
  /// availability, when [l] has them (in a worker).
  static LibraryIndex _limited(LibraryIndex index, Map<String, List<Object?>> l) {
    if (l['maxRank'] case [final int rank]) index = index.restrictedTo(rank);
    if (l['scanTime'] case [final DateTime at]) {
      Map<String, DateTime>? known;
      if (l.containsKey('availabilityGiven')) {
        final ids = l['availabilityIds'] ?? const [], times = l['availabilityTimes'] ?? const [];
        known = {for (var i = 0; i < ids.length; i++) ids[i]! as String: times[i]! as DateTime};
      }
      index = index.withAvailabilityBy(known == null ? null : (id) => known![id], at);
    }
    return index;
  }

  /// In the worker, after the build: the roots; the part written under the
  /// server's ids (multi-server-memory D2), streamed as
  /// [LibraryIndex.writeJson] writes it; then the rating limit and
  /// availability. The index handed back keeps the server's own ids, as a
  /// scan's always has. A failed write is handed back as text, with the
  /// index: the scan then fails for that server.
  static Future<_Built> _finish(LibraryIndex index, Map<String, List<Object?>> l) async {
    if (l.containsKey('rootsGiven')) {
      index = index.withRoots({
        for (final r in (l['roots'] ?? const []).cast<List<Object?>>()) r[0]! as String: {...(r[1]! as List).cast<String>()},
      }, missing: {...(l['missing'] ?? const []).cast<String>()});
    }
    String? writeError;
    if (l['target'] case final target?) {
      final key = target[1] as String?;
      final part = key == null ? index : index.withServerKey((id) => ServerSet.globalId(key, id));
      try {
        await AppStorage.writeStreamAtomic(target[0]! as String, part.writeJson);
      } on Object catch (e) {
        writeError = '${e.runtimeType}: $e';
      }
    }
    return (index: _limited(index, l), writeError: writeError);
  }

  static Future<LibraryIndex> _built(Future<_Built> build, IndexFinish? finish) async {
    final built = await build;
    _note(built.index.scanNotes);
    if (finish != null) {
      finish.applied = true;
      finish.writeError = built.writeError;
      finish.written = finish.partPath != null && built.writeError == null;
    }
    return built.index;
  }

  /// [mergeLibraries] on [parts], in a worker (multi-server-memory D2), then
  /// [LibraryIndex.restrictedTo] [maxRank] (when set) and
  /// [LibraryIndex.withAvailabilityBy] as of [scanTime], with [availability]
  /// the times the library had for its episodes (null on a first scan): so
  /// the main isolate only ever holds the library before and the one
  /// handed back. Each part is a saved part's path, read, decoded and
  /// re-keyed there as [saved] does (a missing or unreadable one is left
  /// out), or an index in memory (a YouTube server's catalog). Parts are
  /// read one at a time ([mergeLibraryParts]). [kept]: the ids the library
  /// holds now, sent a [chunk] at a time; null on a profile's first scan.
  /// Null when no part could be read.
  static Future<LibraryIndex?> merge(List<Object> parts,
      {List<String>? kept, int? maxRank, Availability? availability, DateTime? scanTime}) async {
    final merged = await _inWorker('library merge', {
      'parts': parts,
      if (kept != null) 'keptGiven': const [true],
      'kept': ?kept,
      ..._limits(maxRank, scanTime, availability),
    }, _merge);
    _note(merged.notes);
    return merged.index;
  }

  static ({LibraryIndex? index, List<String> notes}) _merge(Map<String, List<Object?>> l) {
    final notes = <String>[];
    final parts = l['parts'] ?? const [];
    final noted = <int>{};
    LibraryIndex? load(int i) {
      final p = parts[i];
      if (p is LibraryIndex) return p;
      final path = p! as String;
      final read = _read(path, rekey: true);
      final first = noted.add(i);
      try {
        final index = read.index;
        if (first && index != null) notes.addAll(index.scanNotes);
        return index;
      } on Object catch (e) {
        if (first) notes.add('unreadable library part ${path.split('/').last}: ${e.runtimeType}');
        return null;
      }
    }

    final kept = l.containsKey('keptGiven') ? {...(l['kept'] ?? const []).cast<String>()} : null;
    final index = mergeLibraryParts(parts.length, load, kept: kept);
    if (index == null) return (index: null, notes: notes);
    return (index: _limited(index, l), notes: notes);
  }

  /// The index saved at [path] ([LibraryIndex.fromJson]), re-keyed when
  /// [rekey]; null when the file is missing or isn't an index. Read and
  /// decoded in the worker.
  static Future<LibraryIndex?> saved(String path, {bool rekey = false}) async =>
      (await savedRead(path, rekey: rekey)).index;

  /// [saved], with the path it took (crash-visibility D4): `saved` (the
  /// index was used), `missing` (no file) or `unreadable (<type>)` (with the
  /// exception type, never the content). Reading is unchanged: a corrupt
  /// file or one that isn't an object gives no index, and an error from
  /// [LibraryIndex.fromJson] is still thrown, by [SavedIndexRead.index].
  static Future<SavedIndexRead> savedRead(String path, {bool rekey = false}) async {
    final result = useIsolate ? await Isolate.run(() => _read(path, rekey: rekey), debugName: 'saved index') : _read(path, rekey: rekey);
    if (result._index case final index?) _note(index.scanNotes);
    return result;
  }

  /// Reads the index at [path] an entry at a time
  /// ([LibraryIndex.fromJsonBytes]), never as a whole map tree.
  static SavedIndexRead _read(String path, {required bool rekey}) {
    final file = File(path);
    if (!file.existsSync()) return const SavedIndexRead._(null, 'missing');
    final LibraryIndex index;
    try {
      index = LibraryIndex.fromJsonBytes(file.readAsBytesSync());
    } on FormatException catch (e) {
      // A corrupt file is treated as missing, as AppStorage.readJson does.
      return SavedIndexRead._(null, 'unreadable (${e.runtimeType})');
    } on NotAJsonObject catch (e) {
      return SavedIndexRead._(null, 'unreadable (not an object: ${e.value.runtimeType})');
    } on IndexJsonRejected catch (e) {
      // As text: the read comes back from the worker isolate.
      return SavedIndexRead._(null, 'unreadable (${e.error.runtimeType})', e.error, StackTrace.fromString('${e.stack}'));
    }
    try {
      return SavedIndexRead._(rekey ? index.rekeyed() : index, 'saved');
    } on Object catch (e, stack) {
      return SavedIndexRead._(null, 'unreadable (${e.runtimeType})', e, StackTrace.fromString('$stack'));
    }
  }

  /// [index] re-keyed ([LibraryIndex.rekeyed]): only its shows and
  /// episodes go to the worker.
  static Future<LibraryIndex> rekeyed(LibraryIndex index) async {
    final shows = await _inWorker('rekeyed index', {'series': index.series, 'episodes': index.episodes}, _rekey);
    _note(shows.notes);
    return index.withShows(shows.series, shows.episodes, scanNotes: shows.notes);
  }

  static ({List<SeriesEntry> series, List<MediaEntry> episodes, List<String> notes}) _rekey(
          Map<String, List<Object?>> l) =>
      LibraryIndex.rekeyShows(l['series']!.cast<SeriesEntry>(), l['episodes']!.cast<MediaEntry>());

  static List<Map<String, Object?>> _maps(List<Object?>? list) => (list ?? const []).cast<Map<String, Object?>>();

  static Map<String, List<String>> _pools(List<Object?>? list) => {
        for (final e in (list ?? const []).cast<List<Object?>>()) e[0]! as String: (e[1]! as List).cast<String>(),
      };

  static void _note(List<String> notes) {
    for (final note in notes) {
      PlaybackDiagnostics.note('SCAN', note);
    }
  }

  /// Runs [build] on [lists] in a worker isolate, sending the lists over a
  /// [chunk] at a time and letting the event loop run between chunks. With
  /// [handOver], the caller gives the lists up: each is emptied once it's
  /// sent, so a scan's raw items aren't held here and in the worker at once
  /// (multi-server-memory).
  static Future<R> _inWorker<R>(String name, Map<String, List<Object?>> lists, FutureOr<R> Function(Map<String, List<Object?>>) build,
      {bool handOver = false}) async {
    if (!useIsolate) return build(lists);
    final port = ReceivePort(name);
    final worker = Completer<SendPort>();
    final result = Completer<R>();
    void fail(Object error) {
      if (!worker.isCompleted) worker.completeError(error);
      if (!result.isCompleted) result.completeError(error);
    }

    port.listen((message) {
      switch (message) {
        case SendPort to:
          worker.complete(to);
        case ('result', final value):
          result.complete(value as R);
        case [final error, final stack]:
          // An error in the worker (onError): its text and stack.
          fail(RemoteError('$error', '$stack'));
        case null:
          // The worker ended (onExit) without a result.
          fail(StateError('The $name worker stopped without a result.'));
      }
    });
    final clock = Stopwatch()..start();
    var items = 0, chunks = 0;
    var slowest = Duration.zero;
    try {
      await Isolate.spawn(_work<R>, (port.sendPort, build),
          debugName: name, onError: port.sendPort, onExit: port.sendPort, errorsAreFatal: true);
      final to = await worker.future;
      for (final MapEntry(:key, :value) in lists.entries) {
        for (var i = 0; i < value.length; i += chunk) {
          final sent = clock.elapsed;
          final part = value.sublist(i, min(value.length, i + chunk));
          to.send((key, part));
          if (clock.elapsed - sent > slowest) slowest = clock.elapsed - sent;
          items += part.length;
          chunks++;
          // Frames and input between chunks.
          await Future<void>.delayed(Duration.zero);
        }
        if (handOver) {
          try {
            value.clear();
          } on UnsupportedError {
            // A fixed-length or constant list: nothing of it to give up.
          }
        }
      }
      to.send('done');
      final handedOver = clock.elapsed;
      final value = await result.future;
      PlaybackDiagnostics.note('SCAN', '$name: $items items in $chunks chunks handed over in ${handedOver.inMilliseconds} ms '
          '(slowest chunk ${slowest.inMilliseconds} ms), built ${(clock.elapsed - handedOver).inMilliseconds} ms later');
      return value;
    } finally {
      port.close();
    }
  }

  /// The worker: collects the lists, builds, and hands the result back
  /// without copying it.
  static Future<void> _work<R>((SendPort, FutureOr<R> Function(Map<String, List<Object?>>)) start) async {
    final (reply, build) = start;
    final inbox = ReceivePort();
    reply.send(inbox.sendPort);
    final lists = <String, List<Object?>>{};
    await for (final message in inbox) {
      if (message case (String key, List<Object?> part)) {
        (lists[key] ??= []).addAll(part);
      } else {
        break;
      }
    }
    inbox.close();
    final result = await build(lists);
    Isolate.exit(reply, ('result', result));
  }
}

/// A saved index read (crash-visibility D4): the index, and which path the
/// launch took.
class SavedIndexRead {
  const SavedIndexRead._(this._index, this.path, [this._error, this._stack]);

  final LibraryIndex? _index;

  /// `saved`, `missing` or `unreadable (<type>)`.
  final String path;
  final Object? _error;
  final StackTrace? _stack;

  /// The index, or null when there's none; throws what reading it threw.
  LibraryIndex? get index {
    if (_error case final e?) Error.throwWithStackTrace(e, _stack ?? StackTrace.empty);
    return _index;
  }
}

/// A build's index, and why writing its part failed, if it did.
typedef _Built = ({LibraryIndex index, String? writeError});

/// The channel roots a scan found on its server (see [fetchRoots]): the
/// programs under each, and those the server had nothing under.
typedef ScanRoots = ({Map<String, Set<String>> found, Set<String> missing});

/// The times a library had for its episodes ([MediaEntry.availableAt]),
/// as lists a worker is sent ([LibraryIndex.withAvailabilityBy]).
typedef Availability = ({List<String> ids, List<DateTime> times});

/// What the worker that builds a scan's index does with it before handing it
/// back (multi-server-memory): saves it as a server's library part, under
/// the server's ids, and restricts it to a rating limit and gives its
/// episodes their availability, so the main isolate neither encodes it nor
/// copies it.
class IndexFinish {
  IndexFinish({this.partPath, this.key, this.maxRank, this.scanTime, this.availability});

  /// Where the index is saved as a server's part (its full path); null: it
  /// isn't saved.
  final String? partPath;

  /// The added server's key, which the part's ids take; null for the main
  /// server, whose ids are its own.
  final String? key;

  /// [LibraryIndex.restrictedTo] this rank, when set.
  final int? maxRank;

  /// [LibraryIndex.withAvailabilityBy] as of this time, when set, with
  /// [availability] the times the library had (null on a first scan).
  final DateTime? scanTime;
  final Availability? availability;

  /// The worker applied [maxRank] and [scanTime]. A client that builds its
  /// index some other way leaves it false, and whoever scanned applies them.
  bool applied = false;

  /// The worker wrote the part. Left false by a client that builds its
  /// index some other way, and the part is written by whoever scanned.
  bool written = false;

  /// Why the write failed (the exception's type and text), when it did.
  String? writeError;
}
