// Menu → Profiles & account → Account (account tasks 4.5, 4.6, 5.1): where it is in the menu, the
// same screens as the onboarding modal while signed out (no Skip), every
// signed-in step with a D-pad, an air mouse and touch, upright, and the
// options each kind of build offers.
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_scope.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/account/account_build.dart';
import 'package:nightingale_tv/account/backend.dart';
import 'package:nightingale_tv/account/account.dart';
import 'package:nightingale_tv/account/sync_api.dart';
import 'package:nightingale_tv/account/sync_engine.dart';
import 'package:nightingale_tv/account/account_texts.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/account_screen.dart';
import 'package:nightingale_tv/ui/menu_screen.dart';
import 'package:nightingale_tv/ui/widgets/tv_canvas.dart';
import 'package:nightingale_tv/ui/widgets/settings_rows.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'backup_fixtures.dart';
import 'fake_playback.dart';
import 'fixtures.dart';
import 'account/fake_household_backend.dart';

/// The build's backend, standing in for Nightingale TV's.
const _own = BackendConfig(url: 'https://official.example', key: 'pk', own: false);

void main() {
  late Directory dir;
  late Household h;
  late Tuner tuner;
  late FakeHousehold backend;
  late Account sync;

  Future<void> settle(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Writes started under the test's clock finish only while it's pumped.
  Future<void> drainWrites(WidgetTester tester) async {
    for (var i = 0; i < 200 && AppStorage.writesPending; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Mom and Kids, [watching] in front, with Account on the fake
  /// backend and the build's backend [build] (null: none).
  Future<void> setUpHousehold(WidgetTester tester,
      {String watching = 'Mom',
      BackendConfig? build = _own,
      Size? window,
      bool serverMode = false,
      AccountBuild kind = AccountBuild.official}) async {
    tester.view.physicalSize = window ?? const Size(3200, 4000);
    tester.view.devicePixelRatio = window == null ? 1 : 2.625;
    addTearDown(tester.view.reset);
    backend = FakeHousehold();
    AccountBackend.debugBuildBackend = () => build;
    AccountBackend.debugOfficialUrl = _own.url;
    AccountBackend.debugCheck = (url, key) async => null;
    addTearDown(() {
      AccountBackend.debugCheck = null;
      AccountBackend.debugBuildBackend = null;
      AccountBackend.debugOfficialUrl = null;
      AppStorage.onWritten = null;
    });
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('nightingale_tv_hs_screen');
      await writeHousehold(dir, momAndKids(), fakeLibrary(), logos: 0);
      h = await openHousehold(dir);
      await h.select(h.profiles.firstWhere((p) => p.name == watching));
      sync = h.account = Account(
          household: h,
          serverMode: serverMode,
          kind: kind,
          apiFor: (b, store) => FakeHouseholdApi(backend)..store = store);
      await sync.load();
    });
    tuner = Tuner(h.app!, player: FakePlayer([]));
    addTearDown(() async {
      tuner.dispose();
      await tester.runAsync(() async {
        await sync.engine?.close();
        h.leave();
        h.backups!.dispose();
        await AppStorage.flushAll();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await dir.delete(recursive: true);
      });
    });
    // Registered last, so it runs first (tear-downs run in reverse), also after a failure.
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await drainWrites(tester);
    });
  }

  Future<void> show(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(HouseholdScope(
      household: h,
      child: AppScope(
        app: h.app!,
        tuner: tuner,
        child: MaterialApp(
          theme: GuideTheme.cableGuide.toThemeData(),
          builder: (context, child) => TvCanvas(child: child!),
          home: screen,
        ),
      ),
    ));
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await sync.engine?.close();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await drainWrites(tester);
  }

  String? focused() => (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TvButton>()?.label ?? FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<SettingsRow>()?.label);

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key, [int rounds = 3]) async {
    await tester.sendKeyEvent(key);
    await settle(tester, rounds);
  }

  /// Settles until [done] (real work: files, the fake backend), at most
  /// [max] rounds.
  Future<void> until(WidgetTester tester, bool Function() done, {int max = 150}) async {
    for (var i = 0; i < max && !done(); i++) {
      await settle(tester, 1);
    }
  }

  Future<void> moveTo(WidgetTester tester, String label, LogicalKeyboardKey key, {int max = 20}) async {
    for (var i = 0; i < max && focused() != label; i++) {
      await press(tester, key, 1);
    }
    expect(focused(), label);
  }

  /// An account that already holds a household: "Den" with 3 channels.
  Future<void> accountHasHousehold(WidgetTester tester) => tester.runAsync(() async {
        final other = FakeHouseholdApi(backend);
        await other.register(device: '00000000-0000-4000-8000-0000000000ff', name: 'Den TV', kind: 'tv');
        final at = DateTime.now();
        await other.push('00000000-0000-4000-8000-0000000000ff', [
          SyncChange(kind: 'profile', key: 'den0000000000009', data: {'id': 'den0000000000009', 'name': 'Den', 'kind': 'adult', 'color': 3}, madeAt: at),
          for (var i = 1; i <= 3; i++)
            SyncChange(
                kind: 'channel',
                key: 'den0000000000009/user:$i',
                data: {'id': 'user:$i', 'number': i, 'name': 'Den $i', 'playlist': <String>[]},
                madeAt: at),
        ]);
      });

  group('the menu (5.1)', () {
    testWidgets('Account is after Profiles in Profiles & account, and the overview heads the media server "Media server"',
        (tester) async {
      await setUpHousehold(tester);
      await show(tester, const MenuScreen());
      expect(find.text(tr.mediaServer), findsOneWidget);
      expect(tr.mediaServer, 'MEDIA SERVER');
      await tester.tap(find.widgetWithText(SettingsRow, tr.menuProfilesAccount));
      await settle(tester);
      final labels = [for (final r in tester.widgetList<SettingsRow>(find.byType(SettingsRow))) r.label];
      expect(labels.indexOf(tr.account), labels.indexOf(tr.profiles) + 1);
      expect(tester.widget<SettingsRow>(find.widgetWithText(SettingsRow, tr.account)).icon, Icons.account_circle);
      await finish(tester);
    });

    testWidgets('a kid profile asks for a grown-up\'s PIN at Profiles & account', (tester) async {
      await setUpHousehold(tester, watching: 'Kids');
      await show(tester, const MenuScreen());
      expect(tester.widget<SettingsRow>(find.widgetWithText(SettingsRow, tr.menuProfilesAccount)).locked, isTrue);
      await tester.tap(find.widgetWithText(SettingsRow, tr.menuProfilesAccount));
      await settle(tester);
      expect(find.text(tr.parentalControls), findsWidgets, reason: 'the PIN prompt');
      expect(find.byType(MenuCategoryPage), findsNothing);
      expect(find.byType(AccountScreen), findsNothing);
      await finish(tester);
    });

    test('no separate account sign-in on the first-run sign-in screen or Welcome back', () {
      for (final file in ['lib/ui/login_screen.dart', 'lib/ui/backup_screen.dart']) {
        expect(File(file).readAsStringSync(), isNot(contains('AccountScreen')), reason: file);
      }
    });
  });

  group('signed out: the onboarding\'s screens without Skip (4.5)', () {
    testWidgets('official: Sign in, and Use your own Supabase', (tester) async {
      await setUpHousehold(tester);
      await show(tester, const AccountScreen());
      expect(find.text(tr.accountSignInTitle), findsOneWidget);
      expect(find.text(tr.accountStoredOfficial), findsOneWidget);
      expect(find.widgetWithText(TvButton, tr.onboardingSkip), findsNothing);
      expect(find.widgetWithText(TvButton, tr.accountUseOwnBackend), findsOneWidget);
      expect(focused(), tr.onboardingContinue);
      await finish(tester);
    });

    for (final (what, server) in [('own builds', false), ('server mode', true)]) {
      testWidgets('$what: only Your own Supabase', (tester) async {
        await setUpHousehold(tester, build: null, serverMode: server, kind: AccountBuild.own);
        await show(tester, const AccountScreen());
        expect(find.text(tr.accountBackendTitle), findsOneWidget);
        expect(find.text(tr.accountSignInTitle), findsNothing, reason: 'no Nightingale TV backend');
        expect(find.widgetWithText(TvButton, tr.onboardingSkip), findsNothing);
        expect(find.widgetWithText(TvButton, tr.accountUseOfficial), findsNothing);
        await finish(tester);
      });
    }

    testWidgets('play: Sign in only', (tester) async {
      await setUpHousehold(tester, kind: AccountBuild.play);
      await show(tester, const AccountScreen());
      expect(find.text(tr.accountSignInTitle), findsOneWidget);
      expect(find.widgetWithText(TvButton, tr.accountUseOwnBackend), findsNothing);
      expect(find.widgetWithText(TvButton, tr.onboardingSkip), findsNothing);
      await finish(tester);
    });

    testWidgets('a secret key is refused; Use your phone or computer shows a code to scan', (tester) async {
      await setUpHousehold(tester, build: null, kind: AccountBuild.own);
      AccountBackend.debugCheck = null;
      await show(tester, const AccountScreen());
      await tester.enterText(find.widgetWithText(TvTextField, tr.accountBackendAddress), 'https://mine.supabase.co');
      await tester.enterText(find.widgetWithText(TvTextField, tr.accountBackendKey), 'sb_secret_abcdef');
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingContinue));
      await settle(tester, 6);
      expect(find.text(tr.accountSecretKey), findsOneWidget);
      expect(await tester.runAsync(() => AccountBackend.own(h.root)), isNull, reason: 'nothing kept');
      await tester.tap(find.widgetWithText(TvButton, tr.useYourPhone));
      await settle(tester, 6);
      expect(find.byType(QrImageView), findsOneWidget);
      await press(tester, LogicalKeyboardKey.enter, 4);
      await finish(tester);
    });

    testWidgets('a code asked for too soon says "Too many tries", and the email step stays', (tester) async {
      await setUpHousehold(tester);
      await show(tester, const AccountScreen());
      await tester.enterText(find.byType(EditableText), 'sam@example.org');
      backend.sendCodeFails = SyncFailure.tooManyTries;
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingContinue));
      await settle(tester, 6);
      expect(find.text(tr.sharingTooManyTries), findsOneWidget);
      expect(find.widgetWithText(TvTextField, tr.sharingCodeLabel), findsNothing, reason: 'still on the email step');
      await finish(tester);
    });
  });

  group('signed in (4.5)', () {
    testWidgets('D-pad only: status, Devices and Sign out', (tester) async {
      await setUpHousehold(tester);
      await tester.runAsync(() => sync.signedInForTest('sam@example.org'));
      await show(tester, const AccountScreen());
      await until(tester, () => focused() == tr.accountSyncNow);
      expect(find.text(tr.accountSignedInAs('sam@example.org')), findsOneWidget);
      expect(find.text(tr.accountBackendIs(tr.accountOfficialBackend)), findsOneWidget);
      await moveTo(tester, tr.accountDevices, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(find.textContaining(tr.accountThisDevice), findsOneWidget);
      expect(focused(), tr.remove);
      await moveTo(tester, tr.back, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter);
      await moveTo(tester, tr.signOut, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.text(tr.accountSignOutTitle), findsOneWidget);
      await moveTo(tester, tr.signOut, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.enter);
      await until(tester, () => sync.stage == AccountStage.signedOut);
      expect(h.profiles.map((p) => p.name), ['Mom', 'Kids'], reason: 'the setup stays');
      expect(backend.devices, isEmpty, reason: 'this device left Devices');
      await settle(tester, 4);
      expect(find.text(tr.accountSignInTitle), findsOneWidget, reason: 'the sign-in screens again');
      await finish(tester);
    });

    testWidgets('play: no Backend option', (tester) async {
      await setUpHousehold(tester, kind: AccountBuild.play);
      await tester.runAsync(() => sync.signedInForTest('sam@example.org'));
      await show(tester, const AccountScreen());
      expect(find.widgetWithText(TvButton, tr.accountSyncNow), findsOneWidget);
      expect(find.widgetWithText(TvButton, tr.accountBackend), findsNothing);
      expect(find.text(tr.accountUseOwnBackend), findsNothing);
      await finish(tester);
    });

    testWidgets('official: Backend moves to your own Supabase after confirming, and keeps the setup', (tester) async {
      await setUpHousehold(tester);
      await tester.runAsync(() => sync.signedInForTest('sam@example.org'));
      await show(tester, const AccountScreen());
      await tester.tap(find.widgetWithText(TvButton, tr.accountBackend));
      await settle(tester);
      expect(find.text(tr.accountBackendTitle), findsOneWidget);
      expect(find.widgetWithText(TvButton, tr.accountUseOfficial), findsNothing, reason: 'already on it');
      await tester.enterText(find.widgetWithText(TvTextField, tr.accountBackendAddress), 'https://mine.example');
      await tester.enterText(find.widgetWithText(TvTextField, tr.accountBackendKey), 'pk');
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingContinue));
      await settle(tester);
      expect(find.text(tr.accountChangeBackendTitle), findsOneWidget, reason: 'it asks first');
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingContinue).last);
      await until(tester, () => sync.stage == AccountStage.signedOut);
      await settle(tester, 4);
      expect(sync.backend!.url, 'https://mine.example');
      expect(find.text(tr.accountPasswordIntro), findsOneWidget, reason: 'then the password step there');
      expect(h.profiles.map((p) => p.name), ['Mom', 'Kids']);
      await finish(tester);
    });

    for (final input in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets('${input.name} only, upright: sign in and Use the household from your account', (tester) async {
        await setUpHousehold(tester, window: const Size(1080, 2340));
        await accountHasHousehold(tester);
        await show(tester, const AccountScreen());
        await tester.enterText(find.byType(EditableText), 'sam@example.org');
        var next = find.widgetWithText(TvButton, tr.onboardingContinue);
        await tester.ensureVisible(next);
        await tester.tap(next, kind: input);
        await settle(tester, 6);
        await tester.enterText(find.byType(EditableText), FakeHouseholdApi.code);
        next = find.widgetWithText(TvButton, tr.onboardingContinue);
        await tester.ensureVisible(next);
        await tester.tap(next, kind: input);
        await until(tester, () => sync.stage == AccountStage.choosingJoin);
        await settle(tester, 2);
        expect(find.text(tr.accountJoinTitle), findsOneWidget);
        expect(find.text(tr.accountSide('Den', 3)), findsOneWidget);
        expect(find.textContaining('Mom, Kids · '), findsOneWidget, reason: 'this TV\'s side');
        final button = find.widgetWithText(TvButton, tr.accountJoinAccount);
        await tester.ensureVisible(button);
        await tester.tap(button, kind: input);
        await until(tester, () => sync.stage == AccountStage.signedIn && h.profiles.length == 1);
        expect(h.profiles.map((p) => p.name), ['Den']);
        await until(tester, () => find.text(tr.accountDevices).evaluate().isNotEmpty);
        await tester.tap(find.text(tr.accountDevices), kind: input);
        await until(tester, () => find.textContaining(tr.accountThisDevice).evaluate().isNotEmpty);
        expect(find.text('Den TV'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'nothing overflows upright');
        await finish(tester);
      });
    }

    testWidgets('Replace it with this TV\'s setup, by D-pad', (tester) async {
      await setUpHousehold(tester);
      await accountHasHousehold(tester);
      await tester.runAsync(() => sync.signedInForTest('sam@example.org'));
      await show(tester, const AccountScreen());
      expect(focused(), tr.accountJoinAccount, reason: 'the default');
      await moveTo(tester, tr.accountJoinReplace, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter);
      await until(tester, () => sync.stage == AccountStage.signedIn);
      expect(backend.live.keys.where((k) => k.startsWith('profile|')).map((k) => k.split('|')[1]),
          unorderedEquals(['mom0000000000001', 'kids000000000002']));
      await finish(tester);
    });

    testWidgets('Delete account data by D-pad: the confirmation\'s OK has the focus, not the screen behind', (tester) async {
      await setUpHousehold(tester);
      await tester.runAsync(() => sync.signedInForTest('sam@example.org'));
      await show(tester, const AccountScreen());
      await until(tester, () => focused() == tr.accountSyncNow);
      await moveTo(tester, tr.signOut, LogicalKeyboardKey.arrowDown);
      await moveTo(tester, tr.accountDelete, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.enter, 6);
      await moveTo(tester, tr.accountDelete, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter);
      await until(tester, () => find.text(tr.accountDeleted).evaluate().isNotEmpty);
      await settle(tester, 6);
      expect(find.text(tr.accountDeleted), findsOneWidget);
      expect(focused(), tr.ok, reason: 'the D-pad answers the dialog, not the screen behind it');
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(find.text(tr.accountDeleted), findsNothing);
      expect(sync.stage, AccountStage.signedOut);
      await finish(tester);
    });
  });

  test('the status messages', () {
    const own = true;
    expect(accountStatusText(const SyncStatus(phase: SyncPhase.unreachable, waiting: 3), ownBackend: own),
        'Can\'t reach the backend. 3 changes will be sent when it\'s back.');
    expect(accountStatusText(const SyncStatus(phase: SyncPhase.full, full: SyncFailure.limitFiles), ownBackend: own),
        'Your account is full: logos and files.');
    expect(accountStatusText(const SyncStatus(phase: SyncPhase.full, full: SyncFailure.limitRecords), ownBackend: own),
        'Your account is full: channels and settings.');
    expect(accountStatusText(const SyncStatus(phase: SyncPhase.needsUpdate), ownBackend: false), 'This backend needs updating.');
    expect(accountStatusText(const SyncStatus(phase: SyncPhase.needsUpdate), ownBackend: true),
        'This backend needs updating. Run supabase/deploy.sh migrations.');
    expect(accountStatusText(SyncStatus(syncedAt: DateTime.now()), ownBackend: own), 'Synced just now');
    expect(accountBackendProblem(BackendProblem.notSetUp),
        'This Supabase project isn\'t set up for Nightingale TV. SELF_HOSTING.md says how.');
    expect(accountBackendProblem(BackendProblem.unreachable), 'Couldn\'t reach a Supabase project at this address.');
    expect(accountFailureText(SyncFailure.limitDevices, ownBackend: true),
        'This account has 10 devices. Remove one in Devices first.');
  });
}
