import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nightingale_tv/commercials/analysis/stream_proxy.dart';

/// A file on a server that goes quiet (or drops the transfer) partway
/// through each of its first answers: the proxy asks again from where it
/// got to, and the reader gets every byte once, in order.
void main() {
  final file = List<int>.generate(300000, (i) => i * 7 % 251);
  late List<String?> ranges;

  setUp(() {
    ranges = [];
    LoopbackStreamProxy.stallAfter = const Duration(milliseconds: 300);
  });
  tearDown(() => LoopbackStreamProxy.stallAfter = const Duration(seconds: 3));

  /// Serves [file] (from the asked range on); the first [breaks] answers stop
  /// after 100 000 bytes, by [how].
  http.Client server(int breaks, {required bool drop, bool ranges0 = true}) =>
      MockClient.streaming((request, _) async {
        final range = request.headers[HttpHeaders.rangeHeader];
        ranges.add(range);
        final from = range == null ? 0 : int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
        final body = StreamController<List<int>>();
        final cut = ranges.length <= breaks;
        unawaited(() async {
          final end = cut ? from + 100000 : file.length;
          for (var at = from; at < end; at += 10000) {
            body.add(file.sublist(at, at + 10000 > end ? end : at + 10000));
            await Future<void>.delayed(Duration.zero);
          }
          if (!cut) {
            await body.close();
          } else if (drop) {
            body.addError(http.ClientException('Connection closed while receiving data'));
            await body.close();
          }
          // Else silent: never closes.
        }());
        return http.StreamedResponse(body.stream, range == null ? 200 : 206,
            contentLength: file.length - from,
            headers: {
              if (ranges0) HttpHeaders.acceptRangesHeader: 'bytes',
              if (range != null) HttpHeaders.contentRangeHeader: 'bytes $from-${file.length - 1}/${file.length}',
            });
      });

  Future<List<int>> read(http.Client upstream, {String? range}) async {
    final proxy = LoopbackStreamProxy(
      upstream: (id) => Uri.parse('https://jf.example/Videos/$id/stream?static=true'),
      headers: () => const {},
      httpClient: () => upstream,
    );
    await proxy.start();
    addTearDown(proxy.close);
    await proxy.allow('ep');
    final client = HttpClient();
    addTearDown(client.close);
    final req = await client.getUrl(proxy.urlFor('ep'));
    if (range != null) req.headers.set(HttpHeaders.rangeHeader, range);
    final res = await req.close();
    final got = <int>[];
    try {
      await res.forEach(got.addAll).timeout(const Duration(seconds: 10));
    } on HttpException {
      // Cut short (a server that takes no ranges).
    }
    return got;
  }

  test('a server that goes silent: asked again from where it got to', () async {
    final got = await read(server(2, drop: false));
    expect(got.length, file.length);
    expect(got, file);
    expect(ranges, [null, 'bytes=100000-', 'bytes=200000-']);
  });

  test('a server that drops the transfer: asked again, from a seek too', () async {
    final got = await read(server(1, drop: true), range: 'bytes=50000-');
    expect(got, file.sublist(50000));
    expect(ranges, ['bytes=50000-', 'bytes=150000-']);
  });

  test('a server that takes no ranges: the transfer just ends', () async {
    final got = await read(server(1, drop: true, ranges0: false));
    expect(got.length, 100000);
    expect(ranges, [null]);
  });
}
