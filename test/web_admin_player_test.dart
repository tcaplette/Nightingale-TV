import 'dart:async';
import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/playback/caption_size.dart';
import 'package:nightingale_tv/playback/caption_style.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nightingale_tv/web_admin/api_client.dart';
import 'package:nightingale_tv/web_admin/app.dart';
import 'package:nightingale_tv/web_admin/pages/player_page.dart';
import 'package:nightingale_tv/web_admin/pages/watch_page.dart';
import 'package:nightingale_tv/web_admin/video_element.dart';
import 'package:nightingale_tv/web_admin/youtube_frame.dart';

/// The web player (docker-web-player 2.2–2.7) against a fake API and a fake
/// `<video>`: keyboard, mouse and touch.
/// The test's clock, which pumps move on.
late DateTime Function() _now;

void main() {
  late _Api api;
  late _Video video;

  setUp(() {
    // Server seeks go at once here; the test of quick presses sets the real wait.
    PlayerPage.seekSettle = const Duration(milliseconds: 100);
    api = _Api();
    video = _Video();
    VideoElement.override = () => video = _Video();
    YouTubeFrame.override = () => _Frame();
  });
  tearDown(() {
    PlayerPage.now = DateTime.now;
    VideoElement.override = null;
    YouTubeFrame.override = null;
  });

  /// Pumps [n] quarter seconds (the player's own clock ticks run forever, so
  /// it never settles).
  Future<void> wait(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> start(WidgetTester tester, String path, {Size size = const Size(1280, 900)}) async {
    _now = () => tester.binding.clock.now();
    PlayerPage.now = _now;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(WebAdminApp(api: ApiClient(api.client, base: Uri.parse('http://nas.local:8484/'))));
    await tester.pumpAndSettle();
    AdminScope.of(tester.element(find.byType(Navigator).first)).router.go(path);
    await wait(tester);
  }

  /// Opens channel 2 from the Watch list, playing at live.
  Future<void> openAlpha(WidgetTester tester, {Size size = const Size(1280, 900), PointerDeviceKind kind = PointerDeviceKind.mouse}) async {
    await start(tester, '/profiles/p1/watch', size: size);
    expect(find.text('2  Alpha TV'), findsOneWidget);
    await tester.tap(find.text('2  Alpha TV'), kind: kind);
    await wait(tester, 2);
    video.emit(const VideoPlaying());
    // The lag behind the schedule at live is measured after 3 s.
    await wait(tester, 14);
  }

  String seekBody() => jsonEncode(api.lastBody['POST profiles/p1/watch/s1/seek']);
  double? behindSent() => ((api.lastBody['POST profiles/p1/watch/s1/seek'] as Map?)?['behind'] as num?)?.toDouble();

  group('on demand (on-demand-browse 4.2)', () {
    testWidgets('keyboard: the show page\'s main button resumes; ← is a plain seek; Home restarts far away; Esc goes back',
        (tester) async {
      await start(tester, '/profiles/p1/ondemand/show?key=cheers%7C1982');
      expect(find.text('Resume S3 E6'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget, reason: 'S3E5 watched');
      expect(find.byType(LinearProgressIndicator), findsOneWidget, reason: 'S3E6 part-watched');
      // The main button has the focus: Enter plays.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await wait(tester, 4);
      expect(find.byType(PlayerPage), findsOneWidget);
      expect(api.lastBody['POST profiles/p1/ondemand/item/e6/session'], {'at': 860});
      video.emit(const VideoPlaying());
      await wait(tester, 4);
      expect(find.text('On Demand'), findsOneWidget);
      expect(find.text('LIVE'), findsNothing, reason: 'no live point on demand');
      expect(find.byKey(const ValueKey('player-left')), findsOneWidget);
      // ← is inside what the playlist holds: no request.
      final seeks = api.calls.where((c) => c.endsWith('/seek')).length;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await wait(tester, 1);
      expect(api.calls.where((c) => c.endsWith('/seek')).length, seeks);
      // Home: back to the start, 14 minutes away: the stream starts again there.
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await wait(tester, 2);
      final at = DateTime.parse((api.lastBody['POST profiles/p1/watch/s1/seek'] as Map)['at'] as String);
      expect(at, api.onDemandStart!.toUtc());
      expect(video.loads.last, '/api/v1/profiles/p1/watch/s1/s1/index.m3u8');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(PlayerPage), findsNothing);
      expect(find.text('Resume S3 E6'), findsOneWidget, reason: 'back on the show page');
      expect(api.calls, contains('DELETE profiles/p1/watch/s1'));
    });

    testWidgets('Forward 30 four times in quick succession asks for one stream, two minutes on', (tester) async {
      await start(tester, '/profiles/p1/ondemand/show?key=cheers%7C1982');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await wait(tester, 4);
      video.emit(const VideoPlaying());
      await wait(tester, 4);
      PlayerPage.seekSettle = const Duration(seconds: 1);
      final seeks = api.calls.where((c) => c.endsWith('/seek')).length;
      final from = video.dateAt(video.currentTime)!;
      for (var i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
        // About as fast as clicks on Forward 30.
        await tester.pump(const Duration(milliseconds: 600));
      }
      await wait(tester, 6);
      expect(api.calls.where((c) => c.endsWith('/seek')).length, seeks + 1, reason: 'one new stream, not four');
      final at = DateTime.parse((api.lastBody['POST profiles/p1/watch/s1/seek'] as Map)['at'] as String);
      expect(at.difference(from).inSeconds, closeTo(120, 2));
    });

    testWidgets('slow presses while the new stream starts: one more request, to the last target, once it plays', (tester) async {
      await start(tester, '/profiles/p1/ondemand/show?key=cheers%7C1982');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await wait(tester, 4);
      video.emit(const VideoPlaying());
      await wait(tester, 4);
      final seeks = api.calls.where((c) => c.endsWith('/seek')).length;
      final from = video.dateAt(video.currentTime)!;
      // Home: far away, a new stream, slow to start; then three Forward 30
      // two seconds apart while it starts.
      video.stalls = true;
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await wait(tester, 2);
      expect(api.calls.where((c) => c.endsWith('/seek')).length, seeks + 1);
      final restartAt = DateTime.parse((api.lastBody['POST profiles/p1/watch/s1/seek'] as Map)['at'] as String);
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
        await wait(tester, 8);
      }
      expect(api.calls.where((c) => c.endsWith('/seek')).length, seeks + 1, reason: 'waiting for the stream asked for');
      video.stalls = false;
      video.emit(const VideoPlaying());
      await wait(tester, 2);
      expect(api.calls.where((c) => c.endsWith('/seek')).length, seeks + 2, reason: 'then the last target, once');
      final at = DateTime.parse((api.lastBody['POST profiles/p1/watch/s1/seek'] as Map)['at'] as String);
      expect(at.difference(restartAt).inSeconds, closeTo(90, 2));
      expect(from.isAfter(restartAt), isTrue);
    });

    testWidgets('presses either way while the new stream starts all count', (tester) async {
      await start(tester, '/profiles/p1/ondemand/show?key=cheers%7C1982');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await wait(tester, 4);
      video.emit(const VideoPlaying());
      await wait(tester, 4);
      final seeks = api.calls.where((c) => c.endsWith('/seek')).length;
      video.stalls = true;
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await wait(tester, 2);
      final restartAt = DateTime.parse((api.lastBody['POST profiles/p1/watch/s1/seek'] as Map)['at'] as String);
      // → twice and J while it starts: where Home went, plus 50 s.
      for (final k in [LogicalKeyboardKey.keyL, LogicalKeyboardKey.keyL, LogicalKeyboardKey.keyJ]) {
        await tester.sendKeyEvent(k);
        await wait(tester, 2);
      }
      video.stalls = false;
      video.emit(const VideoPlaying());
      await wait(tester, 2);
      expect(api.calls.where((c) => c.endsWith('/seek')).length, seeks + 2);
      final at = DateTime.parse((api.lastBody['POST profiles/p1/watch/s1/seek'] as Map)['at'] as String);
      expect(at.difference(restartAt).inSeconds, closeTo(50, 2));
    });

    testWidgets('the last 10 seconds say what\'s next', (tester) async {
      await start(tester, '/profiles/p1/ondemand/show?key=cheers%7C1982');
      api.onDemandStart = null;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await wait(tester, 4);
      video.emit(const VideoPlaying());
      await wait(tester, 4);
      // Jump near the end: 21:52 into the 22-minute episode.
      final itemStart = api.onDemandStart!;
      video.currentTime = video.currentTime + itemStart.add(const Duration(minutes: 21, seconds: 52)).difference(video.dateAt(video.currentTime)!).inMilliseconds / 1000;
      await wait(tester, 2);
      expect(find.text('Next: S3 E7 Diane'), findsOneWidget);
    });

    testWidgets('mouse: search, a show, an episode with a resume point offers Resume or Play from the start', (tester) async {
      await start(tester, '/profiles/p1/ondemand');
      expect(find.text('Continue watching'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('od-search')), 'chee');
      await tester.pump(const Duration(milliseconds: 400));
      await wait(tester, 2);
      expect(find.byKey(const ValueKey('od-heat')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('od-cheers|1982')), kind: PointerDeviceKind.mouse);
      await wait(tester, 4);
      await tester.tap(find.byKey(const ValueKey('od-ep-e6')), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(find.text('Play from the start'), findsOneWidget);
      await tester.tap(find.text('Play from the start'), kind: PointerDeviceKind.mouse);
      await wait(tester, 4);
      expect(api.lastBody['POST profiles/p1/ondemand/item/e6/session'], {'at': 0});
    });

    testWidgets('mouse: Play on Live TV says where it went, and that the queue is shared', (tester) async {
      await start(tester, '/profiles/p1/ondemand/item/heat');
      await tester.tap(find.byKey(const ValueKey('od-live-tv')), kind: PointerDeviceKind.mouse);
      await wait(tester, 2);
      expect(api.lastBody['PUT profiles/p1/ondemand/queue'], {'item': 'heat'});
      expect(find.text('Queued on the On Demand channel, 999.'), findsOneWidget);
      expect(find.text("Everyone watching this profile's On Demand channel sees the same queue."), findsOneWidget);
    });

    testWidgets('touch on a phone: Continue watching resumes where it was left', (tester) async {
      await start(tester, '/profiles/p1/ondemand', size: const Size(400, 860));
      await tester.tap(find.byKey(const ValueKey('od-e6')), kind: PointerDeviceKind.touch);
      await wait(tester, 4);
      expect(find.byType(PlayerPage), findsOneWidget);
      expect(api.lastBody['POST profiles/p1/ondemand/item/e6/session'], {'at': 860});
    });
  });

  group('the list (2.6)', () {
    testWidgets('every channel with its tabs; YouTube opens YouTube\'s player, others the web player', (tester) async {
      await start(tester, '/profiles/p1/watch');
      expect(find.text('2  Alpha TV'), findsOneWidget);
      expect(find.text('3  Beta'), findsOneWidget);
      expect(find.text('501  Apples'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('watch-tab-movies')));
      await tester.pumpAndSettle();
      expect(find.text('2  Alpha TV'), findsNothing);
      expect(find.text('3  Beta'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('watch-tab-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('501  Apples'));
      await wait(tester);
      expect(find.byType(WatchPlayerPage), findsOneWidget);
      expect(find.byType(PlayerPage), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await wait(tester);
      await tester.tap(find.text('2  Alpha TV'));
      await wait(tester);
      expect(find.byType(PlayerPage), findsOneWidget);
      expect(video.loads, ['/api/v1/profiles/p1/watch/s1/s0/index.m3u8']);
      expect(video.leaveUrl, 'http://nas.local:8484/api/v1/profiles/p1/watch/s1/leave');
      expect(find.byKey(const ValueKey('player-channel')), findsOneWidget);
      expect(find.text('Pilot · S1 E1'), findsOneWidget, reason: 'the bar above the picture says what\'s on');
    });
  });

  group('keyboard (2.7)', () {
    testWidgets('pause, skip, restart, live, channels, strip, captions, mute, full screen and leave', (tester) async {
      await openAlpha(tester);
      expect(find.text('LIVE'), findsOneWidget);
      // Space pauses and plays; K too.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await wait(tester, 1);
      expect(video.paused, isTrue);
      expect(find.byTooltip('Play'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await wait(tester, 1);
      expect(video.paused, isFalse);
      // ← goes 10 s back: a stream of its own.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await wait(tester, 2);
      expect(behindSent(), closeTo(18, 1.5), reason: seekBody());
      expect(video.loads.last, '/api/v1/profiles/p1/watch/s1/s1/index.m3u8');
      video.emit(const VideoPlaying());
      await wait(tester, 16);
      expect(find.text('-0:13'), findsOneWidget, reason: '10 s back, and the 3 s its stream took to start');
      // J again, inside its own playlist: a plain seek, nothing asked.
      final asked = api.calls.where((c) => c.endsWith('/seek')).length;
      final t = video.currentTime;
      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await wait(tester, 1);
      expect(api.calls.where((c) => c.endsWith('/seek')).length, asked);
      expect(video.currentTime, closeTo(t - 10 + 0.25, 0.01), reason: 'it played on for the quarter second pumped');
      // Home restarts the program (20 minutes in).
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await wait(tester, 2);
      // Back to the program's first picture, as one of the `now` answers said
      // (the newest may still be on its way).
      final sent = behindSent()!;
      expect(api.restarts.any((r) => (_now().difference(r).inMilliseconds / 1000 - sent).abs() < 1), isTrue,
          reason: '$sent s behind; restarts ${api.restarts}');
      // End goes live.
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await wait(tester, 2);
      expect(api.lastBody['POST profiles/p1/watch/s1/seek'], {'live': true});
      // C: captions, the profile's English first; the French PGS track can't.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await wait(tester, 1);
      expect(find.byKey(const ValueKey('player-captions-menu')), findsOneWidget);
      expect(find.text('Not available in the browser'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await wait(tester, 4);
      expect(api.calls, contains('GET profiles/p1/watch/s1/captions/e1/2.vtt'));
      expect(find.text('Hello there.'), findsOneWidget);
      // M mutes, F goes full screen.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await wait(tester, 1);
      expect(video.muted, isTrue);
      expect(video.fullScreen, isTrue);
      // G: the strip; → and Enter open the next channel.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
      await wait(tester, 1);
      expect(find.byKey(const ValueKey('player-strip')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await wait(tester, 4);
      expect(api.calls, contains('DELETE profiles/p1/watch/s1'));
      expect(api.calls, contains('POST profiles/p1/watch/c2/session'));
      expect(find.text('3  Beta'), findsOneWidget);
      // PageDown goes back down; PageUp up again.
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await wait(tester, 4);
      expect(find.text('2  Alpha TV'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await wait(tester, 4);
      expect(find.text('3  Beta'), findsOneWidget);
      // Esc leaves for the list, and the stream with it.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(PlayerPage), findsNothing);
      expect(find.text('3  Beta'), findsOneWidget);
      expect(api.calls.lastWhere((c) => c.contains('/watch/s1')), 'DELETE profiles/p1/watch/s1', reason: 'the stream is left');
    });

    testWidgets('a long pause: loading stops, and play opens the paused point', (tester) async {
      await openAlpha(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(seconds: 51));
      expect(video.suspended, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await wait(tester, 2);
      // Paused at the live point, ~51 s ago: that much behind, and the lag.
      expect(behindSent(), closeTo(51 + 8, 2.5), reason: seekBody());
    });

    testWidgets('the old stream failing while a seek is on its way doesn\'t count', (tester) async {
      await openAlpha(tester);
      final gate = api.seekGate = Completer<void>();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      // The server has stopped the stream being left: its segments 404.
      for (var i = 0; i < 4; i++) {
        video.emit(const VideoSegmentError());
      }
      video.emit(const VideoFailed('networkError'));
      gate.complete();
      await wait(tester, 4);
      expect(api.calls.where((c) => c == 'POST profiles/p1/watch/c1/session'), hasLength(1), reason: 'not reopened');
      expect(find.byKey(const ValueKey('player-error')), findsNothing);
      expect(video.loads.last, '/api/v1/profiles/p1/watch/s1/s1/index.m3u8');
      // Failures of the stream now playing count again.
      for (var i = 0; i < 3; i++) {
        video.emit(const VideoSegmentError());
      }
      await wait(tester, 2);
      expect(api.calls.where((c) => c == 'POST profiles/p1/watch/c1/session'), hasLength(2), reason: 'reopened once');
    });

    testWidgets('back 10 s with every stream in use stays live and says so', (tester) async {
      api.seekFull = true;
      await openAlpha(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await wait(tester, 2);
      expect(find.text('All streams are in use. Watching live.'), findsOneWidget);
      expect(video.loads, hasLength(1), reason: 'still the shared stream');
    });
  });

  group('mouse (2.7)', () {
    testWidgets('a click on the picture plays or pauses; the bar\'s buttons work', (tester) async {
      await openAlpha(tester);
      final picture = find.byWidgetPredicate((w) => w is GestureDetector && w.supportedDevices != null);
      await tester.tap(picture, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 400));
      expect(video.paused, isTrue);
      await tester.tap(picture, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 400));
      expect(video.paused, isFalse);
      await tester.tap(find.byTooltip('Back 10'), kind: PointerDeviceKind.mouse);
      await wait(tester, 2);
      expect(behindSent(), closeTo(18, 1.5));
      await tester.tap(find.byKey(const ValueKey('player-live')), kind: PointerDeviceKind.mouse);
      await wait(tester, 2);
      expect(api.lastBody['POST profiles/p1/watch/s1/seek'], {'live': true});
      await tester.tap(find.byKey(const ValueKey('player-captions')), kind: PointerDeviceKind.mouse);
      await wait(tester, 1);
      await tester.tap(find.text('English'), kind: PointerDeviceKind.mouse);
      await wait(tester, 4);
      expect(find.text('Hello there.'), findsOneWidget);
      // Hidden after 4 s, back on hover.
      await tester.pump(const Duration(seconds: 5));
      final bar = find.ancestor(of: find.byKey(const ValueKey('player-play')), matching: find.byType(AnimatedOpacity));
      expect(tester.widget<AnimatedOpacity>(bar).opacity, 0);
      // A second mouse, so the taps' one stays where it is.
      final mouse = TestPointer(7, PointerDeviceKind.mouse, 7, kPrimaryButton);
      await tester.sendEventToBinding(mouse.addPointer(location: const Offset(600, 400)));
      await tester.sendEventToBinding(mouse.hover(const Offset(620, 420)));
      await tester.pump();
      expect(tester.widget<AnimatedOpacity>(bar).opacity, 1);
      await tester.sendEventToBinding(mouse.removePointer());
      // The strip button and a channel in it.
      await tester.tap(find.byTooltip('Channels'), kind: PointerDeviceKind.mouse);
      await wait(tester, 1);
      await tester.tap(find.byKey(const ValueKey('strip-c2')), kind: PointerDeviceKind.mouse);
      await wait(tester, 4);
      expect(find.text('3  Beta'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(find.byType(PlayerPage), findsNothing);
    });

    testWidgets('captions in the profile\'s style and size: Yellow on blue, Large', (tester) async {
      api.captionStyle = CaptionStyle.lookJson(const CaptionStyle(CaptionPreset.yellowOnBlue));
      api.captionSize = 'large';
      await openAlpha(tester);
      await tester.tap(find.byKey(const ValueKey('player-captions')), kind: PointerDeviceKind.mouse);
      await wait(tester, 1);
      await tester.tap(find.text('English'), kind: PointerDeviceKind.mouse);
      await wait(tester, 4);
      final caption = tester.widget<CaptionText>(find.byKey(const ValueKey('player-caption')));
      expect(caption.lines, ['Hello there.']);
      expect(caption.look.textColor, CaptionColor.yellow);
      expect(caption.look.background, const Color(0xff0000ff));
      expect(caption.size, CaptionSize.large);
      final text = tester.widget<Text>(find.text('Hello there.'));
      expect(text.style!.color, const Color(0xffffff00));
      expect(text.style!.background!.color, const Color(0xff0000ff));
    });

    testWidgets('a profile following the system style gets Default in the browser', (tester) async {
      api.captionStyle = CaptionStyle.lookJson(null);
      await openAlpha(tester);
      await tester.tap(find.byKey(const ValueKey('player-captions')), kind: PointerDeviceKind.mouse);
      await wait(tester, 1);
      await tester.tap(find.text('English'), kind: PointerDeviceKind.mouse);
      await wait(tester, 4);
      final text = tester.widget<Text>(find.text('Hello there.'));
      expect(text.style!.color, const Color(0xffffffff));
      expect(text.style!.background!.color.toARGB32(), 0xaa000000);
    });

    testWidgets('a YouTube channel from the strip opens YouTube\'s player', (tester) async {
      await openAlpha(tester);
      await tester.tap(find.byTooltip('Channels'), kind: PointerDeviceKind.mouse);
      await wait(tester, 1);
      await tester.tap(find.byKey(const ValueKey('strip-yt1')), kind: PointerDeviceKind.mouse);
      await wait(tester, 4);
      expect(find.byType(WatchPlayerPage), findsOneWidget);
      expect(api.calls, contains('DELETE profiles/p1/watch/s1'));
    });
  });

  group('touch (2.7)', () {
    testWidgets('a tap shows and hides the controls; a double tap on a side skips', (tester) async {
      await openAlpha(tester, size: const Size(390, 800), kind: PointerDeviceKind.touch);
      expect(tester.takeException(), isNull, reason: 'nothing overflows on a phone');
      final bar = find.ancestor(of: find.byKey(const ValueKey('player-play')), matching: find.byType(AnimatedOpacity));
      // Finger taps come from the page (the video element's listener).
      final picture = find.byWidgetPredicate((w) => w is GestureDetector && w.supportedDevices != null);
      final box = tester.getRect(picture);
      Future<void> tapAt(Offset at) async {
        video.touch(at);
        await tester.pump();
      }

      // Hidden 4 s after the last input; a tap shows them, another hides.
      await tester.pump(const Duration(seconds: 5));
      expect(tester.widget<AnimatedOpacity>(bar).opacity, 0);
      await tapAt(box.center);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<AnimatedOpacity>(bar).opacity, 1);
      // A tap on the bar is the bar's: the controls stay.
      await tapAt(tester.getCenter(find.byKey(const ValueKey('player-play'))));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<AnimatedOpacity>(bar).opacity, 1);
      await tapAt(box.center);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<AnimatedOpacity>(bar).opacity, 0);
      expect(video.paused, isFalse, reason: 'a tap never pauses');
      // Double tap on the left third: back 10 s.
      final left = Offset(box.left + box.width / 6, box.center.dy);
      await tapAt(left);
      await tester.pump(const Duration(milliseconds: 50));
      await tapAt(left);
      await wait(tester, 2);
      expect(behindSent(), closeTo(18, 1.5));
      // A tap in the captions list is the list's: the track goes on.
      await tester.tap(find.byKey(const ValueKey('player-captions')));
      await tester.pump(const Duration(milliseconds: 400));
      final english = tester.getCenter(find.text('English'));
      video.touch(english);
      await tester.tapAt(english);
      await wait(tester, 4);
      expect(find.text('Hello there.'), findsOneWidget);
      // On its own stream, a double tap on the right third goes 30 s on.
      final t = video.currentTime;
      final right = Offset(box.right - box.width / 6, box.center.dy);
      await tapAt(right);
      await tester.pump(const Duration(milliseconds: 50));
      await tapAt(right);
      await wait(tester, 2);
      // 18 s behind, 30 on is live.
      expect(api.lastBody['POST profiles/p1/watch/s1/seek'], {'live': true});
      expect(video.currentTime, lessThanOrEqualTo(t + 31));
    });
  });

  group('errors (2.2)', () {
    testWidgets('every stream in use: says so, with Try again and Back', (tester) async {
      api.full = true;
      await start(tester, '/profiles/p1/watch/c1');
      expect(find.text('All streams are in use'), findsOneWidget);
      api.full = false;
      await tester.tap(find.text('Try again'));
      await wait(tester, 2);
      expect(find.byKey(const ValueKey('player-error')), findsNothing);
      expect(video.loads, hasLength(1));
    });

    testWidgets('segments failing: reopened once, then "This channel isn\'t playing right now"', (tester) async {
      await openAlpha(tester);
      for (var i = 0; i < 3; i++) {
        video.emit(const VideoSegmentError());
      }
      await wait(tester, 2);
      expect(api.calls.where((c) => c == 'POST profiles/p1/watch/c1/session'), hasLength(2));
      expect(find.byKey(const ValueKey('player-error')), findsNothing);
      video.emit(const VideoFailed('networkError'));
      await wait(tester, 2);
      expect(find.text("This channel isn't playing right now"), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);
    });

    testWidgets('a stream that never starts: loaded again, reopened, then "This channel isn\'t playing right now"', (tester) async {
      VideoElement.override = () => video = _Video()..stalls = true;
      await start(tester, '/profiles/p1/watch');
      await tester.tap(find.text('2  Alpha TV'));
      await wait(tester, 2);
      expect(video.loads, hasLength(1));
      await tester.pump(PlayerPageState.startLimit);
      await wait(tester, 2);
      expect(video.loads, hasLength(2), reason: 'the same stream loaded again');
      expect(video.loads.last, video.loads.first);
      await tester.pump(PlayerPageState.startLimit);
      await wait(tester, 2);
      expect(api.calls.where((c) => c == 'POST profiles/p1/watch/c1/session'), hasLength(2), reason: 'the channel opened again');
      expect(find.byKey(const ValueKey('player-error')), findsNothing);
      await tester.pump(PlayerPageState.startLimit);
      await wait(tester, 2);
      await tester.pump(PlayerPageState.startLimit);
      await wait(tester, 2);
      expect(find.text("This channel isn't playing right now"), findsOneWidget);
    });

    testWidgets('a stream that starts late, within the limit, is left alone', (tester) async {
      VideoElement.override = () => video = _Video()..stalls = true;
      await start(tester, '/profiles/p1/watch');
      await tester.tap(find.text('2  Alpha TV'));
      await wait(tester, 2);
      await tester.pump(const Duration(seconds: 10));
      video.emit(const VideoPlaying());
      await tester.pump(const Duration(seconds: 40));
      await wait(tester, 2);
      expect(video.loads, hasLength(1));
      expect(api.calls.where((c) => c == 'POST profiles/p1/watch/c1/session'), hasLength(1));
    });
  });

  test('WebVTT: cues with hours or without, tags left out', () {
    final cues = PlayerPageState.parseVtt('WEBVTT\n\n1\n00:01.000 --> 00:02.500\n<i>Hi</i> &amp; bye\n\n'
        '01:00:00.000 --> 01:00:01.000 align:start\nLate\n');
    expect([for (final c in cues) (c.start, c.end, c.text)], [
      (const Duration(seconds: 1), const Duration(milliseconds: 2500), 'Hi & bye'),
      (const Duration(hours: 1), const Duration(hours: 1, seconds: 1), 'Late'),
    ]);
  });
}

/// The `<video>`: its timeline is the schedule 8 s behind the clock at load,
/// with 60 s either side seekable.
class _Video extends VideoElement {
  final loads = <String>[];
  bool _paused = true;

  /// Loads but never starts playing, as a stalled media stack does.
  bool stalls = false;

  /// The timeline: [_at] seconds when the clock said [_since]; it runs while
  /// playing.
  double _at = 100;
  DateTime? _since;
  double get _time => _paused || _since == null ? _at : _at + _now().difference(_since!).inMilliseconds / 1000;
  set _time(double t) {
    _at = t;
    _since = _now();
  }

  DateTime? _base;
  int suspended = 0;
  bool _muted = false;
  double _volume = 1;
  bool _full = false;
  String? leaveUrl;
  bool disposed = false;
  final _events = StreamController<VideoEvent>.broadcast(sync: true);
  final _esc = StreamController<void>.broadcast(sync: true);
  final _touches = StreamController<({Offset at, bool down})>.broadcast(sync: true);

  void emit(VideoEvent e) => _events.add(e);

  /// A finger tap on the page: down, then up.
  void touch(Offset at) {
    _touches
      ..add((at: at, down: true))
      ..add((at: at, down: false));
  }

  @override
  Widget view() => const ColoredBox(color: Colors.black, child: SizedBox.expand());
  @override
  Future<bool> load(String url) async {
    loads.add(url);
    // The shared stream shows the schedule 8 s late; one of its own starts
    // where it was asked, less the server's 3 s start-up (which passes as
    // it plays).
    final behind = _Api.lastBehind ?? 8;
    _base = _now().toUtc().subtract(Duration(milliseconds: (behind * 1000).round())).subtract(Duration(milliseconds: (_time * 1000).round()));
    return true;
  }

  @override
  Future<bool> play() async {
    if (_paused) _since = _now();
    _paused = false;
    if (!stalls) scheduleMicrotask(() => _events.add(const VideoPlaying()));
    return true;
  }

  @override
  void pause() {
    _at = _time;
    _paused = true;
  }
  @override
  bool get paused => _paused;
  @override
  void suspend() => suspended++;
  @override
  double get currentTime => _time;
  @override
  set currentTime(double t) => _time = t;
  @override
  ({double start, double end})? get seekable => (start: _time - 60, end: _time + 6.5);
  @override
  DateTime? dateAt(double time) => _base?.add(Duration(milliseconds: (time * 1000).round()));
  @override
  double get volume => _volume;
  @override
  set volume(double v) => _volume = v;
  @override
  bool get muted => _muted;
  @override
  set muted(bool m) => _muted = m;
  @override
  Size? get videoSize => const Size(1280, 720);
  @override
  bool get fullScreen => _full;
  @override
  Future<void> toggleFullScreen() async => _full = !_full;
  @override
  Stream<VideoEvent> get events => _events.stream;
  @override
  Stream<void> get escapes => _esc.stream;
  @override
  Stream<({Offset at, bool down})> get touches => _touches.stream;
  @override
  void leaveOnClose(String? url) => leaveUrl = url ?? leaveUrl;
  @override
  void dispose() => disposed = true;
}

class _Frame extends YouTubeFrame {
  @override
  Widget view() => const ColoredBox(color: Colors.black, child: SizedBox.expand());
  @override
  Future<void> load(String videoId, Duration start) async {}
  @override
  void pause() {}
  @override
  void dispose() {}
  @override
  Stream<YouTubeFrameEvent> get events => const Stream.empty();
  @override
  Stream<bool> get hiddenChanges => const Stream.empty();
  @override
  Stream<void> get escapes => const Stream.empty();
  @override
  bool get hidden => false;
}

class _Api {
  /// The profile's caption size and resolved style, as the "now" answer
  /// gives them.
  String captionSize = 'medium';
  Map<String, Object?>? captionStyle;
  bool full = false;
  bool seekFull = false;

  /// Holds seek answers back until completed.
  Completer<void>? seekGate;

  /// The program's first picture, as each `now` said.
  final restarts = <DateTime>[];
  final calls = <String>[];
  final lastBody = <String, Object?>{};
  int _stream = 0;

  /// What the last seek put the stream behind by (seconds), for the video.
  static double? lastBehind;

  /// On demand: where the session started (seconds into the item), and the
  /// item's start in schedule time.
  double? onDemandAt;
  DateTime? onDemandStart;

  _Api() {
    lastBehind = null;
  }

  late final client = MockClient((request) async {
    final path = request.url.path.replaceFirst('/api/v1/', '');
    final key = '${request.method} $path';
    calls.add(key);
    final body = request.body.isEmpty ? null : jsonDecode(request.body);
    lastBody[key] = body;
    http.Response json(Object? data, {int status = 200}) =>
        http.Response(jsonEncode(data), status, headers: {'content-type': 'application/json', 'etag': '"p1"'});
    final now = _now().toUtc();
    String iso(DateTime t) => t.toIso8601String();
    Map<String, Object?> state(double behind, int stream) => {
          'playlist': '/api/v1/profiles/p1/watch/s1/s$stream/index.m3u8',
          'behind': behind,
          'earliest': iso(now.subtract(const Duration(minutes: 30))),
          'now': iso(now),
          'timeshift': true,
        };
    switch (key) {
      case 'GET auth':
        return json({'password': true, 'signedIn': true});
      case 'GET me':
        return json({'id': 'u1', 'name': 'sam', 'role': 'admin', 'profiles': ['p1'], 'needsPassword': false, 'grownUp': true});
      case 'GET profiles':
        return json([
          {'id': 'p1', 'name': 'Home', 'kind': 'adult', 'color': 1, 'hasPin': false, 'exported': true, 'signedIn': true, 'hasChannels': true},
        ]);
      case 'GET profiles/p1/watch/channels':
        return json({
          'channels': [
            {'id': 'c1', 'number': 2, 'name': 'Alpha TV', 'kind': 'stream', 'icon': {'kind': 'badge', 'value': 'A'}, 'now': {'title': 'Pilot'}},
            {'id': 'c2', 'number': 3, 'name': 'Beta', 'kind': 'stream', 'icon': {'kind': 'badge', 'value': 'B'}, 'now': {'title': 'Movie'}},
            {'id': 'yt1', 'number': 501, 'name': 'Apples', 'kind': 'youtube', 'icon': {'kind': 'badge', 'value': 'AP'}},
          ],
          'tabs': [
            {'id': 'all', 'name': 'All', 'channels': ['c1', 'c2', 'yt1']},
            {'id': 'movies', 'name': 'Movies', 'channels': ['c2']},
          ],
          'notes': [],
        });
      case 'POST profiles/p1/watch/c1/session' || 'POST profiles/p1/watch/c2/session':
        if (full) return json({'error': 'All streams are in use', 'reason': 'streams'}, status: 503);
        lastBehind = null;
        _stream = 0;
        return json({'session': 's1', ...state(0, 0)});
      case 'POST profiles/p1/watch/s1/seek':
        if (seekGate case final gate?) await gate.future;
        final b = body as Map;
        if (b['at'] case final String at) {
          // On demand: the target plays now.
          lastBehind = now.difference(DateTime.parse(at)).inMilliseconds / 1000;
          return json({...state(0, ++_stream), 'onDemand': true});
        }
        if (b['live'] == true) {
          lastBehind = null;
          return json(state(0, ++_stream));
        }
        if (seekFull) return json({...state(0, _stream), 'full': true});
        final behind = (b['behind'] as num).toDouble() + 3;
        lastBehind = behind;
        return json(state(behind, ++_stream));
      case 'GET profiles/p1/watch/s1/now' when onDemandAt != null:
        // The item started (in schedule time) where the session asked.
        final start = onDemandStart ??= now.subtract(Duration(milliseconds: (onDemandAt! * 1000).round()));
        return json({
          ...state(0, _stream),
          'onDemand': true,
          'program': {'title': 'Cheers', 'detail': 'Bar Wars', 'start': iso(start), 'end': iso(start.add(const Duration(minutes: 22))),
            'restart': iso(start)},
          'piece': {'start': iso(start), 'end': iso(start.add(const Duration(minutes: 22)))},
          'item': {'id': 'e6', 'title': 'Bar Wars', 'season': 3, 'episode': 6},
          'next': {'id': 'e7', 'title': 'Diane', 'season': 3, 'episode': 7},
          'tracks': [],
        });
      case 'GET profiles/p1/watch/s1/now':
        restarts.add(now.subtract(const Duration(minutes: 20)));
        return json({
          ...state(lastBehind ?? 0, _stream),
          'program': {'title': 'Pilot', 'detail': 'S1 E1', 'start': iso(now.subtract(const Duration(minutes: 20))),
            'end': iso(now.add(const Duration(minutes: 10))), 'restart': iso(now.subtract(const Duration(minutes: 20)))},
          'piece': {'start': iso(now.subtract(const Duration(minutes: 20))), 'end': iso(now.add(const Duration(minutes: 10))),
            'item': 'e1', 'itemFrom': 0},
          'tracks': [
            {'id': '2', 'language': 'eng', 'label': 'English', 'text': true},
            {'id': '3', 'language': 'fre', 'label': 'French', 'text': false},
          ],
          'captionLanguage': 'eng',
          'captionSize': captionSize,
          'captionStyle': ?captionStyle,
        });
      // On demand (on-demand-browse 4.2): Cheers S3E6 resumes at 14:20.
      case 'GET profiles/p1/ondemand':
        final q = request.url.queryParameters['q'] ?? '';
        return json({
          'continue': [
            {'id': 'e6', 'kind': 'episode', 'title': 'Bar Wars', 'show': 'Cheers', 'season': 3, 'episode': 6, 'runtime': 1320,
              'position': 860, 'art': 'cheers'},
          ],
          'shows': [if ('cheers'.contains(q.toLowerCase())) {'id': 'cheers|1982', 'kind': 'show', 'name': 'Cheers', 'year': 1982, 'genres': [], 'art': 'cheers'}],
          'movies': [if (q.isEmpty) {'id': 'heat', 'kind': 'movie', 'name': 'Heat', 'year': 1995, 'genres': [], 'art': 'heat'}],
          'genres': [], 'decades': [],
        });
      case 'GET profiles/p1/ondemand/show':
        return json({
          'id': 'cheers|1982', 'name': 'Cheers', 'year': 1982, 'genres': ['Comedy'], 'art': 'cheers', 'exported': true, 'channelNumber': 999,
          'episodes': [
            {'id': 'e5', 'kind': 'episode', 'title': 'Old Flame', 'season': 3, 'episode': 5, 'runtime': 1320, 'watched': true},
            {'id': 'e6', 'kind': 'episode', 'title': 'Bar Wars', 'season': 3, 'episode': 6, 'runtime': 1320, 'position': 860},
            {'id': 'e7', 'kind': 'episode', 'title': 'Diane', 'season': 3, 'episode': 7, 'runtime': 1320},
          ],
          'main': {'id': 'e6', 'position': 860},
        });
      case 'GET profiles/p1/ondemand/item/heat':
        return json({'id': 'heat', 'kind': 'movie', 'title': 'Heat', 'year': 1995, 'genres': [], 'runtime': 9000, 'exported': true,
          'channelNumber': 999});
      case 'PUT profiles/p1/ondemand/queue':
        return json({'message': 'Queued on the On Demand channel, 999.'});
      case 'POST profiles/p1/ondemand/item/e6/session' || 'POST profiles/p1/ondemand/item/e5/session' || 'POST profiles/p1/ondemand/item/heat/session':
        lastBehind = 0;
        _stream = 0;
        onDemandAt = ((body as Map)['at'] as num).toDouble();
        return json({'session': 's1', ...state(0, 0), 'onDemand': true});
      case 'GET profiles/p1/watch/s1/captions/e1/2.vtt':
        return http.Response('WEBVTT\n\n00:00:00.000 --> 05:00:00.000\nHello there.\n', 200, headers: {'content-type': 'text/vtt'});
      case 'DELETE profiles/p1/watch/s1' || 'POST profiles/p1/watch/s1/leave':
        return json({'left': true});
      case 'GET profiles/p1/youtube/yt1/now':
        return json({'channel': {'id': 'yt1', 'number': 501, 'name': 'Apples'}, 'videoId': 'a1', 'title': 'Apple pie',
          'offsetSeconds': 1, 'endsAt': iso(now.add(const Duration(minutes: 5))), 'next': null});
    }
    if (request.method == 'GET' && path.endsWith('/logo')) return http.Response('', 404);
    return json({'error': 'not found: $key'}, status: 404);
  });
}
