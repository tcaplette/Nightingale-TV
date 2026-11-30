import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

import 'video_element.dart';

@JS('document.createElement')
external _Element _create(String tag);

@JS('document.head.appendChild')
external void _appendToHead(_Element e);

@JS('document.addEventListener')
external void _addDocumentListener(String type, JSFunction listener);

@JS('document.removeEventListener')
external void _removeDocumentListener(String type, JSFunction listener);

@JS('document.addEventListener')
external void _addDocumentListenerCapture(String type, JSFunction listener, JSBoolean capture);

@JS('document.removeEventListener')
external void _removeDocumentListenerCapture(String type, JSFunction listener, JSBoolean capture);

@JS('window.addEventListener')
external void _addWindowListener(String type, JSFunction listener);

@JS('window.removeEventListener')
external void _removeWindowListener(String type, JSFunction listener);

@JS('navigator.sendBeacon')
external bool _sendBeacon(String url);

@JS('document')
external JSObject get _document;

@JS('navigator.vendor')
external String? get _vendor;

@JS('Hls')
external JSObject? get _hlsGlobal;

extension type _Element(JSObject _) implements JSObject {
  external set src(String v);
  external _Style get style;
  external void setAttribute(String name, String value);
  external void addEventListener(String type, JSFunction listener);
}

extension type _Style(JSObject _) implements JSObject {
  external set cssText(String v);
}

extension type _Video(JSObject _) implements _Element {
  external JSPromise<JSAny?> play();
  external void pause();
  external bool get paused;
  external double get currentTime;
  external set currentTime(double t);
  external double get volume;
  external set volume(double v);
  external bool get muted;
  external set muted(bool m);
  external int get videoWidth;
  external int get videoHeight;
  external String canPlayType(String type);
  external _Ranges get seekable;
  external void removeAttribute(String name);
  external void load();
}

extension type _Ranges(JSObject _) implements JSObject {
  external int get length;
  external double start(int i);
  external double end(int i);
}

@JS('Hls')
extension type _Hls._(JSObject _) implements JSObject {
  external factory _Hls(JSObject config);
  external static bool isSupported();
  external void loadSource(String url);
  external void attachMedia(_Video media);
  external void on(String event, JSFunction handler);
  external void destroy();
  external JSObject? get playingDate;
  external void stopLoad();
}

/// hls.js, loaded once from the setup server (web/vendor/hls).
Future<void>? _hlsScript;

Future<void> _loadHls() => _hlsScript ??= () {
      if (_hlsGlobal != null) return Future<void>.value();
      final done = Completer<void>();
      final script = _create('script')..src = '/vendor/hls/hls.light.min.js';
      script.addEventListener('load', (() => done.complete()).toJS);
      script.addEventListener('error', (() {
        _hlsScript = null;
        if (!done.isCompleted) done.completeError(StateError('hls.js did not load'));
      }).toJS);
      _appendToHead(script);
      return done.future;
    }();

int _views = 0;

VideoElement createVideo() => _WebVideo();

