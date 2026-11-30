// Menu → Household sync (household-sync tasks 5.2, 5.3, 5.5): every step
// with a D-pad, an air mouse and touch, upright, and the backend each kind of
// build offers.
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_scope.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/household_sync/backend.dart';
import 'package:nightingale_tv/household_sync/household_sync.dart';
import 'package:nightingale_tv/household_sync/sync_api.dart';
import 'package:nightingale_tv/household_sync/sync_engine.dart';
import 'package:nightingale_tv/household_sync/sync_texts.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/household_sync_screen.dart';
import 'package:nightingale_tv/ui/menu_screen.dart';
import 'package:nightingale_tv/ui/widgets/tv_canvas.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'backup_fixtures.dart';
import 'fake_playback.dart';
import 'fixtures.dart';
import 'household_sync/fake_household_backend.dart';

const _own = BackendConfig(url: 'https://fork.example', key: 'pk', own: false);

void main() {
  late Directory dir;
  late Household h;
  late Tuner tuner;
  late FakeHousehold backend;
  late HouseholdSync sync;

  Future<void> settle(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Mom and Kids, [watching] in front, with Household sync on the fake
  /// backend and the build's backend [build] (null: none).
  Future<void> setUpHousehold(WidgetTester tester,
      {String watching = 'Mom', BackendConfig? build = _own, Size? window, bool serverMode = false}) async {
    tester.view.physicalSize = window ?? const Size(3200, 4000);
    tester.view.devicePixelRatio = window == null ? 1 : 2.625;
    addTearDown(tester.view.reset);
    backend = FakeHousehold();
    HouseholdBackend.debugBuildBackend = () => build;
    addTearDown(() {
      HouseholdBackend.debugBuildBackend = null;
      HouseholdBackend.debugOfficialUrl = null;
      AppStorage.onWritten = null;
    });
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('nightingale_tv_hs_screen');
      await writeHousehold(dir, momAndKids(), fakeLibrary(), logos: 0);
      h = await openHousehold(dir);
      await h.select(h.profiles.firstWhere((p) => p.name == watching));
      sync = h.householdSync = HouseholdSync(
          household: h, serverMode: serverMode, apiFor: (b, store) => FakeHouseholdApi(backend)..store = store);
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
  }

  String? focused() => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TvButton>()?.label;

  bool fieldFocused(String label) =>
      FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TvTextField>()?.label == label;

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

  Future<void> type(WidgetTester tester, String text) async {
    final field = find.descendant(
        of: find.byWidgetPredicate((w) => w is TvTextField && fieldFocused(w.label)), matching: find.byType(EditableText));
    await tester.enterText(field, text);
    await settle(tester, 2);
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

  group('the menu and first run (5.3)', () {
    testWidgets('Household sync is in the menu; a kid profile asks for a grown-up\'s PIN', (tester) async {
      await setUpHousehold(tester, watching: 'Kids');
      await show(tester, const MenuScreen());
      await tester.scrollUntilVisible(find.text(tr.householdSync), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text(tr.householdSync), findsOneWidget);
      await tester.tap(find.text(tr.householdSync));
      await settle(tester);
      expect(find.text(tr.parentalControls), findsWidgets, reason: 'the PIN prompt');
      expect(find.byType(HouseholdSyncScreen), findsNothing);
      await finish(tester);
    });

    testWidgets('first run and Welcome back offer Sign in to Household sync', (tester) async {
      await setUpHousehold(tester);
      // The sign-in screen's and Welcome back's button both open the intro with
      // Sign in focused: what's stored and where, and Backend, before the email.
      await show(tester, const HouseholdSyncScreen(signIn: true));
      expect(find.text(tr.householdSyncIntroStored('fork.example')), findsOneWidget);
      expect(find.text(tr.householdSyncOptOut), findsOneWidget);
      expect(find.text(tr.householdSyncBackendIs('fork.example')), findsOneWidget);
      expect(focused(), tr.signIn);
      await press(tester, LogicalKeyboardKey.enter);
      expect(fieldFocused(tr.sharingEmailLabel), isTrue, reason: 'one press to the email');
      await finish(tester);
      final login = File('lib/ui/login_screen.dart').readAsStringSync();
      final welcome = File('lib/ui/backup_screen.dart').readAsStringSync();
      expect(login, contains('tr.householdSyncSignInTo'));
      expect(welcome, contains('tr.householdSyncSignInTo'));
    });
  });

  group('every step (5.2, 5.5)', () {
    testWidgets('D-pad only: sign in, the first upload, status, Devices and Sign out', (tester) async {
      await setUpHousehold(tester);
      await show(tester, const HouseholdSyncScreen());
      expect(find.text(tr.householdSyncIntroTitle), findsOneWidget);
      expect(find.text(tr.householdSyncIntroStored('fork.example')), findsOneWidget, reason: 'where it\'s stored');
      expect(focused(), tr.signIn);
      await press(tester, LogicalKeyboardKey.enter);
      expect(fieldFocused(tr.sharingEmailLabel), isTrue);
      await type(tester, 'sam@example.org');
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(focused(), tr.sharingSendCode);
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(fieldFocused(tr.sharingCodeLabel), isTrue);
      await type(tester, '000000');
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(focused(), tr.signIn);
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(find.text(tr.sharingWrongCode), findsOneWidget);
      await tester.tap(find.byType(EditableText));
      await settle(tester, 2);
      await type(tester, FakeHouseholdApi.code);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter);
      await until(tester, () => sync.stage == HouseholdSyncStage.signedIn && focused() == tr.householdSyncSyncNow);
      // Signed in: the household went up.
      expect(sync.stage, HouseholdSyncStage.signedIn);
      expect(backend.live.keys.where((k) => k.startsWith('profile|')), hasLength(2));
      expect(find.text(tr.householdSyncSignedInAs('sam@example.org')), findsOneWidget);
      expect(focused(), tr.householdSyncSyncNow);
      await moveTo(tester, tr.householdSyncDevices, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(find.textContaining(tr.householdSyncThisDevice), findsOneWidget);
      expect(focused(), tr.remove);
      await moveTo(tester, tr.back, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter);
      await moveTo(tester, tr.signOut, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.text(tr.householdSyncSignOutTitle), findsOneWidget);
      await moveTo(tester, tr.signOut, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.enter);
      await until(tester, () => sync.stage == HouseholdSyncStage.signedOut);
      expect(sync.stage, HouseholdSyncStage.signedOut);
      expect(h.profiles.map((p) => p.name), ['Mom', 'Kids'], reason: 'the setup stays');
      expect(backend.devices, isEmpty, reason: 'this device left Devices');
      await finish(tester);
    });

    for (final input in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets('${input.name} only, upright: sign in and Use the household from your account', (tester) async {
        await setUpHousehold(tester, window: const Size(1080, 2340));
        await accountHasHousehold(tester);
        await show(tester, const HouseholdSyncScreen());
        await tester.tap(find.text(tr.signIn), kind: input);
        await settle(tester);
        await tester.enterText(find.byType(EditableText), 'sam@example.org');
        await tester.tap(find.text(tr.sharingSendCode), kind: input);
        await settle(tester, 6);
        await tester.enterText(find.byType(EditableText), FakeHouseholdApi.code);
        await tester.tap(find.text(tr.signIn), kind: input);
        await until(tester, () => sync.stage == HouseholdSyncStage.choosingJoin);
        await settle(tester, 2);
        // This device has its own setup: the choice, naming both sides.
        expect(find.text(tr.householdSyncJoinTitle), findsOneWidget);
        expect(find.text(tr.householdSyncSide('Den', 3)), findsOneWidget);
        expect(find.textContaining('Mom, Kids · '), findsOneWidget, reason: 'this TV\'s side');
        final button = find.widgetWithText(TvButton, tr.householdSyncJoinAccount);
        await tester.ensureVisible(button);
        await tester.tap(button, kind: input);
        await until(tester, () => sync.stage == HouseholdSyncStage.signedIn && h.profiles.length == 1);
        expect(sync.stage, HouseholdSyncStage.signedIn);
        expect(h.profiles.map((p) => p.name), ['Den']);
        // Devices: this device and the Den TV, this one first.
        await until(tester, () => find.text(tr.householdSyncDevices).evaluate().isNotEmpty);
        await tester.tap(find.text(tr.householdSyncDevices), kind: input);
        await until(tester, () => find.textContaining(tr.householdSyncThisDevice).evaluate().isNotEmpty);
        expect(find.textContaining(tr.householdSyncThisDevice), findsOneWidget);
        expect(find.text('Den TV'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'nothing overflows upright');
        await finish(tester);
      });
    }

    testWidgets('Replace it with this TV\'s setup, by D-pad', (tester) async {
      await setUpHousehold(tester);
      await accountHasHousehold(tester);
      await tester.runAsync(() => sync.signedInForTest('sam@example.org'));
      await show(tester, const HouseholdSyncScreen());
      expect(focused(), tr.householdSyncJoinAccount, reason: 'the default');
      await moveTo(tester, tr.householdSyncJoinReplace, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter);
      await until(tester, () => sync.stage == HouseholdSyncStage.signedIn);
      expect(sync.stage, HouseholdSyncStage.signedIn);
      expect(backend.live.keys.where((k) => k.startsWith('profile|')).map((k) => k.split('|')[1]),
          unorderedEquals(['mom0000000000001', 'kids000000000002']));
      await finish(tester);
    });
  });

  group('the backend each build offers (5.5)', () {
    testWidgets('Delete household data by D-pad: the confirmation\'s OK has the focus, not the screen behind', (tester) async {
      await setUpHousehold(tester);
      await tester.runAsync(() => sync.signedInForTest('sam@example.org'));
      await show(tester, const HouseholdSyncScreen());
      await until(tester, () => focused() == tr.householdSyncSyncNow);
      await moveTo(tester, tr.signOut, LogicalKeyboardKey.arrowDown);
      await moveTo(tester, tr.householdSyncDelete, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.enter, 6);
      // The confirmation's long action wraps below Cancel in this window.
      await moveTo(tester, tr.householdSyncDelete, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter);
      await until(tester, () => find.text(tr.householdSyncDeleted).evaluate().isNotEmpty);
      await settle(tester, 6);
      expect(find.text(tr.householdSyncDeleted), findsOneWidget);
      expect(focused(), tr.ok, reason: 'the D-pad answers the dialog, not the screen behind it');
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(find.text(tr.householdSyncDeleted), findsNothing);
      expect(sync.stage, HouseholdSyncStage.signedOut);
      await finish(tester);
    });

    testWidgets('a code asked for too soon says "Too many tries", and the email step stays', (tester) async {
      await setUpHousehold(tester);
      await show(tester, const HouseholdSyncScreen());
      await press(tester, LogicalKeyboardKey.enter);
      await type(tester, 'sam@example.org');
      backend.sendCodeFails = SyncFailure.tooManyTries;
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(find.text(tr.sharingTooManyTries), findsOneWidget);
      expect(find.text(tr.householdSyncUnreachable), findsNothing);
      expect(fieldFocused(tr.sharingCodeLabel), isFalse, reason: 'still on the email step');
      await finish(tester);
    });

    testWidgets('an official release: Nightingale TV\'s backend, and Use my own backend', (tester) async {
      await setUpHousehold(tester);
      HouseholdBackend.debugOfficialUrl = _own.url;
      await show(tester, const HouseholdSyncScreen());
      expect(find.text(tr.householdSyncBackendIs(tr.householdSyncOfficialBackend)), findsOneWidget);
      await tester.tap(find.text(tr.householdSyncBackendIs(tr.householdSyncOfficialBackend)));
      await settle(tester);
      expect(find.text(tr.householdSyncUseOwnBackend), findsOneWidget);
      expect(fieldFocused(tr.householdSyncBackendAddress), isTrue);
      await finish(tester);
    });

    testWidgets('a source release with its own sharing.env: that backend, by its address', (tester) async {
      await setUpHousehold(tester);
      await show(tester, const HouseholdSyncScreen());
      expect(find.text(tr.householdSyncBackendIs('fork.example')), findsOneWidget);
      await finish(tester);
    });

    for (final (what, server) in [('a release without sharing.env, or a debug build', false), ('server mode', true)]) {
      testWidgets('$what: only Use my own backend', (tester) async {
        await setUpHousehold(tester, build: null, serverMode: server);
        await show(tester, const HouseholdSyncScreen());
        expect(find.text(tr.householdSyncNoBackend), findsOneWidget);
        expect(focused(), tr.householdSyncUseOwnBackend);
        expect(find.text(tr.signIn), findsNothing, reason: 'no sign-in before a backend');
        await press(tester, LogicalKeyboardKey.enter);
        expect(fieldFocused(tr.householdSyncBackendAddress), isTrue);
        await finish(tester);
      });
    }

    testWidgets('a secret key is refused; Use your phone or computer shows a code to scan', (tester) async {
      await setUpHousehold(tester, build: null);
      await show(tester, const HouseholdSyncScreen(signIn: true));
      await type(tester, 'https://mine.supabase.co');
      await press(tester, LogicalKeyboardKey.arrowDown);
      await type(tester, 'sb_secret_abcdef');
      await moveTo(tester, tr.householdSyncCheckBackend, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(find.text(tr.householdSyncSecretKey), findsOneWidget);
      expect(await tester.runAsync(() => HouseholdBackend.own(h.root)), isNull, reason: 'nothing kept');
      await moveTo(tester, tr.useYourPhone, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(find.byType(QrImageView), findsOneWidget);
      await press(tester, LogicalKeyboardKey.enter, 4);
      await finish(tester);
    });
  });

  test('the status messages', () {
    const own = true;
    expect(householdSyncStatusText(const SyncStatus(phase: SyncPhase.unreachable, waiting: 3), ownBackend: own),
        'Can\'t reach the backend. 3 changes will be sent when it\'s back.');
    expect(householdSyncStatusText(const SyncStatus(phase: SyncPhase.full, full: SyncFailure.limitFiles), ownBackend: own),
        'Household sync is full: logos and files.');
    expect(householdSyncStatusText(const SyncStatus(phase: SyncPhase.full, full: SyncFailure.limitRecords), ownBackend: own),
        'Household sync is full: channels and settings.');
    expect(householdSyncStatusText(const SyncStatus(phase: SyncPhase.needsUpdate), ownBackend: false), 'This backend needs updating.');
    expect(householdSyncStatusText(const SyncStatus(phase: SyncPhase.needsUpdate), ownBackend: true),
        'This backend needs updating. Run supabase/deploy.sh migrations.');
    expect(householdSyncStatusText(SyncStatus(syncedAt: DateTime.now()), ownBackend: own), 'Synced just now');
    expect(householdSyncBackendProblem(BackendProblem.notSetUp), 'This backend isn\'t set up for Household sync. SELF_HOSTING.md says how.');
    expect(householdSyncBackendProblem(BackendProblem.unreachable), 'Couldn\'t reach a Supabase project at this address.');
  });
}
