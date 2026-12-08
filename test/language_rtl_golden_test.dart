// Arabic golden screens (arabic-language D10): the main TV screens laid out
// right to left, drawn with the bundled fonts, so a mirroring regression shows
// up as a changed image. The English guide is kept beside them: it must not
// change when right-to-left work lands. Update with
//   flutter test --update-goldens test/language_rtl_golden_test.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/channels/break_notices.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/channel_generator.dart';
import 'package:nightingale_tv/channels/schedule.dart';
import 'package:nightingale_tv/commercials/analysis/break_points.dart';
import 'package:nightingale_tv/commercials/break_plan.dart';
import 'package:nightingale_tv/commercials/break_sources.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/guide_view.dart';
import 'package:nightingale_tv/ui/menu_entries.dart';
import 'package:nightingale_tv/ui/menu_screen.dart';
import 'package:nightingale_tv/ui/playback_screen.dart';
import 'package:nightingale_tv/ui/profiles_screen.dart';
import 'package:nightingale_tv/ui/tv_screen.dart';
import 'package:nightingale_tv/ui/widgets/tv_canvas.dart';

import 'fixtures.dart';
import 'language_arb_support.dart';
import 'portrait_harness.dart';

/// 8:10 PM on a Wednesday: the guide's window and every clock on screen.
final _now = DateTime(2026, 11, 18, 20, 10);

class _Points implements BreakPointSource {
  const _Points();

  @override
  ProgramBreakInfo pointsFor(MediaEntry program, DateTime asOf) =>
      ProgramBreakInfo(source: PointSource.chapters, candidates: const [Duration(minutes: 7, seconds: 10)]);
}

void main() {
  setUpAll(loadAppFonts);
  // Generated channels start at midnight on the test's day, not the day the
  // test runs, so what's on air at [_now] is always the same.
  setUp(() => ChannelGenerator.clock = () => _now);
  tearDown(() => ChannelGenerator.clock = DateTime.now);

  late PortraitHarness h;

  void speak(WidgetTester tester, String language) {
    tester.platformDispatcher.localesTestValue = [localeOf(language)];
    activeLanguage = language;
    addTearDown(() {
      tester.platformDispatcher.clearLocalesTestValue();
      activeLanguage = 'en';
    });
  }

  Future<void> open(WidgetTester tester, String language, Widget screen) async {
    speak(tester, language);
    runAs(TargetPlatform.linux);
    setWindow(tester, const Size(1920, 1080));
    h = await PortraitHarness.start(tester, clock: () => _now);
    // The library's "updated" time, which the menu shows, on the same clock.
    final l = h.app.library;
    h.app.library = LibraryIndex(
        series: l.series,
        episodes: l.episodes,
        movies: l.movies,
        commercials: l.commercials,
        songs: l.songs,
        musicVideos: l.musicVideos,
        rootsByItem: l.rootsByItem,
        roots: l.roots,
        missingRoots: l.missingRoots,
        fetchedAt: _now);
    await h.show(tester, screen);
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final language in ['ar', 'en']) {
    testWidgets('the guide in $language', (tester) async {
      await open(tester, language, GuideView(onWatch: (_) {}, onClose: () {}, onMenu: () {}, clock: () => _now));
      await expectLater(find.byType(GuideView), matchesGoldenFile('goldens/guide_$language.png'));
      await h.end(tester);
    });
  }

  for (final language in ['ar', 'en']) {
    testWidgets('the menu in ${language == 'ar' ? 'Arabic' : 'English'}', (tester) async {
      await open(tester, language, const MenuScreen());
      await expectLater(find.byType(MenuScreen), matchesGoldenFile('goldens/menu_$language.png'));
      await h.end(tester);
    });
  }

  testWidgets('the Channels page in English', (tester) async {
    await open(tester, 'en', MenuCategoryPage(id: MenuCategoryId.channels, lock: MenuLock(kid: false)));
    await expectLater(find.byType(MenuCategoryPage), matchesGoldenFile('goldens/menu_channels_en.png'));
    await h.end(tester);
  });

  testWidgets('settings (Playback) in Arabic', (tester) async {
    await open(tester, 'ar', const PlaybackScreen());
    await expectLater(find.byType(PlaybackScreen), matchesGoldenFile('goldens/settings_ar.png'));
    await h.end(tester);
  });

  testWidgets('the profile picker in Arabic', (tester) async {
    await open(tester, 'ar', const ProfilePickerScreen());
    await expectLater(find.byType(ProfilePickerScreen), matchesGoldenFile('goldens/profile_picker_ar.png'));
    await h.end(tester);
  });

  testWidgets('the transport bar in Arabic stays left to right', (tester) async {
    speak(tester, 'ar');
    runAs(TargetPlatform.linux);
    setWindow(tester, const Size(1920, 1080));
    h = await PortraitHarness.start(tester, clock: () => _now);
    await tester.runAsync(() => h.app.setLastChannel(h.app.channels.firstWhere((c) => !c.isMusic)));
    await h.show(tester, const TvScreen());
    for (var i = 0; i < 20 && h.tuner.status != TunerStatus.playing; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 6));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(TvScreen), matchesGoldenFile('goldens/transport_ar.png'));
    await h.end(tester);
  });

  testWidgets('a break notice in Arabic', (tester) async {
    speak(tester, 'ar');
    final library = fakeLibrary(shows: {'Archer': 10});
    MediaEntry clip(String id) =>
        MediaEntry(id: id, kind: MediaKind.commercial, title: id, runtime: const Duration(seconds: 30), poolIds: const ['ads']);
    final ads = [for (var i = 0; i < 12; i++) clip('ad$i')];
    final anchor = DateTime(2026, 10, 10, 18);
    final schedule = ChannelSchedule.build(
        Channel(
          id: 'ch',
          number: 2,
          name: 'Test',
          icon: const ChannelIcon.builtin('tv'),
          source: const ChannelSource(),
          order: PlaybackOrder.cyclic,
          playlist: [for (var i = 1; i <= 10; i++) 'Archer-e$i'],
          anchor: anchor,
        ),
        library,
        const [],
        BreakContext(plan: BreakPlan.automatic, clips: FixedClips(ads, byPool: {'ads': ads}), points: const _Points()))!;
    var at = anchor.add(const Duration(seconds: 1));
    while (breakNoticeAt(schedule, at)?.kind != BreakNoticeKind.breakStarts) {
      at = at.add(const Duration(seconds: 1));
    }
    final shownAt = at.add(const Duration(seconds: 3));
    final testStart = tester.binding.clock.now();
    setWindow(tester, TvCanvas.size);
    await tester.pumpWidget(MaterialApp(
      locale: localeOf('ar'),
      supportedLocales: [for (final l in supportedLanguages) localeOf(l)],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: GuideTheme.cableGuide.toThemeData(),
      home: TvCanvas(
        child: ColoredBox(
          color: Colors.black,
          child: Stack(fit: StackFit.expand, children: [
            PositionedDirectional(
              start: 90,
              bottom: 70,
              child: BreakNoticeCard(
                schedule: schedule,
                hidden: false,
                clock: () => shownAt.add(tester.binding.clock.now().difference(testStart)),
              ),
            ),
          ]),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(BreakNoticeCard), matchesGoldenFile('goldens/break_notice_ar.png'));
    await tester.pumpWidget(const SizedBox());
  });
}
