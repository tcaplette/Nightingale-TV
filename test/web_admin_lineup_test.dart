// lineup-rewrite 4.3, 5.3: the web admin's Channels page shows the
// Channels and Music channels settings and, once, the rebuild's banner.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nightingale_tv/web_admin/api_client.dart';
import 'package:nightingale_tv/web_admin/app.dart';

void main() {
  late _Api api;
  setUp(() => api = _Api());

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(WebAdminApp(api: ApiClient(api.client, base: Uri.parse('http://nas.local:8484/'))));
    await tester.pumpAndSettle();
    AdminScope.of(tester.element(find.byType(Navigator).first)).router.go('/profiles/p1/channels');
    await tester.pumpAndSettle();
  }

  testWidgets('the rebuild banner shows the channel count and goes once dismissed', (tester) async {
    api.rebuilt = true;
    await start(tester);
    expect(find.byKey(const ValueKey('lineup-rebuilt-banner')), findsOneWidget);
    expect(find.text('Your channels were rebuilt'), findsOneWidget);
    expect(find.textContaining('Your library makes 14 channels now'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lineup-rebuilt-dismiss')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('POST profiles/p1/lineup/notice/dismiss'));
    expect(find.byKey(const ValueKey('lineup-rebuilt-banner')), findsNothing);
  });

  testWidgets('no banner when there was no rebuild', (tester) async {
    await start(tester);
    expect(find.byKey(const ValueKey('lineup-rebuilt-banner')), findsNothing);
    expect(find.text('Lineup'), findsOneWidget);
  });

  testWidgets('Channels: Automatic says what the library fills; a number is saved; Automatic again', (tester) async {
    await start(tester);
    expect(find.text('Automatic (up to 41)'), findsOneWidget);
    expect(find.textContaining('Your library fills up to 41 channels without repeats.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lineup-channel-limit')));
    await tester.pumpAndSettle();
    // The list stops at what the library fills, and at its mix channels.
    expect(find.text('42'), findsNothing);
    final list = find.byType(Scrollable).last;
    final twentyFive = find.descendant(of: list, matching: find.text('25'));
    await tester.scrollUntilVisible(twentyFive, 200, scrollable: list);
    await tester.ensureVisible(twentyFive);
    await tester.pumpAndSettle();
    await tester.tap(twentyFive);
    await tester.pumpAndSettle();
    expect(api.lastBody['PUT profiles/p1/lineup'], {'channelLimit': 25});
    expect(api.limit, 25);
    await tester.tap(find.byKey(const ValueKey('lineup-channel-limit')));
    await tester.pumpAndSettle();
    // The menu opens at 25: Automatic is at its top.
    final menu = find.byType(Scrollable).last;
    final automatic = find.descendant(of: menu, matching: find.text('Automatic (up to 41)'));
    await tester.scrollUntilVisible(automatic, -200, scrollable: menu);
    await tester.ensureVisible(automatic);
    await tester.pumpAndSettle();
    await tester.tap(automatic);
    await tester.pumpAndSettle();
    expect(api.lastBody['PUT profiles/p1/lineup'], {'channelLimit': null});
    expect(api.limit, isNull);
  });

  testWidgets('Clear watch history on the profile page asks first, then clears (6.3)', (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(WebAdminApp(api: ApiClient(api.client, base: Uri.parse('http://nas.local:8484/'))));
    await tester.pumpAndSettle();
    AdminScope.of(tester.element(find.byType(Navigator).first)).router.go('/profiles');
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('clear-watch-history-p1'));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Clear watch history?'), findsOneWidget);
    expect(find.textContaining('What this app remembers Home watched is removed'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.calls, isNot(contains('POST profiles/p1/watch-history/clear')));
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Clear').last);
    await tester.pumpAndSettle();
    expect(api.calls, contains('POST profiles/p1/watch-history/clear'));
    expect(find.text('Watch history cleared'), findsOneWidget);
  });

  testWidgets('Music channels: the switch saves Off and On', (tester) async {
    await start(tester);
    final toggle = find.byKey(const ValueKey('lineup-music-channels'));
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(api.lastBody['PUT profiles/p1/lineup'], {'musicChannels': false});
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(api.lastBody['PUT profiles/p1/lineup'], {'musicChannels': true});
  });
}

class _Api {
  bool rebuilt = false;
  int? limit;
  bool music = true;
  final calls = <String>[];
  final lastBody = <String, Object?>{};

  Map<String, Object?> get lineup => {
        'channelLimit': limit,
        'musicChannels': music,
        'capacity': 41,
        'minimum': 4,
        'generated': 14,
        'rebuilt': rebuilt,
      };

  late final client = MockClient((request) async {
    final path = request.url.path.replaceFirst('/api/v1/', '');
    final key = '${request.method} $path';
    calls.add(key);
    final body = request.body.isEmpty ? null : jsonDecode(request.body);
    lastBody[key] = body;
    http.Response json(Object? data, {int status = 200}) =>
        http.Response(jsonEncode(data), status, headers: {'content-type': 'application/json', 'etag': '"p1"'});
    switch (key) {
      case 'GET auth':
        return json({'password': true, 'signedIn': true});
      case 'GET me':
        return json({'id': 'u1', 'name': 'sam', 'role': 'admin', 'profiles': ['p1'], 'needsPassword': false, 'grownUp': true});
      case 'GET profiles':
        return json([
          {'id': 'p1', 'name': 'Home', 'kind': 'adult', 'color': 1, 'hasPin': false, 'exported': true, 'signedIn': true},
        ]);
      case 'GET status':
        return json({'started': true, 'device': 'nas', 'host': 'nas.local', 'profiles': [], 'canStartFresh': false});
      case 'GET profiles/p1/channels':
        return json({'logoMode': 'nowAndThen', 'plan': {'mode': 'off'}, 'premieres': {}, 'lineup': lineup, 'channels': []});
      case 'GET profiles/p1/lineup':
        return json(lineup);
      case 'PUT profiles/p1/lineup':
        final b = body as Map<String, Object?>;
        if (b.containsKey('channelLimit')) limit = b['channelLimit'] as int?;
        if (b['musicChannels'] case final bool on) music = on;
        return json(lineup);
      case 'POST profiles/p1/watch-history/clear':
        return json({'cleared': true});
      case 'POST profiles/p1/lineup/notice/dismiss':
        rebuilt = false;
        return json(lineup);
      case 'GET convert-helper':
        return json({'available': false});
      case 'GET profiles/p1/colors':
        return json({'on': false, 'palette': [], 'sources': []});
    }
    return json(request.method == 'GET' ? <String, Object?>{} : null);
  });
}
