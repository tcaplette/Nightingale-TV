import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/server/http_body.dart';

/// A response body on the connection itself (smb-probe-cache-memory).
void main() {
  late HttpServer server;
  late Future<Object?> Function(HttpResponse response) answer;
  final results = <Object?>[];

  setUp(() async {
    results.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      try {
        results.add(await answer(response));
      } on Object catch (e) {
        results.add(e);
      } finally {
        try {
          await response.close();
        } on Object {
          // Detached.
        }
      }
    });
  });
  tearDown(() => server.close(force: true));

  Future<Object?> result() async {
    for (var i = 0; i < 100 && results.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return results.single;
  }

  test('a whole body arrives, with its headers, and the connection closes', () async {
    answer = (response) async {
      response.headers.set('x-kind', 'test');
      response.contentLength = 6;
      final out = await HttpBody.start(response);
      final sent = await out.send(Stream.fromIterable([
        [1, 2, 3],
        [4, 5, 6],
      ]));
      await out.close();
      return sent;
    };
    final client = HttpClient();
    addTearDown(client.close);
    final r = await (await client.getUrl(Uri.parse('http://127.0.0.1:${server.port}/'))).close();
    expect(r.headers.value('x-kind'), 'test');
    expect(await r.fold<List<int>>([], (a, b) => a..addAll(b)), [1, 2, 3, 4, 5, 6]);
    expect(await result(), isTrue);
  });

  test('no length: the body runs until the connection closes', () async {
    answer = (response) async {
      final out = await HttpBody.start(response);
      final sent = await out.send(Stream.value([7, 8, 9]));
      await out.close();
      return sent;
    };
    final client = HttpClient();
    addTearDown(client.close);
    final r = await (await client.getUrl(Uri.parse('http://127.0.0.1:${server.port}/'))).close();
    expect(await r.fold<List<int>>([], (a, b) => a..addAll(b)), [7, 8, 9]);
    expect(await result(), isTrue);
  });

  test('a reader that stops reading and hangs up: the body ends, and its source is cancelled', () async {
    final cancelled = Completer<void>();
    answer = (response) async {
      response.contentLength = 1 << 40;
      final out = await HttpBody.start(response);
      late final StreamController<List<int>> source;
      source = StreamController<List<int>>(
          onListen: () async {
            // Far more than the connection holds: a write ends up waiting.
            while (!source.isClosed && !cancelled.isCompleted) {
              source.add(Uint8List(1 << 20));
              await Future<void>.delayed(Duration.zero);
            }
          },
          onCancel: () {
            if (!cancelled.isCompleted) cancelled.complete();
          });
      return out.send(source.stream);
    };
    final socket = await Socket.connect(InternetAddress.loopbackIPv4, server.port);
    socket.write('GET / HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n');
    final got = Completer<void>();
    late StreamSubscription<Uint8List> sub;
    var n = 0;
    sub = socket.listen((d) {
      n += d.length;
      if (n > 65536 && !got.isCompleted) {
        sub.pause();
        got.complete();
      }
    });
    await got.future;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    socket.destroy();
    expect(await result(), isFalse);
    await cancelled.future.timeout(const Duration(seconds: 5));
  });

  test("an error of the body's own is rethrown", () async {
    answer = (response) async {
      final out = await HttpBody.start(response);
      return out.send(Stream<List<int>>.error(const FormatException('bad')));
    };
    final client = HttpClient();
    addTearDown(client.close);
    final r = await (await client.getUrl(Uri.parse('http://127.0.0.1:${server.port}/'))).close();
    await r.drain<void>().catchError((Object _) {});
    expect(await result(), isA<FormatException>());
  });
}
