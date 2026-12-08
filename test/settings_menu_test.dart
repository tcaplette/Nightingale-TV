// The menu (menu-reorganization; settings-menu): its top level, each
// category's entries per platform and profile, the kid lock, focus and Back,
// the context pane, the upright layout, and the category pages' rows.
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_scope.dart';
import 'package:nightingale_tv/app_version.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/convert/convert_helper.dart';
import 'package:nightingale_tv/export/export_service.dart';
import 'package:nightingale_tv/export/ssdp_responder.dart';
import 'package:nightingale_tv/playback/sleep_timer.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/profiles/profile.dart';
import 'package:nightingale_tv/remote/firewall_check.dart';
import 'package:nightingale_tv/remote/remote_control.dart';
import 'package:nightingale_tv/sharing/share_service.dart';
import 'package:nightingale_tv/server/youtube/google_sign_in.dart';
import 'package:nightingale_tv/server/youtube/youtube_client_config.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/server/sign_in_flow.dart' show SignInFlow, SignInStage;
import 'package:nightingale_tv/ui/login_screen.dart';
import 'package:nightingale_tv/ui/youtube_screens.dart';
import 'package:nightingale_tv/store/store.dart';
import 'package:nightingale_tv/store/unlock.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/menu_entries.dart';
import 'package:nightingale_tv/ui/menu_screen.dart';
import 'package:nightingale_tv/ui/widgets/screen_layout.dart';
import 'package:nightingale_tv/ui/widgets/settings_rows.dart';
import 'package:nightingale_tv/ui/widgets/tv_canvas.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import '../integration_test/fake_google.dart';
import 'backup_fixtures.dart';
import 'fake_playback.dart';
import 'fixtures.dart';
import 'portrait_harness.dart';
import 'sharing_fakes.dart';

/// "Mom" (grown-up, PIN 1234), "Kids" and "Dad".
List<Profile> threeProfiles() => [...momAndKids(), Profile(id: 'dad0000000000003', name: 'Dad', color: 2)];

