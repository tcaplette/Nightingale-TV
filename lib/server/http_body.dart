import 'dart:async';
import 'dart:io';

/// A response body sent on the connection itself, so a reader that hangs up
/// is noticed (smb-probe-cache-memory).
///
/// While dart:io's server answers a request it doesn't read the connection,
/// so when the reader hangs up while a write waits (ffprobe and mpv do, as
/// they seek), neither the write nor the response ever finishes. Every such
/// request then kept its file open and what it had read, until the app ran
/// out of memory. Here the connection's own end is watched, and a hang-up
/// ends the body at once.
///
/// The headers are sent as set; the connection closes after the body.
class HttpBody {
  HttpBody._(this._socket) {
    _socket.listen((_) {}, onDone: _hangUp, onError: (Object _) => _hangUp(), cancelOnError: true);
  }

  /// Sends [response]'s headers and takes over its connection. With no
  /// length set, the body runs until the connection closes.
  static Future<HttpBody> start(HttpResponse response) async {
    response.persistentConnection = false;
    if (response.contentLength < 0) response.headers.chunkedTransferEncoding = false;
    return HttpBody._(await response.detachSocket());
  }

  final Socket _socket;
  final _gone = Completer<void>();

  /// The reader hung up.
  bool get gone => _gone.isCompleted;

  /// Sends [data] at the reader's pace. False when the reader hung up
  /// first; an error of [data]'s own ends the body and is rethrown.
  Future<bool> send(Stream<List<int>> data) async {
    if (gone) {
      await data.listen(null).cancel();
      return false;
    }
    (Object, StackTrace)? failed;
    final watched = data.cast<List<int>>().transform(StreamTransformer<List<int>, List<int>>.fromHandlers(handleError: (e, s, sink) {
      failed ??= (e, s);
      sink.addError(e, s);
    }));
    try {
      await Future.any([_socket.addStream(watched), _gone.future]);
    } on Object {
      // A write that failed: the reader hung up. Its own error is below.
    }
    if (failed case (final error, final trace)) {
      // The reader can't be told mid-body: the connection ends short.
      _hangUp();
      Error.throwWithStackTrace(error, trace);
    }
    return !gone;
  }

  /// The body is complete: the connection closes once it's sent.
  Future<void> close() async {
    if (gone) return;
    try {
      await Future.any([_socket.close(), _gone.future]);
    } on Object {
      // The reader went at the last moment.
    }
    _socket.destroy();
  }

  void _hangUp() {
    if (gone) return;
    _gone.complete();
    // Ends a write still waiting, and the stream it reads.
    _socket.destroy();
  }
}
