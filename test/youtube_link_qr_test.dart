// The policy and client-guide addresses under /projects/nightingale-tv/ (ntv-legal-routes D6): their QR codes
// stay readable at the smallest size they're drawn, every QR code holds the full address, and every short
// address beside a QR code is shown in full at 80% or more of its style size in every app language, on a
// 1080p TV and upright.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/server/youtube/youtube_links.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/licenses_screen.dart';
import 'package:nightingale_tv/ui/widgets/screen_layout.dart';
import 'package:nightingale_tv/ui/youtube_screens.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'language_arb_support.dart';

const _addresses = {
  'https://coffeehauslabs.com/projects/nightingale-tv/privacy': 'coffeehauslabs.com/projects/nightingale-tv/privacy',
  'https://coffeehauslabs.com/projects/nightingale-tv/terms': 'coffeehauslabs.com/projects/nightingale-tv/terms',
  'https://coffeehauslabs.com/projects/nightingale-tv/youtube-client':
      'coffeehauslabs.com/projects/nightingale-tv/youtube-client',
};

const _tv = Size(1920, 1080);
const _portrait = Size(1080, 1920);

Future<void> _show(WidgetTester tester, Size window, Widget child) async {
  tester.view.physicalSize = window;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: GuideTheme.cableGuide.toThemeData(), home: child));
  await tester.pump(const Duration(milliseconds: 500));
}

Widget _page(Widget child) => Scaffold(
    body: Builder(
        builder: (context) => SingleChildScrollView(
            padding: ScreenLayout.of(context).pagePadding(const EdgeInsetsDirectional.fromSTEB(100, 32, 100, 40)),
            child: child)));

/// Every short address in a [LinkQr] is drawn whole, at 80% or more of its style size, inside the window.
void _expectShortAddressesFit(WidgetTester tester, Size window) {
  final links = find.byType(LinkQr);
  expect(links, findsWidgets);
  for (final e in links.evaluate()) {
    final link = e.widget as LinkQr;
    final text = find.descendant(of: find.byWidget(link), matching: find.byKey(LinkQr.shortKey));
    expect(text, findsOneWidget, reason: link.short);
    final shown = tester.widget<Text>(text).data!;
    expect(shown.replaceAll('\n', ''), link.short, reason: 'the whole address is shown');
    final box = tester.renderObject<RenderBox>(text);
    final scale = box.localToGlobal(const Offset(1, 0)).dx - box.localToGlobal(Offset.zero).dx;
    expect(scale, greaterThanOrEqualTo(0.8), reason: '${link.short} drawn at ${(scale * 100).round()}%');
    final rect = box.localToGlobal(Offset.zero) & (box.size * scale);
    expect(rect.left >= -0.5 && rect.right <= window.width + 0.5, isTrue, reason: '${link.short} at $rect');
  }
}

void main() {
  test('the app\'s addresses are the /projects/nightingale-tv/ ones', () {
    expect(YouTubeAddresses.privacy, _addresses.keys.elementAt(0));
    expect(YouTubeAddresses.privacyShort, _addresses.values.elementAt(0));
    expect(YouTubeAddresses.appTerms, _addresses.keys.elementAt(1));
    expect(YouTubeAddresses.appTermsShort, _addresses.values.elementAt(1));
    expect(YouTubeAddresses.clientGuide, _addresses.keys.elementAt(2));
    expect(YouTubeAddresses.clientGuideShort, _addresses.values.elementAt(2));
  });

  test('each QR code has modules of 3 px or more at 110 and 120 px', () {
    for (final url in _addresses.keys) {
      // qr_flutter's default error correction, the one QrImageView draws with.
      final result = QrValidator.validate(data: url);
      expect(result.status, QrValidationStatus.valid, reason: url);
      final modules = result.qrCode!.moduleCount;
      for (final size in [110.0, 120.0]) {
        expect(size / modules, greaterThanOrEqualTo(3), reason: '$url: $modules modules at $size px');
      }
    }
  });

  group('every QR code holds the full address', () {
    setUpAll(loadAppFonts);

    testWidgets('consent step', (tester) async {
      await _show(tester, _tv, _page(const YouTubeConsent()));
      final keys = {for (final e in find.byType(QrImageView).evaluate()) (e.widget.key! as ValueKey<String>).value};
      expect(keys, containsAll([YouTubeAddresses.privacy, YouTubeAddresses.appTerms]));
    });

    testWidgets('own-client step', (tester) async {
      await _show(tester, _tv, _page(GoogleClientForm(onUse: (_) {})));
      final keys = {for (final e in find.byType(QrImageView).evaluate()) (e.widget.key! as ValueKey<String>).value};
      expect(keys, {YouTubeAddresses.clientGuide});
      expect(find.textContaining(YouTubeAddresses.clientGuideShort), findsOneWidget);
    });

    testWidgets('about page', (tester) async {
      await _show(tester, _tv, const LicensesScreen());
      final keys = {for (final e in find.byType(QrImageView).evaluate()) (e.widget.key! as ValueKey<String>).value};
      expect(keys, {YouTubeAddresses.privacy, YouTubeAddresses.appTerms, YouTubeAddresses.clientGuide});
    });
  });

  group('short addresses fit', () {
    setUpAll(loadAppFonts);
    for (final language in supportedLanguages) {
      group(language, () {
        setUp(() {
          TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.localesTestValue = [localeOf(language)];
          activeLanguage = language;
        });
        tearDown(() {
          TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.clearLocalesTestValue();
          activeLanguage = 'en';
        });
        for (final (name, window) in [('TV', _tv), ('portrait', _portrait)]) {
          testWidgets('consent step, $name', (tester) async {
            await _show(tester, window, _page(const YouTubeConsent()));
            _expectShortAddressesFit(tester, window);
            expect(tester.takeException(), isNull);
          });
          testWidgets('own-client step, $name', (tester) async {
            await _show(tester, window, _page(GoogleClientForm(onUse: (_) {})));
            expect(find.textContaining(YouTubeAddresses.clientGuideShort), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'no overflow');
          });
          testWidgets('about page, $name', (tester) async {
            await _show(tester, window, const LicensesScreen());
            _expectShortAddressesFit(tester, window);
            expect(tester.takeException(), isNull);
          });
        }
      });
    }
  });
}