void main() {
  late Directory dir;
  late Household h;
  late Tuner tuner;
  late FakePlayer player;
  SleepTimer? sleep;

  Future<void> settle(WidgetTester tester, [int rounds = 4]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// A household of [profiles] watched by [watching], as [platform]; with
  /// the services that platform runs: the phone remote (Android TVs and
  /// desktop), Live TV export and Convert for other TVs (desktop).
  Future<void> setUpHousehold(WidgetTester tester,
      {List<Profile>? profiles,
      String watching = 'Mom',
      TargetPlatform platform = TargetPlatform.linux,
      bool television = false,
      bool withSharing = false,
      Size window = const Size(1920, 1080)}) async {
    runAs(platform, television: television);
    setWindow(tester, window);
    final desktop = platform == TargetPlatform.linux;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('nightingale_tv_settings_menu');
      await writeHousehold(dir, profiles ?? threeProfiles(), fakeLibrary());
      h = await openHousehold(dir);
      await h.select(h.profiles.firstWhere((p) => p.name == watching));
    });
    if (desktop || television) h.remote = RemoteControl(h, firewallCheck: FirewallCheck(linux: false));
    if (desktop) {
      h.export = ExportService(h, ssdp: () => SsdpResponder()..sendOverride = (_, _, _) {});
      h.convertHelper = ConvertHelper(h.root, deviceName: 'Test PC', port: 0);
    }
    if (withSharing) {
      h.sharing = ShareService(h, h.root,
          url: 'https://share.test', key: 'k', host: 'share.example', httpClient: FakeShareBackend().client, watchLifecycle: false);
    }
    player = FakePlayer([]);
    tuner = Tuner(h.app!, player: player);
    sleep = SleepTimer(tuner, keepScreenOn: (_) async {});
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      sleep?.dispose();
      tuner.dispose();
      h.unlock?.dispose();
      h.unlock = null;
      h.sharing?.dispose();
      h.sharing = null;
      h.remote = null;
      h.export = null;
      h.convertHelper = null;
      await tester.runAsync(() async {
        h.leave();
        h.backups!.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await h.root.flush().timeout(const Duration(seconds: 2), onTimeout: () {});
        await dir.delete(recursive: true);
      });
    });
  }

  /// The TV (a placeholder) with the menu opened over it.
  Future<void> openMenu(WidgetTester tester, {ScreenLayout? layout}) async {
    await tester.pumpWidget(HouseholdScope(
      household: h,
      child: AppScope(
        app: h.app!,
        tuner: tuner,
        sleep: sleep,
        child: MaterialApp(
          theme: GuideTheme.cableGuide.toThemeData(),
          builder: (context, child) => TvCanvas(child: child!),
          home: const Text('TV'),
        ),
      ),
    ));
    await tester.pump();
    Navigator.of(tester.element(find.text('TV'))).push(MaterialPageRoute<void>(builder: (_) => const MenuScreen()));
    await settle(tester, 6);
  }

  BuildContext menuContext(WidgetTester tester) => tester.element(find.byType(MenuScreen));

  /// Each category's entry ids, in order.
  Map<MenuCategoryId, List<String>> entries(WidgetTester tester) => {
        for (final c in menuCategories(menuContext(tester))) c.id: [for (final e in c.entries) e.id],
      };

  /// The labels of the rows on screen, in order.
  List<String> rows(WidgetTester tester) => [
        for (final r in tester.widgetList<SettingsRow>(find.byType(SettingsRow).hitTestable(at: Alignment.centerLeft)))
          r.label,
      ];

  List<String> allRows(WidgetTester tester) => [for (final r in tester.widgetList<SettingsRow>(find.byType(SettingsRow))) r.label];

  String? focused() {
    final context = FocusManager.instance.primaryFocus?.context;
    return context?.findAncestorWidgetOfExactType<SettingsRow>()?.label ??
        context?.findAncestorWidgetOfExactType<TvButton>()?.label;
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await settle(tester, 3);
  }

  Future<void> moveTo(WidgetTester tester, String label) async {
    for (var i = 0; i < 20 && focused() != label; i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(focused(), label);
  }

  Future<void> typePin(WidgetTester tester, String pin) async {
    for (final d in pin.split('')) {
      await tester.sendKeyEvent(LogicalKeyboardKey(LogicalKeyboardKey.digit0.keyId + int.parse(d)));
      await tester.pump();
    }
    await settle(tester, 4);
  }

  const channelsEntries = [
    'edit-channels',
    'channel-limit',
    'music-channels',
    'channel-groups',
    'guide-range',
    'programming-blocks',
    'commercials',
    'channel-logo',
    'reset-lineup',
  ];

  group('the entries per category (4.1)', () {
    testWidgets('a grown-up on Linux with three profiles', (tester) async {
      await setUpHousehold(tester, withSharing: true);
      await openMenu(tester);
      expect(entries(tester), {
        MenuCategoryId.channels: channelsEntries,
        MenuCategoryId.pictureSound: ['playback', 'retro-look'],
        MenuCategoryId.servers: ['add-server', 'add-youtube', 'servers', 'live-tv-sources', 'refresh-library'],
        MenuCategoryId.profilesAccount: ['profiles', 'sharing', 'clear-watch-history'],
        MenuCategoryId.otherDevices: ['phone-remote', 'live-tv-export', 'convert'],
        MenuCategoryId.system: ['language', 'backup', 'error-reports', 'licences', 'sign-out'],
      });
      // What asks for the PIN on a kid profile: everything but Sharing,
      // Language, Error reports and Licences.
      final open = [
        for (final c in menuCategories(menuContext(tester)))
          for (final e in c.entries)
            if (!e.needsPin) e.id,
      ];
      expect(open, ['sharing', 'language', 'error-reports', 'licences']);
    });

    testWidgets('an Android TV: Phone remote only in Other devices, Exit last in System', (tester) async {
      await setUpHousehold(tester, platform: TargetPlatform.android, television: true);
      await openMenu(tester);
      final e = entries(tester);
      expect(e[MenuCategoryId.otherDevices], ['phone-remote']);
      expect(e[MenuCategoryId.system], ['language', 'backup', 'error-reports', 'licences', 'sign-out', 'exit']);
    });

    testWidgets('an Android phone: no Other devices', (tester) async {
      await setUpHousehold(tester, platform: TargetPlatform.android);
      await openMenu(tester);
      expect(entries(tester).keys, isNot(contains(MenuCategoryId.otherDevices)));
      expect(allRows(tester), isNot(contains(tr.menuOtherDevices)));
    });

    testWidgets('a kid profile: no Live TV sources and no Sharing', (tester) async {
      await setUpHousehold(tester, watching: 'Kids', withSharing: true);
      await openMenu(tester);
      final e = entries(tester);
      expect(e[MenuCategoryId.servers], ['add-server', 'add-youtube', 'servers', 'refresh-library']);
      expect(e[MenuCategoryId.profilesAccount], ['profiles', 'clear-watch-history']);
    });

    testWidgets('a Play trial: Unlock and Redeem after the quick actions, before Channels', (tester) async {
      await setUpHousehold(tester, platform: TargetPlatform.android, television: true);
      final unlock = h.unlock = Unlock(h.root, store: FakeStore('buy', h.root), offsetDays: 15);
      await tester.runAsync(() => unlock.start(watchLifecycle: false));
      await openMenu(tester);
      expect(rows(tester), [
        tr.sleepTimer,
        tr.switchProfile,
        tr.unlockNightingaleTv,
        tr.redeemPlayCode,
        tr.channels5,
        tr.menuPictureSound,
        tr.servers,
        tr.menuProfilesAccount,
        tr.menuOtherDevices,
        tr.menuSystem,
      ]);
      expect(find.text(tr.trialDaysLeftMenu(unlock.value.daysLeft)), findsOneWidget);
      // All of it on screen.
      expect(find.text(tr.menuSystem).hitTestable(), findsOneWidget);
    });
  });

  group('the top level (4.2)', () {
    testWidgets('Linux: the quick actions, the six categories and Exit (no Full screen row), all on a 1080p screen', (tester) async {
      await setUpHousehold(tester);
      await openMenu(tester);
      final expected = [
        tr.sleepTimer,
        tr.switchProfile,
        tr.channels5,
        tr.menuPictureSound,
        tr.servers,
        tr.menuProfilesAccount,
        tr.menuOtherDevices,
        tr.menuSystem,
        tr.exitNightingaleTv,
      ];
      expect(allRows(tester), expected);
      // Every row is on screen and can be hit: nothing to scroll to.
      expect(rows(tester), expected);
      final list = tester.state<ScrollableState>(find.byType(Scrollable).first);
      expect(list.position.maxScrollExtent, 0);
      expect(find.text(tr.backToTv), findsNothing);
      expect(tester.widget<SettingsRow>(find.widgetWithText(SettingsRow, tr.exitNightingaleTv)).danger, isTrue);
    });

    testWidgets('an Android TV: no Full screen and no Exit; Sleep timer has the highlight', (tester) async {
      await setUpHousehold(tester, platform: TargetPlatform.android, television: true);
      await openMenu(tester);
      expect(allRows(tester), [
        tr.sleepTimer,
        tr.switchProfile,
        tr.channels5,
        tr.menuPictureSound,
        tr.servers,
        tr.menuProfilesAccount,
        tr.menuOtherDevices,
        tr.menuSystem,
      ]);
      expect(focused(), tr.sleepTimer);
    });

    testWidgets('Back from a category returns to the menu with that category highlighted', (tester) async {
      await setUpHousehold(tester);
      await openMenu(tester);
      await moveTo(tester, tr.servers);
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.byType(MenuCategoryPage), findsOneWidget);
      expect(focused(), tr.addAServer, reason: 'a category page opens on its first row');
      await press(tester, LogicalKeyboardKey.escape);
      await settle(tester, 6);
      expect(find.byType(MenuCategoryPage), findsNothing);
      expect(focused(), tr.servers);
      // Back on the menu returns to the TV.
      await press(tester, LogicalKeyboardKey.escape);
      await settle(tester, 6);
      expect(find.byType(MenuScreen), findsNothing);
      expect(find.text('TV'), findsOneWidget);
    });

    testWidgets('a kid profile: the PIN once for Channels, then not for Servers', (tester) async {
      await setUpHousehold(tester, watching: 'Kids');
      await openMenu(tester);
      SettingsRow row(String label) => tester.widget<SettingsRow>(find.widgetWithText(SettingsRow, label));
      expect(row(tr.channels5).locked, isTrue, reason: 'every Channels entry needs the PIN');
      expect(row(tr.menuSystem).locked, isFalse, reason: 'Language, Error reports and Licences are open');
      await moveTo(tester, tr.channels5);
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.text(tr.parentalControls), findsWidgets, reason: 'the PIN prompt');
      expect(find.byType(MenuCategoryPage), findsNothing);
      await typePin(tester, '1234');
      expect(find.byType(MenuCategoryPage), findsOneWidget);
      expect([for (final r in tester.widgetList<SettingsRow>(find.byType(SettingsRow))) if (r.locked) r.label], isEmpty,
          reason: 'no locks once the PIN is in');
      await press(tester, LogicalKeyboardKey.escape);
      expect(row(tr.channels5).locked, isFalse);
      await moveTo(tester, tr.servers);
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.text(tr.parentalControls), findsNothing, reason: 'one PIN per visit');
      expect(find.byType(MenuCategoryPage), findsOneWidget);
    });

    testWidgets('a kid profile: System opens without the PIN, Backup & restore and Sign out locked', (tester) async {
      await setUpHousehold(tester, watching: 'Kids');
      await openMenu(tester);
      await tester.tap(find.widgetWithText(SettingsRow, tr.menuSystem));
      await settle(tester, 6);
      expect(find.text(tr.parentalControls), findsNothing);
      expect(find.byType(MenuCategoryPage), findsOneWidget);
      final locked = {for (final r in tester.widgetList<SettingsRow>(find.byType(SettingsRow))) r.label: r.locked};
      expect(locked, {
        tr.languageTitle: false,
        tr.backupRestore: true,
        tr.errorReports: false,
        tr.licencesTitle: false,
        tr.signOut: true,
      });
      // Sign out asks for the PIN.
      await tester.tap(find.widgetWithText(SettingsRow, tr.signOut));
      await settle(tester, 4);
      expect(find.text(tr.parentalControls), findsWidgets);
    });
  });

  group('the context pane (4.3)', () {
    testWidgets('it follows focus: the overview, then Channels, Servers and System', (tester) async {
      await setUpHousehold(tester);
      await openMenu(tester);
      final app = h.app!;
      expect(find.byKey(const ValueKey('menu-pane-overview')), findsOneWidget);
      expect(find.text(tr.mediaServer), findsOneWidget);
      expect(find.text(tr.watching), findsOneWidget);
      await moveTo(tester, tr.channels5);
      expect(find.byKey(const ValueKey('menu-pane-channels')), findsOneWidget);
      expect(find.text(tr.channels2), findsOneWidget);
      expect(find.textContaining(tr.countOnTheAir(app.channels.length)), findsOneWidget);
      expect(find.text(tr.commercials2), findsOneWidget);
      expect(find.text(tr.mediaServer), findsNothing);
      await moveTo(tester, tr.servers);
      expect(find.text(tr.mediaServer), findsOneWidget);
      expect(find.text(app.session!.userName), findsOneWidget);
      expect(find.textContaining(app.session!.serverName), findsOneWidget);
      await moveTo(tester, tr.menuSystem);
      expect(find.text(tr.menuVersion(appVersion)), findsOneWidget);
      expect(find.text(tr.menuAboutSystem), findsOneWidget);
    });

    testWidgets('pointing at Channels shows the Channels pane (pointer-focus)', (tester) async {
      await setUpHousehold(tester);
      await openMenu(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.widgetWithText(SettingsRow, tr.channels5)));
      await settle(tester, 2);
      expect(focused(), tr.channels5);
      expect(find.byKey(const ValueKey('menu-pane-channels')), findsOneWidget);
    });

    testWidgets('a category page shows its pane beside its rows', (tester) async {
      await setUpHousehold(tester);
      await openMenu(tester);
      await tester.tap(find.widgetWithText(SettingsRow, tr.channels5));
      await settle(tester, 6);
      final pane = tester.getRect(find.byKey(const ValueKey('menu-pane-channels')));
      final first = tester.getRect(find.widgetWithText(SettingsRow, tr.menuEditChannels));
      expect(pane.left, greaterThan(first.right));
      expect(pane.top, lessThan(first.bottom));
    });
  });

  group('the Channels page (5.1)', () {
    Future<void> openChannels(WidgetTester tester) async {
      await setUpHousehold(tester);
      await openMenu(tester);
      await tester.tap(find.widgetWithText(SettingsRow, tr.channels5));
      await settle(tester, 6);
      expect(find.byType(MenuCategoryPage), findsOneWidget);
    }

    String? valueOf(WidgetTester tester, String key) => tester.widget<SettingsRow>(find.byKey(ValueKey(key))).value;

    testWidgets('Edit channels reads the channel count', (tester) async {
      await openChannels(tester);
      final app = h.app!;
      expect(app.allChannels, isNotEmpty);
      expect(valueOf(tester, 'menu-edit-channels'), tr.menuChannelCount(app.allChannels.length));
    });

    testWidgets('Guide range reads 8 hours; picking 3 hours sets it with no re-tune', (tester) async {
      await openChannels(tester);
      expect(valueOf(tester, 'menu-guide-range'), tr.hours(8));
      final opens = player.opens.length;
      await tester.tap(find.byKey(const ValueKey('menu-guide-range')));
      await settle(tester, 4);
      expect(find.text(tr.howFarAhead), findsOneWidget, reason: 'the help is in the picker');
      await tester.tap(find.byKey(const ValueKey('guide-range-3')));
      await settle(tester, 6);
      expect(h.app!.settings.guideRangeHours, 3);
      expect(valueOf(tester, 'menu-guide-range'), tr.hours(3));
      expect(player.opens.length, opens, reason: 'no re-tune');
      expect(find.byType(MenuCategoryPage), findsOneWidget);
    });

    testWidgets('Channel logo reads Now and then and picks from its picker', (tester) async {
      await openChannels(tester);
      expect(valueOf(tester, 'menu-channel-logo'), h.app!.settings.logoMode.label);
      expect(valueOf(tester, 'menu-channel-logo'), tr.nowAndThen);
      await tester.tap(find.byKey(const ValueKey('menu-channel-logo')));
      await settle(tester, 4);
      expect(find.text(tr.theChannelLogo), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('logo-mode-always')));
      await settle(tester, 6);
      expect(h.app!.settings.logoMode, LogoMode.always);
      expect(valueOf(tester, 'menu-channel-logo'), LogoMode.always.label);
    });

    testWidgets('Reset channel lineup confirms, then returns to the TV', (tester) async {
      await openChannels(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('menu-reset-lineup')));
      await tester.tap(find.byKey(const ValueKey('menu-reset-lineup')));
      await settle(tester, 4);
      expect(find.text(tr.rebuildsTheDefault), findsOneWidget);
      // Cancel changes nothing.
      await tester.tap(find.widgetWithText(TvButton, tr.cancel));
      await settle(tester, 4);
      expect(find.byType(MenuCategoryPage), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('menu-reset-lineup')));
      await settle(tester, 4);
      await tester.tap(find.widgetWithText(TvButton, tr.reset));
      // The backup and the rebuild are real file work.
      for (var i = 0; i < 50 && find.byType(MenuCategoryPage).evaluate().isNotEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await settle(tester, 4);
      expect(find.byType(MenuCategoryPage), findsNothing);
      expect(find.byType(MenuScreen), findsNothing);
      expect(find.text('TV'), findsOneWidget);
    });
  });

  group('the other category pages (5.2)', () {
    Future<void> openCategory(WidgetTester tester, MenuCategoryId id) async {
      await tester.tap(find.byKey(ValueKey('menu-category-${id.name}')));
      await settle(tester, 6);
      expect(find.byType(MenuCategoryPage), findsOneWidget);
    }

    Future<void> tapEntry(WidgetTester tester, String id) async {
      final row = find.byKey(ValueKey('menu-$id'));
      await tester.ensureVisible(row);
      await settle(tester, 1);
      await tester.tap(row);
      await settle(tester, 6);
    }

    testWidgets('each entry opens the same screen as before', (tester) async {
      await setUpHousehold(tester, withSharing: true);
      await openMenu(tester);
      final categories = menuCategories(menuContext(tester));
      var opened = 0;
      for (final category in categories) {
        for (final entry in category.entries) {
          final page = entry.page;
          if (page == null) continue;
          await openCategory(tester, category.id);
          await tapEntry(tester, entry.id);
          final type = page().runtimeType;
          expect(find.byType(type), findsOneWidget, reason: '${category.id.name} → ${entry.id} opens $type');
          // Back to the category page, then the menu.
          Navigator.of(tester.element(find.byType(type))).pop();
          await settle(tester, 4);
          Navigator.of(tester.element(find.byType(MenuCategoryPage))).pop();
          await settle(tester, 4);
          opened++;
        }
      }
      expect(opened, greaterThanOrEqualTo(15));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Refresh library shows its value, then reports', (tester) async {
      await setUpHousehold(tester);
      await openMenu(tester);
      await openCategory(tester, MenuCategoryId.servers);
      final app = h.app!;
      expect(tester.widget<SettingsRow>(find.byKey(const ValueKey('menu-refresh-library'))).value,
          refreshValue(false, null, app.library.fetchedAt));
      await tapEntry(tester, 'refresh-library');
      for (var i = 0; i < 40 && find.byType(Dialog).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      final (title, _) = refreshReport(app.syncError, app.lastRefresh, app.session?.serverName);
      expect(find.descendant(of: find.byType(Dialog), matching: find.text(title)), findsOneWidget);
    });

    testWidgets('Sign out and Clear watch history confirm with Cancel focused, and Cancel changes nothing', (tester) async {
      await setUpHousehold(tester);
      await openMenu(tester);
      for (final (category, id, title) in [
        (MenuCategoryId.system, 'sign-out', tr.signOut2),
        (MenuCategoryId.profilesAccount, 'clear-watch-history', tr.clearWatchHistoryQuestion),
      ]) {
        await openCategory(tester, category);
        final rows = allRows(tester);
        expect(tester.widget<SettingsRow>(find.byKey(ValueKey('menu-$id'))).danger, isTrue);
        expect(rows.last, tester.widget<SettingsRow>(find.byKey(ValueKey('menu-$id'))).label, reason: '$id is last');
        await tapEntry(tester, id);
        expect(find.text(title), findsOneWidget);
        expect(focused(), tr.cancel);
        await press(tester, LogicalKeyboardKey.enter);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(MenuCategoryPage), findsOneWidget, reason: 'nothing changed');
        expect(h.app, isNotNull);
        Navigator.of(tester.element(find.byType(MenuCategoryPage))).pop();
        await settle(tester, 4);
      }
    });

    testWidgets('Language reads Automatic, or the language in its own name', (tester) async {
      await setUpHousehold(tester);
      await openMenu(tester);
      await openCategory(tester, MenuCategoryId.system);
      String? value() => tester.widget<SettingsRow>(find.byKey(const ValueKey('menu-language'))).value;
      expect(value(), tr.languageAutomatic);
      await tester.runAsync(() => h.setLanguage(h.current!, 'fr'));
      await settle(tester, 4);
      expect(value(), 'Français');
    });
  });

  group('the Servers page (servers-menu-default-colour)', () {
    List<String> pageRows(WidgetTester tester) => [
          for (final r in tester.widgetList<SettingsRow>(
              find.descendant(of: find.byType(MenuCategoryPage), matching: find.byType(SettingsRow))))
            r.label,
        ];

    Future<void> openServers(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('menu-category-servers')));
      await settle(tester, 6);
      expect(find.byType(MenuCategoryPage), findsOneWidget);
    }

    testWidgets('Windows: no Full screen row', (tester) async {
      await setUpHousehold(tester, platform: TargetPlatform.windows);
      await openMenu(tester);
      expect(allRows(tester), isNot(contains('Full screen (F11)')));
      expect(find.byKey(const ValueKey('menu-full-screen')), findsNothing);
    });

    testWidgets('the rows in order, Add a server highlighted, and the kinds line beside them', (tester) async {
      await setUpHousehold(tester);
      await openMenu(tester);
      await moveTo(tester, tr.servers);
      await press(tester, LogicalKeyboardKey.enter);
      expect(pageRows(tester), [tr.addAServer, tr.menuAddYouTube, tr.manageServers, tr.liveTvSources, tr.refreshLibrary]);
      expect(focused(), tr.addAServer);
      Finder onPage(Finder f) => find.descendant(of: find.byType(MenuCategoryPage), matching: f);
      final kinds = tester.getRect(onPage(find.byKey(const ValueKey('server-kinds-help'))));
      final description = tester.getRect(onPage(find.text(tr.menuAboutServers)));
      expect(kinds.top, greaterThanOrEqualTo(description.bottom), reason: 'under the description');
      expect(kinds.left, greaterThan(tester.getRect(find.widgetWithText(SettingsRow, tr.addAServer)).right), reason: 'beside the rows');
      expect(onPage(find.text(tr.serverKindsHelp)), findsOneWidget);
    });

    testWidgets('upright: the kinds line after the rows', (tester) async {
      await setUpHousehold(tester, platform: TargetPlatform.android, window: pixel8);
      await openMenu(tester);
      await openServers(tester);
      final page = find.byType(MenuCategoryPage);
      final help = find.descendant(of: page, matching: find.byKey(const ValueKey('server-kinds-help')));
      await tester.scrollUntilVisible(help, 300, scrollable: find.descendant(of: page, matching: find.byType(Scrollable)).first);
      final kinds = tester.getRect(help);
      final last = tester.getRect(find.widgetWithText(SettingsRow, tr.refreshLibrary));
      expect(kinds.top, greaterThan(last.bottom));
    });

    testWidgets('German at 1080p: the menu and the Servers page fit, nothing overflows', (tester) async {
      await setUpHousehold(tester);
      // After the profile is chosen, which applies its own language.
      activeLanguage = 'de';
      addTearDown(() => activeLanguage = 'en');
      await openMenu(tester);
      expect(tester.takeException(), isNull);
      expect(rows(tester), contains('Server'), reason: 'the category, in German');
      await openServers(tester);
      expect(pageRows(tester).take(2), ['Server hinzufügen', 'YouTube hinzufügen']);
      expect(find.descendant(of: find.byType(MenuCategoryPage), matching: find.text(tr.serverKindsHelp)).hitTestable(),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Add a server opens the connect step, without YouTube; done, back here with Add a server highlighted',
        (tester) async {
      await setUpHousehold(tester);
      await openMenu(tester);
      await openServers(tester);
      await press(tester, LogicalKeyboardKey.enter);
      final login = tester.widget<LoginScreen>(find.byType(LoginScreen));
      expect(login.adding, isTrue);
      expect(login.youTube, isFalse);
      expect(find.byKey(const ValueKey('smb-share')), findsOneWidget);
      expect(find.byKey(const ValueKey('youtube')), findsNothing, reason: 'Add YouTube is its own row');
      // A finished sign-in closes the screen the way LoginScreen does.
      await Navigator.of(tester.element(find.byType(LoginScreen))).maybePop();
      await settle(tester, 6);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(MenuCategoryPage), findsOneWidget);
      expect(focused(), tr.addAServer);
    });

    testWidgets('a first sign-in still has YouTube, directly under SMB share', (tester) async {
      await setUpHousehold(tester);
      await tester.pumpWidget(HouseholdScope(
        household: h,
        child: AppScope(
          app: h.app!,
          tuner: tuner,
          child: MaterialApp(
              theme: GuideTheme.cableGuide.toThemeData(),
              builder: (context, child) => TvCanvas(child: child!),
              home: const LoginScreen()),
        ),
      ));
      await settle(tester, 4);
      final smb = tester.getRect(find.byKey(const ValueKey('smb-share')));
      final youtube = tester.getRect(find.byKey(const ValueKey('youtube')));
      expect(youtube.top, greaterThan(smb.bottom));
      expect(youtube.top - smb.bottom, lessThan(40));
    });

    group('Add YouTube', () {
      late FakeGoogle google;

      /// The fake Google, real HTTP, and Nightingale TV's client in the build
      /// unless [noClient].
      Future<void> withGoogle(WidgetTester tester, {bool noClient = false}) async {
        await tester.runAsync(() async => google = await FakeGoogle.start());
        GoogleEndpoints.override = GoogleEndpoints(oauth: google.url, api: google.url);
        google.channels['UCa'] = FakeChannel('UCa', 'Apples', videos: [FakeVideo('a1')]);
        google.accounts['mom'] = FakeAccount('mom', title: 'Mom', subscriptions: ['UCa']);
        if (!noClient) GoogleClient.sharedOverride = const GoogleClient(id: 'shared-client', secret: 'shared-client-secret');
        // Token checks without the real wait, which the test clock would hold.
        SignInFlow.googleDelayOverride = (_) => Future<void>.delayed(Duration.zero);
        final http = HttpOverrides.current;
        HttpOverrides.global = _RealHttp();
        addTearDown(() async {
          HttpOverrides.global = http;
          GoogleClient.sharedOverride = null;
          SignInFlow.googleDelayOverride = null;
          GoogleEndpoints.override = null;
          await tester.runAsync(() => google.close());
        });
      }

      Future<void> until(WidgetTester tester, bool Function() done, {int rounds = 150}) async {
        for (var i = 0; i < rounds && !done(); i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(done(), isTrue);
      }

      Future<void> addYouTube(WidgetTester tester) async {
        await openMenu(tester);
        await openServers(tester);
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(focused(), tr.menuAddYouTube);
        await press(tester, LogicalKeyboardKey.enter);
      }

      /// Closes everything, then lets a token check still on its way finish
      /// (its time limit is on the test clock).
      Future<void> end(WidgetTester tester) async {
        await tester.pumpWidget(const SizedBox());
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
          await tester.pump(const Duration(seconds: 30));
        }
      }

      Finder dialogText(String text) => find.descendant(of: find.byType(Dialog), matching: find.text(text));

      testWidgets('opens at the code, with the consent and Use my own Google client; Back returns here, nothing added',
          (tester) async {
        await setUpHousehold(tester);
        await withGoogle(tester);
        final before = h.app!.servers.all.length;
        await addYouTube(tester);
        await until(tester, () => find.byType(YouTubeConsent).evaluate().isNotEmpty);
        expect(find.byKey(const ValueKey('smb-share')), findsNothing, reason: 'never the connect step');
        expect(find.byKey(const ValueKey('use-own-google-client')), findsOneWidget);
        expect(find.text(tr.menuAddYouTube), findsWidgets);
        await press(tester, LogicalKeyboardKey.escape);
        await until(tester, () => find.byType(LoginScreen).evaluate().isEmpty);
        await settle(tester, 4);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(MenuCategoryPage), findsOneWidget);
        expect(focused(), tr.menuAddYouTube);
        expect(h.app!.servers.all.length, before);
        await end(tester);
      });

      testWidgets('Use my own Google client, then Back, returns to the code', (tester) async {
        await setUpHousehold(tester);
        await withGoogle(tester);
        await addYouTube(tester);
        await until(tester, () => find.byKey(const ValueKey('use-own-google-client')).evaluate().isNotEmpty);
        await tester.ensureVisible(find.byKey(const ValueKey('use-own-google-client')));
        await tester.tap(find.byKey(const ValueKey('use-own-google-client')));
        await settle(tester, 4);
        expect(find.byKey(const ValueKey('client-id')), findsOneWidget);
        await tester.ensureVisible(find.byKey(const ValueKey('own-client-back')));
        await tester.tap(find.byKey(const ValueKey('own-client-back')));
        await until(tester, () => find.byKey(const ValueKey('use-own-google-client')).evaluate().isNotEmpty);
        expect(find.byType(YouTubeConsent), findsOneWidget);
        expect(find.byType(LoginScreen), findsOneWidget);
        await end(tester);
      });

      testWidgets('a declined sign-in shows "Sign-in was cancelled" over the page', (tester) async {
        await setUpHousehold(tester);
        await withGoogle(tester);
        google.deny = true;
        await addYouTube(tester);
        await until(tester, () => find.byType(Dialog).evaluate().isNotEmpty, rounds: 300);
        await until(tester, () => find.byType(LoginScreen).evaluate().isEmpty);
        expect(dialogText(tr.signInWasCancelled), findsOneWidget);
        expect(find.byType(MenuCategoryPage), findsOneWidget);
        await end(tester);
      });

      testWidgets('a build without a client says so over the page', (tester) async {
        await setUpHousehold(tester);
        await withGoogle(tester, noClient: true);
        await addYouTube(tester);
        await until(tester, () => find.byType(Dialog).evaluate().isNotEmpty);
        await until(tester, () => find.byType(LoginScreen).evaluate().isEmpty);
        expect(dialogText(tr.youTubeNoClient), findsOneWidget);
        expect(find.byType(MenuCategoryPage), findsOneWidget);
      });

      testWidgets('a full sign-in: the picker, then the colour step, then back here with YouTube added', (tester) async {
        await setUpHousehold(tester);
        await withGoogle(tester);
        google.approveAs = 'mom';
        await addYouTube(tester);
        await until(tester, () => find.byKey(const ValueKey(SignInStage.youtubePicker)).evaluate().isNotEmpty, rounds: 300);
        await tester.tap(find.widgetWithText(TvButton, tr.done));
        await until(tester, () => find.byKey(const ValueKey(SignInStage.color)).evaluate().isNotEmpty, rounds: 300);
        expect(find.byKey(const ValueKey('color-default')), findsOneWidget, reason: 'Default first in the colour step');
        String? color() =>
            (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TvToggle>()?.key as ValueKey<String>?)?.value;
        for (var i = 0; i < 12 && color() != 'color-default'; i++) {
          await press(tester, LogicalKeyboardKey.arrowUp);
        }
        expect(color(), 'color-default');
        await press(tester, LogicalKeyboardKey.enter);
        await until(tester, () => find.byType(LoginScreen).evaluate().isEmpty, rounds: 300);
        await settle(tester, 4);
        expect(find.byType(MenuCategoryPage), findsOneWidget);
        final yt = h.app!.servers.all.firstWhere((s) => s.kind == ServerKind.youtube);
        expect(h.app!.settings.serverColors[yt.key], 'default');
        for (var i = 0; i < 100 && h.app!.refreshing; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        }
        await end(tester);
      });
    });
  });

  group('upright (4.4)', () {
    testWidgets('the overview is above the first row, nothing is focused, and no row is cut off', (tester) async {
      await setUpHousehold(tester, platform: TargetPlatform.android, window: pixel8);
      await openMenu(tester);
      expect(ScreenLayout.of(menuContext(tester)).isPortrait, isTrue);
      final overview = tester.getRect(find.byKey(const ValueKey('menu-pane-overview')));
      final first = tester.getRect(find.widgetWithText(SettingsRow, tr.sleepTimer));
      expect(overview.bottom, lessThanOrEqualTo(first.top));
      expect(focused(), isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a category page: its rows, then its details', (tester) async {
      await setUpHousehold(tester, platform: TargetPlatform.android, window: pixel8);
      await openMenu(tester);
      await tester.tap(find.widgetWithText(SettingsRow, tr.channels5));
      await settle(tester, 6);
      final page = find.byType(MenuCategoryPage);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('menu-pane-channels')), 300,
          scrollable: find.descendant(of: page, matching: find.byType(Scrollable)).first);
      final pane = tester.getRect(find.byKey(const ValueKey('menu-pane-channels')));
      final last = tester.getRect(find.widgetWithText(SettingsRow, tr.resetChannelLineup2));
      expect(pane.top, greaterThan(last.bottom));
    });
  });
}

class _RealHttp extends HttpOverrides {}
