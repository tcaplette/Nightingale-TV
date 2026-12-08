// lineup-rewrite 4.3, 5.1, 5.2: the rebuild notice, and the Channels and
// Music channels settings in the app and the TV menu (design D6, D10).
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/account/sync_schema.dart';
import 'package:nightingale_tv/app_scope.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/backup/backup_archive.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/lineup_settings.dart';
import 'package:nightingale_tv/ui/menu_entries.dart';
import 'package:nightingale_tv/ui/menu_screen.dart';
import 'package:nightingale_tv/ui/widgets/settings_rows.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import 'backup_fixtures.dart';
import 'fake_playback.dart';
import 'fixtures.dart';
import 'lineup_dedup_test.dart' show lineupProblems;
import 'lineup_fixture.dart';

/// Laugh Track, Drama Central, Movie Channel, Music Videos, 80s Music
/// Videos, Music Radio and Rock Radio: under 2,000 titles, so the lineup is
/// placed on the main isolate, as widget tests need.
LibraryIndex musicLibrary() {
  final lib = ScenarioLibrary();
  for (var i = 1; i <= 2; i++) {
    lib.show('Com $i', year: null, genres: const ['Comedy']);
    lib.show('Dra $i', year: null, genres: const ['Drama']);
  }
  lib.movies('plain', 20);
  lib.music('rock', 450, genres: const ['Rock']);
  lib.music('misc', 450);
  lib.music('mv80', 450, year: 1985, videos: true);
  lib.music('mvx', 450, videos: true);
  return lib.build();
}

bool isGeneratedMusic(Channel c) => c.auto && c.isMusic;

