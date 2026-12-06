// The multi-server memory gate (multi-server-memory D7): with six servers of
// realistic size added one after another, and a full refresh after, the
// memory all of the app's isolates hold during each scan stays within 2.5
// times the main isolate's live heap before it.
//
// What's measured is live memory: every isolate group's heap and external
// memory, each group counted once (isolates spawned from the app share their
// group's heap, so adding up isolates counts it once per isolate), sampled
// with a full collection each time, so garbage the collector hasn't reached
// yet doesn't count. The VM service gives those figures; `flutter test` runs
// without it, so in the suite the gate runs itself again with it on.
import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:vm_service/vm_service.dart' hide Isolate;
import 'package:vm_service/vm_service_io.dart';

import 'fixtures.dart';
import 'multi_server_fakes.dart';

/// The spec's bound: the live memory of every isolate during a scan over
/// the main isolate's live heap before it.
const _bound = 2.5;

const _gate = 'six servers added and a full refresh stay within 2.5 times the live heap';

const _shows = 150, _episodesPerShow = 60, _movies = 1500;

/// A server's library of [_shows] shows of [_episodesPerShow] episodes and
/// [_movies] movies, made on demand. [prefix] gives the server its own ids;
/// [titles] picks the titles: the same [titles] on two servers are mirrors
/// (the same programs, provider ids included).
FakeItems _library(String prefix, String titles) {
  String show(int s) => '$titles Show ${s + 1}';
  const overview = 'An ordinary episode overview of about the length a real server sends back for one episode, '
      'with a sentence or two about what happens and who is in it.';
  return (
    series: GeneratedItems(
        _shows,
        (s) => {
              'Id': '${prefix}series-$s',
              'Name': show(s),
              'Type': 'Series',
              'ProductionYear': 2000 + s % 20,
              'Genres': [if (s.isEven) 'Comedy' else 'Drama'],
              'OfficialRating': 'TV-PG',
              'ProviderIds': {'Tvdb': '$titles-show-$s'},
            }),
    episodes: GeneratedItems(_shows * _episodesPerShow, (i) {
      final s = i ~/ _episodesPerShow, e = i % _episodesPerShow;
      return {
        'Id': '${prefix}ep-$i',
        'Name': '${show(s)} episode ${e + 1}',
        'Type': 'Episode',
        'SeriesId': '${prefix}series-$s',
        'SeriesName': show(s),
        'ParentIndexNumber': e ~/ 20 + 1,
        'IndexNumber': e % 20 + 1,
        'RunTimeTicks': const Duration(minutes: 22).inMicroseconds * 10,
        'LocationType': 'FileSystem',
        'Overview': overview,
        'Etag': '$prefix$i-etag',
        'DateCreated': '2024-01-01T00:00:00.0000000Z',
        'ProviderIds': {'Tvdb': '$titles-ep-$i'},
        'UserData': {'PlayCount': i % 3},
      };
    }),
    movies: GeneratedItems(
        _movies,
        (m) => {
              'Id': '${prefix}movie-$m',
              'Name': '$titles Movie ${m + 1}',
              'ProductionYear': 1950 + m % 70,
              'Type': 'Movie',
              'Genres': [if (m.isEven) 'Family' else 'Comedy'],
              'OfficialRating': 'PG',
              'RunTimeTicks': const Duration(minutes: 95).inMicroseconds * 10,
              'LocationType': 'FileSystem',
              'Overview': overview,
              'Etag': '$prefix$m-etag',
              'ProviderIds': {'Tmdb': '$titles-movie-$m'},
              'UserData': {'PlayCount': m % 2},
            }),
    commercials: const [],
  );
}

/// The VM service: the main isolate's live heap, and a sampler.
class _Memory {
  _Memory._(this.service, this.uri, this.mainIsolate);

  final VmService service;
  final String uri;
  final String mainIsolate;

  /// Null when this run has no VM service.
  static Future<_Memory?> open() async {
    final http = (await developer.Service.getInfo()).serverUri;
    if (http == null) return null;
    final uri = http.replace(scheme: 'ws', path: '${http.path}ws').toString();
    return _Memory._(await vmServiceConnectUri(uri), uri, developer.Service.getIsolateId(Isolate.current)!);
  }

