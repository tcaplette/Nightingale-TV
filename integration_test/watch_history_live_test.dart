// Watch history over Household sync, live (lineup-rewrite 6.4, design D8):
// two real apps signed in to test account B (test-data.md) on Nightingale TV's
// backend. One records a movie as watched on B's Kids profile; the other counts
// it within a minute. Codes come from a helper on the host that runs the peer
// tool's `otp`, so no secret is in the build:
//
//   python3 otp_helper.py <repo> &        # listens on 127.0.0.1:8990
//   # first the device that waits:
//   flutter test integration_test/watch_history_live_test.dart -d emulator-NNNN \
//     --dart-define-from-file=sharing.env --dart-define=NTV_ACCOUNT_BUILD=official \
//     --dart-define=WH_ROLE=receive --dart-define=WH_NONCE=<n> --dart-define=NTV_TEST_INPUT=dpad
//   # then the one that watches:
//   flutter test integration_test/watch_history_live_test.dart -d linux ... --dart-define=WH_ROLE=send \
//     --dart-define=WH_NONCE=<n> --dart-define=NTV_TEST_INPUT=mouse
//
// The receiver removes the entry once it has counted it, so the delete syncs and
// B is left as it was; both devices sign out at the end.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:media_kit/media_kit.dart' hide AudioTrack;
import 'package:nightingale_tv/account/account.dart';
import 'package:nightingale_tv/account/account_build.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/library/watch_history.dart';
import 'package:nightingale_tv/main.dart';
import 'package:nightingale_tv/ui/account/onboarding_modal.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import '../test/backup_fixtures.dart';

const _b = 'support+ntv-test-household-b@coffeehauslabs.com';
const _role = String.fromEnvironment('WH_ROLE');
const _nonce = String.fromEnvironment('WH_NONCE');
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

  bool shows(String text) => find.text(text).evaluate().isNotEmpty;
  Element? focusedElement() => FocusManager.instance.primaryFocus?.context as Element?;

  Future<void> dpadTo(WidgetTester tester, Finder target) async {
    for (var i = 0; i < 40; i++) {
      final f = focusedElement();
      final t = tester.getRect(target.first);
      if (f != null &&
          (find.descendant(of: target.first, matching: find.byElementPredicate((e) => e == f)).evaluate().isNotEmpty ||
              target.evaluate().any((e) => e == f))) {
        return;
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

  testWidgets('watch history: a movie watched on one device counts on the other within a minute ($_role)',
      (tester) async {
    expect(_role == 'send' || _role == 'receive', isTrue, reason: 'run with --dart-define=WH_ROLE=send|receive');
    expect(_nonce, isNotEmpty, reason: 'run with --dart-define=WH_NONCE=<n>, the same on both devices');
    if (!Platform.isAndroid) MediaKit.ensureInitialized();
    final dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('nightingale_tv_history_live')))!;
    final h = (await tester.runAsync(() => openHousehold(dir)))!;
    final account = h.account = Account(household: h, kind: AccountBuild.overridden ?? AccountBuild.official);
    await tester.runAsync(account.load);
    await tester.pumpWidget(NightingaleTvApp(household: h));
    await settle(tester, 10);
    expect(find.byType(OnboardingModal), findsOneWidget);

    // Sign in to B with an emailed code.
    await type(tester, tr.sharingEmailLabel, _b);
    await press(tester, tr.onboardingContinue);
    await until(tester, () => shows(tr.sharingCodeSent(_b)) || shows(tr.sharingTooManyTries));
    final waitUntil = DateTime.now().add(const Duration(seconds: 90));
    while (shows(tr.sharingTooManyTries) && DateTime.now().isBefore(waitUntil)) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 15)));
      await press(tester, tr.onboardingContinue);
      await until(tester, () => shows(tr.sharingCodeSent(_b)) || shows(tr.sharingTooManyTries));
    }
    expect(shows(tr.sharingCodeSent(_b)), isTrue, reason: 'the code was sent');
    final code = (await tester.runAsync(() => _get('/otp?email=${Uri.encodeQueryComponent(_b)}')))!;
    await type(tester, tr.sharingCodeLabel, code.trim());
    await press(tester, tr.onboardingContinue);
    await until(tester, () => account.stage == AccountStage.signedIn && find.byType(OnboardingModal).evaluate().isEmpty,
        max: const Duration(seconds: 60));
    expect(account.stage, AccountStage.signedIn);
    final kids = h.profiles.firstWhere((p) => p.name == 'Kids');
    await tester.runAsync(() => h.select(kids));
    final app = h.app!;
    final id = 'history-live-$_nonce';

    if (_role == 'send') {
      final movie = MediaEntry(id: id, kind: MediaKind.movie, title: 'Live check', runtime: const Duration(minutes: 90));
      final at = DateTime.now();
      await tester.runAsync(() => app.recordWatched(movie, at));
      debugPrint('HISTORY_LIVE recorded $id at ${at.toUtc().toIso8601String()}');
      // Long enough for the change to go out.
      await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 20)));
      await settle(tester, 4);
    } else {
      // Waits for the other device's record, for up to 10 minutes.
      final storage = (await tester.runAsync(() => h.storageFor(kids)))!;
      Seen? seen;
      final end = DateTime.now().add(const Duration(minutes: 10));
      while (seen == null && DateTime.now().isBefore(end)) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
        await settle(tester, 1);
        seen = WatchHistory.decode(await tester.runAsync<Object?>(() => storage.readRaw(WatchHistory.fileName)))[id];
      }
      expect(seen, isNotNull, reason: 'the record arrived');
      final arrived = DateTime.now().toUtc();
      final took = arrived.difference(seen!.at);
      debugPrint('HISTORY_LIVE counted $id ${took.inMilliseconds} ms after it was watched');
      expect(took, lessThan(const Duration(minutes: 1)));
      expect(app.watchHistory.at(id), isNotNull, reason: 'the app counts it');
      expect(app.lastWatchedOf(MediaEntry(id: id, kind: MediaKind.movie, title: 'x', runtime: const Duration(minutes: 90))),
          seen.at);
      // Leaves B as it was: the delete syncs.
      final rest = Map.of(WatchHistory.decode(await tester.runAsync<Object?>(() => storage.readRaw(WatchHistory.fileName))))
        ..remove(id);
      await tester.runAsync(() => storage.writeJson(WatchHistory.fileName, WatchHistory.encode(rest)));
      await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 15)));
      await settle(tester, 4);
    }
    await tester.runAsync(account.signOut);
    await settle(tester, 6);
    expect(account.stage, isNot(AccountStage.signedIn));
  });
}
