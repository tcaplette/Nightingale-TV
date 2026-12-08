import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_scope.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/server/server_set.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/servers_screen.dart';
import 'package:nightingale_tv/ui/widgets/settings_rows.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import 'backup_fixtures.dart';
import 'fake_playback.dart';
import 'fixtures.dart';

/// Menu → Servers → Manage servers on the TV (multi-server 7.1): rows, Move up/down, quality
/// limit and Remove, by D-pad and by touch.
void main() {
  late Directory dir;
  late Household h;
  late Tuner tuner;

  Future<void> settle(WidgetTester tester, [int rounds = 15]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Pumps until [done] holds (real async work, such as disk writes, can
  /// take longer under load than a fixed number of rounds), at most ~10 s.
  Future<void> settleUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 500 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(3200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('servers_screen');
      await writeHousehold(dir, momAndKids().take(1).toList(), fakeLibrary());
      h = await openHousehold(dir);
      await h.select(h.profiles.first);
      final plex = ServerSession(
          kind: ServerKind.plex,
          serverUrl: 'http://plex.example:32400',
          serverName: 'Basement Plex',
          serverId: 'plex-1',
          userId: '7',
          userName: 'dad',
          accessToken: 't',
          deviceId: 'd');
      await h.app!.addServer(plex, FakeClient([], serverUrl: plex.serverUrl), refresh: false);
    });
    tuner = Tuner(h.app!, player: FakePlayer([]));
    addTearDown(() async {
      tuner.dispose();
      await tester.runAsync(() async {
        final app = h.app;
        h.leave();
        h.backups!.dispose();
        // Writes still under way finish before the folder goes.
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await app?.storage.flush().timeout(const Duration(seconds: 2), onTimeout: () {});
        await dir.delete(recursive: true);
      });
    });
    // The scopes above the app, as main() has them, so pushed screens see them.
    await tester.pumpWidget(HouseholdScope(
      household: h,
      child: AppScope(
        app: h.app!,
        tuner: tuner,
        child: MaterialApp(theme: GuideTheme.cableGuide.toThemeData(), home: const ServersScreen()),
      ),
    ));
    await settle(tester);
  }

  String? focused() => (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TvButton>()?.label ?? FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<SettingsRow>()?.label);

  testWidgets('every server is listed with its kind, state and user; the main one has no Remove', (tester) async {
    await start(tester);
    expect(find.textContaining('Basement Plex'), findsWidgets);
    expect(find.textContaining('Plex · OK'), findsOneWidget);
    expect(find.textContaining('Main server'), findsOneWidget);
    expect(find.textContaining('Signed in as dad'), findsOneWidget);
    expect(find.text('Signing out of this profile changes its main server.'), findsOneWidget);
    expect(find.widgetWithText(TvButton, 'Remove'), findsOneWidget);
  });

  testWidgets('no Add a server and no kinds line; the first control shown has the focus (servers-menu-default-colour)',
      (tester) async {
    await start(tester);
    expect(find.widgetWithText(TvButton, 'Add a server'), findsNothing);
    expect(find.byKey(const ValueKey('server-kinds-help')), findsNothing);
    expect(find.textContaining('You can add Jellyfin'), findsNothing);
    // Two sources and no share: the colours toggle comes first.
    expect(FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TvToggle>()?.label,
        'Server colours in the guide');
  });

  testWidgets("one source (no colours toggle): the first server's first button has the focus", (tester) async {
    await start(tester);
    final plex = h.app!.servers.all.firstWhere((s) => s.kind == ServerKind.plex).key;
    await tester.runAsync(() => h.app!.removeServer(plex));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(HouseholdScope(
      household: h,
      child: AppScope(
        app: h.app!,
        tuner: tuner,
        child: MaterialApp(theme: GuideTheme.cableGuide.toThemeData(), home: const ServersScreen()),
      ),
    ));
    await settle(tester);
    expect(find.byType(TvToggle), findsNothing);
    expect(focused(), 'Quality limit');
  });

  testWidgets('Move up with the D-pad puts Plex first, kept after a restart', (tester) async {
    await start(tester);
    // Down to the Plex row's buttons: Move up is its first enabled one.
    for (var i = 0; i < 12 && !(focused() == 'Move up' && _onRowOf(tester, 'Basement Plex')); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await settle(tester, 3);
      if (focused() == 'Move down' && !_onRowOf(tester, 'Basement Plex')) continue;
    }
    expect(focused(), 'Move up');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(h.app!.servers.order, ['s2', ServerSet.mainKey]);
    // The order's save is queued, and a restart reads what's on disk. The
    // write runs on the test's clock, so it's pumped until it lands.
    var saved = false;
    unawaited(h.app!.storage.flush().then((_) => saved = true));
    await settleUntil(tester, () => saved);
    expect(saved, isTrue, reason: 'the order is saved');
    await tester.runAsync(() async {
      final again = await openHousehold(dir);
      await again.select(again.profiles.first);
      expect(again.app!.servers.order, ['s2', ServerSet.mainKey]);
      final reopened = again.app;
      again.leave();
      again.backups!.dispose();
      // Its writes finish before the folder goes.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await reopened?.storage.flush().timeout(const Duration(seconds: 2), onTimeout: () {});
    });
  });

  testWidgets('a quality limit and Remove by touch', (tester) async {
    await start(tester);
    await tester.tap(find.widgetWithText(TvButton, 'Quality limit').last);
    await settle(tester);
    await tester.tap(find.text('2 Mbps'));
    // The page's pop transition ends before the next tap.
    await settle(tester, 30);
    await settleUntil(tester, () => find.textContaining('Quality: 2 Mbps').evaluate().isNotEmpty);
    expect(h.app!.servers.byKey('s2')!.qualityLimit, 2000000);
    expect(find.textContaining('Quality: 2 Mbps'), findsOneWidget);
    await tester.tap(find.widgetWithText(TvButton, 'Remove'));
    await settle(tester);
    await tester.tap(find.widgetWithText(TvButton, 'Remove').last);
    await settle(tester, 40);
    await settleUntil(tester, () => !h.app!.servers.multiple);
    expect(h.app!.servers.multiple, isFalse);
    expect(find.textContaining('Basement Plex'), findsNothing);
  });

  testWidgets('with five servers, the counts are worked out once per library, not on every status update (multi-server-memory D5)',
      (tester) async {
    await start(tester);
    final app = h.app!;
    await tester.runAsync(() async {
      for (final (i, kind) in [ServerKind.jellyfin, ServerKind.emby, ServerKind.plex].indexed) {
        final session = ServerSession(
            kind: kind,
            serverUrl: 'http://more-$i.example',
            serverName: 'More $i',
            serverId: 'more-$i',
            userId: 'u',
            userName: 'u',
            accessToken: 't',
            deviceId: 'd');
        await app.addServer(session, FakeClient([], serverUrl: session.serverUrl), refresh: false);
      }
    });
    await settle(tester);
    expect(app.servers.ordered, hasLength(5));
    List<String> shown() => [for (final e in find.byType(Text).evaluate()) (e.widget as Text).data ?? ''];
    final before = shown();
    // A new library (as a scan's end brings), then a scan's status lines.
    app.library = app.library.withYouTubeVideos(app.library.youtubeVideos);
    final walks = app.serverCountWalks;
    for (var i = 0; i < 50; i++) {
      app.syncStatus = 'Scanning More 1 (2 of 5): $i';
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      app.notifyListeners();
      await tester.pump();
    }
    expect(app.serverCountWalks - walks, 1, reason: 'once for the new library');
    expect(shown(), before);
  });
}

/// Whether focus is inside the card that names [server].
bool _onRowOf(WidgetTester tester, String server) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  var found = false;
  context.visitAncestorElements((e) {
    if (e.widget is Column) {
      final texts = find.descendant(of: find.byElementPredicate((x) => x == e), matching: find.textContaining(server));
      if (texts.evaluate().isNotEmpty) {
        found = true;
        return false;
      }
    }
    return true;
  });
  return found;
}
