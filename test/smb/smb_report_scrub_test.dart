import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/reporting/error_reports.dart';
import 'package:nightingale_tv/reporting/household_names.dart';
import 'package:nightingale_tv/reporting/report_breadcrumbs.dart';
import 'package:nightingale_tv/reporting/report_scrubber.dart';
import 'package:nightingale_tv/reporting/report_switch.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/server/server_log.dart';
import 'package:nightingale_tv/server/sign_in_flow.dart';
import 'package:nightingale_tv/server/smb/smb_share.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

class _Sent implements Transport {
  final envelopes = <SentryEnvelope>[];

  @override
  Future<SentryId?> send(SentryEnvelope envelope) async {
    envelopes.add(envelope);
    return envelope.header.eventId;
  }

  Future<List<Map<String, Object?>>> events() async => [
        for (final e in envelopes)
          for (final item in e.items)
            if (item.header.type == 'event') jsonDecode(utf8.decode(await item.dataFactory())) as Map<String, Object?>,
      ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final s = ReportScrubber(names: ['alice', 'Basement NAS', 'Family']);

  for (final (input, gone) in [
    (r'Failed to open \\NAS\media\Movies\Heat.mkv for alice', ['NAS', 'media', 'Movies', 'Heat', 'alice']),
    (r'Can not read \\192.168.1.5\Media Share\TV Shows\Show A (2001)\S01E01.mkv: access denied', ['192.168', 'Media Share', 'TV Shows', 'Show A', 'S01E01']),
    ('smb://nas.local:1445/media/Movies/Heat (1995)/Heat.mkv went away', ['nas.local', 'media', 'Movies', 'Heat']),
    ('Cannot connect to //nas.local:1445/media: Session setup failed', ['nas.local', 'media']),
    ('Stat failed for TV/Show A/Season 1/Show.A.S01E01.mkv', ['Show.A', 'S01E01']),
    ('ffmpeg: http://127.0.0.1:41234/0123456789abcdef0123456789abcdef01234567/t1/c/5f872b13c1ed9f13296d?ss=12: Invalid data', ['41234', '0123456789abcdef', '5f872b13c1ed9f13296d']),
    ('History name Family on Basement NAS', ['Family', 'Basement NAS']),
  ]) {
    test('scrubs: $input', () {
      final out = s.scrub(input);
      for (final g in gone) {
        expect(out, isNot(contains(g)), reason: out);
      }
    });
  }

  test('ordinary text stays', () {
    expect(s.scrub('Playback failed: decoder error at 12 s'), 'Playback failed: decoder error at 12 s');
  });

  test("the server log never shows a share's password", () {
    final lines = <String>[];
    ServerLog.output = lines.add;
    addTearDown(ServerLog.reset);
    ServerLog.secret('hunter2-pass');
    ServerLog.info('signing in with hunter2-pass');
    expect(lines.single, isNot(contains('hunter2-pass')));
  });

  group('SMB sign-in reports (smb-legacy-hosts)', () {
    late Directory dir;
    late AppStorage storage;
    late _Sent sent;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('smb_report');
      storage = await AppStorage.at(Directory('${dir.path}/r'));
      sent = _Sent();
      await ErrorReports.debugReset();
      HouseholdNames.debugReset();
      ReportSwitch.instance.reset();
      ErrorReports.debugDsn = 'https://public@reports.invalid/2';
      ErrorReports.debugTransport = sent;
      ErrorReports.debugInstallHandlers = false;
      await ErrorReports.startApp(storage);
    });
    tearDown(() async {
      await pumpEventQueue();
      await ErrorReports.debugReset();
      HouseholdNames.debugReset();
      ReportSwitch.instance.reset();
      await storage.flush();
      await dir.delete(recursive: true);
    });

    Future<Map<String, Object?>> onlyEvent() async {
      for (var i = 0; i < 50 && sent.envelopes.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      return (await sent.events()).single;
    }

    String title(Map<String, Object?> event) =>
        (((event['exception'] as Map)['values'] as List).last as Map)['value'] as String;

    test("the status comes through whole, and the tags hold no names", () async {
      HouseholdNames.addSessionNames(['192.168.1.1', 'Media', 'alice']);
      final e = ServerException("Media isn't there any more.",
          statusCode: 404, detail: const SmbException(SmbErrorKind.gone, r'\\192.168.1.1\Media', protocol: SmbProtocol.smb1, status: 0xC00000CC, guest: false).reportDetail);
      reportServerResult('sign-in', ServerKind.smb, e);
      ErrorReports.capture(e, StackTrace.current, area: 'sign-in');
      final event = await onlyEvent();
      final tags = (event['tags'] as Map).cast<String, Object?>();
      expect(tags, containsPair('smb', 'smb1'));
      expect(tags, containsPair('smb.status', '0xc00000cc'));
      expect(tags, containsPair('smb.who', 'user'));
      expect(title(event), "<name> isn't there any more.");
      final crumb = [for (final b in event['breadcrumbs'] as List? ?? const []) b as Map]
          .lastWhere((b) => b['category'] == 'server');
      expect(crumb['data'], containsPair('smb.status', '0xc00000cc'));
      expect(crumb['data'], containsPair('smb', 'smb1'));
      expect(crumb['data'], containsPair('smb.who', 'user'));
      final all = jsonEncode(event);
      for (final name in ['192.168.1.1', 'alice', RegExp(r'\bMedia\b')]) {
        expect(all, isNot(contains(name)), reason: '$name');
      }
    });

    test("a sign-in that fails with 'not there' before any share is saved names nothing", () async {
      final app = AppState(await AppStorage.at(Directory('${dir.path}/p'), logosDir: Directory('${dir.path}/logos')),
          runAnalysis: false, profileName: () => 'Mom');
      await app.start();
      addTearDown(app.close);
      final f = SignInFlow(app, adding: true, completeSignIn: (_, _) async {})
        ..openShare = (address, who) async => throw SmbException(SmbErrorKind.gone, 'tree connect to \\\\192.168.1.1\\Media',
            protocol: SmbProtocol.smb1, status: 0xC00000CC, guest: who.isGuest);
      addTearDown(f.dispose);
      await f.connect(r'\\192.168.1.1\Media');
      expect(f.step.stage, SignInStage.smbSignIn, reason: "a guest's 'not there' asks for a sign-in, and isn't reported");
      expect(sent.envelopes, isEmpty);
      await f.smbSignIn('alice', 'pw');
      expect(f.step.error, "Media isn't there any more.", reason: 'the screen still names it');
      final event = await onlyEvent();
      expect(title(event), "<name> isn't there any more.");
      expect((event['tags'] as Map)['smb.who'], 'user');
      final crumbs = jsonEncode(event['breadcrumbs']);
      expect(crumbs, isNot(contains('192.168.1.1')));
      expect(crumbs, isNot(contains(RegExp(r'\bMedia\b'))));
      final all = jsonEncode(event);
      for (final name in ['192.168.1.1', 'alice', RegExp(r'\bMedia\b')]) {
        expect(all, isNot(contains(name)), reason: '$name');
      }
    });
  });
}
