// The onboarding modal and its gate (account tasks 4.4–4.6): which screens
// each kind of build shows, Skip, the switch link, the email-and-code and the
// password paths, joining, the gate before Welcome back and the server step,
// Play's mandatory sign-in, the offline message, and every input upright.
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/account/account.dart';
import 'package:nightingale_tv/account/account_build.dart';
import 'package:nightingale_tv/account/backend.dart';
import 'package:nightingale_tv/account/sync_api.dart';
import 'package:nightingale_tv/app_scope.dart';
import 'package:nightingale_tv/backup/backup_archive.dart';
import 'package:nightingale_tv/backup/backup_store.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/main.dart' show NightingaleTvApp;
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/ui/login_screen.dart';
import 'package:nightingale_tv/platform/install_info.dart';
import 'package:nightingale_tv/platform/platform_info.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/account/account_gate.dart';
import 'package:nightingale_tv/ui/account/onboarding_modal.dart';
import 'package:nightingale_tv/ui/widgets/tv_canvas.dart';
import 'package:nightingale_tv/ui/widgets/settings_rows.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import '../backup_fixtures.dart';
import '../fake_playback.dart';
import '../fixtures.dart';
import 'fake_household_backend.dart';

/// Nightingale TV's backend, as the build's (play and official builds).
const _official = BackendConfig(url: 'https://official.example', key: 'pk', own: false);

/// The user's own Supabase project.
const _mine = 'https://mine.example';

