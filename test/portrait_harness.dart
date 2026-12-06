import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_scope.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/l10n/language_controller.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/platform/orientation.dart';
import 'package:nightingale_tv/platform/platform_info.dart';
import 'package:nightingale_tv/playback/sleep_timer.dart';
import 'package:nightingale_tv/playback/still_watching.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/profiles/profile.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/sleep_overlay.dart';
import 'package:nightingale_tv/ui/widgets/tv_canvas.dart';

import 'backup_fixtures.dart';
import 'fake_playback.dart';
import 'fixtures.dart';

/// Phone portrait sizes (dp) the portrait layout is checked at.
const narrowPhone = Size(360, 740);
const pixel8 = Size(412, 915);
const tabletUpright = Size(800, 1280);

/// Runs as [platform] (an Android phone, unless [television]) until the
/// test ends.
void runAs(TargetPlatform platform, {bool television = false}) {
  PlatformInfo.debugOverride = platform;
  PlatformInfo.debugTelevision = television;
  addTearDown(() {
    PlatformInfo.debugReset();
    FullScreen.instance.debugReset();
  });
}

/// Makes the test window [size] dp (one pixel per dp).
void setWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// A signed-in household of one ("Mom"), its tuner on a fake player, shown
/// the way main() shows it: scopes above the app, the canvas in its builder.
class PortraitHarness {
  PortraitHarness._(this.household, this.tuner, this._dir, this.sleep, this.screenOn, {this.stillAfter});

  final Household household;
  final Tuner tuner;
  final Directory _dir;

  /// The sleep timer, when asked for, on the tuner's clock.
  final SleepTimer? sleep;

  /// "Are you still watching?", when a time is given; [stillAfter] is its
  /// time, which a test may change (null is Off).
  StillWatching? still;
  Duration? stillAfter;

  /// What the sleep timer asked of Android's screen-on flag.
  final List<bool> screenOn;

  AppState get app => household.app!;

  /// [clock] is the tuner's (the real time by default). [sleep]: with a
  /// sleep timer, on the same clock. [stillWatching]: with the
  /// still-watching prompt after that long (needs [sleep]).
  static Future<PortraitHarness> start(WidgetTester tester,
      {LibraryIndex? library, DateTime Function()? clock, bool sleep = false, Duration? stillWatching}) async {
    late Directory dir;
    late Household h;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('nightingale_tv_portrait');
      await writeHousehold(dir, [Profile(id: 'mom0000000000001', name: 'Mom')],
          library ?? portraitLibrary());
      // Automatic follows the test device's languages (a test sets them
      // with localesTestValue), as it follows the device's in the app.
      h = await openHousehold(dir,
          language: LanguageController(
              deviceLanguages: () => [for (final l in tester.platformDispatcher.locales) l.toLanguageTag()]));
      await h.select(h.profiles.first);
      h.app!.client = FakeClient([]);
    });
    final tuner = Tuner(h.app!, player: FakePlayer([]), clock: clock)
      ..prefetch = false
      ..preload = false;
    final screenOn = <bool>[];
    final timer =
        sleep ? SleepTimer(tuner, clock: clock, keepScreenOn: (on) async => screenOn.add(on)) : null;
    final harness = PortraitHarness._(h, tuner, dir, timer, screenOn, stillAfter: stillWatching);
    if (stillWatching != null) {
      harness.still = StillWatching(tuner, timer!, clock: clock, after: () => harness.stillAfter);
    }
    addTearDown(() => harness._dispose(tester));
    return harness;
  }

  /// Shows [home] (null: nothing yet) in the app.
  Future<void> show(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(HouseholdScope(
      household: household,
      child: AppScope(
        app: app,
        tuner: tuner,
        sleep: sleep,
        stillWatching: still,
        // The app's locale and localizations (main.dart), so a screen lays
        // out in its language's direction (arabic-language D2).
        child: MaterialApp(
          locale: household.language.locale,
          supportedLocales: [for (final l in supportedLanguages) localeOf(l)],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: GuideTheme.cableGuide.toThemeData(),
          builder: (context, child) => TvCanvas(child: SleepOverlay(child: child!)),
          home: home,
        ),
      ),
    ));
    await tester.pump();
  }

  /// Stops playback and lets its timers go, at the end of a test's body.
  Future<void> end(WidgetTester tester) async {
    // No sleep timer left counting.
    if (sleep?.armed ?? false) sleep!.choose(SleepChoice.off);
    stillAfter = null;
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(tuner.stop);
    await tester.pump(const Duration(minutes: 10));
  }

  Future<void> _dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    still?.dispose();
    sleep?.dispose();
    tuner.dispose();
    await tester.runAsync(() async {
      final app = household.app;
      household.leave();
      household.backups!.dispose();
      // Writes still under way finish before the folder goes, a library
      // refresh's among them (it saves when its server calls come back).
      await Future<void>.delayed(const Duration(milliseconds: 100));
      for (var i = 0; i < 50 && (app?.refreshing ?? false); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      // Bounded: a save waiting on the test's fake clock never finishes.
      await app?.storage.flush().timeout(const Duration(seconds: 2), onTimeout: () {});
      await _dir.delete(recursive: true);
    });
  }
}

/// Shows with names as long as real libraries have, in several genres, with
/// movies and music: channels in several tabs, a music channel among them.
/// Each holds a day (lineup-rewrite): All Shows (the two long names), 2000s
/// Comedy TV, 2000s Kids TV, Movie Channel and Music Radio.
LibraryIndex portraitLibrary() => fakeLibrary(
      shows: const {
        'The Adventures of Brisco County, Jr.': 40,
        'Star Trek: Deep Space Nine': 40,
        'Alpha': 59,
        'Beta': 59,
        'Gamma': 59,
        'Delta': 59,
      },
      genres: const {
        'The Adventures of Brisco County, Jr.': ['Western'],
        'Star Trek: Deep Space Nine': ['Science Fiction'],
        'Alpha': ['Comedy'],
        'Beta': ['Comedy'],
        'Gamma': ['Kids'],
        'Delta': ['Kids'],
      },
      ratings: const {'Gamma': 'TV-Y', 'Delta': 'TV-Y'},
      movies: 6,
      songs: fakeMusic(200),
    );
