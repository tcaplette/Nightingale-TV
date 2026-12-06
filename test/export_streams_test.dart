import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/commercials/analysis/stream_proxy.dart';
import 'package:nightingale_tv/export/broadcast_art.dart';
import 'package:nightingale_tv/export/card_chunks.dart';
import 'package:nightingale_tv/export/encode_args.dart';
import 'package:nightingale_tv/export/export_settings.dart';
import 'package:nightingale_tv/export/export_streams.dart';
import 'package:nightingale_tv/export/lineup_server.dart';
import 'package:nightingale_tv/ondemand/on_demand_queue.dart';
import 'package:nightingale_tv/playback/audio_tracks.dart';

import 'fake_playback.dart';
import 'fixtures.dart';

Uint8List _packet(int pid, List<int> payload, {bool start = true, bool keyframe = false, int? pts}) {
  final b = Uint8List(188)..fillRange(0, 188, 0xFF);
  b[0] = 0x47;
  b[1] = (start ? 0x40 : 0) | (pid >> 8);
  b[2] = pid & 0xFF;
  var p = 4;
  if (keyframe) {
    b[3] = 0x30;
    b[4] = 1;
    b[5] = 0x40;
    p = 6;
  } else {
    b[3] = 0x10;
  }
  if (pts != null) {
    final v = pts % (1 << 33);
    payload = [
      0, 0, 1, pid == 0x100 ? 0xE0 : 0xC0, 0, 0, 0x80, 0x80, 5,
      0x21 | (((v >> 30) & 7) << 1), (v >> 22) & 0xFF, (((v >> 15) & 0x7F) << 1) | 1, (v >> 7) & 0xFF, ((v & 0x7F) << 1) | 1,
    ];
  }
  b.setAll(p, payload);
  return b;
}

final _pat = _packet(0, [0, 0x00, 0xB0, 0x0D, 0x00, 0x01, 0xC1, 0x00, 0x00, 0x00, 0x01, 0xF0, 0x00, 0, 0, 0, 0]);
final _pmt = _packet(0x1000, [
  0, 0x02, 0xB0, 23, 0x00, 0x01, 0xC1, 0x00, 0x00, 0xE1, 0x00, 0xF0, 0x00, //
  0x1B, 0xE1, 0x00, 0xF0, 0x00, 0x0F, 0xE1, 0x01, 0xF0, 0x00, 0, 0, 0, 0,
]);

/// A second of stream: tables, then 30 frames, the first a keyframe.
Uint8List _second() => Uint8List.fromList([
      ..._pat,
      ..._pmt,
      for (var i = 0; i < 30; i++) ...[
        ..._packet(0x100, const [], keyframe: i == 0, pts: 126000 + i * 3003),
        ..._packet(0x101, const [], pts: 126000 + i * 3003),
      ],
    ]);

class _Chunks extends CardChunks {
  _Chunks(Directory dir) : super(BroadcastArt(dir));
  final asked = <String>[];
  @override
  Future<Uint8List> chunkFor(BroadcastCard card, AppState app, ExportQuality quality, VideoEncoder encoder) async {
    asked.add(card.key);
    return _second();
  }
}

/// Echoes what it's given, paced like -re (a frame per 1/30 s).
class _EchoMuxer implements StreamConsumer<List<int>> {
  final out = StreamController<List<int>>();

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final data in stream) {
      out.add(data);
      var frames = 0;
      for (var o = 0; o + 188 <= data.length; o += 188) {
        if (((data[o + 1] & 0x1F) << 8 | data[o + 2]) == 0x100 && data[o + 1] & 0x40 != 0) frames++;
      }
      await Future<void>.delayed(Duration(milliseconds: frames * 33));
    }
  }

  @override
  Future<void> close() async => out.close();
}

class _Process implements Process {
  _Process(this.arguments, {_EchoMuxer? muxer})
      : _muxer = muxer,
        stdin = IOSink(muxer ?? _Sink());

  final List<String> arguments;
  final _EchoMuxer? _muxer;
  final _out = StreamController<List<int>>();
  final err = StreamController<List<int>>();
  final _exit = Completer<int>();
  bool killed = false;

  /// Like an ffmpeg stuck in a network read: only SIGKILL ends it.
  static bool ignoreTerm = false;

  @override
  final IOSink stdin;
  @override
  Stream<List<int>> get stdout => _muxer?.out.stream ?? _out.stream;
  @override
  Stream<List<int>> get stderr => err.stream;
  @override
  Future<int> get exitCode => _exit.future;
  @override
  int get pid => 1;

