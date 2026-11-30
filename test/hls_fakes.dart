import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:nightingale_tv/export/export_streams.dart';

/// Fakes for the web player's HLS (docker-web-player): a channel stream and
/// ffmpeg's hls muxer.

/// A video PES start with [pts], as the first packet of a segment.
Uint8List videoPacket(int pts) {
  final b = Uint8List(188)..fillRange(0, 188, 0xFF);
  b[0] = 0x47;
  b[1] = 0x41;
  b[2] = 0x00;
  b[3] = 0x10;
  final v = pts % (1 << 33);
  b.setAll(4, [
    0, 0, 1, 0xE0, 0, 0, 0x80, 0x80, 5,
    0x21 | (((v >> 30) & 7) << 1), (v >> 22) & 0xFF, (((v >> 15) & 0x7F) << 1) | 1, (v >> 7) & 0xFF, ((v & 0x7F) << 1) | 1,
  ]);
  return b;
}

/// A channel stream: bytes to whoever attaches, and PTS 0 at [zero] (90 kHz).
class FakeFeed implements StreamFeed {
  FakeFeed(this.zero, {this.behind = Duration.zero});
  final DateTime zero;
  @override
  final Duration behind;
  final sinks = <IOSink>[];
  final _ended = Completer<void>();
  @override
  bool get own => behind > Duration.zero;
  @override
  bool get running => !_ended.isCompleted;

  void end() {
    if (!_ended.isCompleted) _ended.complete();
  }

  @override
  Future<void> attach(IOSink sink, {Stream<List<int>>? incoming}) async {
    sinks.add(sink);
    sink.add(Uint8List(188 * 4));
    await Future.any([_ended.future, sink.done.then((_) {}, onError: (Object _) {})]);
    sinks.remove(sink);
  }

  @override
  DateTime? scheduleTimeOf(int pts) => zero.add(Duration(microseconds: pts * 100 ~/ 9));
}

/// ffmpeg's hls muxer, played by the test: it writes the files itself.
class FakeRemux implements Process {
  FakeRemux(this.arguments);
  final List<String> arguments;
  final _exit = Completer<int>();
  final received = <int>[];
  late final IOSink _stdin = IOSink(_RemuxStdin(this));
  bool killed = false;

  String get dir => File(arguments.last).parent.path;

  @override
  IOSink get stdin => _stdin;
  @override
  Stream<List<int>> get stdout => const Stream.empty();
  @override
  Stream<List<int>> get stderr => const Stream.empty();
  @override
  Future<int> get exitCode => _exit.future;
  @override
  int get pid => 2;

  void exit(int code) {
    if (!_exit.isCompleted) _exit.complete(code);
  }

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    killed = true;
    exit(-15);
    return true;
  }

  /// Writes segments [from]..[to] (2 s each, the first frame at n·2 s) and
  /// a playlist listing them.
  void write(int from, int to) {
    final lines = ['#EXTM3U', '#EXT-X-VERSION:6', '#EXT-X-TARGETDURATION:2', '#EXT-X-MEDIA-SEQUENCE:$from', '#EXT-X-INDEPENDENT-SEGMENTS'];
    for (var n = from; n <= to; n++) {
      File('$dir/seg-$n.ts').writeAsBytesSync([...videoPacket(n * 180000), ...Uint8List(188 * 3)]);
      lines
        ..add('#EXTINF:2.000000,')
        ..add('seg-$n.ts');
    }
    File('$dir/index.m3u8').writeAsStringSync('${lines.join('\n')}\n');
  }
}

class _RemuxStdin implements StreamConsumer<List<int>> {
  _RemuxStdin(this.p);
  final FakeRemux p;
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.forEach(p.received.addAll);
  @override
  Future<void> close() async {}
}

