import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/export/broadcast_art.dart';
import 'package:nightingale_tv/export/export_settings.dart';
import 'package:nightingale_tv/export/lineup_server.dart';
import 'package:nightingale_tv/export/xmltv_writer.dart';
import 'package:nightingale_tv/export/m3u_writer.dart';
import 'package:nightingale_tv/export/offscreen_renderer.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/ui/widgets/tv_canvas.dart';
import 'package:nightingale_tv/ui/widgets/broadcast_cards.dart';

import 'fixtures.dart';

void main() {
  late Directory dir;
  late AppState app;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('nightingale_tv_language_export');
    app = await signedInApp(dir, fakeLibrary(shows: {'Alpha': 20}, movies: 20));
  });

  tearDown(() async {
    await app.close();
    await app.storage.flush();
    await dir.delete(recursive: true);
  });

  final urls = ExportUrls(Uri.parse('http://tv:5004'));
  String guide() => buildXmltv(channels: app.channels, scheduleFor: app.scheduleFor, library: app.library, urls: urls, now: DateTime.now());

  test('a guide in Spanish keeps its category values', () {
    final xml = runInLanguage('es', guide);
    expect(xml, contains('<category>Movie</category>'));
    expect(xml, isNot(contains('<category>Película</category>')));
  });

  test('two profiles at once get their own card text', () async {
    Future<List<String>> card(String language) => runInLanguage(language, () async {
          final out = <String>[];
          for (var i = 0; i < 5; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 1));
            final standBy = const StandByCard.rightBack();
            out.add('${standBy.key}=${standBy.text}');
          }
          return out;
        });
    final both = await Future.wait([card('de'), card('fr')]);
    expect(both[0].toSet(), {'standby|Wir sind gleich zurück|de=Wir sind gleich zurück'});
    expect(both[1].toSet(), {'standby|Nous revenons tout de suite|fr=Nous revenons tout de suite'});
  });

  test('an off-air card and the off-air guide entry are in the profile\'s language', () {
    expect(runInLanguage('de', () => tr.offTheAir), 'SENDEPAUSE');
    expect(runInLanguage('de', () => OffAirCard(next: (when: '19:00', title: 'Cartoons')).message), 'Wieder auf Sendung 19:00 mit Cartoons');
  });

  testWidgets('an Arabic profile\'s off-air card is right to left, and an English one left to right', (tester) async {
    Future<(TextDirection, String?)> card(String language) => runInLanguage(language, () async {
          late TextDirection seen;
          const offAir = OffAirCard(next: (when: '7:00', title: 'Star Wars: Episode IV!'));
          final image = await OffscreenRenderer.render(
            Builder(builder: (context) {
              seen = Directionality.of(context);
              return StatusCard(icon: Icons.tv_off, title: tr.offTheAir, message: offAir.message);
            }),
            logicalSize: TvCanvas.size,
            pixelRatio: 0.25,
          );
          image.dispose();
          return (seen, offAir.message);
        });
    final (arabic, arabicMessage) = (await tester.runAsync(() => card('ar')))!;
    final (english, _) = (await tester.runAsync(() => card('en')))!;
    expect(arabic, TextDirection.rtl);
    expect(english, TextDirection.ltr);
    expect(arabicMessage, stringsFor('ar').backOnThe('7:00', 'Star Wars: Episode IV!'));
    expect(arabicMessage, contains('\u2068Star Wars: Episode IV!\u2069'), reason: 'the title keeps its own direction');
  });

  test('a lineup server answers in its profile\'s language', () async {
    final server = LineupServer(
      profileId: 'p',
      appFor: () => app,
      profileName: () => 'p',
      language: () => 'de',
      export: const ProfileExport(exported: true, port: 1, deviceId: '7B8AF336', deviceAuth: 'x'),
    );
    await server.start(port: 0);
    addTearDown(server.stop);
    // A real client: the card test's widget binding answers others with 400.
    final client = HttpOverrides.runWithHttpOverrides(HttpClient.new, _RealHttp());
    addTearDown(client.close);
    final request = await client.get('127.0.0.1', server.port!, '/xmltv.xml');
    final response = await request.close();
    final body = await response.transform(const SystemEncoding().decoder).join();
    expect(body, contains('<programme'));
    expect(body, contains('<category>Movie</category>'));
  });
}

/// Plain `dart:io` HTTP, under the widget test binding's mock.
class _RealHttp extends HttpOverrides {}