  void finish(int code) {
    if (_exit.isCompleted) return;
    if (_muxer == null) unawaited(_out.close());
    unawaited(err.close());
    _exit.complete(code);
  }

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    if (ignoreTerm && signal != ProcessSignal.sigkill) return true;
    killed = true;
    if (_muxer != null) unawaited(_muxer.out.close());
    finish(-15);
    return true;
  }
}

class _Sink implements StreamConsumer<List<int>> {
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain<void>();
  @override
  Future<void> close() async {}
}

/// An IOSink that never finishes a flush: a viewer that stopped reading.
class _StuckSink implements IOSink {
  final added = <List<int>>[];
  final _done = Completer<void>();
  bool closed = false;
  @override
  void add(List<int> data) => added.add(data);
  @override
  Future<void> flush() => Completer<void>().future;
  @override
  Future<void> close() async {
    closed = true;
    if (!_done.isCompleted) _done.complete();
  }

  @override
  Future<void> get done => _done.future;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FastSink extends _StuckSink {
  @override
  Future<void> flush() async {}
}

void main() {
  // Channels with a logo draw it for their stream; the tuner clients here
  // are real connections, so the binding's mock HTTP is taken off again.
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  late Directory dir;
  late AppState app;
  late ExportStreams streams;
  late List<LineupServer> servers;
  late _Chunks chunks;
  final muxers = <_Process>[];
  final encoders = <_Process>[];
  var limit = 2;
  final streaming = ValueNotifier(false);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('nightingale_tv_streams');
    app = await signedInApp(
        dir,
        fakeLibrary(shows: {'Alpha': 10, 'Beta': 10}, movies: 6));
    expect(app.channels.length, greaterThan(1));
    muxers.clear();
    encoders.clear();
    limit = 2;
    ExportStreams.linger = const Duration(milliseconds: 300);
    streams = ExportStreams(
      policy: StreamPolicy(
          limit: () => limit, quality: () => ExportQuality.p720, encoder: () async => VideoEncoder.x264),
      chunks: chunks = _Chunks(dir),
      streaming: streaming,
      proxyFor: (app) => LoopbackStreamProxy(
          upstream: (id) => Uri.parse('http://jellyfin.invalid/$id'),
          headers: () => const {},
          httpClient: () => MockClient((_) async => http.Response('', 404))),
      start: (exe, args) async {
        if (exe == 'ffmpeg') {
          final m = _Process(args, muxer: _EchoMuxer());
          muxers.add(m);
          return m;
        }
        // Encoders never get going: the stream stays on its tuning card.
        final e = _Process(args);
        encoders.add(e);
        return e;
      },
    );
    servers = [];
    for (final id in ['p1', 'p2']) {
      final s = LineupServer(
        profileId: id,
        appFor: () => app,
        profileName: () => id,
        export: const ProfileExport(exported: true, port: 1, deviceId: '7B8AF336', deviceAuth: 'x'),
        streamer: streams,
      );
      await s.start(port: 0);
      servers.add(s);
    }
  });

  tearDown(() async {
    await streams.stopAll();
    for (final s in servers) {
      await s.stop();
    }
    await app.close();
    await dir.delete(recursive: true);
  });

  /// Each request on its own client, so ending it really drops the
  /// connection.
  final clients = <HttpClientResponse, HttpClient>{};
  Future<HttpClientResponse> open(int server, int channel) async {
    final c = HttpClient();
    final r = await (await c.getUrl(Uri.parse('http://127.0.0.1:${servers[server].port}/stream/$channel.ts'))).close();
    clients[r] = c;
    return r;
  }

  /// Hangs up on [r].
  void hangUp(HttpClientResponse r) => clients.remove(r)?.close(force: true);

  /// Reads at least [n] bytes from [r], keeping the connection.
  Future<(Uint8List, StreamSubscription<List<int>>)> read(HttpClientResponse r, int n) async {
    final got = BytesBuilder();
    final enough = Completer<void>();
    final sub = r.listen((b) {
      got.add(b);
      if (got.length >= n && !enough.isCompleted) enough.complete();
    });
    await enough.future.timeout(const Duration(seconds: 10));
    return (got.toBytes(), sub);
  }

  int number(int i) => app.channels[i].number;

  test('the black card and every tuning card are made ahead, once', () async {
    streams.warm(app);
    streams.warm(app);
    await pumpEventQueue();
    expect(chunks.asked, [
      const BlackCard().key,
      for (final c in app.channels) TuningCardSpec(c).key,
    ]);
    streams.warm(app);
    await pumpEventQueue();
    expect(chunks.asked, hasLength(app.channels.length + 1));
  });

  test('stopping everything stops making cards ahead, after the one in hand', () async {
    streams.warm(app);
    await streams.stopAll();
    final made = chunks.asked.length;
    expect(made, lessThanOrEqualTo(1));
    await pumpEventQueue();
    expect(chunks.asked, hasLength(made), reason: 'nothing more after the stop');
    // Warming again later works.
    streams.warm(app);
    await pumpEventQueue();
    expect(chunks.asked.toSet(), {const BlackCard().key, for (final c in app.channels) TuningCardSpec(c).key});
  });

  test("each encoder plays the profile's audio track, asked for once per item (audio-tracks D7)", () async {
    final client = FakeClient([], userId: 'u1');
    app.client = client;
    client.audioFor = (_) => [
          AudioTrack(position: 0, serverId: '1', language: 'eng', title: 'Main', isDefault: true),
          AudioTrack(position: 1, serverId: '2', language: 'spa', title: 'Comentario del director'),
          AudioTrack(position: 2, serverId: '3', language: 'spa'),
        ];
    await app.setPlayback(app.settings.playback.copyWith(audioLanguage: () => 'spa'));
    Future<void> encoderStarted(int n) async {
      for (var i = 0; i < 150 && encoders.length < n; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(encoders.length, greaterThanOrEqualTo(n));
    }

    var (_, a) = await read(await open(0, number(0)), 188 * 10);
    await encoderStarted(1);
    // The stream stops, then the same channel is tuned again: a new
    // encoder for the same item, with no second request.
    await a.cancel();
    await streams.stopAll();
    final first = encoders.length;
    (_, a) = await read(await open(0, number(0)), 188 * 10);
    await encoderStarted(first + 1);
    for (final e in encoders) {
      final map = e.arguments.indexed.where((p) => p.$2 == '-map').map((p) => e.arguments[p.$1 + 1]).toList();
      expect(map, contains('0:a:2?'), reason: 'Spanish, not the Spanish commentary: ${e.arguments}');
    }
    expect(client.audioRequests, hasLength(1), reason: 'once per item: ${client.audioRequests}');
    await a.cancel();
  });

  test('two viewers of a channel share one stream', () async {
    final (_, a) = await read(await open(0, number(0)), 188 * 10);
    final (_, b) = await read(await open(0, number(0)), 188 * 10);
    expect(muxers, hasLength(1));
    expect(streams.running.single.viewers, 2);
    expect(streaming.value, isTrue);
    await a.cancel();
    await b.cancel();
  });

  test('a new viewer starts with the tables and a keyframe', () async {
    final (_, first) = await read(await open(0, number(0)), 188 * 100);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final (bytes, second) = await read(await open(0, number(0)), 188 * 3);
    int pid(int o) => ((bytes[o + 1] & 0x1F) << 8) | bytes[o + 2];
    expect(pid(0), 0);
    expect(pid(188), 0x1000);
    expect(pid(376), 0x100);
    expect(bytes[376 + 5] & 0x40, 0x40, reason: 'random access');
    await first.cancel();
    await second.cancel();
  });

  test('over the limit, tuners are busy', () async {
    limit = 1;
    final (_, a) = await read(await open(0, number(0)), 188);
    final busy = await open(0, number(1));
    expect(busy.statusCode, 503);
    expect(busy.headers.value('X-HDHomeRun-Error'), '805 All Tuners In Use');
    await busy.drain<void>();
    // Another profile's channel counts against the same limit.
    final other = await open(1, number(0));
    expect(other.statusCode, 503);
    await other.drain<void>();
    // The channel already streaming can still be joined.
    final (_, b) = await read(await open(0, number(0)), 188);
    await a.cancel();
    await b.cancel();
  });

  test('stopping every stream waits for their processes together, not one by one', () async {
    final (_, a) = await read(await open(0, number(0)), 188 * 10);
    final (_, b) = await read(await open(1, number(0)), 188 * 10);
    expect(streams.running, hasLength(2));
    _Process.ignoreTerm = true;
    addTearDown(() => _Process.ignoreTerm = false);
    final watch = Stopwatch()..start();
    await streams.stopAll();
    // Each process is killed 2 s after SIGTERM; together, not 4 s.
    expect(watch.elapsed, lessThan(const Duration(milliseconds: 3500)));
    expect(watch.elapsed, greaterThanOrEqualTo(const Duration(seconds: 2)));
    expect([...muxers, ...encoders].every((p) => p.killed), isTrue);
    expect(streams.running, isEmpty);
    await a.cancel();
    await b.cancel();
  });

  test('at the limit, a stream nobody is watching gives way to a new channel', () async {
    limit = 1;
    final ra = await open(0, number(0));
    final (_, a) = await read(ra, 188 * 10);
    await a.cancel();
    hangUp(ra);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(streams.running, hasLength(1), reason: 'lingering');
    // A channel change on a one-tuner setup, within the linger.
    final rb = await open(0, number(1));
    expect(rb.statusCode, 200);
    final (_, b) = await read(rb, 188 * 10);
    expect(streams.running.single.channel.number, number(1));
    expect(muxers.first.killed, isTrue);
    // A stream with a viewer never gives way.
    final busy = await open(1, number(0));
    expect(busy.statusCode, 503);
    await busy.drain<void>();
    await b.cancel();
  });

  test('a viewer back within the linger rejoins; then the stream stops', () async {
    final ra = await open(0, number(0));
    final (_, a) = await read(ra, 188 * 10);
    await a.cancel();
    hangUp(ra);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final rb = await open(0, number(0));
    final (_, b) = await read(rb, 188 * 10);
    expect(muxers, hasLength(1), reason: 'same stream');
    await b.cancel();
    hangUp(rb);
    for (var i = 0; i < 300 && streams.running.isNotEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(streams.running, isEmpty);
    expect(muxers.single.killed, isTrue);
    expect(encoders.every((e) => e.killed), isTrue);
    expect(streaming.value, isFalse);
  });

  test('the On Demand channel keeps the place its last viewer left at, not where it got to while lingering', () async {
    ExportStreams.linger = const Duration(seconds: 1);
    await app.queueOnDemand(app.library.episodes.first);
    final ch = OnDemandQueue.numberFor(app.channels);
    final r = await open(0, ch);
    final (_, sub) = await read(r, 188 * 10);
    await Future<void>.delayed(const Duration(milliseconds: 4000));
    final left = DateTime.now();
    await sub.cancel();
    hangUp(r);
    for (var i = 0; i < 300 && streams.running.isNotEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(streams.running, isEmpty, reason: 'stopped after the linger');
    // The queue's place plays from the expected start-up (3 s with no
    // starts measured yet), and the 1 s linger isn't counted: about a
    // second in, not two.
    final kept = app.onDemandQueue!.position;
    expect(kept.inMilliseconds, closeTo(1000, 400), reason: 'left at ${left.toIso8601String()}');
  });

  test('the On Demand channel\'s queued place plays once the picture is due, after the tuning card', () async {
    await app.queueOnDemand(app.library.episodes.first);
    final before = DateTime.now();
    final r = await open(0, OnDemandQueue.numberFor(app.channels));
    final (_, sub) = await read(r, 188 * 10);
    final schedule = app.scheduleFor(app.onDemandExportChannel(app.channels))!;
    // Its first item starts at the queued place 3 s from the tune.
    final first = schedule.programAt(before.add(const Duration(seconds: 3, milliseconds: 500)));
    expect(first.start.difference(before).inMilliseconds, closeTo(3000, 400));
    await sub.cancel();
    hangUp(r);
  });

  test('a channel no longer in the lineup is a 404', () async {
    final r = await open(0, 4321);
    expect(r.statusCode, 404);
    await r.drain<void>();
  });

  test('a viewer that stops reading is dropped without holding up the others', () async {
    final stuck = _StuckSink(), fast = _FastSink();
    final slow = ViewerQueue(stuck, 1000), ok = ViewerQueue(fast, 1000000);
    for (var i = 0; i < 20; i++) {
      final chunk = Uint8List(188);
      slow.send(chunk);
      ok.send(chunk);
      await Future<void>.delayed(Duration.zero);
    }
    await slow.done.timeout(const Duration(seconds: 1));
    expect(stuck.closed, isTrue);
    expect(fast.closed, isFalse);
    expect(fast.added.length, 20);
  });

  test('requests go out with the right headers', () async {
    final r = await open(0, number(0));
    expect(r.statusCode, 200);
    expect(r.headers.contentType?.mimeType, 'video/mp2t');
    expect(r.headers.value('cache-control'), 'no-store');
    final (_, sub) = await read(r, 188);
    await sub.cancel();
    expect(utf8.decode(utf8.encode('ok')), 'ok');
  });

  // HEAD (idle-cpu D1). Times are scaled to the 300 ms test linger: a probe
  // every 100 ms is one every 5 s against the real 15 s.
  Future<HttpClientResponse> head(int server, int channel) async {
    final c = HttpClient();
    try {
      final r = await (await c.headUrl(Uri.parse('http://127.0.0.1:${servers[server].port}/stream/$channel.ts'))).close();
      await r.drain<void>();
      return r;
    } finally {
      c.close(force: true);
    }
  }

  group('HEAD', () {
    test('repeated probes start nothing', () async {
      for (var i = 0; i < 12; i++) {
        final r = await head(0, number(0));
        expect(r.statusCode, 200);
        expect(r.headers.contentType?.mimeType, 'video/mp2t');
        expect(r.headers.value('cache-control'), 'no-store');
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(muxers, isEmpty);
      expect(encoders, isEmpty);
      expect(streams.running, isEmpty);
      expect(streaming.value, isFalse);
    });

    test('probes during the linger don\'t keep the stream alive', () async {
      final ra = await open(0, number(0));
      final (_, a) = await read(ra, 188 * 10);
      await a.cancel();
      hangUp(ra);
      final left = Stopwatch()..start();
      Duration? stoppedAt;
      for (var i = 0; i < 12; i++) {
        expect((await head(0, number(0))).statusCode, 200);
        if (stoppedAt == null && streams.running.isEmpty) stoppedAt = left.elapsed;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(stoppedAt, isNotNull, reason: 'the stream never stopped while probed');
      expect(stoppedAt!, lessThan(const Duration(milliseconds: 700)));
      expect(muxers, hasLength(1), reason: 'no stream started by a probe');
      expect(muxers.single.killed, isTrue);
    });

    test('at the limit with a viewer, a probe is busy and the viewer keeps playing', () async {
      limit = 1;
      final (_, a) = await read(await open(0, number(0)), 188);
      final r = await head(0, number(1));
      expect(r.statusCode, 503);
      expect(r.headers.value('X-HDHomeRun-Error'), '805 All Tuners In Use');
      expect(streams.running.single.channel.number, number(0));
      expect(streams.running.single.viewers, 1);
      expect(muxers.single.killed, isFalse);
      await a.cancel();
    });

    test('at the limit with only a lingering stream, a probe is 200 and the stream still lingers', () async {
      limit = 1;
      final ra = await open(0, number(0));
      final (_, a) = await read(ra, 188 * 10);
      await a.cancel();
      hangUp(ra);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect((await head(0, number(1))).statusCode, 200);
      expect(streams.running.single.channel.number, number(0), reason: 'not stopped to make room');
      expect(muxers.single.killed, isFalse);
      for (var i = 0; i < 50 && streams.running.isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(streams.running, isEmpty, reason: 'still stops on time');
    });

    test('GET and HEAD agree: start, join and full', () async {
      Future<int> get(int server, int channel, List<StreamSubscription<List<int>>> keep) async {
        final r = await open(server, channel);
        if (r.statusCode == 200) {
          keep.add((await read(r, 188)).$2);
        } else {
          await r.drain<void>();
        }
        return r.statusCode;
      }

      final keep = <StreamSubscription<List<int>>>[];
      limit = 1;
      // Start: nothing running.
      expect((await head(0, number(0))).statusCode, 200);
      expect(await get(0, number(0), keep), 200);
      // Join: the channel already streams.
      expect((await head(0, number(0))).statusCode, 200);
      expect(await get(0, number(0), keep), 200);
      // Full: another channel, with every tuner watched.
      expect((await head(0, number(1))).statusCode, 503);
      expect(await get(0, number(1), keep), 503);
      expect(muxers, hasLength(1));
      for (final k in keep) {
        await k.cancel();
      }
    });
  });

  // Web player viewers (docker-web-player 1.1): the HLS packager is a
  // client that isn't a tuner socket, and a viewer behind live has a
  // stream of its own.
  group('web viewers', () {
    /// A packager's stdin: takes everything, and closes when told.
    Future<_FastSink> join(StreamFeed feed) async {
      final sink = _FastSink();
      unawaited(feed.attach(sink));
      for (var i = 0; i < 200 && sink.added.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(sink.added, isNotEmpty, reason: 'the feed sends the stream');
      return sink;
    }

    test('a web viewer and a tuner client share one stream', () async {
      final (_, a) = await read(await open(0, number(0)), 188 * 10);
      final feed = await streams.feed(app, 'p1', app.channels[0]);
      final sink = await join(feed);
      expect(muxers, hasLength(1), reason: 'one encode');
      expect(streams.running.single.viewers, 2);
      expect(feed.own, isFalse);
      await sink.close();
      await a.cancel();
    });

    test('a stream of one\'s own replays the schedule later, and counts against the limit', () async {
      limit = 2;
      final (_, a) = await read(await open(0, number(0)), 188 * 10);
      final started = DateTime.now();
      final own = await streams.feed(app, 'p1', app.channels[0], behind: const Duration(minutes: 10), viewer: 'v1');
      final sink = await join(own);
      expect(own.own, isTrue);
      expect(muxers, hasLength(2), reason: 'its own encode');
      expect(streams.running, hasLength(2));
      final at = own.scheduleTimeOf(0)!;
      expect(at.difference(started.subtract(const Duration(minutes: 10))).inSeconds.abs(), lessThan(2));
      // The limit is full: a tuner client of another channel is busy, and so
      // is another viewer's own stream.
      final busy = await open(0, number(1));
      expect(busy.statusCode, 503);
      await busy.drain<void>();
      expect(() => streams.feed(app, 'p1', app.channels[0], behind: const Duration(minutes: 5), viewer: 'v2'),
          throwsA(isA<StreamsFullException>()));
      // A HEAD agrees.
      final probe = await head(0, number(1));
      expect(probe.statusCode, 503);
      await sink.close();
      await a.cancel();
    });

    test('the limit full with tuner clients: a web viewer is refused', () async {
      limit = 1;
      final (_, a) = await read(await open(0, number(0)), 188);
      expect(() => streams.feed(app, 'p1', app.channels[1]), throwsA(isA<StreamsFullException>()));
      // The channel already streaming can be joined.
      final sink = await join(await streams.feed(app, 'p1', app.channels[0]));
      expect(muxers, hasLength(1));
      await sink.close();
      await a.cancel();
    });

    test('a viewer back on a lingering shared stream: it waits for their remux to attach', () async {
      final first = await join(await streams.feed(app, 'p1', app.channels[0]));
      await first.close();
      // Most of the linger (300 ms) passes, then the viewer comes back (Live
      // after a Restart) and their remux takes a while to start.
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final feed = await streams.feed(app, 'p1', app.channels[0]);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(feed.running, isTrue, reason: 'not stopped under the coming viewer');
      final again = await join(feed);
      expect(muxers, hasLength(1), reason: 'the same encode');
      await again.close();
    });

    test('a web viewer leaving: the shared stream lingers, one\'s own stops at once', () async {
      final shared = await join(await streams.feed(app, 'p1', app.channels[0]));
      final own = await join(
          await streams.feed(app, 'p1', app.channels[1], behind: const Duration(minutes: 3), viewer: 'v1'));
      expect(streams.running, hasLength(2));
      await own.close();
      for (var i = 0; i < 100 && streams.running.length > 1; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(streams.running.single.channel.id, app.channels[0].id, reason: 'own stream stopped, no linger');
      await shared.close();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(streams.running, hasLength(1), reason: 'the shared stream lingers');
      for (var i = 0; i < 100 && streams.running.isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(streams.running, isEmpty);
      expect(muxers.every((m) => m.killed), isTrue);
    });

    test('a new stream of one\'s own while the last is still stopping gets a stream that sends', () async {
      final first = await join(
          await streams.feed(app, 'p1', app.channels[0], behind: const Duration(minutes: 3), viewer: 'v1'));
      // Its ffmpeg takes its time to go (as a real one can, up to 2 s).
      _Process.ignoreTerm = true;
      addTearDown(() => _Process.ignoreTerm = false);
      await first.close();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final again = await join(
          await streams.feed(app, 'p1', app.channels[0], behind: const Duration(minutes: 2), viewer: 'v1'));
      expect(again.added, isNotEmpty, reason: 'the new one sends');
      expect(muxers, hasLength(2), reason: 'a new encode, not the stopping one');
      expect(streams.running.single.viewers, 1);
      await again.close();
    });

    test('a HEAD never starts or joins a stream for a web viewer', () async {
      final sink = await join(await streams.feed(app, 'p1', app.channels[0]));
      for (var i = 0; i < 3; i++) {
        expect((await head(0, number(0))).statusCode, 200);
      }
      expect(streams.running.single.viewers, 1);
      expect(muxers, hasLength(1));
      await sink.close();
    });
  });
}
