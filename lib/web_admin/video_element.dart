import 'dart:async';

import 'package:flutter/widgets.dart';

import 'video_element_stub.dart' if (dart.library.js_interop) 'video_element_web.dart' as impl;

/// What the video says.
sealed class VideoEvent {
  const VideoEvent();
}

/// The picture moves.
class VideoPlaying extends VideoEvent {
  const VideoPlaying();
}

/// Waiting for data.
class VideoWaiting extends VideoEvent {
  const VideoWaiting();
}

/// A segment failed to load (hls.js retries it).
class VideoSegmentError extends VideoEvent {
  const VideoSegmentError();
}

/// The player gave up on the stream.
class VideoFailed extends VideoEvent {
  const VideoFailed(this.detail);
  final String detail;
}

/// The web player's `<video>` (docker-web-player D4): HLS played natively
/// on Safari and by hls.js (served by the setup server) elsewhere. It takes
/// no pointer input itself, so every click and tap reaches the page's own
/// controls.
abstract class VideoElement {
  /// The picture, for the page to lay out.
  Widget view();

  /// Plays the playlist at [url] (a path on this server), from its live
  /// point. False when the browser can't play HLS at all.
  Future<bool> load(String url);

  /// Starts playing; false when the browser held it back (autoplay with
  /// sound), after which it plays muted.
  Future<bool> play();

  void pause();
  bool get paused;

  /// Stops loading while it stays paused, holding the picture, so the
  /// server's stream can stop; [load] starts again.
  void suspend();

  /// Seconds on the video's timeline.
  double get currentTime;
  set currentTime(double t);

  /// What can be played now, on the timeline (the playlist's window).
  ({double start, double end})? get seekable;

  /// The playlist's program date-time at [time] on the timeline: the
  /// schedule time it shows. Null until it's known.
  DateTime? dateAt(double time);

  double get volume;
  set volume(double v);
  bool get muted;
  set muted(bool m);

  /// The picture's size, once known.
  Size? get videoSize;

  bool get fullScreen;
  Future<void> toggleFullScreen();

  Stream<VideoEvent> get events;

  /// The page is going away (tab closed, reload): [url] gets a POST the
  /// browser sends even as the page closes.
  void leaveOnClose(String? url);

  /// Escape pressed while focus was outside Flutter (after full screen).
  Stream<void> get escapes;

  /// Fingers on the page: each going down (seen before anything else on
  /// the page handles it) and lifting, where (logical pixels). Read from the
  /// page itself: with the page's accessibility tree on, a phone browser
  /// hands touches that aren't on a button to it, not to Flutter's gestures.
  Stream<({Offset at, bool down})> get touches;

  /// Stops and lets go of the player.
  void dispose();

  /// The element for this platform; tests set [override].
  static VideoElement create() => override?.call() ?? impl.createVideo();

  @visibleForTesting
  static VideoElement Function()? override;
}