class _WebVideo extends VideoElement {
  _WebVideo() {
    _viewType = 'ntv-video-${_views++}';
    _video = _Video(_create('video'))
      // The page draws every control: clicks and taps go to Flutter.
      ..style.cssText = 'width:100%;height:100%;background:#000;object-fit:contain;pointer-events:none;display:block'
      ..setAttribute('playsinline', '')
      ..setAttribute('webkit-playsinline', '')
      ..setAttribute('disablepictureinpicture', '');
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) => _video);
    _video
      // A play() cut short by the source loading: again once it can play.
      ..addEventListener('canplay', (() {
        if (_wantPlay && _video.paused && !_disposed) unawaited(play());
      }).toJS)
      ..addEventListener('playing', (() => _emit(const VideoPlaying())).toJS)
      ..addEventListener('waiting', (() => _emit(const VideoWaiting())).toJS)
      ..addEventListener('error', (() {
        if (_hls == null) _emit(const VideoFailed('media error'));
      }).toJS);
    _keydown = ((JSObject e) {
      if ((e['key'] as JSString?)?.toDart == 'Escape') _escapes.add(null);
    }).toJS;
    _addDocumentListener('keydown', _keydown);
    JSFunction finger(bool down) => ((JSObject e) {
          if ((e['pointerType'] as JSString?)?.toDart != 'touch') return;
          final x = (e['clientX'] as JSNumber?)?.toDartDouble, y = (e['clientY'] as JSNumber?)?.toDartDouble;
          if (x != null && y != null) _touches.add((at: Offset(x, y), down: down));
        }).toJS;
    // Captured at the document: before the page (Flutter) handles them.
    _pointerdown = finger(true);
    _pointerup = finger(false);
    _addDocumentListenerCapture('pointerdown', _pointerdown, true.toJS);
    _addDocumentListenerCapture('pointerup', _pointerup, true.toJS);
    _pagehide = (() {
      if (_leaveUrl case final url?) _sendBeacon(url);
    }).toJS;
    _addWindowListener('pagehide', _pagehide);
  }

  late final String _viewType;
  late final _Video _video;
  late final JSFunction _keydown;
  late final JSFunction _pointerdown;
  late final JSFunction _pointerup;
  final _touches = StreamController<({Offset at, bool down})>.broadcast();
  late final JSFunction _pagehide;
  final _events = StreamController<VideoEvent>.broadcast();

  /// The element and hls.js can still fire after [dispose] closed [_events].
  void _emit(VideoEvent e) {
    if (!_events.isClosed) _events.add(e);
  }
  final _escapes = StreamController<void>.broadcast();
  _Hls? _hls;
  bool _native = false;

  /// Asked to play (not paused by the viewer).
  bool _wantPlay = false;
  String? _leaveUrl;
  bool _disposed = false;

  @override
  Widget view() => HtmlElementView(viewType: _viewType);

  @override
  Stream<VideoEvent> get events => _events.stream;

  @override
  Stream<void> get escapes => _escapes.stream;

  @override
  Stream<({Offset at, bool down})> get touches => _touches.stream;

  @override
  Future<bool> load(String url) async {
    if (_disposed) return false;
    _hls?.destroy();
    _hls = null;
    // Safari (and every iPhone and iPad browser) plays HLS itself;
    // everything else through hls.js. Other browsers that claim HLS of their
    // own (Chrome's) can't read these MPEG-TS segments.
    final canNative = _video.canPlayType('application/vnd.apple.mpegurl').isNotEmpty;
    var native = canNative && (_vendor ?? '').startsWith('Apple');
    if (!native) {
      var hlsJs = false;
      try {
        await _loadHls();
        hlsJs = _Hls.isSupported();
      } on Object {
        hlsJs = false;
      }
      if (_disposed) return false;
      if (!hlsJs) {
        if (!canNative) return false;
        native = true;
      }
    }
    _native = native;
    if (_native) {
      _video
        ..removeAttribute('poster')
        ..src = url;
      return true;
    }
    final hls = _hls = _Hls(JSObject()
      ..['lowLatencyMode'] = false.toJS
      ..['liveSyncDurationCount'] = 3.toJS
      ..['backBufferLength'] = 90.toJS
      ..['enableWorker'] = true.toJS);
    hls.on('hlsError', ((JSString _, JSObject data) {
      final details = (data['details'] as JSString?)?.toDart ?? '';
      final fatal = (data['fatal'] as JSBoolean?)?.toDart ?? false;
      if (details.startsWith('fragLoad')) _emit(const VideoSegmentError());
      if (fatal) _emit(VideoFailed(details));
    }).toJS);
    hls
      ..loadSource(url)
      ..attachMedia(_video);
    return true;
  }

  @override
  Future<bool> play() async {
    _wantPlay = true;
    try {
      await _video.play().toDart;
      return true;
    } on Object {
      // Autoplay with sound held back: muted, it plays.
      _video.muted = true;
      try {
        await _video.play().toDart;
      } on Object {
        // Nothing to play yet; it starts when the user presses play.
      }
      return false;
    }
  }

  @override
  void pause() {
    _wantPlay = false;
    _video.pause();
  }

  @override
  bool get paused => _video.paused;

  @override
  void suspend() {
    if (_hls case final hls?) {
      hls.stopLoad();
      return;
    }
    // Safari keeps asking for the playlist while it has a source: the
    // picture becomes the poster, and the source goes.
    final w = _video.videoWidth, h = _video.videoHeight;
    if (w > 0) {
      final canvas = _create('canvas');
      canvas
        ..['width'] = w.toJS
        ..['height'] = h.toJS;
      final g = canvas.callMethod<JSObject>('getContext'.toJS, '2d'.toJS);
      try {
        g.callMethodVarArgs<JSAny?>('drawImage'.toJS, [_video, 0.toJS, 0.toJS, w.toJS, h.toJS]);
        _video.setAttribute('poster', canvas.callMethod<JSString>('toDataURL'.toJS, 'image/jpeg'.toJS).toDart);
      } on Object {
        // No picture to hold: black.
      }
    }
    _video
      ..removeAttribute('src')
      ..load();
  }

  @override
  double get currentTime => _video.currentTime;

  @override
  set currentTime(double t) => _video.currentTime = t;

  @override
  ({double start, double end})? get seekable {
    final r = _video.seekable;
    if (r.length == 0) return null;
    return (start: r.start(0), end: r.end(r.length - 1));
  }

  @override
  DateTime? dateAt(double time) {
    final JSObject? date;
    double base;
    if (_native) {
      if (!_video.has('getStartDate')) return null;
      date = _video.callMethod<JSObject?>('getStartDate'.toJS);
      base = 0;
    } else {
      date = _hls?.playingDate;
      base = _video.currentTime;
    }
    if (date == null) return null;
    final ms = date.callMethod<JSNumber>('getTime'.toJS).toDartDouble;
    if (ms.isNaN) return null;
    return DateTime.fromMillisecondsSinceEpoch((ms + (time - base) * 1000).round(), isUtc: true);
  }

  @override
  double get volume => _video.volume;

  @override
  set volume(double v) => _video.volume = v.clamp(0, 1);

  @override
  bool get muted => _video.muted;

  @override
  set muted(bool m) => _video.muted = m;

  @override
  Size? get videoSize => _video.videoWidth > 0 ? Size(_video.videoWidth.toDouble(), _video.videoHeight.toDouble()) : null;

  @override
  bool get fullScreen =>
      _document['fullscreenElement'] != null || _document['webkitFullscreenElement'] != null;

  @override
  Future<void> toggleFullScreen() async {
    final root = _document['documentElement']! as JSObject;
    try {
      if (fullScreen) {
        if (_document.has('exitFullscreen')) {
          await (_document.callMethod<JSPromise<JSAny?>>('exitFullscreen'.toJS)).toDart;
        } else if (_document.has('webkitExitFullscreen')) {
          _document.callMethod<JSAny?>('webkitExitFullscreen'.toJS);
        }
      } else if (root.has('requestFullscreen')) {
        await (root.callMethod<JSPromise<JSAny?>>('requestFullscreen'.toJS)).toDart;
      } else if (root.has('webkitRequestFullscreen')) {
        root.callMethod<JSAny?>('webkitRequestFullscreen'.toJS);
      } else if (_video.has('webkitEnterFullscreen')) {
        // iPhone: only the video itself goes full screen, in Safari's player.
        _video.callMethod<JSAny?>('webkitEnterFullscreen'.toJS);
      }
    } on Object {
      // Refused (no user gesture): nothing changes.
    }
  }

  @override
  void leaveOnClose(String? url) => _leaveUrl = url;

  @override
  void dispose() {
    _disposed = true;
    _removeDocumentListener('keydown', _keydown);
    _removeDocumentListenerCapture('pointerdown', _pointerdown, true.toJS);
    _removeDocumentListenerCapture('pointerup', _pointerup, true.toJS);
    unawaited(_touches.close());
    _removeWindowListener('pagehide', _pagehide);
    _hls?.destroy();
    _hls = null;
    _video
      ..pause()
      ..removeAttribute('src')
      ..load();
    unawaited(_events.close());
    unawaited(_escapes.close());
  }
}
