import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/ondemand/on_demand_catalog.dart';
import 'package:nightingale_tv/ondemand/on_demand_history.dart';
import 'package:nightingale_tv/ondemand/on_demand_offer.dart';
import 'package:nightingale_tv/ondemand/on_demand_schedule.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/profiles/profile.dart' show ratingRank;
import 'package:nightingale_tv/ui/guide_view.dart';
import 'package:nightingale_tv/ui/on_demand_screens.dart';
import 'package:nightingale_tv/ui/portrait_watch_screen.dart';
import 'package:nightingale_tv/ui/tv_screen.dart';
import 'package:nightingale_tv/ui/widgets/broadcast_cards.dart';
import 'package:nightingale_tv/ui/widgets/transport_bar.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import 'fake_playback.dart';
import 'portrait_harness.dart';

/// On demand in the TV app (on-demand D2–D4): the button row, the guide's
/// program card, the On Demand screen, the show page and the transport bar,
/// with the D-pad, the air mouse (pointer) and touch, landscape and
/// portrait.
void main() {
  late PortraitHarness h;
  Tuner tuner() => h.tuner;
  const up = LogicalKeyboardKey.arrowUp;
  const left = LogicalKeyboardKey.arrowLeft, right = LogicalKeyboardKey.arrowRight;
  const ok = LogicalKeyboardKey.select;
  const back = LogicalKeyboardKey.escape;

  Future<void> settle(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> key(WidgetTester tester, LogicalKeyboardKey k) async {
    await tester.sendKeyEvent(k);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> keys(WidgetTester tester, List<LogicalKeyboardKey> ks) async {
    for (final k in ks) {
      await key(tester, k);
    }
  }

  List<String> lit(WidgetTester tester) => [
        for (final b in tester.widgetList<TvPointerButton>(find.byType(TvPointerButton)))
          if (b.highlighted) b.label.isEmpty && b.icon == Icons.arrow_back ? 'Back' : b.label,
      ];

  /// The TV screen playing the first episode channel, Pause and rewind on.
  Future<void> start(WidgetTester tester, {Size window = const Size(1920, 1080), bool television = true}) async {
    runAs(TargetPlatform.android, television: television);
    setWindow(tester, window);
    h = await PortraitHarness.start(tester);
    final ch = h.app.channels.firstWhere((c) => !c.isMusic);
    await tester.runAsync(() => h.app.setLastChannel(ch));
    await h.show(tester, const TvScreen());
    for (var i = 0; i < 20 && tuner().status != TunerStatus.playing; i++) {
      await settle(tester, 1);
    }
    expect(tuner().status, TunerStatus.playing);
    await tester.pump(const Duration(seconds: 6));
  }

  /// What the row offers now.
  OnDemandOffer offer() => onDemandOffer(
      channel: tuner().channel,
      schedule: tuner().schedule,
      program: tuner().program,
      now: tuner().viewNow(),
      inParty: false,
      onDemand: tuner().onDemand)!;

  /// The episode the page's main button plays for More of this show on
  /// [e]: the one after it, or (at the show's last) the show's first.
  MediaEntry nextOf(MediaEntry e) =>
      OnDemandHistory.nextEpisode(h.app.library, e) ??
      OnDemandSchedule.showEpisodes(h.app.library, e.seriesKey!).firstWhere((x) => x.season != 0);

  group('the button row (D2)', () {
    testWidgets('D-pad: Right, Up, Right to More of this show, OK; Play next focused, OK plays; Back twice is the channel live',
        (tester) async {
      await start(tester);
      final channel = tuner().channel!;
      final o = offer();
      await keys(tester, [right, up]);
      for (var i = 0; i < 6 && !(lit(tester).firstOrNull?.startsWith('More of') ?? false); i++) {
        await key(tester, right);
      }
      expect(lit(tester).single, startsWith('More of'));
      await key(tester, ok);
      await settle(tester);
      expect(find.byType(ShowPage), findsOneWidget);
      final next = nextOf(o.item);
      final main = find.widgetWithText(TvButton, 'Play next ${episodeCode(next)}');
      expect(main, findsOneWidget);
      expect(Focus.of(tester.element(find.descendant(of: main, matching: find.byType(Row)).first)).hasFocus, isTrue,
          reason: 'focus on the main button');
      await key(tester, ok);
      await settle(tester, 6);
      expect(find.byType(ShowPage), findsNothing);
      expect(tuner().onDemand, isTrue);
      expect(tuner().segment!.item!.id, next.id);
      expect(tuner().channel!.name, 'On demand');
      expect(find.descendant(of: find.byType(ChannelBanner), matching: find.byIcon(Icons.video_library)), findsOneWidget,
          reason: 'the banner shows On Demand\'s icon, not a number');
      // The transport bar on demand: the whole item, no LIVE.
      await key(tester, right);
      expect(find.byType(TransportBar), findsOneWidget);
      expect(find.text('LIVE'), findsNothing);
      expect(find.byIcon(Icons.skip_previous), findsWidgets, reason: 'Restart');
      final t = tuner().timeline;
      expect(t.to.difference(t.from), next.runtime);
      await key(tester, back);
      await key(tester, back);
      await settle(tester);
      expect(find.byType(ShowPage), findsOneWidget, reason: 'Back goes to the page it came from');
      expect(tuner().paused, isTrue);
      await key(tester, back);
      await settle(tester, 6);
      expect(find.byType(ShowPage), findsNothing);
      expect(tuner().onDemand, isFalse);
      expect(tuner().channel!.id, channel.id);
      expect(tuner().shifted, isFalse, reason: 'at its live point');
      await h.end(tester);
    });

    testWidgets('air mouse: hover shows the row, a click on More of this show opens the page, a click plays', (tester) async {
      await start(tester);
      final m = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await m.addPointer(location: const Offset(900, 500));
      addTearDown(m.removePointer);
      await m.moveTo(const Offset(910, 510));
      await tester.pump(const Duration(milliseconds: 300));
      final button = find.byWidgetPredicate((w) => w is TvPointerButton && w.label.startsWith('More of'));
      expect(button, findsOneWidget);
      await tester.tap(button, kind: PointerDeviceKind.mouse);
      await settle(tester);
      expect(find.byType(ShowPage), findsOneWidget);
      await tester.tap(find.textContaining('Play next'), kind: PointerDeviceKind.mouse);
      await settle(tester, 6);
      expect(tuner().onDemand, isTrue);
      await h.end(tester);
    });

    testWidgets('a channel key leaves on demand', (tester) async {
      await start(tester);
      final channel = tuner().channel!;
      await tester.runAsync(() => playOnDemandFrom(tester.element(find.byType(TvScreen)), h.app.library['Alpha-e3']!));
      await settle(tester);
      expect(tuner().onDemand, isTrue);
      await key(tester, LogicalKeyboardKey.channelUp);
      await settle(tester);
      expect(tuner().onDemand, isFalse);
      expect(tuner().channel!.id, isNot(channel.id));
      await h.end(tester);
    });
  });

  group('the Up Next card (3.2)', () {
    testWidgets('touch: Next episode plays the show\'s next episode when the channel plays something else next', (tester) async {
      runAs(TargetPlatform.android, television: false);
      setWindow(tester, const Size(412, 915));
      // Find a moment 50 s before an episode ends, the channel's next
      // program not that show's next episode.
      var now = DateTime.now();
      h = await PortraitHarness.start(tester, clock: () => now);
      final app = h.app;
      final ch = app.channels.firstWhere((c) => !c.isMusic);
      final schedule = app.scheduleFor(ch)!;
      var p = schedule.programAt(now);
      for (var i = 0; i < 300; i++) {
        final item = p.item;
        final next = schedule.next(p);
        final following = item == null || item.kind != MediaKind.episode ? null : OnDemandHistory.nextEpisode(app.library, item);
        if (following != null && next.item?.id != following.id && p.item!.runtime >= const Duration(minutes: 5)) break;
        p = next;
      }
      final episode = p.item!;
      now = p.end.subtract(const Duration(seconds: 50));
      await tester.runAsync(() => app.setLastChannel(ch));
      await h.show(tester, const TvScreen());
      for (var i = 0; i < 20 && tuner().status != TunerStatus.playing; i++) {
        await settle(tester, 1);
      }
      // The player's own controls (over the picture) go after a few seconds.
      await tester.pump(const Duration(seconds: 6));
      final button = find.widgetWithText(TvPointerButton, 'Next episode');
      expect(button, findsOneWidget);
      await tester.tap(button);
      await settle(tester, 6);
      expect(tuner().onDemand, isTrue);
      expect(tuner().segment!.item!.id, OnDemandHistory.nextEpisode(app.library, episode)!.id);
      await h.end(tester);
    });
  });

  group('the guide\'s program card (D3)', () {
    Future<void> openGuide(WidgetTester tester) async {
      await key(tester, LogicalKeyboardKey.keyG);
      await settle(tester, 2);
      expect(find.byType(GuideView), findsOneWidget);
    }

    testWidgets('D-pad: OK on a later program opens its card; Play this episode plays it on demand', (tester) async {
      await start(tester);
      await openGuide(tester);
      await key(tester, right);
      await key(tester, ok);
      await settle(tester, 2);
      expect(find.widgetWithText(TvButton, 'Watch channel'), findsOneWidget);
      final play = find.byWidgetPredicate((w) => w is TvButton && (w.label == 'Play this episode' || w.label == 'Play movie'));
      expect(play, findsOneWidget);
      await key(tester, LogicalKeyboardKey.arrowDown);
      await key(tester, ok);
      await settle(tester, 6);
      expect(tuner().onDemand, isTrue);
      expect(find.byType(GuideView), findsNothing);
      await h.end(tester);
    });

    testWidgets('holding OK on the program on now opens its card instead of tuning; Info too; Back closes it', (tester) async {
      await start(tester);
      final tunes = tuner().tunes;
      await openGuide(tester);
      await tester.sendKeyDownEvent(ok);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.sendKeyUpEvent(ok);
      await settle(tester, 2);
      expect(find.widgetWithText(TvButton, 'Watch channel'), findsOneWidget);
      expect(tuner().tunes, tunes);
      await key(tester, back);
      await settle(tester, 2);
      expect(find.widgetWithText(TvButton, 'Watch channel'), findsNothing);
      await key(tester, LogicalKeyboardKey.info);
      await settle(tester, 2);
      expect(find.widgetWithText(TvButton, 'Watch channel'), findsOneWidget);
      // Watch channel: the guide closes and the channel plays live.
      await key(tester, ok);
      await settle(tester, 4);
      expect(find.byType(GuideView), findsNothing);
      await h.end(tester);
    });

    testWidgets('pointer: a right-click on a program opens its card; a click on one on now tunes', (tester) async {
      await start(tester);
      await openGuide(tester);
      final cell = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_ProgramCell').first;
      await tester.tap(cell, buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
      await settle(tester, 2);
      expect(find.widgetWithText(TvButton, 'Watch channel'), findsOneWidget);
      await h.end(tester);
    });

    testWidgets('touch: a long press on a program opens its card', (tester) async {
      await start(tester, television: false);
      await openGuide(tester);
      final cell = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_ProgramCell').first;
      await tester.longPress(cell);
      await settle(tester, 2);
      expect(find.widgetWithText(TvButton, 'Watch channel'), findsOneWidget);
      await h.end(tester);
    });

    testWidgets('the header: Up lands on Menu, Left is On Demand, OK opens the On Demand screen', (tester) async {
      await start(tester);
      await openGuide(tester);
      for (var i = 0; i < 30 && lit(tester).isEmpty; i++) {
        await key(tester, up);
      }
      expect(lit(tester), ['Menu']);
      await key(tester, left);
      expect(lit(tester), ['On Demand']);
      await key(tester, ok);
      await settle(tester, 3);
      expect(find.byType(OnDemandScreen), findsOneWidget);
      await h.end(tester);
    });
  });

  group('the On Demand screen and show page (D4)', () {
    testWidgets('rows, search, a show, and a part-watched episode offers Resume or Play from the start', (tester) async {
      await start(tester);
      await tester.runAsync(() async {
        await h.app.setPlayback(h.app.settings.playback.copyWith(reportPlayback: false));
        h.app.onDemandHistory
          ..record(h.app.library['Alpha-e1']!, h.app.library['Alpha-e1']!.runtime, DateTime.now())
          ..record(h.app.library['Alpha-e2']!, const Duration(minutes: 8), DateTime.now());
      });
      unawaited(openOnDemandScreen(tester.element(find.byType(TvScreen))));
      await settle(tester, 3);
      expect(find.text('Continue watching'), findsOneWidget);
      // The D-pad starts on the first tile.
      var onFirst = false;
      FocusManager.instance.primaryFocus!.context!.visitAncestorElements((e) {
        onFirst = e.widget.key == const ValueKey('cw:Alpha-e2');
        return !onFirst;
      });
      expect(onFirst, isTrue, reason: 'focus opens on the first Continue watching tile');
      expect(find.text('Shows'), findsWidgets);
      expect(find.text('Movies'), findsWidgets);
      await tester.enterText(find.byType(TextField), 'alph');
      await settle(tester, 2);
      expect(find.byKey(const ValueKey('od:Movie 1')), findsNothing);
      final tile = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('od:alpha'));
      expect(tile, findsOneWidget);
      await tester.ensureVisible(tile);
      await tester.pump();
      await tester.tap(tile);
      await settle(tester, 3);
      expect(find.byType(ShowPage), findsOneWidget);
      expect(find.widgetWithText(TvButton, 'Resume S1 E2'), findsOneWidget, reason: 'this device\'s history with reporting off');
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('ep:Alpha-e2')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('ep:Alpha-e2')));
      await settle(tester, 2);
      expect(find.textContaining('Resume · 8:00'), findsOneWidget);
      expect(find.text('Play from the start'), findsOneWidget);
      await tester.tap(find.textContaining('Resume · 8:00'));
      await settle(tester, 6);
      expect(tuner().onDemand, isTrue);
      expect(tuner().segment!.item!.id, 'Alpha-e2');
      expect(tuner().segment!.positionAt(tuner().viewNow()).inSeconds, closeTo(480, 2));
      await h.end(tester);
    });
  });

  testWidgets('an exported stream\'s tuning card: the channel number, none for on demand in a browser', (tester) async {
    Channel channel(int number) => Channel(
          id: 'c$number',
          number: number,
          name: 'On Demand',
          icon: const ChannelIcon.builtin('movie'),
          source: const ChannelSource(includeEpisodes: false),
          order: PlaybackOrder.cyclic,
          playlist: const [],
          anchor: DateTime(2026),
          auto: false,
          logoMode: LogoMode.off,
          premieres: false,
        );
    Future<void> show(int number) => tester.pumpWidget(MaterialApp(
        theme: GuideTheme.cableGuide.toThemeData(), home: SizedBox(width: 1920, height: 1080, child: TuningCard(channel: channel(number)))));
    await show(999);
    expect(find.byType(ChannelNumberOsd), findsOneWidget, reason: 'the export lineup\'s On Demand channel');
    await show(0);
    expect(find.byType(ChannelNumberOsd), findsNothing, reason: 'a browser session\'s stream has no number');
    expect(find.text('ON DEMAND'), findsOneWidget);
  });

  group('the show page (D4)', () {
    testWidgets('the main button follows the episode watched most recently once the server answers', (tester) async {
      await start(tester);
      expect(h.app.settings.playback.reportPlayback, isTrue);
      final client = h.app.client! as FakeClient;
      final hold = client.holdProgress = Completer<void>();
      // A channel marked S1 E9 last week; S1 E1 was watched today.
      client.progress
        ..['Alpha-e1'] = (played: true, resume: Duration.zero, last: DateTime.utc(2026, 11, 27))
        ..['Alpha-e9'] = (played: true, resume: Duration.zero, last: DateTime.utc(2026, 11, 20));
      unawaited(openOnDemandPage(tester.element(find.byType(TvScreen)), ShowRef(h.app.library['Alpha-e1']!.seriesKey!)));
      await settle(tester, 3);
      expect(find.widgetWithText(TvButton, 'Play next S1 E1'), findsOneWidget, reason: 'nothing marked yet: it plays at once');
      hold.complete();
      await settle(tester, 3);
      expect(find.widgetWithText(TvButton, 'Play next S1 E2'), findsOneWidget, reason: 'after S1 E1, not after S1 E9');
      await h.end(tester);
    });
  });

  group('portrait (touch)', () {
    testWidgets('the now card\'s action opens the show page; a tap plays', (tester) async {
      await start(tester, window: const Size(412, 915), television: false);
      expect(find.byType(PortraitWatchScreen), findsOneWidget);
      final action = find.byKey(const ValueKey('portrait-on-demand'));
      expect(action, findsOneWidget);
      await tester.tap(action);
      await settle(tester, 3);
      expect(find.byType(ShowPage), findsOneWidget);
      await tester.tap(find.textContaining('Play next'));
      await settle(tester, 6);
      expect(tuner().onDemand, isTrue);
      // The now card's badge: On Demand's icon, not the channel's number.
      final number = '${h.app.channels.firstWhere((c) => !c.isMusic).number}';
      expect(find.descendant(of: find.byType(PortraitWatchScreen), matching: find.byIcon(Icons.video_library)), findsWidgets);
      expect(find.descendant(of: find.byType(PortraitWatchScreen), matching: find.text(number)), findsNWidgets(1),
          reason: 'only its row in the channel list');
      await h.end(tester);
    });

    testWidgets('the On Demand screen is a vertical list', (tester) async {
      await start(tester, window: const Size(412, 915), television: false);
      unawaited(openOnDemandScreen(tester.element(find.byType(TvScreen))));
      await settle(tester, 3);
      expect(find.byType(OnDemandScreen), findsOneWidget);
      final list = tester.widget<ListView>(find.descendant(of: find.byType(OnDemandScreen), matching: find.byType(ListView)).first);
      expect(list.scrollDirection, Axis.vertical);
      expect(tester.takeException(), isNull);
      await h.end(tester);
    });
  });

  test('a kid profile\'s catalog lists nothing above its limit', () {
    final library = portraitLibrary().restrictedTo(ratingRank('TV-Y')!);
    final catalog = OnDemandCatalog(library);
    expect([for (final s in catalog.shows) s.name], ['Delta', 'Gamma']);
    expect(catalog.movies, isEmpty, reason: 'unrated movies are left out');
    expect(catalog.filtered(search: 'alpha').shows, isEmpty);
  });
}