  /// The main isolate's live heap: heap plus external, after a full
  /// collection, in bytes.
  Future<int> live() async {
    final usage = (await service.getAllocationProfile(mainIsolate, gc: true)).memoryUsage!;
    return usage.heapUsage! + usage.externalUsage!;
  }

  /// The peaks while [scan] runs, sampled over and over in an isolate of
  /// its own, so sampling goes on while the main isolate is busy.
  Future<_Peaks> peaksDuring(Future<void> Function() scan) async {
    final replies = ReceivePort();
    final messages = StreamIterator(replies);
    await Isolate.spawn(_sample, (uri, mainIsolate, replies.sendPort), debugName: 'memory sampler');
    await messages.moveNext();
    final control = messages.current as SendPort;
    // Sampling.
    await messages.moveNext();
    try {
      await scan();
    } finally {
      control.send('stop');
    }
    await messages.moveNext();
    final peaks = messages.current as _Peaks;
    await messages.cancel();
    replies.close();
    return peaks;
  }

  static Future<void> _sample((String, String, SendPort) start) async {
    final (uri, mainIsolate, reply) = start;
    final service = await vmServiceConnectUri(uri);
    final inbox = ReceivePort();
    var stopped = false;
    inbox.listen((_) => stopped = true);
    reply.send(inbox.sendPort);
    var groups = <String>[];
    var isolates = <String>[];
    var live = 0, used = 0, perIsolate = 0, rss = 0;
    for (var n = 0; !stopped; n++) {
      if (n % 5 == 0) {
        final vm = await service.getVM();
        groups = [for (final g in vm.isolateGroups ?? <IsolateGroupRef>[]) g.id!];
        isolates = [for (final i in vm.isolates ?? <IsolateRef>[]) i.id!];
      }
      // Garbage counted too, as the collector left it (for the record).
      for (final g in groups) {
        try {
          final usage = await service.getIsolateGroupMemoryUsage(g);
          used = max(used, usage.heapUsage! + usage.externalUsage!);
        } on SentinelException {
          // A group that ended between listing and sampling.
        }
      }
      // Each isolate's figure added up, as the design first measured: it
      // counts the shared heap once per isolate (for the record).
      var sum = 0;
      for (final i in isolates) {
        try {
          final usage = await service.getMemoryUsage(i);
          sum += usage.heapUsage! + usage.externalUsage!;
        } on Object {
          // Ended.
        }
      }
      perIsolate = max(perIsolate, sum);
      rss = max(rss, ProcessInfo.currentRss);
      // Live: after a full collection of the app's group.
      var total = 0;
      final usage = (await service.getAllocationProfile(mainIsolate, gc: true)).memoryUsage!;
      total += usage.heapUsage! + usage.externalUsage!;
      live = max(live, total);
      if (n == 0) reply.send('sampling');
    }
    inbox.close();
    await service.dispose();
    Isolate.exit(reply, (live: live, used: used, perIsolate: perIsolate, rss: rss));
  }

  Future<void> close() => service.dispose();
}

typedef _Peaks = ({int live, int used, int perIsolate, int rss});

String _mb(int bytes) => '${(bytes / (1 << 20)).toStringAsFixed(0)} MB';

