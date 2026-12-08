import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/reporting/error_reports.dart';
import 'package:nightingale_tv/platform/platform_info.dart';
import 'package:nightingale_tv/reporting/report_switch.dart';
import 'package:nightingale_tv/reporting/session_record.dart';
import 'package:nightingale_tv/reporting/video_report.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/error_reports_screen.dart';
import 'package:nightingale_tv/ui/widgets/settings_rows.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Keeps what would have gone to GlitchTip.
class _Sent implements Transport {
  final envelopes = <SentryEnvelope>[];

  @override
  Future<SentryId?> send(SentryEnvelope envelope) async {
    envelopes.add(envelope);
    return envelope.header.eventId;
  }
}

void main() {
  late Directory dir;
  late AppStorage storage;
  late _Sent sent;

  void testHooks({bool dsn = true}) {
    ErrorReports.debugDsn = dsn ? 'https://public@reports.invalid/2' : '';
    ErrorReports.debugTransport = sent;
    ErrorReports.debugInstallHandlers = false;
  }

  /// Waits for the saves asked for so far. A save started on the test's
  /// fake clock finishes only while that clock is pumped, so awaiting
  /// [AppStorage.flush] inside runAsync can wait forever when the real
  /// write is slow (a loaded machine).
  Future<void> flushPumping(WidgetTester tester) async {
    var flushed = false;
    storage.flush().whenComplete(() => flushed = true).ignore();
    final until = DateTime.now().add(const Duration(seconds: 30));
    while (!flushed && DateTime.now().isBefore(until)) {
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    }
    expect(flushed, isTrue, reason: 'the saves never finished');
  }

  Future<void> show(WidgetTester tester, {bool dsn = true, bool android = false}) async {
    if (android) {
      PlatformInfo.debugOverride = TargetPlatform.android;
      // The Dart SDK alone: no native plugin in a test.
      PlatformInfo.debugAndroidSdk = 24;
      addTearDown(() {
        PlatformInfo.debugOverride = null;
        PlatformInfo.debugAndroidSdk = null;
        VideoReports.instance.debugReset();
      });
    }
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    sent = _Sent();
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('nightingale_tv_error_reports');
      storage = await AppStorage.at(dir);
      await ErrorReports.debugReset();
      ReportSwitch.instance.reset();
      testHooks(dsn: dsn);
      await ErrorReports.startApp(storage);
    });
    await tester.pumpWidget(MaterialApp(
      theme: GuideTheme.cableGuide.toThemeData(),
      home: const ErrorReportsScreen(),
    ));
    await tester.pumpAndSettle();
    addTearDown(() async {
      for (var i = 0; i < 5; i++) {
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      }
      await flushPumping(tester);
      await tester.runAsync(() async {
        await ErrorReports.debugReset();
        ReportSwitch.instance.reset();
        await dir.delete(recursive: true);
      });
    });
  }

  /// What has focus: a button's label, or "back".
  String? focused() {
    final node = FocusManager.instance.primaryFocus;
    if (node?.debugLabel == 'back button') return 'back';
    return (node?.context?.findAncestorWidgetOfExactType<TvButton>()?.label ?? node?.context?.findAncestorWidgetOfExactType<SettingsRow>()?.label);
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  /// Lets real file and transport work finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('D-pad: switch, test button and back, Select works each', (tester) async {
    await show(tester);
    expect(find.text(tr.errorReportsExplain), findsOneWidget);
    expect(focused(), tr.sendErrorReportsFrom, reason: 'the switch has focus first');
    expect(tester.widget<TvToggle>(find.byType(TvToggle)).on, isTrue, reason: 'on by default');

    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focused(), tr.sendATestReport);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await settle(tester);
    expect(sent.envelopes, hasLength(1));
    final id = ReportSwitch.shortId(sent.envelopes.single.header.eventId.toString());
    expect(find.text(tr.testReportSent(id)), findsOneWidget, reason: 'the ID shows at once');
    expect(ReportSwitch.instance.shortLastId, id);

    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(focused(), tr.sendErrorReportsFrom);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await settle(tester);
    expect(ReportSwitch.instance.on, isFalse);
    expect(ErrorReports.running, isFalse, reason: 'off stops reporting at once');
    expect(tester.widget<TvToggle>(find.byType(TvToggle)).on, isFalse);
    expect(tester.widget<TvButton>(find.widgetWithText(TvButton, tr.sendATestReport)).onPressed, isNull);

    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(focused(), 'back');
  });

  testWidgets('recent reports: newest first, kind, time and short ID; focus moves as before', (tester) async {
    await show(tester, android: true);
    final now = DateTime.now();
    final record = ErrorReports.session!;
    for (final (i, kind) in ['error', 'exit', 'slowStart'].indexed) {
      record.addReport(RecentReport(kind: kind, at: now.subtract(Duration(minutes: 10 - i)), id: '${i}a${i}b${i}c${i}d0000111122223333'));
    }
    await settle(tester);
    expect(find.text(tr.recentReports), findsOneWidget);
    expect(find.text(tr.errorReportsAutomatic), findsOneWidget);
    final lines = [
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data != null && t.data!.contains('  ·  ')) t.data!,
    ];
    expect(lines, hasLength(3));
    expect(lines.first, startsWith(tr.reportKindSlowStart), reason: 'newest first');
    expect(lines.first, endsWith('2a2b2c2d'));
    expect(lines[1], startsWith(tr.reportKindExit));
    expect(lines.last, startsWith(tr.reportKindError));
    // D-pad: the list takes no focus; the controls are as before.
    expect(focused(), tr.sendErrorReportsFrom);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focused(), tr.sendATestReport);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focused(), tr.sendAVideoReport);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focused(), tr.sendAVideoReport, reason: 'nothing below the last button takes focus');
    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(focused(), 'back');
    // A test report joins the list at the top.
    await tester.tap(find.text(tr.sendATestReport), kind: PointerDeviceKind.touch);
    await settle(tester);
    final after = [
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data != null && t.data!.contains('  ·  ')) t.data!,
    ];
    expect(after, hasLength(4));
    expect(after.first, startsWith(tr.reportKindTest));
  });

  testWidgets('pointer and touch: tapping the switch and the button', (tester) async {
    await show(tester);
    await tester.tap(find.text(tr.sendATestReport), kind: PointerDeviceKind.mouse);
    await settle(tester);
    expect(sent.envelopes, hasLength(1));
    await tester.tap(find.text(tr.sendErrorReportsFrom), kind: PointerDeviceKind.touch);
    await settle(tester);
    expect(ReportSwitch.instance.on, isFalse);
    await tester.tap(find.text(tr.sendErrorReportsFrom), kind: PointerDeviceKind.touch);
    await settle(tester);
    expect(ReportSwitch.instance.on, isTrue);
    expect(ErrorReports.running, isTrue);
  });

  testWidgets('the switch is saved for this device and survives a restart', (tester) async {
    await show(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await settle(tester);
    expect(ReportSwitch.instance.on, isFalse);
    await flushPumping(tester);
    await tester.runAsync(() async {
      ReportSwitch.instance.reset();
      await ErrorReports.debugReset();
      testHooks();
      await ErrorReports.startApp(await AppStorage.at(dir));
    });
    expect(ReportSwitch.instance.on, isFalse);
    expect(ErrorReports.running, isFalse, reason: 'off: the SDK is never started');
  });

  testWidgets('a build without a DSN: says so, nothing can be pressed', (tester) async {
    await show(tester, dsn: false);
    expect(ErrorReports.running, isFalse);
    expect(find.text(tr.reportsNotInBuild), findsOneWidget);
    expect(tester.widget<TvToggle>(find.byType(TvToggle)).onPressed, isNull);
    expect(tester.widget<TvToggle>(find.byType(TvToggle)).on, isFalse);
    expect(tester.widget<TvButton>(find.widgetWithText(TvButton, tr.sendATestReport)).onPressed, isNull);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focused(), 'back', reason: 'the back button is all there is to focus');
    await tester.tap(find.text(tr.sendATestReport));
    await settle(tester);
    expect(sent.envelopes, isEmpty);
  });

  group('Android: the video report button', () {
    testWidgets('D-pad: switch, test button, video report button and back; Select arms a report', (tester) async {
      await show(tester, android: true);
      expect(find.text(tr.videoReportsExplain), findsOneWidget);
      expect(find.text(tr.videoReportHelp), findsOneWidget);
      expect(focused(), tr.sendErrorReportsFrom);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(focused(), tr.sendATestReport);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(focused(), tr.sendAVideoReport);
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await settle(tester);
      expect(VideoReports.instance.armed, VideoTrigger.button);
      expect(find.text(tr.videoReportArmed), findsOneWidget, reason: 'says to go back to a channel');
      expect(sent.envelopes, isEmpty, reason: 'nothing is sent from this page');
      await press(tester, LogicalKeyboardKey.arrowUp);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(focused(), tr.sendErrorReportsFrom);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(focused(), 'back');
    });

    testWidgets('a mouse click arms it as Select does', (tester) async {
      await show(tester, android: true);
      await tester.tap(find.text(tr.sendAVideoReport), kind: PointerDeviceKind.mouse);
      await settle(tester);
      expect(VideoReports.instance.armed, VideoTrigger.button);
      expect(find.text(tr.videoReportArmed), findsOneWidget);
    });

    testWidgets('a tap arms it as Select does; the switch off disarms it', (tester) async {
      await show(tester, android: true);
      await tester.tap(find.text(tr.sendAVideoReport), kind: PointerDeviceKind.touch);
      await settle(tester);
      expect(VideoReports.instance.armed, VideoTrigger.button);
      await tester.tap(find.text(tr.sendErrorReportsFrom), kind: PointerDeviceKind.touch);
      await settle(tester);
      expect(VideoReports.instance.armed, isNull);
      expect(tester.widget<TvButton>(find.widgetWithText(TvButton, tr.sendAVideoReport)).onPressed, isNull);
      expect(find.text(tr.videoReportArmed), findsNothing);
    });

    testWidgets('a build without a DSN: the button cannot be pressed', (tester) async {
      await show(tester, dsn: false, android: true);
      expect(find.text(tr.reportsNotInBuild), findsOneWidget);
      expect(tester.widget<TvButton>(find.widgetWithText(TvButton, tr.sendAVideoReport)).onPressed, isNull);
      await tester.tap(find.text(tr.sendAVideoReport));
      await settle(tester);
      expect(VideoReports.instance.armed, isNull);
    });

    testWidgets('Linux shows no video report button', (tester) async {
      await show(tester);
      expect(find.text(tr.sendAVideoReport), findsNothing);
    });
  });
}
