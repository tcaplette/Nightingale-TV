// Account against Nightingale TV's backend, live (account tasks 3.7, 8.1, 8.2): the
// real app, the real onboarding modal and the official project, signed in to test
// account B (test-data.md) with a real emailed code. The codes come from a helper on
// the host that runs tool/share_peer (`otp`, `account-dump`), so no secret key is in
// the build:
//
//   python3 otp_helper.py <repo> &        # listens on 127.0.0.1:8990
//   flutter test integration_test/account_live_test.dart -d <linux|emulator-NNNN> \
//     --dart-define-from-file=sharing.env --dart-define=NTV_ACCOUNT_BUILD=<play|official> \
//     --dart-define=NTV_TEST_INPUT=<dpad|mouse|touch>
//
// play: only the Sign in screen, no Skip; signing in takes B's household; signing out
// brings the modal back.
// official: both screens (the switch link, there and back), Skip leads to the server
// step and the modal doesn't come back; then signing in takes B's household, an edit
// here reaches the backend within 10 seconds, and the files kept before the rename
// (household_sync/) come up signed in.
// Each run leaves B as it was: its device signs out (and leaves Devices) at the end.
// Screenshots go to <temp>/account_shots/ (the test prints where).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:media_kit/media_kit.dart' hide AudioTrack;
import 'package:nightingale_tv/account/account.dart';
import 'package:nightingale_tv/account/account_build.dart';
import 'package:nightingale_tv/account/sync_schema.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/main.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/ui/account/onboarding_modal.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import '../test/backup_fixtures.dart';

const _b = 'support+ntv-test-household-b@coffeehauslabs.com';

// own (8.1): a Supabase project of your own (deployed with no SMTP) and a server signed in to it.
const _ownUrl = String.fromEnvironment('OWN_URL');
const _ownKey = String.fromEnvironment('OWN_KEY');
const _ownEmail = String.fromEnvironment('OWN_EMAIL');
const _ownPassword = String.fromEnvironment('OWN_PASSWORD');
const _server = String.fromEnvironment('SERVER_BASE');
const _serverPw = String.fromEnvironment('SERVER_ADMIN_PW');

/// The server's data folder (on this computer): its profiles' files, which its guide is built from. A
/// profile that isn't signed in to a media server lists no channels in the web admin, so the files are
/// what shows the edit arrived.
const _serverData = String.fromEnvironment('SERVER_DATA');

/// The server's web admin API, signed in as its admin.
class _ServerApi {
  final _c = HttpClient();
  String _cookie = '';

  Future<Object?> call(String method, String path, [Object? body]) async {
    final rq = await _c.openUrl(method, Uri.parse('$_server/api/v1/$path'));
    rq.headers
      ..set('X-Nightingale-TV', '1')
      ..set('Content-Type', 'application/json')
      ..set('Cookie', _cookie);
    if (body != null) rq.write(jsonEncode(body));
    final r = await rq.close();
    final text = await utf8.decodeStream(r);
    final set = r.headers['set-cookie'];
    if (set != null && set.isNotEmpty) _cookie = set.first.split(';').first;
    if (r.statusCode >= 300) throw StateError('$method $path: ${r.statusCode} $text');
    return text.isEmpty ? null : jsonDecode(text);
  }

  Future<void> signIn() => call('POST', 'session', {'name': 'admin', 'password': _serverPw});
}
const _input = String.fromEnvironment('NTV_TEST_INPUT', defaultValue: 'dpad');
final _helper = Platform.isAndroid ? 'http://10.0.2.2:8990' : 'http://127.0.0.1:8990';