void main() {
  group('the settings in the app (5.1)', () {
    late Directory dir;
    late AppState app;
    setUp(() async => dir = await Directory.systemTemp.createTemp('nightingale_tv_lineup_settings'));
    tearDown(() async {
      await app.close();
      await dir.delete(recursive: true);
    });

    Future<Channel> userRadio() => app.createMusicChannel(
        'My Radio', const ChannelSource(genres: ['Rock'], includeEpisodes: false, includeSongs: true));

    test('Music channels off retires the generated music channels and keeps the user\'s radio channel', () async {
      app = await signedInApp(dir, musicLibrary());
      final mine = await userRadio();
      expect(app.allChannels.where(isGeneratedMusic).map((c) => c.id).toSet(),
          {'auto:music-videos', 'auto:music-videos:decade:1980', 'auto:radio', 'auto:radio:genre:Rock'});
      await app.setMusicChannels(false);
      expect(app.allChannels.where(isGeneratedMusic), isEmpty);
      expect(app.channelById(mine.id), isNotNull);
      expect(app.settings.musicChannels, isFalse);
      expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty);
    });

    test('reset with Music channels off makes none; back on, they follow the highest generated channel', () async {
      app = await signedInApp(dir, musicLibrary());
      await app.setMusicChannels(false);
      await app.resetChannels();
      expect(app.allChannels.where(isGeneratedMusic), isEmpty);
      final highest = app.allChannels.where((c) => c.auto && !c.isLive).fold(0, (n, c) => c.number > n ? c.number : n);
      await app.setMusicChannels(true);
      final music = [for (final c in app.allChannels) if (isGeneratedMusic(c)) c.number]..sort();
      expect(music, [for (var i = 1; i <= 4; i++) highest + i]);
      expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty);
    });

    test('the Channels limit going down retires the smallest; going back up brings them back', () async {
      app = await signedInApp(dir, musicLibrary());
      final before = {for (final c in app.allChannels) if (c.auto) c.id};
      expect(app.generatedChannelCount, 7);
      expect(app.lineupCapacity, 7);
      await app.setChannelLimit(5);
      expect(app.generatedChannelCount, 5);
      expect(app.settings.generatedChannelLimit, 5);
      expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty);
      expect(before.containsAll({for (final c in app.allChannels) if (c.auto) c.id}), isTrue);
      await app.setChannelLimit(null);
      expect({for (final c in app.allChannels) if (c.auto) c.id}, before);
      expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty);
    });

    test('the limit stops at what the library fills and at its mix channels', () async {
      app = await signedInApp(dir, musicLibrary());
      expect(app.maxChannelLimit, 7);
      expect(app.minChannelLimit, 4, reason: 'All Shows, Movie Channel, Music Videos and Music Radio');
      await app.setChannelLimit(50);
      expect(app.settings.generatedChannelLimit, 7);
      await app.setChannelLimit(1);
      expect(app.settings.generatedChannelLimit, 4);
      expect(app.generatedChannelCount, 4);
      expect({for (final c in app.allChannels) if (c.auto) c.id},
          {'auto:all-shows', 'auto:movies', 'auto:music-videos', 'auto:radio'});
      expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty);
    });

    test('a change synced from another device applies the same way', () async {
      app = await signedInApp(dir, musicLibrary());
      Future<void> synced(void Function(Map<String, Object?> json) change) async {
        final json = (await app.storage.readJson('settings.json'))! as Map<String, Object?>;
        change(json);
        await app.storage.writeJson('settings.json', json);
        await app.reloadSynced({'settings.json'});
      }

      await synced((j) => j['musicChannels'] = false);
      expect(app.allChannels.where(isGeneratedMusic), isEmpty);
      await synced((j) => j['generatedChannelLimit'] = 2);
      expect(app.generatedChannelCount, 2, reason: 'All Shows and Movie Channel, with music off');
      await synced((j) => j.remove('generatedChannelLimit'));
      expect(app.generatedChannelCount, 3);
      expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty);
    });

    test('the settings are saved and sync; the notice flags stay on the device', () {
      final settings = AppSettings.fresh()
        ..generatedChannelLimit = 25
        ..musicChannels = false
        ..lineupRewriteNotice = true
        ..lineupRewriteBanner = true;
      final json = settings.toJson();
      expect((json['generatedChannelLimit'], json['musicChannels']), (25, false));
      final read = AppSettings.fromJson(json);
      expect((read.generatedChannelLimit, read.musicChannels, read.lineupRewriteNotice, read.lineupRewriteBanner),
          (25, false, true, true));
      final plain = AppSettings.fromJson(AppSettings.fresh().toJson());
      expect((plain.generatedChannelLimit, plain.musicChannels), (null, true));
      expect(SyncSchema.settingsNotSynced, containsAll(['lineupRewriteNotice', 'lineupRewriteBanner']));
      expect(SyncSchema.settingsNotSynced.intersection({'generatedChannelLimit', 'musicChannels'}), isEmpty);
    });
  });

  group('on the TV (4.3, 5.2)', () {
    late Directory dir;
    late Household h;
    late Tuner tuner;
    final mom = momAndKids().first;

    setUp(() => BackupArchive.useIsolate = false);
    tearDown(() => BackupArchive.useIsolate = true);

    Future<void> settle(WidgetTester tester, [int rounds = 15]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    Future<void> setUpHousehold(WidgetTester tester, {String watching = 'Mom'}) async {
      tester.view.physicalSize = const Size(1920, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp('nightingale_tv_lineup_menu');
        await writeHousehold(dir, momAndKids(), musicLibrary());
        h = await openHousehold(dir);
        await h.select(h.profiles.firstWhere((p) => p.name == watching));
      });
      tuner = Tuner(h.app!, player: FakePlayer([]));
      addTearDown(() async {
        tuner.dispose();
        await tester.runAsync(() async {
          h.leave();
          h.backups!.dispose();
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await dir.delete(recursive: true);
        });
      });
    }

    Future<void> show(WidgetTester tester, Widget screen) async {
      // The scopes above the app, as main() has them, so the menu's pages
      // are under them too.
      await tester.pumpWidget(HouseholdScope(
        household: h,
        child: AppScope(
          app: h.app!,
          tuner: tuner,
          child: MaterialApp(theme: GuideTheme.cableGuide.toThemeData(), home: screen),
        ),
      ));
      await settle(tester);
    }

    /// The menu, then its [category] page (menu-reorganization D2, D7).
    Future<void> openCategory(WidgetTester tester, String category) async {
      await show(tester, const MenuScreen());
      await tester.tap(find.widgetWithText(SettingsRow, category));
      await settle(tester);
    }

    /// Number of channels' value.
    String? limit(WidgetTester tester) => tester.widget<SettingsRow>(find.byKey(ChannelLimitButton.buttonKey)).value;

    /// Music channels' switch.
    bool music(WidgetTester tester) => tester.widget<SettingsSwitchRow>(find.byKey(MusicChannelsButton.buttonKey)).on;

    String? focused() =>
        (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TvButton>()?.label ?? FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<SettingsRow>()?.label);

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await settle(tester, 3);
    }

    /// A screen with a button that shows the notice, as the TV screen does.
    Widget noticeHost() => Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TvButton(label: 'TV', autofocus: true, onPressed: () => LineupRewriteNotice.maybeShow(context)),
            ),
          ),
        );

    for (final how in ['D-pad', 'pointer', 'touch']) {
      testWidgets('the rebuild notice shows once, with the channel count; $how dismisses it', (tester) async {
        await setUpHousehold(tester);
        h.app!.settings.lineupRewriteNotice = true;
        await show(tester, noticeHost());
        await press(tester, LogicalKeyboardKey.enter);
        expect(find.text('Your channels were rebuilt'), findsOneWidget);
        expect(find.textContaining('Your library makes 7 channels now'), findsOneWidget);
        expect(find.textContaining('undo point in Backups'), findsOneWidget);
        switch (how) {
          case 'D-pad':
            expect(focused(), 'OK');
            await press(tester, LogicalKeyboardKey.enter);
          case 'pointer':
            await tester.tap(find.byKey(LineupRewriteNotice.okKey), kind: PointerDeviceKind.mouse);
          default:
            await tester.tap(find.byKey(LineupRewriteNotice.okKey));
        }
        await settle(tester);
        expect(find.text('Your channels were rebuilt'), findsNothing);
        expect(h.app!.settings.lineupRewriteNotice, isFalse);
        // Not again.
        await tester.tap(find.widgetWithText(TvButton, 'TV'));
        await settle(tester);
        expect(find.text('Your channels were rebuilt'), findsNothing);
      });
    }

    FocusNode buttonNode(WidgetTester tester, Key key) => tester
        .widget<FocusableActionDetector>(find.descendant(of: find.byKey(key), matching: find.byType(FocusableActionDetector)))
        .focusNode!;

    testWidgets('Channels: left and right step the number, applied once the steps stop; past the top is Automatic',
        (tester) async {
      await setUpHousehold(tester);
      await openCategory(tester, 'Channels');
      final app = h.app!;
      expect(limit(tester), 'Automatic (up to 7)');
      expect(tester.widget<SettingsRow>(find.byKey(ChannelLimitButton.buttonKey)).label, 'Number of channels');
      buttonNode(tester, ChannelLimitButton.buttonKey).requestFocus();
      await settle(tester, 3);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(focused(), 'Number of channels');
      expect(limit(tester), '5');
      expect(app.generatedChannelCount, 7, reason: 'not yet');
      await tester.pump(ChannelLimitButton.settle + const Duration(milliseconds: 100));
      await settle(tester);
      expect(app.settings.generatedChannelLimit, 5);
      expect(app.generatedChannelCount, 5);
      expect(focused(), 'Number of channels');
      expect(limit(tester), '5');
      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(limit(tester), 'Automatic (up to 7)');
      await tester.pump(ChannelLimitButton.settle + const Duration(milliseconds: 100));
      await settle(tester);
      expect(app.settings.generatedChannelLimit, isNull);
      expect(app.generatedChannelCount, 7);
    });

    for (final how in ['D-pad', 'pointer', 'touch']) {
      testWidgets('Channels: $how opens the picker, which stops at what the library fills and says why', (tester) async {
        await setUpHousehold(tester);
        await openCategory(tester, 'Channels');
        switch (how) {
          case 'D-pad':
            buttonNode(tester, ChannelLimitButton.buttonKey).requestFocus();
            await settle(tester, 3);
            await press(tester, LogicalKeyboardKey.enter);
          case 'pointer':
            await tester.tap(find.byKey(ChannelLimitButton.buttonKey), kind: PointerDeviceKind.mouse);
          default:
            await tester.tap(find.byKey(ChannelLimitButton.buttonKey));
        }
        await settle(tester);
        expect(find.text('How many channels?'), findsOneWidget);
        expect(find.textContaining('Your library fills up to 7 channels without repeats.'), findsOneWidget);
        expect(find.byKey(const ValueKey('channel-limit-7')), findsOneWidget);
        expect(find.byKey(const ValueKey('channel-limit-8')), findsNothing, reason: 'it stops at what the library fills');
        expect(find.byKey(const ValueKey('channel-limit-4')), findsOneWidget);
        expect(find.byKey(const ValueKey('channel-limit-3')), findsNothing, reason: 'nor below the mix channels');
        expect(focused(), 'Automatic (up to 7)');
        if (how == 'D-pad') {
          await press(tester, LogicalKeyboardKey.arrowDown);
          await press(tester, LogicalKeyboardKey.arrowDown);
          expect(focused(), '6');
          await press(tester, LogicalKeyboardKey.enter);
        } else {
          await tester.tap(find.byKey(const ValueKey('channel-limit-6')),
              kind: how == 'pointer' ? PointerDeviceKind.mouse : PointerDeviceKind.touch);
        }
        await settle(tester);
        expect(find.text('How many channels?'), findsNothing);
        expect(h.app!.settings.generatedChannelLimit, 6);
        expect(h.app!.generatedChannelCount, 6);
        expect(limit(tester), '6');
      });
    }

    for (final how in ['D-pad', 'pointer', 'touch']) {
      testWidgets('Music channels: $how turns them off, retiring the generated music channels', (tester) async {
        await setUpHousehold(tester);
        await openCategory(tester, 'Channels');
        expect(music(tester), isTrue);
        switch (how) {
          case 'D-pad':
            buttonNode(tester, MusicChannelsButton.buttonKey).requestFocus();
            await settle(tester, 3);
            await press(tester, LogicalKeyboardKey.enter);
          case 'pointer':
            await tester.tap(find.byKey(MusicChannelsButton.buttonKey), kind: PointerDeviceKind.mouse);
          default:
            await tester.tap(find.byKey(MusicChannelsButton.buttonKey));
        }
        await settle(tester);
        expect(music(tester), isFalse, reason: 'the switch shows off');
        expect(h.app!.allChannels.where(isGeneratedMusic), isEmpty);
        expect(h.app!.settings.musicChannels, isFalse);
      });
    }

    testWidgets('Clear watch history asks first: Cancel keeps it, Clear clears it (6.3)', (tester) async {
      await setUpHousehold(tester);
      final app = h.app!;
      await tester.runAsync(() => app.recordWatched(app.library.movies.first, DateTime.now()));
      await openCategory(tester, 'Profiles & account');
      // Last on the page, in red.
      expect(tester.widgetList<SettingsRow>(find.byType(SettingsRow)).last.label, 'Clear watch history');
      expect(tester.widget<SettingsRow>(find.byKey(clearWatchHistoryKey)).danger, isTrue);
      await tester.tap(find.byKey(clearWatchHistoryKey));
      await settle(tester);
      expect(find.text('Clear watch history?'), findsOneWidget);
      expect(find.textContaining('What this app remembers Mom watched is removed'), findsOneWidget);
      expect(focused(), 'Cancel', reason: 'OK-mashing is safe');
      await press(tester, LogicalKeyboardKey.enter);
      await settle(tester);
      expect(find.text('Clear watch history?'), findsNothing);
      expect(app.watchHistory.length, 1, reason: 'Cancel keeps it');
      await tester.tap(find.byKey(clearWatchHistoryKey));
      await settle(tester);
      await tester.tap(find.widgetWithText(TvButton, 'Clear'));
      await settle(tester);
      expect(app.watchHistory.length, 0);
      expect(app.settings.watchHistoryClearedAt, isNotNull);
    });

    testWidgets("on a kid profile, Channels asks for a grown-up's PIN before any change", (tester) async {
      await setUpHousehold(tester, watching: 'Kids');
      await show(tester, const MenuScreen());
      await tester.tap(find.widgetWithText(SettingsRow, 'Channels'));
      await settle(tester);
      expect(find.text('Parental controls'), findsOneWidget);
      expect(find.byType(MenuCategoryPage), findsNothing);
      // The row on its own (the page opened without the menu) asks too.
      await tester.pumpWidget(const SizedBox());
      await show(tester, MenuCategoryPage(id: MenuCategoryId.channels, lock: MenuLock(kid: true)));
      await tester.tap(find.byKey(ChannelLimitButton.buttonKey));
      await settle(tester);
      expect(find.text('Parental controls'), findsOneWidget);
      expect(find.text('How many channels?'), findsNothing);
      expect(mom.name, 'Mom');
    });
  });
}
