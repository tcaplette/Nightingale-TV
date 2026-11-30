import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/platform/memory_pressure.dart';
import 'package:nightingale_tv/platform/platform_info.dart';
import 'package:nightingale_tv/reporting/error_reports.dart';
import 'package:nightingale_tv/reporting/memory_watch.dart';
import 'package:nightingale_tv/reporting/session_record.dart';
import 'package:nightingale_tv/server/smb/smb_probe.dart';

/// The memory-pressure hold on background SMB work (smb-probe-cache-memory D5).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var now = DateTime(2026, 11, 27, 17, 30);
  late MemoryPressure pressure;
  late List<String> crumbs;

  MemorySample sample({bool low = false}) =>
      MemorySample(at: now, available: (low ? 120 : 260) << 20, total: 1000 << 20, threshold: 144 << 20, lowMemory: low, rss: 300 << 20);

  setUp(() {
    now = DateTime(2026, 11, 27, 17, 30);
    crumbs = [];
    pressure = MemoryPressure(clock: () => now, onCrumb: (m, _) => crumbs.add(m));
  });

  group('trim levels', () {
    for (final level in ['RUNNING_LOW', 'RUNNING_CRITICAL', 'MODERATE', 'COMPLETE']) {
      test('$level holds', () {
        pressure.trim(level);
        expect(pressure.short.value, isTrue);
        expect(crumbs, [MemoryPressure.pausedCrumb]);
      });
    }
    for (final level in ['RUNNING_MODERATE', 'UI_HIDDEN', 'BACKGROUND', 'LEVEL_99']) {
      test("$level doesn't hold", () {
        pressure.trim(level);
        expect(pressure.short.value, isFalse);
        expect(crumbs, isEmpty);
      });
    }
  });

  group('release', () {
    test('a not-low sample within 60 s keeps the hold; one after 60 s ends it', () {
      pressure.trim('RUNNING_CRITICAL');
      now = now.add(const Duration(seconds: 30));
      pressure.sample(sample());
      expect(pressure.short.value, isTrue);
      now = now.add(const Duration(seconds: 30));
      pressure.sample(sample());
      expect(pressure.short.value, isFalse);
      expect(crumbs, [MemoryPressure.pausedCrumb, MemoryPressure.resumedCrumb]);
    });

    test('a low sample after 60 s keeps the hold', () {
      pressure.trim('RUNNING_LOW');
      now = now.add(const Duration(seconds: 90));
      pressure.sample(sample(low: true));
      expect(pressure.short.value, isTrue);
      now = now.add(const Duration(seconds: 30));
      pressure.sample(sample());
      expect(pressure.short.value, isFalse);
    });

    test('a second trim starts the 60 s again, with one paused crumb', () {
      pressure.trim('RUNNING_LOW');
      now = now.add(const Duration(seconds: 50));
      pressure.trim('RUNNING_CRITICAL');
      now = now.add(const Duration(seconds: 20));
      pressure.sample(sample());
      expect(pressure.short.value, isTrue, reason: '70 s after the first trim, 20 s after the second');
      now = now.add(const Duration(seconds: 40));
      pressure.sample(sample());
      expect(pressure.short.value, isFalse);
      expect(crumbs, [MemoryPressure.pausedCrumb, MemoryPressure.resumedCrumb]);
    });

    test('samples without a hold do nothing', () {
      pressure.sample(sample(low: true));
      pressure.sample(sample());
      expect(pressure.short.value, isFalse);
      expect(crumbs, isEmpty);
    });

    test('MemoryWatch hands every sample to it', () async {
      var recorded = 0;
      final watch = MemoryWatch(onSample: (_) => recorded++, onCrumb: (_, _) {}, pressure: pressure, sample: () async => sample());
      pressure.trim('RUNNING_CRITICAL');
      now = now.add(const Duration(seconds: 61));
      await watch.sampleNow();
      expect(recorded, 1);
      expect(pressure.short.value, isFalse);
    });
  });

  test('SmbProber starts no reads while held and resumes on release', () async {
    final started = <String>[];
    final prober = SmbProber(
      probe: (id) async {
        started.add(id);
        return const SmbProbe(size: 1, modified: 1);
      },
      onProbed: (_, _) {},
      onBatch: ({required last}) async {},
      hold: pressure.short,
    );
    pressure.trim('RUNNING_CRITICAL');
    prober.add(['a', 'b', 'c']);
    await pumpEventQueue();
    expect(started, isEmpty);
    expect(prober.left.value, 3, reason: 'the count on Servers stays put');
    now = now.add(const Duration(seconds: 61));
    pressure.sample(sample());
    await prober.idle();
    expect(started, ['a', 'b', 'c']);
    expect(prober.left.value, 0);
    prober.close();
  });

  group('error reporting', () {
    setUp(() async => ErrorReports.debugReset());
    tearDown(() async => ErrorReports.debugReset());

    test('trim crumbs still reach the trail, and the hold says when it starts', () {
      final record = ErrorReports.debugSession = SessionRecord.start(version: 'v', platform: 'android', recording: true);
      ErrorReports.watchApp(launchedAt: DateTime.now());
      final hold = ValueNotifier(false);
      MemoryPressure.instance.short.addListener(() => hold.value = MemoryPressure.instance.short.value);
      PlatformInfo.trimMemory('RUNNING_MODERATE');
      PlatformInfo.trimMemory('RUNNING_CRITICAL');
      final messages = [for (final t in record.trail) if (t.category == 'memory') t.message];
      expect(messages, ['Memory trim: RUNNING_MODERATE', 'Memory trim: RUNNING_CRITICAL', MemoryPressure.pausedCrumb]);
      expect(hold.value, isTrue);
    });

    test('debugReset stops listening', () async {
      final record = ErrorReports.debugSession = SessionRecord.start(version: 'v', platform: 'android', recording: true);
      ErrorReports.watchApp(launchedAt: DateTime.now());
      await ErrorReports.debugReset();
      PlatformInfo.trimMemory('RUNNING_CRITICAL');
      expect([for (final t in record.trail) if (t.category == 'memory') t.message], isEmpty);
      expect(MemoryPressure.instance.short.value, isFalse);
    });
  });

  test('the app holds SMB work while memory is short, tuning or asleep, and stops listening on close', () async {
    final dir = await Directory.systemTemp.createTemp('memory_pressure');
    addTearDown(() => dir.delete(recursive: true));
    final app = AppState(await AppStorage.at(dir), runAnalysis: false, memoryPressure: pressure);
    expect(app.smbHold.value, isFalse);
    pressure.trim('RUNNING_CRITICAL');
    expect(app.smbHold.value, isTrue);
    app.playbackBusy.value = true;
    now = now.add(const Duration(seconds: 61));
    pressure.sample(sample());
    expect(app.smbHold.value, isTrue, reason: 'still tuning');
    app.playbackBusy.value = false;
    expect(app.smbHold.value, isFalse);
    app.asleep = true;
    expect(app.smbHold.value, isTrue);
    app.asleep = false;
    await app.close();
    pressure.trim('RUNNING_CRITICAL');
    expect(app.smbHold.value, isFalse, reason: 'a closed app no longer listens');
  });
}