Future<String> _get(String path) async {
  final c = HttpClient();
  try {
    final r = await (await c.getUrl(Uri.parse('$_helper$path'))).close();
    final body = await utf8.decodeStream(r);
    if (r.statusCode != 200) throw StateError('helper $path: ${r.statusCode} $body');
    return body;
  } finally {
    c.close(force: true);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final kind = AccountBuild.overridden;
  late Directory dir;
  late Household h;
  late Account account;
  late Directory shots;

  Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> until(WidgetTester tester, bool Function() done, {Duration max = const Duration(seconds: 40)}) async {
    final end = DateTime.now().add(max);
    while (!done() && DateTime.now().isBefore(end)) {
      await settle(tester, 1);
    }
  }

  Future<void> snap(WidgetTester tester, String name) async {
    await tester.pump();
    final view = tester.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    final image = await tester.runAsync(() => layer.toImage(Offset.zero & view.size, pixelRatio: 1));
    final bytes = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
    await tester.runAsync(() => File('${shots.path}/${kind?.name}_${_input}_$name.png').writeAsBytes(bytes!.buffer.asUint8List()));
  }

  bool shows(String text) => find.text(text).evaluate().isNotEmpty;

  Element? focusedElement() => FocusManager.instance.primaryFocus?.context as Element?;

  /// Moves the D-pad focus onto [target] by its place on screen, one press at a time.
  Future<void> dpadTo(WidgetTester tester, Finder target) async {
    for (var i = 0; i < 40; i++) {
      final f = focusedElement();
      final t = tester.getRect(target.first);
      if (f != null) {
        final inTarget = find.descendant(of: target.first, matching: find.byElementPredicate((e) => e == f)).evaluate().isNotEmpty ||
            target.evaluate().any((e) => e == f);
        if (inTarget) return;
      }
      final box = f?.renderObject is RenderBox ? f!.renderObject! as RenderBox : null;
      final c = box == null ? Offset.zero : box.localToGlobal(box.size.center(Offset.zero));
      final key = t.center.dy > c.dy + 20
          ? LogicalKeyboardKey.arrowDown
          : t.center.dy < c.dy - 20
              ? LogicalKeyboardKey.arrowUp
              : (t.center.dx > c.dx ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(key);
      await settle(tester, 2);
    }
    fail('the D-pad never reached $target');
  }

  /// Presses the button [label] with this run's input: the D-pad (focus, then OK), an
  /// air mouse (a mouse pointer), or touch.
  Future<void> press(WidgetTester tester, String label) async {
    final button = find.widgetWithText(TvButton, label);
    expect(button, findsWidgets, reason: label);
    await tester.ensureVisible(button.first);
    await settle(tester, 2);
    if (_input == 'dpad') {
      await dpadTo(tester, button);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    } else {
      await tester.tap(button.first, kind: _input == 'mouse' ? PointerDeviceKind.mouse : PointerDeviceKind.touch);
    }
    await settle(tester, 4);
  }

  /// Types [text] into the field [label] (a TV's keyboard, a phone's).
  Future<void> type(WidgetTester tester, String label, String text) async {
    final field = find.widgetWithText(TvTextField, label);
    await tester.ensureVisible(field.first);
    if (_input == 'dpad') {
      await dpadTo(tester, field);
    } else {
      await tester.tap(field.first, kind: _input == 'mouse' ? PointerDeviceKind.mouse : PointerDeviceKind.touch);
    }
    await settle(tester, 2);
    await tester.enterText(find.descendant(of: field.first, matching: find.byType(EditableText)), text);
    await settle(tester, 2);
  }

  Future<void> startApp(WidgetTester tester) async {
    await tester.pumpWidget(NightingaleTvApp(household: h));
    await settle(tester, 10);
  }

  Future<Account> newAccount() async {
    final a = h.account = Account(household: h, kind: kind);
    await a.load();
    return a;
  }

  setUp(() async {
    if (!Platform.isAndroid) MediaKit.ensureInitialized();
    dir = await Directory.systemTemp.createTemp('nightingale_tv_account_live');
    shots = await Directory('${Directory.systemTemp.path}/account_shots').create(recursive: true);
    debugPrint('ACCOUNT_SHOTS ${shots.path}');
  });

  /// Signs in to test account B from the modal's Sign in screen.
  Future<void> signInB(WidgetTester tester) async {
    await type(tester, tr.sharingEmailLabel, _b);
    await press(tester, tr.onboardingContinue);
    await until(tester, () => shows(tr.sharingCodeSent(_b)) || shows(tr.sharingTooManyTries));
    // Auth sends one code a minute per address (share_peer asks for codes too):
    // "Too many tries" waits that minute out, then Continue again.
    final waitUntil = DateTime.now().add(const Duration(seconds: 90));
    while (shows(tr.sharingTooManyTries) && DateTime.now().isBefore(waitUntil)) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 15)));
      await press(tester, tr.onboardingContinue);
      await until(tester, () => shows(tr.sharingCodeSent(_b)) || shows(tr.sharingTooManyTries));
    }
    if (!shows(tr.sharingCodeSent(_b))) {
      await snap(tester, 'code_not_sent');
      debugPrint('ACCOUNT_LIVE screen: ${tester.widgetList<Text>(find.byType(Text)).map((w) => w.data).whereType<String>().join(' | ')}');
    }
    expect(shows(tr.sharingCodeSent(_b)), isTrue, reason: 'the code was sent');
    expect(find.widgetWithText(TvTextField, tr.accountPassword), findsNothing, reason: 'never a password here');
    await snap(tester, 'code');
    final code = (await tester.runAsync(() => _get('/otp?email=${Uri.encodeQueryComponent(_b)}')))!;
    await type(tester, tr.sharingCodeLabel, code.trim());
    await press(tester, tr.onboardingContinue);
    await until(tester, () => account.stage == AccountStage.signedIn && find.byType(OnboardingModal).evaluate().isEmpty,
        max: const Duration(seconds: 60));
    expect(account.stage, AccountStage.signedIn);
    expect(account.usesOfficialBackend, isTrue);
    expect(h.profiles.map((p) => p.name), contains('Kids'), reason: 'B\'s household was taken');
    await snap(tester, 'signed_in');
  }

  Future<void> signOut(WidgetTester tester) async {
    await tester.runAsync(account.signOut);
    await settle(tester, 6);
  }

  testWidgets('Account on Nightingale TV\'s backend: ${kind?.name}, by $_input', (tester) async {
    expect(kind, isNotNull, reason: 'run with --dart-define=NTV_ACCOUNT_BUILD=play|official|own');
    h = (await tester.runAsync(() => openHousehold(dir)))!;
    account = (await tester.runAsync(newAccount))!;
    expect(account.onboardingDue, isTrue, reason: 'a new install');
    await startApp(tester);
    expect(find.byType(OnboardingModal), findsOneWidget, reason: 'before the server step');
    if (kind == AccountBuild.own) {
      // Your own Supabase only; the server already signed in there with this email and password.
      expect(shows(tr.accountSignInTitle), isFalse);
      expect(shows(tr.accountBackendTitle), isTrue);
      await snap(tester, 'first_run');
      await type(tester, tr.accountBackendAddress, _ownUrl);
      await type(tester, tr.accountBackendKey, _ownKey);
      await press(tester, tr.onboardingContinue);
      await until(tester, () => shows(tr.accountPasswordIntro));
      expect(find.widgetWithText(TvTextField, tr.sharingCodeLabel), findsNothing, reason: 'never a code on your own Supabase');
      await type(tester, tr.sharingEmailLabel, _ownEmail);
      await type(tester, tr.accountPassword, _ownPassword);
      await press(tester, tr.signIn);
      await until(tester, () => account.stage == AccountStage.signedIn && find.byType(OnboardingModal).evaluate().isEmpty,
          max: const Duration(seconds: 60));
      expect(account.stage, AccountStage.signedIn);
      expect(account.usesPassword, isTrue);
      final server = _ServerApi();
      await tester.runAsync(server.signIn);
      final serverProfiles = ((await tester.runAsync(() => server.call('GET', 'profiles'))) as List).cast<Map>();
      final pid = serverProfiles.first['id'] as String;
      expect(h.profiles.map((p) => p.id), contains(pid), reason: 'the server\'s household was taken');
      Future<List<String>> serverChannels() async {
        final f = File('$_serverData/profiles/$pid/channels.json');
        final text = (await tester.runAsync(() async => await f.exists() ? await f.readAsString() : '[]'))!;
        return [for (final c in jsonDecode(text) as List) '${(c as Map)['name']}'];
      }

      // An edit here reaches the server within 10 seconds.
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final mine = 'From Linux $stamp';
      final storage = (await tester.runAsync(() => h.storageFor(h.profiles.firstWhere((p) => p.id == pid))))!;
      var sent = DateTime.now();
      // Made the way the guide's Add channel makes one, in the profile that's open.
      expect(h.current?.id, pid);
      await tester.runAsync(() => h.app!.createBlockChannel(mine));
      var reached = false;
      while (!reached && DateTime.now().difference(sent) < const Duration(seconds: 10)) {
        await settle(tester, 2);
        reached = (await serverChannels()).contains(mine);
      }
      debugPrint('ACCOUNT_LIVE Linux → server: ${DateTime.now().difference(sent).inMilliseconds} ms');
      expect(reached, isTrue, reason: 'the Linux edit is on the server within 10 seconds');

      // An edit on the server reaches here within 10 seconds.
      final theirs = 'From the server $stamp';
      sent = DateTime.now();
      await tester.runAsync(() => server.call('POST', 'profiles/$pid/channels', {'kind': 'block', 'name': theirs}));
      reached = false;
      while (!reached && DateTime.now().difference(sent) < const Duration(seconds: 10)) {
        await settle(tester, 2);
        final now = (await tester.runAsync(() => storage.readRaw(SyncSchema.channelsFile))) as List? ?? const [];
        reached = now.any((c) => c is Map && c['name'] == theirs);
      }
      debugPrint('ACCOUNT_LIVE server → Linux: ${DateTime.now().difference(sent).inMilliseconds} ms');
      expect(reached, isTrue, reason: 'the server edit is here within 10 seconds');
      await snap(tester, 'synced');
      await signOut(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await account.engine?.close();
        h.leave();
        await AppStorage.flushAll();
        await dir.delete(recursive: true);
      });
      return;
    }
    expect(shows(tr.accountSignInTitle), isTrue);
    expect(shows(tr.accountFeatureEverywhere), isTrue);
    await snap(tester, 'first_run');

    if (kind == AccountBuild.play) {
      expect(find.widgetWithText(TvButton, tr.onboardingSkip), findsNothing);
      expect(find.widgetWithText(TvButton, tr.accountUseOwnBackend), findsNothing);
      await signInB(tester);
      await signOut(tester);
      await until(tester, () => find.byType(OnboardingModal).evaluate().isNotEmpty);
      expect(find.byType(OnboardingModal), findsOneWidget, reason: 'signing out brings the modal back');
      expect(find.widgetWithText(TvButton, tr.onboardingSkip), findsNothing);
      expect(h.profiles.map((p) => p.name), contains('Kids'), reason: 'the setup stays');
      await snap(tester, 'after_sign_out');
    } else {
      // Both screens, there and back.
      await press(tester, tr.accountUseOwnBackend);
      expect(shows(tr.accountBackendTitle), isTrue);
      expect(shows(tr.accountStoredOwn), isTrue);
      await snap(tester, 'own_supabase');
      await press(tester, tr.accountUseOfficial);
      expect(shows(tr.accountSignInTitle), isTrue);
      // Skip: the server step, and the modal doesn't come back.
      await press(tester, tr.onboardingSkip);
      await until(tester, () => find.byType(OnboardingModal).evaluate().isEmpty);
      expect(find.byType(OnboardingModal), findsNothing);
      expect(find.widgetWithText(TvButton, tr.restoreFromA), findsOneWidget, reason: 'the first-run server step');
      await snap(tester, 'after_skip');
      account.dispose();
      account = (await tester.runAsync(newAccount))!;
      await startApp(tester);
      expect(find.byType(OnboardingModal), findsNothing, reason: 'not again after Skip');

      // Signing in later, from Menu → Profiles & account → Account's same screens: here straight from a
      // fresh gate, as the modal is the same panels.
      await tester.runAsync(() async {
        await File('${dir.path}/account/onboarding.json').delete();
      });
      account.dispose();
      account = (await tester.runAsync(newAccount))!;
      await startApp(tester);
      await signInB(tester);

      // An edit here reaches the backend within 10 seconds.
      final kids = h.profiles.firstWhere((p) => p.name == 'Kids');
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final name = 'Account live $stamp';
      final storage = (await tester.runAsync(() => h.storageFor(kids)))!;
      final before = (await tester.runAsync(() => storage.readRaw(SyncSchema.channelsFile))) as List? ?? const [];
      final channel = {'id': 'user:live$stamp', 'number': 900, 'name': name, 'playlist': <String>[]};
      final sent = DateTime.now();
      await tester.runAsync(() => storage.writeJson(SyncSchema.channelsFile, [...before, channel]));
      var reached = false;
      while (!reached && DateTime.now().difference(sent) < const Duration(seconds: 10)) {
        final rows = (await tester.runAsync(() => _get('/dump?email=${Uri.encodeQueryComponent(_b)}')))!;
        reached = rows.contains(name);
        if (!reached) await settle(tester, 2);
      }
      debugPrint('ACCOUNT_LIVE edit reached the backend after ${DateTime.now().difference(sent).inMilliseconds} ms');
      expect(reached, isTrue, reason: 'the edit is on the backend within 10 seconds');
      // Put back, and wait for the delete to reach the backend too, so B is left as it was.
      await tester.runAsync(() => storage.writeJson(SyncSchema.channelsFile, before));
      var gone = false;
      final undone = DateTime.now();
      while (!gone && DateTime.now().difference(undone) < const Duration(seconds: 20)) {
        await settle(tester, 2);
        gone = !(await tester.runAsync(() => _get('/dump?email=${Uri.encodeQueryComponent(_b)}')))!.contains(name);
      }
      expect(gone, isTrue, reason: 'the test channel is deleted on the backend again');

      // Updated from a version that kept its files in household_sync/: still signed in.
      await tester.runAsync(() async {
        await account.engine?.close();
        account.dispose();
        await AppStorage.flushAll();
        await Directory('${dir.path}/account').rename('${dir.path}/household_sync');
      });
      account = (await tester.runAsync(newAccount))!;
      expect(Directory('${dir.path}/household_sync').existsSync(), isFalse);
      expect(account.stage, AccountStage.signedIn, reason: 'signed in before the rename, signed in after');
      expect(account.email, _b);
      await tester.runAsync(account.syncNow);
      await settle(tester, 6);
      debugPrint('ACCOUNT_LIVE after the move: stage=${account.stage} because=${account.signedOutBecause} '
          'engine=${account.engine != null} phase=${account.status?.value.phase}');
      expect(account.status?.value.phase.name, anyOf('idle', 'sending'));
      await signOut(tester);
      expect(account.onboardingDue, isFalse, reason: 'official: not again once answered');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await account.engine?.close();
      h.leave();
      await AppStorage.flushAll();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await dir.delete(recursive: true);
    });
  });
}
