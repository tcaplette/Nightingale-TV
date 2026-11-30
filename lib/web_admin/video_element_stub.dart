import 'dart:async';

import 'package:flutter/widgets.dart';

import 'video_element.dart';

/// Off the web there's no `<video>`: a black box that plays nothing.
VideoElement createVideo() => _NoVideo();

class _NoVideo extends VideoElement {
  @override
  Widget view() => const ColoredBox(color: Color(0xFF000000));
  @override
  Future<bool> load(String url) async => false;
  @override
  Future<bool> play() async => true;
  @override
  void pause() {}
  @override
  bool get paused => true;
  @override
  void suspend() {}
  @override
  double get currentTime => 0;
  @override
  set currentTime(double t) {}
  @override
  ({double start, double end})? get seekable => null;
  @override
  DateTime? dateAt(double time) => null;
  @override
  double get volume => 1;
  @override
  set volume(double v) {}
  @override
  bool get muted => false;
  @override
  set muted(bool m) {}
  @override
  Size? get videoSize => null;
  @override
  bool get fullScreen => false;
  @override
  Future<void> toggleFullScreen() async {}
  @override
  Stream<VideoEvent> get events => const Stream.empty();
  @override
  Stream<void> get escapes => const Stream.empty();
  @override
  Stream<({Offset at, bool down})> get touches => const Stream.empty();
  @override
  void leaveOnClose(String? url) {}
  @override
  void dispose() {}
}