/// The gate, run again in a `flutter test` of its own with the VM service
/// on; its lines are printed as they come.
Future<void> _runWithVmService() async {
  final flutter = '${Platform.environment['FLUTTER_ROOT']}/bin/flutter';
  final child = await Process.start(
      flutter, ['test', '--enable-vmservice', '--reporter', 'expanded', '--plain-name', _gate, 'test/multi_server_memory_test.dart'],
      environment: {'NTV_MEMORY_GATE_CHILD': '1'});
  final lines = <String>[];
  void keep(String line) {
    lines.add(line);
    // ignore: avoid_print
    if (line.contains('MEMORY') || line.contains('[E]') || line.contains('Expected') || line.contains('Actual')) print(line);
  }

  final out = child.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen(keep).asFuture<void>();
  final err = child.stderr.transform(utf8.decoder).transform(const LineSplitter()).listen(keep).asFuture<void>();
  final code = await child.exitCode.timeout(const Duration(minutes: 10), onTimeout: () {
    child.kill();
    return -1;
  });
  await Future.wait([out, err]);
  expect(code, 0, reason: lines.where((l) => l.trim().isNotEmpty).toList().reversed.take(30).toList().reversed.join('\n'));
  expect(lines.where((l) => l.contains('MEMORY ')), hasLength(7), reason: 'every scan measured');
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('multi_memory'));
  tearDown(() => dir.deleteSync(recursive: true));

  test(_gate, () async {
    final memory = await _Memory.open();
    if (memory == null) {
      expect(Platform.environment['NTV_MEMORY_GATE_CHILD'], isNull, reason: 'the VM service is on in the gate\'s own run');
      return _runWithVmService();
    }
    addTearDown(memory.close);
    final home = FakeServer('Home', items: _library('', 'Home'), url: 'https://home.example', serverId: 'home');
    final app = await signedInApp(dir, fakeLibrary(shows: const {'Seed': 1}));
    addTearDown(app.close);
    app.client = home.client;
    app.session = home.session;
    await app.refreshLibrary();
    expect(app.library.episodes.length, _shows * _episodesPerShow);

    final ratios = <String, double>{};
    Future<void> measure(String what, Future<void> Function() scan) async {
      final live = await memory.live();
      final peaks = await memory.peaksDuring(scan);
      ratios[what] = peaks.live / live;
      // ignore: avoid_print
      print('MEMORY $what: live ${_mb(live)}, peak live ${_mb(peaks.live)} (${(peaks.live / live).toStringAsFixed(2)}x); '
          'with garbage ${_mb(peaks.used)}, isolates added up ${_mb(peaks.perIsolate)} '
          '(${(peaks.perIsolate / live).toStringAsFixed(2)}x), RSS ${_mb(peaks.rss)}; '
          '${app.library.episodes.length} episodes, ${app.library.movies.length} movies');
    }

    for (var n = 1; n <= 6; n++) {
      // Odd servers mirror the main one; even ones have programs of their own.
      final titles = n.isOdd ? 'Home' : 'Own$n';
      final server = FakeServer('Server $n',
          items: _library('x$n-', titles), url: 'https://s$n.example', serverId: 'server-$n');
      await measure('add server ${n + 1}', () async {
        await app.addServer(server.session, server.client);
        await app.scansDone;
      });
      expect(app.syncError, isNull);
      expect(app.servers.ordered.length, n + 1);
    }
    // Three mirrors of the main server, and three servers of their own.
    expect(app.library.episodes.length, 4 * _shows * _episodesPerShow);
    expect(app.library.movies.length, 4 * _movies);
    expect(app.library['ep-0']!.alternates.length, 3);
    await measure('full refresh of 7', () => app.refreshLibrary(background: true));
    expect(app.syncError, isNull);
    expect(app.library.episodes.length, 4 * _shows * _episodesPerShow);

    for (final MapEntry(:key, :value) in ratios.entries) {
      expect(value, lessThanOrEqualTo(_bound), reason: '$key: ${value.toStringAsFixed(2)}x');
    }
  }, timeout: const Timeout(Duration(minutes: 12)));

  test('adding a fifth server sends library requests to it alone', () async {
    final home = FakeServer('Home', items: fakeItems(shows: const {'Alpha': 6}, movies: 2), serverId: 'home');
    final app = await signedInApp(dir, fakeLibrary(shows: const {'Seed': 1}));
    addTearDown(app.close);
    app.client = home.client;
    app.session = home.session;
    await app.refreshLibrary();
    final added = <FakeServer>[];
    for (var n = 2; n <= 5; n++) {
      final server = FakeServer('Server $n',
          items: renamed(fakeItems(shows: {'Show$n': 4}, movies: 1), 'p$n'),
          url: 'https://s$n.example',
          serverId: 'server-$n');
      final before = [for (final s in [home, ...added]) s.requests.length];
      await app.addServer(server.session, server.client);
      await app.scansDone;
      if (n == 5) {
        // Spec "Adding a fifth server scans only it".
        expect([for (final s in [home, ...added]) s.requests.length], before);
        expect(server.requests.where((r) => r.startsWith('/Items')), isNotEmpty);
      }
      added.add(server);
    }
    expect(app.servers.ordered.length, 5);
    // Every server's items are in the library, the four others' as last scanned.
    for (final key in ['main', 's2', 's3', 's4', 's5']) {
      expect(app.library.episodes.where((e) => (e.id.contains('~') ? e.id.split('~').first : 'main') == key), isNotEmpty,
          reason: key);
    }
  });
}
