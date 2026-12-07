// youtube-unverified-signin 2.2, 3.1: the code step's Use my own Google
// client (D2) by D-pad, pointer and touch, absent when not offered; the own
// client screen's Back when opened from it; the consent's three QR codes.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/server/youtube/google_sign_in.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/licenses_screen.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';
import 'package:nightingale_tv/ui/youtube_screens.dart';

void main() {
  final code = DeviceCode(
      deviceCode: 'd', userCode: 'ABC-DEF-001', verificationUrl: 'https://www.google.com/device',
      expiresAt: DateTime(2030), interval: const Duration(seconds: 5));

  Future<void> host(WidgetTester tester, Widget child, {Size size = const Size(1920, 1080)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: GuideTheme.cableGuide.toThemeData(),
      home: Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(40), child: child))),
    ));
    await tester.pumpAndSettle();
  }

  int opened = 0, cancelled = 0;
  Widget step({bool offered = true}) => YouTubeCodeStep(
      code: code,
      codeBox: (c) => Text(c),
      onCancel: () => cancelled++,
      onOwnClient: offered ? () => opened++ : null);
  final button = find.byKey(const ValueKey('use-own-google-client'));

  setUp(() => opened = cancelled = 0);

  testWidgets('the line and the button under the code', (tester) async {
    await host(tester, step());
    expect(find.text(tr.youTubeOwnClientHint), findsOneWidget);
    expect(find.text(tr.useMyOwnGoogleClient), findsOneWidget);
    expect(tester.getTopLeft(button).dy, greaterThan(tester.getTopLeft(find.text('ABC-DEF-001')).dy));
  });

  testWidgets('D-pad: down from Cancel reaches it, and OK opens the own-client screen', (tester) async {
    await host(tester, step());
    final cancel = find.byWidgetPredicate((w) => w is TvButton && w.label == tr.cancel);
    expect(Focus.of(tester.element(find.descendant(of: cancel, matching: find.byType(Text)).first)).hasFocus, isTrue,
        reason: 'Cancel starts focused, as before');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(cancelled, 0);
  });

  testWidgets('pointer: an air mouse click presses it', (tester) async {
    await host(tester, step());
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(button));
    await mouse.down(tester.getCenter(button));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(opened, 1);
  });

  testWidgets('touch: a tap presses it', (tester) async {
    await host(tester, step(), size: const Size(720, 1480));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(opened, 1);
  });

  testWidgets('not offered (an own client\'s code, server mode): no line, no button', (tester) async {
    await host(tester, step(offered: false));
    expect(button, findsNothing);
    expect(find.text(tr.youTubeOwnClientHint), findsNothing);
  });

  testWidgets('the own-client screen opened from the code step has Back; from Servers it has none', (tester) async {
    var back = 0;
    await host(tester, GoogleClientForm(onUse: (_) {}, onBack: () => back++));
    final b = find.byKey(const ValueKey('own-client-back'));
    await tester.ensureVisible(b);
    await tester.pumpAndSettle();
    await tester.tap(b);
    expect(back, 1);
    await host(tester, GoogleClientForm(onUse: (_) {}));
    expect(b, findsNothing);
  });

  testWidgets('consent: YouTube\'s terms, the Nightingale TV terms and the privacy policy, each with a QR code',
      (tester) async {
    await host(tester, const SizedBox(width: 760, child: YouTubeConsent()));
    // On Linux and phones each QR code also has a button with its label.
    for (final label in [tr.youTubeTermsOfService, tr.termsOfService, tr.privacyPolicy]) {
      expect(find.descendant(of: find.byType(LinkQr), matching: find.text(label)), findsAtLeastNWidgets(1), reason: label);
    }
    expect(find.byWidgetPredicate((w) => w is LinkQr && w.short == YouTubeLinks.appTermsShort), findsOneWidget);
    expect(find.textContaining('Nightingale TV terms of service'), findsOneWidget);
    expect(find.byType(LinkQr), findsNWidgets(3));
    final tops = {for (final e in find.byType(LinkQr).evaluate()) tester.getTopLeft(find.byWidget(e.widget)).dy};
    expect(tops, hasLength(1), reason: 'on a TV the three share one row');
    expect(YouTubeLinks.appTerms, 'https://coffeehauslabs.com/projects/nightingale-tv/terms');
  });

  testWidgets('about page: the privacy policy and the terms of service side by side, each with address and QR code',
      (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: GuideTheme.cableGuide.toThemeData(), home: const LicensesScreen()));
    await tester.pump(const Duration(milliseconds: 500));
    final privacy = find.byWidgetPredicate((w) => w is LinkQr && w.short == YouTubeLinks.privacyShort);
    final terms = find.byWidgetPredicate((w) => w is LinkQr && w.short == YouTubeLinks.appTermsShort);
    expect(privacy, findsOneWidget);
    expect(terms, findsOneWidget);
    expect(tester.getTopLeft(terms).dy, tester.getTopLeft(privacy).dy, reason: 'side by side');
    expect(tester.widget<LinkQr>(terms).url, 'https://coffeehauslabs.com/projects/nightingale-tv/terms');
  });
}