void main() {
  late Directory dir;
  late Household h;
  late FakeHousehold backend;
  late Account account;

  Future<void> settle(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> until(WidgetTester tester, bool Function() done, {int max = 150}) async {
    for (var i = 0; i < max && !done(); i++) {
      await settle(tester, 1);
    }
  }

  String? focused() => (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TvButton>()?.label ?? FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<SettingsRow>()?.label);

  String? focusedField() => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TvTextField>()?.label;

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key, [int rounds = 3]) async {
    await tester.sendKeyEvent(key);
    await settle(tester, rounds);
  }

  /// Presses [key] until the field [label] has the focus.
  Future<void> toField(WidgetTester tester, String label, LogicalKeyboardKey key, {int max = 20}) async {
    for (var i = 0; i < max && focusedField() != label; i++) {
      await press(tester, key, 1);
    }
    expect(focusedField(), label);
  }

  Future<void> toButton(WidgetTester tester, String label, LogicalKeyboardKey key, {int max = 20}) async {
    for (var i = 0; i < max && focused() != label; i++) {
      await press(tester, key, 1);
    }
    expect(focused(), label);
  }

  Future<void> type(WidgetTester tester, String text) async {
    final field = find.descendant(
        of: find.byWidgetPredicate((w) => w is TvTextField && w.label == focusedField()), matching: find.byType(EditableText));
    await tester.enterText(field, text);
    await settle(tester, 2);
  }

  /// A device with [profiles] (none: a new install) and Account for [kind] on
  /// the fake backend.
  Future<void> setUp(WidgetTester tester,
      {required AccountBuild kind, bool profiles = true, Size? window, bool onboardingAnswered = false}) async {
    tester.view.physicalSize = window ?? const Size(1920, 1080);
    tester.view.devicePixelRatio = window == null ? 1 : 2.625;
    addTearDown(tester.view.reset);
    backend = FakeHousehold();
    AccountBackend.debugBuildBackend = () => kind == AccountBuild.own ? null : _official;
    AccountBackend.debugOfficialUrl = _official.url;
    AccountBackend.debugCheck = (url, key) async => url == _mine ? null : BackendProblem.unreachable;
    addTearDown(() {
      AccountBackend.debugBuildBackend = null;
      AccountBackend.debugOfficialUrl = null;
      AccountBackend.debugCheck = null;
      AppStorage.onWritten = null;
    });
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('nightingale_tv_onboarding');
      if (profiles) await writeHousehold(dir, momAndKids(), fakeLibrary(), logos: 0);
      if (onboardingAnswered) {
        await Directory('${dir.path}/account').create();
        await File('${dir.path}/account/onboarding.json').writeAsString('{"answered":true}');
      }
      h = await openHousehold(dir);
      account = h.account = Account(household: h, kind: kind, apiFor: (b, store) => FakeHouseholdApi(backend)..store = store);
      await account.load();
    });
    final hh = h, d = dir;
    addTearDown(() => tester.runAsync(() async {
          await hh.account?.engine?.close();
          hh.leave();
          hh.backups?.dispose();
          await AppStorage.flushAll();
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await d.delete(recursive: true);
        }));
    // Registered last, so it runs first (tear-downs run in reverse).
    addTearDown(() async {
      // Writes started under the test's clock finish only while it's pumped,
      // also after a failure.
      await tester.pumpWidget(const SizedBox());
      for (var i = 0; i < 200 && AppStorage.writesPending; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
  }

  /// The gate in front of a stand-in home.
  Future<void> showGate(WidgetTester tester) async {
    await tester.pumpWidget(HouseholdScope(
      household: h,
      child: MaterialApp(
        theme: GuideTheme.cableGuide.toThemeData(),
        builder: (context, child) => TvCanvas(child: child!),
        home: AccountGate(account: account, loading: const Text('LOADING'), child: const Text('HOME')),
      ),
    ));
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await account.engine?.close();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    // Writes started under the test's clock finish only while it's pumped.
    for (var i = 0; i < 200 && AppStorage.writesPending; i++) {
      await settle(tester, 1);
    }
    expect(AppStorage.writesPending, isFalse, reason: 'every write finished');
  }

  /// Down to the footer, then along it to Continue.
  Future<void> toContinue(WidgetTester tester) async {
    for (var i = 0; i < 20 && focused() != tr.onboardingContinue; i++) {
      final f = focused();
      final inFooter = f == tr.onboardingSkip || f == tr.accountUseOwnBackend || f == tr.accountUseOfficial;
      await press(tester, inFooter ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowDown, 1);
    }
    expect(focused(), tr.onboardingContinue);
  }

  bool shows(String text) => find.text(text).evaluate().isNotEmpty;
  bool hasButton(String label) => find.widgetWithText(TvButton, label).evaluate().isNotEmpty;

  group('which screens each kind of build shows (4.6)', () {
    testWidgets('play: the Sign in screen only, no Skip, no way to Your own Supabase', (tester) async {
      await setUp(tester, kind: AccountBuild.play);
      await showGate(tester);
      expect(find.byType(OnboardingModal), findsOneWidget);
      expect(shows(tr.accountSignInTitle), isTrue);
      expect(shows(tr.accountStoredOfficial), isTrue);
      expect(shows(tr.accountFeatureEverywhere), isTrue);
      expect(hasButton(tr.onboardingSkip), isFalse);
      expect(hasButton(tr.accountUseOwnBackend), isFalse);
      expect(shows(tr.accountOptOut), isFalse, reason: 'signing in is mandatory');
      expect(focused(), tr.onboardingContinue, reason: 'Continue has the focus');
      await finish(tester);
    });

    testWidgets('official: Sign in first, Use your own Supabase, and Skip', (tester) async {
      await setUp(tester, kind: AccountBuild.official);
      await showGate(tester);
      expect(shows(tr.accountSignInTitle), isTrue);
      expect(hasButton(tr.onboardingSkip), isTrue);
      expect(hasButton(tr.accountUseOwnBackend), isTrue);
      await tester.tap(find.widgetWithText(TvButton, tr.accountUseOwnBackend));
      await settle(tester);
      expect(shows(tr.accountBackendTitle), isTrue);
      expect(shows(tr.accountStoredOwn), isTrue);
      expect(shows(tr.accountFeatureEverywhere), isTrue, reason: 'the same features on both screens');
      expect(hasButton(tr.accountUseOfficial), isTrue, reason: 'and back');
      await finish(tester);
    });

    testWidgets('own (Docker server, source builds): Your own Supabase only, with Skip', (tester) async {
      await setUp(tester, kind: AccountBuild.own);
      await showGate(tester);
      expect(shows(tr.accountBackendTitle), isTrue);
      expect(shows(tr.accountSignInTitle), isFalse);
      expect(hasButton(tr.onboardingSkip), isTrue);
      expect(hasButton(tr.accountUseOfficial), isFalse);
      expect(hasButton(tr.accountUseOwnBackend), isFalse);
      await finish(tester);
    });

    testWidgets('a source build\'s own sharing.env fills in Your own Supabase', (tester) async {
      await setUp(tester, kind: AccountBuild.own);
      AccountBackend.debugBuildBackend = () => const BackendConfig(url: 'https://fork.example', key: 'fork-pk', own: false);
      await showGate(tester);
      expect(find.text('https://fork.example'), findsOneWidget);
      expect(find.text('fork-pk'), findsOneWidget);
      expect(await tester.runAsync(() => AccountBackend.own(h.root)), isNull, reason: 'nothing kept until Continue');
      await finish(tester);
    });
  });

  group('Skip (4.6)', () {
    testWidgets('Skip closes the modal, sends nothing, and the modal doesn\'t come back', (tester) async {
      await setUp(tester, kind: AccountBuild.official);
      await showGate(tester);
      await toButton(tester, tr.onboardingSkip, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(shows('HOME'), isTrue);
      expect(backend.calls, isEmpty, reason: 'no request to any account backend');
      await settle(tester, 4);
      expect(await tester.runAsync(() => File('${dir.path}/account/onboarding.json').exists()), isTrue);
      await finish(tester);
      // The next start.
      await tester.runAsync(() async {
        account.dispose();
        account = h.account = Account(household: h, kind: AccountBuild.official, apiFor: (b, s) => FakeHouseholdApi(backend));
        await account.load();
      });
      await showGate(tester);
      expect(shows('HOME'), isTrue);
      await finish(tester);
    });

    testWidgets('an existing install that isn\'t signed in sees it once', (tester) async {
      await setUp(tester, kind: AccountBuild.official);
      expect(account.onboardingDue, isTrue, reason: 'never answered: shown on this version\'s first start');
      await tester.runAsync(account.skipOnboarding);
      expect(account.onboardingDue, isFalse);
      await setUp(tester, kind: AccountBuild.own, onboardingAnswered: true);
      expect(account.onboardingDue, isFalse);
    });
  });

  group('signing in from the modal (4.6)', () {
    testWidgets('official, by D-pad: email, Continue, code, Continue; the modal closes', (tester) async {
      await setUp(tester, kind: AccountBuild.official);
      await showGate(tester);
      expect(focused(), tr.onboardingContinue);
      await toField(tester, tr.sharingEmailLabel, LogicalKeyboardKey.arrowUp);
      await type(tester, 'sam@example.org');
      await toContinue(tester);
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(shows(tr.sharingCodeSent('sam@example.org')), isTrue);
      expect(find.widgetWithText(TvTextField, tr.accountPassword), findsNothing, reason: 'never a password here');
      expect(focused(), tr.onboardingContinue);
      await toField(tester, tr.sharingCodeLabel, LogicalKeyboardKey.arrowUp);
      await type(tester, '000000');
      await toContinue(tester);
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(shows(tr.sharingWrongCode), isTrue);
      await toField(tester, tr.sharingCodeLabel, LogicalKeyboardKey.arrowUp);
      await type(tester, FakeHouseholdApi.code);
      await toContinue(tester);
      await press(tester, LogicalKeyboardKey.enter);
      await until(tester, () => shows('HOME'));
      expect(account.stage, AccountStage.signedIn);
      expect(shows('HOME'), isTrue);
      expect(backend.calls, contains('verifyCode'));
      expect(backend.calls, isNot(contains('signInWithPassword')));
      await finish(tester);
    });

    testWidgets('Back on the code step goes to the email step', (tester) async {
      await setUp(tester, kind: AccountBuild.official);
      await showGate(tester);
      await toField(tester, tr.sharingEmailLabel, LogicalKeyboardKey.arrowUp);
      await type(tester, 'sam@example.org');
      await toContinue(tester);
      await press(tester, LogicalKeyboardKey.enter, 6);
      expect(shows(tr.sharingCodeSent('sam@example.org')), isTrue);
      await press(tester, LogicalKeyboardKey.escape);
      expect(shows(tr.accountFeatureEverywhere), isTrue, reason: 'the first step again');
      await finish(tester);
    });

    testWidgets('a device with its own setup is asked the join choice before the modal closes', (tester) async {
      await setUp(tester, kind: AccountBuild.official);
      await tester.runAsync(() async {
        final other = FakeHouseholdApi(backend);
        await other.register(device: '00000000-0000-4000-8000-0000000000ff', name: 'Den TV', kind: 'tv');
        await other.push('00000000-0000-4000-8000-0000000000ff', [
          SyncChange(
              kind: 'profile',
              key: 'den0000000000009',
              data: {'id': 'den0000000000009', 'name': 'Den', 'kind': 'adult', 'color': 3},
              madeAt: DateTime.now()),
        ]);
      });
      await showGate(tester);
      await tester.enterText(find.byType(EditableText), 'sam@example.org');
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingContinue));
      await settle(tester, 6);
      await tester.enterText(find.byType(EditableText), FakeHouseholdApi.code);
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingContinue));
      await until(tester, () => account.stage == AccountStage.choosingJoin);
      await settle(tester, 2);
      expect(shows(tr.accountJoinTitle), isTrue);
      expect(shows('HOME'), isFalse);
      expect(focused(), tr.accountJoinAccount, reason: 'the default');
      await press(tester, LogicalKeyboardKey.enter);
      await until(tester, () => shows('HOME'));
      expect(h.profiles.map((p) => p.name), ['Den']);
      expect((await tester.runAsync(() => h.backups!.store.undo()))!.reason, BackupReason.beforeJoining);
      await finish(tester);
    });

    testWidgets('a new device takes the account\'s household without asking', (tester) async {
      await setUp(tester, kind: AccountBuild.play, profiles: false);
      await tester.runAsync(() async {
        final other = FakeHouseholdApi(backend);
        await other.register(device: '00000000-0000-4000-8000-0000000000ff', name: 'Den TV', kind: 'tv');
        await other.push('00000000-0000-4000-8000-0000000000ff', [
          SyncChange(
              kind: 'profile',
              key: 'den0000000000009',
              data: {'id': 'den0000000000009', 'name': 'Den', 'kind': 'adult', 'color': 3},
              madeAt: DateTime.now()),
        ]);
      });
      await showGate(tester);
      await tester.enterText(find.byType(EditableText), 'sam@example.org');
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingContinue));
      await settle(tester, 6);
      await tester.enterText(find.byType(EditableText), FakeHouseholdApi.code);
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingContinue));
      await until(tester, () => shows('HOME'));
      expect(h.profiles.map((p) => p.name), ['Den']);
      expect(await tester.runAsync(() => h.backups!.store.undo()), isNull, reason: 'no undo point on a new device');
      await finish(tester);
    });
  });

  group('password sign-in on your own Supabase (4.6)', () {
    Future<void> toPassword(WidgetTester tester) async {
      await showGate(tester);
      await tester.enterText(find.widgetWithText(TvTextField, tr.accountBackendAddress), _mine);
      await tester.enterText(find.widgetWithText(TvTextField, tr.accountBackendKey), 'sb_publishable_mine');
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingContinue));
      await until(tester, () => shows(tr.accountPasswordIntro));
      expect(shows(tr.accountPasswordIntro), isTrue);
    }

    Future<void> fill(WidgetTester tester, String email, String password, [String? again]) async {
      await tester.enterText(find.widgetWithText(TvTextField, tr.sharingEmailLabel), email);
      await tester.enterText(find.widgetWithText(TvTextField, tr.accountPassword), password);
      if (again != null) await tester.enterText(find.widgetWithText(TvTextField, tr.accountPasswordAgain), again);
      await settle(tester, 2);
    }

    testWidgets('Create account, then a second device signs in to the same household; no code step ever', (tester) async {
      await setUp(tester, kind: AccountBuild.own);
      await toPassword(tester);
      expect(find.widgetWithText(TvTextField, tr.sharingCodeLabel), findsNothing);
      expect(find.widgetWithText(TvTextField, tr.accountPasswordAgain), findsNothing, reason: 'Sign in is the default');
      await tester.tap(find.widgetWithText(TvButton, tr.accountCreate));
      await settle(tester);
      expect(find.widgetWithText(TvTextField, tr.accountPasswordAgain), findsOneWidget);
      // Too short, then two different passwords.
      await fill(tester, 'sam@example.org', 'seven77', 'seven77');
      await tester.tap(find.widgetWithText(TvButton, tr.accountCreate).last);
      await settle(tester);
      expect(shows(tr.accountWeakPassword), isTrue);
      expect(backend.passwords, isEmpty, reason: 'no account made');
      await fill(tester, 'sam@example.org', 'long enough', 'long enougH');
      await tester.tap(find.widgetWithText(TvButton, tr.accountCreate).last);
      await settle(tester);
      expect(shows(tr.accountPasswordsDiffer), isTrue);
      await fill(tester, 'sam@example.org', 'long enough', 'long enough');
      await tester.tap(find.widgetWithText(TvButton, tr.accountCreate).last);
      await until(tester, () => shows('HOME'));
      expect(account.stage, AccountStage.signedIn);
      expect(backend.calls, isNot(contains('sendCode')), reason: 'no email is sent');
      final shared = backend;
      await finish(tester);

      // A second device: the same email and password, the same household.
      await setUp(tester, kind: AccountBuild.own, profiles: false);
      await tester.runAsync(() async {
        account.dispose();
        account = h.account = Account(household: h, kind: AccountBuild.own, apiFor: (b, s) => FakeHouseholdApi(shared)..store = s);
        await account.load();
      });
      backend = shared;
      await toPassword(tester);
      await fill(tester, 'sam@example.org', 'long enough');
      await tester.tap(find.widgetWithText(TvButton, tr.signIn));
      await until(tester, () => shows('HOME'), max: 600);
      expect(account.stage, AccountStage.signedIn);
      expect(shared.devices, hasLength(2), reason: 'both devices of the same household');
      expect(h.profiles.map((p) => p.name), ['Mom', 'Kids'], reason: 'the new device took the household');
      expect(shared.calls, isNot(contains('sendCode')), reason: 'no email was sent');
      await finish(tester);
    });

    testWidgets('the error messages, and Forgot your password?', (tester) async {
      await setUp(tester, kind: AccountBuild.own);
      backend.passwords['sam@example.org'] = 'the right one';
      await toPassword(tester);
      await fill(tester, 'sam@example.org', 'the wrong one');
      await tester.tap(find.widgetWithText(TvButton, tr.signIn));
      await settle(tester, 6);
      expect(shows(tr.accountWrongPassword), isTrue);
      await tester.tap(find.widgetWithText(TvButton, tr.accountForgot));
      await settle(tester);
      expect(shows(tr.accountForgotBody), isTrue);
      expect(backend.calls.where((c) => c != 'signInWithPassword'), isEmpty, reason: 'Forgot your password? sends nothing');
      // The email already has an account.
      await tester.tap(find.widgetWithText(TvButton, tr.accountCreate));
      await settle(tester);
      await fill(tester, 'sam@example.org', 'a new password', 'a new password');
      await tester.tap(find.widgetWithText(TvButton, tr.accountCreate).last);
      await settle(tester, 6);
      expect(shows(tr.accountEmailTaken), isTrue);
      expect(find.widgetWithText(TvTextField, tr.accountPasswordAgain), findsNothing, reason: 'back to Sign in');
      // A project that still confirms emails.
      backend.confirmsEmails = true;
      await tester.tap(find.widgetWithText(TvButton, tr.accountCreate));
      await settle(tester);
      await fill(tester, 'kim@example.org', 'kims password', 'kims password');
      await tester.tap(find.widgetWithText(TvButton, tr.accountCreate).last);
      await settle(tester, 6);
      expect(shows(tr.accountConfirmEmail), isTrue);
      expect(account.stage, isNot(AccountStage.signedIn));
      // Then signing in, once confirmed.
      await fill(tester, 'kim@example.org', 'kims password');
      await tester.tap(find.widgetWithText(TvButton, tr.signIn));
      await until(tester, () => shows('HOME'));
      expect(account.stage, AccountStage.signedIn);
      await finish(tester);
    });

    test('a password is never used on Nightingale TV\'s backend, nor a code on an own one', () async {
      final dir = await Directory.systemTemp.createTemp('nightingale_tv_methods');
      addTearDown(() => dir.delete(recursive: true));
      AccountBackend.debugBuildBackend = () => _official;
      AccountBackend.debugOfficialUrl = _official.url;
      addTearDown(() {
        AccountBackend.debugBuildBackend = null;
        AccountBackend.debugOfficialUrl = null;
      });
      final h = await openHousehold(dir);
      final fake = FakeHousehold();
      final a = Account(household: h, kind: AccountBuild.official, apiFor: (b, s) => FakeHouseholdApi(fake)..store = s);
      await a.load();
      expect(a.usesPassword, isFalse);
      expect(() => a.signInWithPassword('sam@example.org', 'whatever1'), throwsStateError);
      await AccountBackend.keepOwn(h.root, const BackendConfig(url: _mine, key: 'pk', own: true));
      final b = Account(household: h, kind: AccountBuild.official, apiFor: (b, s) => FakeHouseholdApi(fake)..store = s);
      await b.load();
      expect(b.usesPassword, isTrue);
      expect(() => b.sendCode('sam@example.org'), throwsStateError);
      expect(fake.calls, isEmpty);
      h.leave();
      await AppStorage.flushAll();
    });
  });

  group('Play: signing in is mandatory (4.6)', () {
    testWidgets('sign-out, Delete account data, removal and a refused refresh bring the modal back', (tester) async {
      await setUp(tester, kind: AccountBuild.play);
      for (final leave in <String, Future<void> Function()>{
        'sign out': () => account.signOut(),
        'delete': () => account.deleteAccountData(),
        'removed': () async => account.signedOut(SyncFailure.deviceRemoved),
        'refused refresh': () async => account.signedOut(SyncFailure.signedOut),
      }.entries) {
        // A new account each time, so this device's setup goes up as the first.
        backend = FakeHousehold();
        await tester.runAsync(() => account.signedInForTest('sam@example.org'));
        expect(account.onboardingDue, isFalse, reason: leave.key);
        await tester.runAsync(() async {
          await leave.value();
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        expect(account.stage, AccountStage.signedOut, reason: leave.key);
        expect(account.onboardingDue, isTrue, reason: '${leave.key} brings the modal back');
        expect(h.profiles.map((p) => p.name), ['Mom', 'Kids'], reason: 'the setup stays');
      }
      await showGate(tester);
      expect(find.byType(OnboardingModal), findsOneWidget);
      expect(hasButton(tr.onboardingSkip), isFalse);
      await finish(tester);
    });

    testWidgets('no internet: the offline message and Try again, and the modal stays', (tester) async {
      await setUp(tester, kind: AccountBuild.play);
      backend.sendCodeFails = SyncFailure.unreachable;
      await showGate(tester);
      await tester.enterText(find.byType(EditableText), 'sam@example.org');
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingContinue));
      await settle(tester, 6);
      expect(shows(tr.accountOffline), isTrue);
      expect(hasButton(tr.onboardingTryAgain), isTrue);
      expect(find.byType(OnboardingModal), findsOneWidget);
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingTryAgain));
      await settle(tester, 6);
      expect(shows(tr.sharingCodeSent('sam@example.org')), isTrue, reason: 'it worked the second time');
      await finish(tester);
    });

    test('an own build refuses Nightingale TV\'s backend typed as its own, before any request', () async {
      final dir = await Directory.systemTemp.createTemp('nightingale_tv_own_official');
      addTearDown(() => dir.delete(recursive: true));
      AccountBackend.debugOfficialUrl = _official.url;
      var checked = false;
      AccountBackend.debugCheck = (url, key) async {
        checked = true;
        return null;
      };
      addTearDown(() {
        AccountBackend.debugOfficialUrl = null;
        AccountBackend.debugCheck = null;
      });
      final h = await openHousehold(dir);
      final fake = FakeHousehold();
      final a = Account(household: h, kind: AccountBuild.own, apiFor: (b, s) => FakeHouseholdApi(fake));
      await a.load();
      expect(await a.useOwnBackend(_official.url, 'pk'), BackendProblem.official);
      expect(checked, isFalse, reason: 'no request');
      expect(await AccountBackend.own(h.root), isNull);
      h.leave();
      await AppStorage.flushAll();
    });

    test('Play never reads backend.json', () async {
      final dir = await Directory.systemTemp.createTemp('nightingale_tv_play_backend');
      addTearDown(() => dir.delete(recursive: true));
      final root = await AppStorage.at(dir);
      AccountBackend.debugBuildBackend = () => _official;
      addTearDown(() => AccountBackend.debugBuildBackend = null);
      await AccountBackend.keepOwn(root, const BackendConfig(url: _mine, key: 'pk', own: true));
      expect(await AccountBackend.resolve(root, AccountBuild.play), _official);
      expect((await AccountBackend.resolve(root, AccountBuild.official))!.url, _mine);
      expect((await AccountBackend.resolve(root, AccountBuild.own))!.url, _mine);
      await AccountBackend.forgetOwn(root);
      expect(await AccountBackend.resolve(root, AccountBuild.own), isNull, reason: 'own builds never use the build\'s');
    });
  });

  group('the gate in the app (4.6)', () {
    testWidgets('a new install: the modal first, and Skip leads to the server step', (tester) async {
      await setUp(tester, kind: AccountBuild.official, profiles: false);
      expect(h.firstRun, isTrue);
      final tuner = Tuner(h.app!, player: FakePlayer([]));
      addTearDown(tuner.dispose);
      await tester.pumpWidget(MaterialApp(
        theme: GuideTheme.cableGuide.toThemeData(),
        builder: (context, child) => TvCanvas(child: child!),
        home: HouseholdScope(
            household: h,
            child: AppScope(
                app: h.app!,
                tuner: tuner,
                child: AccountGate(account: account, loading: const SizedBox(), child: const LoginScreen()))),
      ));
      await settle(tester);
      expect(find.byType(OnboardingModal), findsOneWidget);
      expect(find.widgetWithText(TvButton, 'Restore from a backup'), findsNothing);
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingSkip));
      await settle(tester, 10);
      expect(find.byType(OnboardingModal), findsNothing);
      expect(find.widgetWithText(TvButton, 'Restore from a backup'), findsOneWidget, reason: 'the server step');
      await finish(tester);
    });

    test('the app puts the gate around every home, outside the Play trial\'s gate', () {
      final main = File('lib/main.dart').readAsStringSync();
      final gate = main.indexOf('home: AccountGate(');
      expect(gate, greaterThan(0));
      expect(main.indexOf('child: UnlockGate(household: widget.household, child: widget.home)', gate), greaterThan(gate));
    });

    testWidgets('an automatic backup found: the modal first, and Skip leads to Welcome back', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      backend = FakeHousehold();
      AccountBackend.debugBuildBackend = () => _official;
      AccountBackend.debugOfficialUrl = _official.url;
      addTearDown(() {
        AccountBackend.debugBuildBackend = null;
        AccountBackend.debugOfficialUrl = null;
      });
      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp('nightingale_tv_onboarding_welcome');
        final old = await Directory('${dir.path}/old').create();
        await writeHousehold(old, momAndKids(), fakeLibrary());
        final bytes = (await (await openHousehold(old, start: false)).backups!.build(BackupReason.daily)).bytes;
        final fresh = await Directory('${dir.path}/fresh').create();
        await BackupStore(Directory('${fresh.path}/backups')).writeLatest(bytes);
        h = await openHousehold(fresh);
        account = h.account = Account(household: h, kind: AccountBuild.official, apiFor: (b, s) => FakeHouseholdApi(backend));
        await account.load();
      });
      addTearDown(() => tester.runAsync(() async {
            await AppStorage.flushAll();
            await dir.delete(recursive: true);
          }));
      expect(h.welcomeBack, isNotNull);
      await tester.pumpWidget(NightingaleTvApp(household: h));
      await settle(tester);
      expect(find.byType(OnboardingModal), findsOneWidget);
      expect(find.text('Welcome back'), findsNothing);
      await tester.tap(find.widgetWithText(TvButton, tr.onboardingSkip));
      await settle(tester, 10);
      expect(find.text('Welcome back'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await settle(tester, 2);
    });
  });

  group('every input, upright (4.6)', () {
    for (final input in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets('${input.name}: every step, Continue and Skip on a phone', (tester) async {
        await setUp(tester, kind: AccountBuild.official, window: const Size(1080, 2340));
        await showGate(tester);
        expect(tester.takeException(), isNull, reason: 'nothing overflows upright');
        await tester.tap(find.widgetWithText(TvButton, tr.accountUseOwnBackend), kind: input);
        await settle(tester);
        await tester.enterText(find.widgetWithText(TvTextField, tr.accountBackendAddress), _mine);
        await tester.enterText(find.widgetWithText(TvTextField, tr.accountBackendKey), 'pk');
        final next = find.widgetWithText(TvButton, tr.onboardingContinue);
        await tester.ensureVisible(next);
        await tester.tap(next, kind: input);
        await until(tester, () => shows(tr.accountPasswordIntro));
        expect(shows(tr.accountPasswordIntro), isTrue);
        expect(tester.takeException(), isNull);
        await tester.tap(find.widgetWithText(TvButton, tr.accountCreate), kind: input);
        await settle(tester);
        await tester.enterText(find.widgetWithText(TvTextField, tr.sharingEmailLabel), 'sam@example.org');
        await tester.enterText(find.widgetWithText(TvTextField, tr.accountPassword), 'long enough');
        await tester.enterText(find.widgetWithText(TvTextField, tr.accountPasswordAgain), 'long enough');
        final create = find.widgetWithText(TvButton, tr.accountCreate).last;
        await tester.ensureVisible(create);
        await tester.tap(create, kind: input);
        await until(tester, () => shows('HOME'));
        expect(account.stage, AccountStage.signedIn);
        await finish(tester);
      });
    }

    testWidgets('Skip by touch, upright', (tester) async {
      await setUp(tester, kind: AccountBuild.own, window: const Size(1080, 2340));
      await showGate(tester);
      final skip = find.widgetWithText(TvButton, tr.onboardingSkip);
      await tester.ensureVisible(skip);
      await tester.tap(skip, kind: PointerDeviceKind.touch);
      await settle(tester);
      expect(shows('HOME'), isTrue);
      await finish(tester);
    });
  });

  group('the build kind (4.1)', () {
    Future<InstallInfo?> Function() info(bool? ownBuild) =>
        () async => ownBuild == null ? null : InstallInfo(ownBuild: ownBuild);

    test('every flavor, own build, release, server mode and sharing.env', () async {
      PlatformInfo.debugOverride = TargetPlatform.android;
      addTearDown(() => PlatformInfo.debugOverride = null);
      const fork = BackendConfig(url: 'https://fork.example', key: 'k', own: false);
      AccountBackend.debugOfficialUrl = _official.url;
      addTearDown(() => AccountBackend.debugOfficialUrl = null);
      Future<AccountBuild> kind(String? flavor, bool? ownBuild, BackendConfig? build, {bool server = false}) =>
          AccountBuild.resolve(flavor: flavor, info: info(ownBuild), serverMode: server, buildBackend: build);
      expect(await kind('play', false, _official), AccountBuild.play);
      expect(await kind('play', false, null), AccountBuild.play, reason: 'Play is Play whatever the backend');
      expect(await kind('play', true, _official), AccountBuild.official, reason: 'signed with someone else\'s key');
      expect(await kind('play', null, _official), AccountBuild.official, reason: 'unknown install: not Play');
      expect(await kind('free', false, _official), AccountBuild.official);
      expect(await kind(null, null, _official), AccountBuild.official, reason: 'the Linux .deb');
      expect(await kind('free', false, fork), AccountBuild.own, reason: 'a source release with its own sharing.env');
      expect(await kind('free', false, null), AccountBuild.own, reason: 'debug, profile, or a release from a fresh clone');
      expect(await kind('play', false, _official, server: true), AccountBuild.own, reason: 'server mode');
      PlatformInfo.debugOverride = TargetPlatform.linux;
      expect(await kind('play', false, _official), AccountBuild.official, reason: 'not Android');
      // The build's backend: release builds with a sharing.env, never server mode.
      expect(AccountBackend.buildBackendFor(release: false, serverMode: false, url: 'u', key: 'k'), isNull);
      expect(AccountBackend.buildBackendFor(release: true, serverMode: true, url: 'u', key: 'k'), isNull);
      expect(AccountBackend.buildBackendFor(release: true, serverMode: false, url: '', key: ''), isNull);
    });

    test('NTV_ACCOUNT_BUILD names a kind; debug and profile builds only', () async {
      expect(AccountBuild.overrideFor('play'), AccountBuild.play);
      expect(AccountBuild.overrideFor('official'), AccountBuild.official);
      expect(AccountBuild.overrideFor('own'), AccountBuild.own);
      expect(AccountBuild.overrideFor(''), isNull);
      expect(AccountBuild.overrideFor('nonsense'), isNull);
      expect(
          await AccountBuild.resolve(
              flavor: 'free', info: info(false), serverMode: false, buildBackend: null, override: AccountBuild.play),
          AccountBuild.play);
      for (final script in ['tool/build_bundle.sh', 'tool/build_apk.sh']) {
        expect(File(script).readAsStringSync(), contains('NTV_ACCOUNT_BUILD'), reason: '$script refuses it');
      }
    });

    test('the paid unlock and Account ask the same Play check', () {
      expect(File('lib/store/unlock.dart').readAsStringSync(), contains('isPlayInstall('));
      expect(File('lib/account/account_build.dart').readAsStringSync(), contains('isPlayInstall('));
    });
  });
}
