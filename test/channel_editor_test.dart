// Edit channels (menu-reorganization D8; channel-editor): the list with New
// channel at the top and no app-wide settings, each kind of channel's rows
// in order, the pickers, typing a number, and a channel's retro look page.

import 'dart:io';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/commercials/break_plan.dart';
import 'package:nightingale_tv/commercials/commercial_pool.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/live/live_data.dart';
import 'package:nightingale_tv/live/live_source.dart';
import 'package:nightingale_tv/server/youtube/google_sign_in.dart';
import 'package:nightingale_tv/server/youtube/youtube_api.dart';
import 'package:nightingale_tv/ui/break_plan_editor_screen.dart';
import 'package:nightingale_tv/ui/channel_editor_screen.dart';
import 'package:nightingale_tv/ui/retro_look_screen.dart';
import 'package:nightingale_tv/ui/widgets/settings_rows.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import '../integration_test/fake_google.dart';
import 'portrait_harness.dart';
import 'youtube_app_test.dart' show addYouTube;

void main() {
  Future<PortraitHarness> openEditor(WidgetTester tester,
      {Size window = const Size(1920, 1080), TargetPlatform platform = TargetPlatform.linux}) async {
    runAs(platform);
    setWindow(tester, window);
    final h = await PortraitHarness.start(tester);
    await h.show(tester, const ChannelEditorScreen());
    await settle(tester);
    return h;
  }

  /// The channel's settings, scrolling.
  Finder details() => find.ancestor(of: find.byType(SettingsSection).first, matching: find.byType(Scrollable)).first;

  /// The setting rows, in order (the list's rows aren't settings rows):
  /// the settings scroll from the top to the end, then back.
  Future<List<String>> rows(WidgetTester tester) async {
    final position = tester.state<ScrollableState>(details()).position;
    final start = position.pixels;
    position.jumpTo(0);
    await tester.pump();
    final seen = <String>[];
    while (true) {
      for (final r in tester.widgetList<SettingsRow>(find.descendant(of: details(), matching: find.byType(SettingsRow)))) {
        if (!seen.contains(r.label)) seen.add(r.label);
      }
      if (position.pixels >= position.maxScrollExtent) break;
      position.jumpTo(min(position.pixels + 300, position.maxScrollExtent));
      await tester.pump();
    }
    position.jumpTo(start);
    await tester.pump();
    return seen;
  }

  Future<SettingsRow> row(WidgetTester tester, String id) async {
    final f = find.byKey(ValueKey('editor-$id'));
    await tester.scrollUntilVisible(f, 200, scrollable: details());
    return tester.widget<SettingsRow>(find.descendant(of: f, matching: find.byType(SettingsRow), matchRoot: true).first);
  }

  String? focused() =>
      FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<SettingsRow>()?.label;

  Future<void> select(WidgetTester tester, PortraitHarness h, Channel ch) async {
    final name = find.text(ch.displayName).first;
    await tester.ensureVisible(name);
    await tester.tap(name);
    await settle(tester);
  }

  /// Focuses [f]'s row, as the D-pad would.
  Future<void> focus(WidgetTester tester, Finder f) async {
    Focus.of(tester.element(find.descendant(of: f, matching: find.byType(Text)).first)).requestFocus();
    await tester.pump();
  }

  /// OK on setting [id], as a remote does: focus stays with the row.
  Future<void> tapRow(WidgetTester tester, String id) async {
    final f = find.byKey(ValueKey('editor-$id'));
    await tester.scrollUntilVisible(f, 200, scrollable: details());
    await focus(tester, f);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await settle(tester);
  }

  /// Pumps until [done], for real file work (at most 5 s).
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 50 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pick(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await settle(tester);
  }

  Channel current(PortraitHarness h, Channel ch) => h.app.allChannels.firstWhere((c) => c.id == ch.id);

  /// A generated show channel (not music, not a movie channel).
  Channel showChannel(PortraitHarness h) =>
      h.app.allChannels.firstWhere((c) => c.playsPrograms && !c.isCustom && !c.source.includeMovies && !c.source.includeSongs);

  group('the screen (6.1)', () {
    testWidgets('titled Edit channels; New channel at the top of the list; no app-wide settings', (tester) async {
      for (final (window, platform) in [(const Size(1920, 1080), TargetPlatform.linux), (pixel8, TargetPlatform.android)]) {
        final h = await openEditor(tester, window: window, platform: platform);
        expect(tester.widget<TvPage>(find.byType(TvPage)).title, tr.menuEditChannels);
        final newChannel = tester.getRect(find.widgetWithText(TvButton, tr.newChannel));
        final firstChannel = tester.getRect(find.text(h.app.allChannels.first.displayName).first);
        expect(newChannel.top, lessThan(firstChannel.top));
        expect(newChannel.top, lessThan(window.height * 0.3), reason: 'at the top of the list column');
        // The main Channel logo and Guide range are on Menu → Channels now.
        expect(find.text(tr.theChannelLogo), findsNothing);
        expect(find.text(tr.howFarAhead), findsNothing);
        expect(find.text('GUIDE RANGE'), findsNothing);
        expect(find.text(tr.menuGuideRange), findsNothing);
        for (final hours in GuideRange.choices) {
          expect(find.widgetWithText(TvToggle, tr.hours(hours)), findsNothing);
        }
        expect(find.byType(TvToggle), findsNothing, reason: 'no radios left');
        expect(tester.takeException(), isNull);
        await h.end(tester);
      }
    });
  });

  group('the rows (6.2)', () {
    testWidgets('a generated show channel playing In order', (tester) async {
      final h = await openEditor(tester);
      var ch = showChannel(h);
      await tester.runAsync(() => h.app.updateChannel(ch, order: PlaybackOrder.cyclic));
      await select(tester, h, ch);
      expect(find.byType(TvTextField), findsOneWidget, reason: 'the name box');
      expect(find.widgetWithText(TvButton, tr.rename), findsOneWidget);
      expect((await rows(tester)), [
        tr.number3,
        tr.icon,
        tr.favorite,
        tr.showInGuide,
        tr.menuOrder,
        tr.slotLength2,
        tr.newEpisodePremieres,
        tr.commercials,
        tr.channelLogo2,
        tr.retroLook,
      ]);
      ch = current(h, ch);
      expect((await row(tester, 'number')).value, '${ch.number}');
      expect((await row(tester, 'order')).value, PlaybackOrder.cyclic.label);
      expect((await row(tester, 'slot-length')).value, tr.off);
      expect((await row(tester, 'retro')).value, tr.menuMainSettingOnly);
      // Section headings, in order.
      final headings = [for (final s in tester.widgetList<SettingsSection>(find.byType(SettingsSection))) s.title];
      expect(headings, [tr.channel3, tr.menuWhatPlays, tr.menuOnScreen]);
      await h.end(tester);
    });

    testWidgets('picking Shuffled adds Reshuffle now after New episode premieres, with Order still focused', (tester) async {
      final h = await openEditor(tester);
      final ch = showChannel(h);
      await tester.runAsync(() => h.app.updateChannel(ch, order: PlaybackOrder.cyclic));
      await select(tester, h, ch);
      await tapRow(tester, 'order');
      expect(find.text(PlaybackOrder.weighted.label), findsOneWidget, reason: 'the picker has every order');
      await pick(tester, 'order-random');
      expect(current(h, ch).order, PlaybackOrder.random);
      final labels = (await rows(tester));
      expect(labels.indexOf(tr.menuReshuffleNow), labels.indexOf(tr.newEpisodePremieres) + 1);
      expect(focused(), tr.menuOrder);
      await h.end(tester);
    });

    testWidgets('a custom channel: Content first in What plays, Remove channel last in red', (tester) async {
      final h = await openEditor(tester);
      late Channel ch;
      await tester.runAsync(() async {
        ch = await h.app.createCustomChannel('80s TV', ChannelSource(seriesKeys: [h.app.library.series.first.key]));
      });
      await settle(tester);
      await select(tester, h, ch);
      final labels = (await rows(tester));
      expect(labels.indexOf(tr.menuContent), labels.indexOf(tr.showInGuide) + 1, reason: 'What plays starts with Content');
      expect(labels.last, tr.removeChannel);
      expect((await row(tester, 'remove')).danger, isTrue);
      expect(labels, contains(tr.menuReshuffleNow), reason: 'custom channels play shuffled');
      await h.end(tester);
    });

    testWidgets("a live channel: only the name, Number, Icon, Source's logo, Favorite, Show in guide, Channel logo and Retro look",
        (tester) async {
      final h = await openEditor(tester);
      await tester.runAsync(() async {
        final source = LiveSource(id: 'iptv', kind: LiveSourceKind.m3u, name: 'My IPTV', playlistUrl: 'http://provider/x.m3u');
        await h.app.live.addSource(source, const [
          LiveChannelInfo(key: 'k0', name: 'WXYZ', number: '2.1', group: 'Locals', url: 'http://p/0.ts', hasGuide: false),
        ]);
        await h.app.live.choose(source, {'k0'}, taken: {for (final c in h.app.allChannels) c.number}, groups: h.app.settings.groups);
      });
      await settle(tester);
      final live = h.app.allChannels.firstWhere((c) => c.isLive);
      await select(tester, h, live);
      expect(find.byType(TvTextField), findsOneWidget);
      expect((await rows(tester)), [
        tr.number3,
        tr.icon,
        tr.sourcesLogo,
        tr.favorite,
        tr.showInGuide,
        tr.channelLogo2,
        tr.retroLook,
      ]);
      await h.end(tester);
    });

    testWidgets('a YouTube channel: no order, slot length, premieres, commercials, logo or retro look; its summary names it',
        (tester) async {
      late FakeGoogle google;
      await tester.runAsync(() async {
        google = await FakeGoogle.start();
        GoogleEndpoints.override = GoogleEndpoints(oauth: google.url, api: google.url);
        google.channels['UCcook'] = FakeChannel('UCcook', 'Cooking Daily', videos: [
          FakeVideo('v1', published: DateTime.utc(2026, 11, 20), length: const Duration(minutes: 10)),
        ]);
        google.accounts['mom'] = FakeAccount('mom', title: 'Mom', subscriptions: ['UCcook']);
      });
      addTearDown(() async {
        GoogleEndpoints.override = null;
        await tester.runAsync(google.close);
      });
      final h = await openEditor(tester);
      // Widget tests answer every HTTP request with 400: the fake Google
      // server is reached for real.
      await tester.runAsync(() => HttpOverrides.runWithHttpOverrides(() async {
        final yt = await addYouTube(h.app, google, 'mom');
        await h.app.setYouTubePicks(yt.key, [
          const YouTubeSubscription(channelId: 'UCcook', title: 'Cooking Daily', avatarUrl: 'https://yt3.ggpht.com/UCcook=s88'),
        ], refresh: false);
      }, _RealHttp()));
      await settle(tester);
      final ch = h.app.allChannels.firstWhere((c) => c.isYouTube);
      await select(tester, h, ch);
      expect((await rows(tester)), [tr.number3, tr.icon, tr.favorite, tr.showInGuide]);
      expect(find.textContaining(tr.youTubeChannelSource(h.app.youTubeTitleOf(ch))), findsOneWidget);
      await h.end(tester);
    });

    testWidgets('a music channel: Order reads Shuffled and opens nothing', (tester) async {
      final h = await openEditor(tester);
      final ch = h.app.allChannels.firstWhere((c) => c.isMusic);
      await select(tester, h, ch);
      expect((await row(tester, 'order')).value, tr.shuffled);
      await tapRow(tester, 'order');
      expect(find.byType(Dialog), findsNothing);
      final labels = (await rows(tester));
      expect(labels, isNot(contains(tr.slotLength2)));
      expect(labels, isNot(contains(tr.newEpisodePremieres)));
      await h.end(tester);
    });

    testWidgets('Show in guide off hides the channel and marks it in the list', (tester) async {
      final h = await openEditor(tester);
      final ch = showChannel(h);
      await select(tester, h, ch);
      await tapRow(tester, 'show-in-guide');
      expect(current(h, ch).hidden, isTrue);
      expect(h.app.channels.any((c) => c.id == ch.id), isFalse, reason: 'out of the guide');
      expect(tester.widget<SettingsSwitchRow>(find.byKey(const ValueKey('editor-show-in-guide'))).on, isFalse);
      expect(find.byIcon(Icons.visibility_off), findsWidgets);
      await h.end(tester);
    });
  });

  group('the pickers (6.3)', () {
    testWidgets('Slot length 30 min shows its three rows; Off takes them away with Slot length still focused', (tester) async {
      final h = await openEditor(tester);
      final ch = showChannel(h);
      await select(tester, h, ch);
      await tapRow(tester, 'slot-length');
      await pick(tester, 'slot-30');
      expect(current(h, ch).slotRule?.length, const Duration(minutes: 30));
      expect((await row(tester, 'slot-length')).value, tr.min(30));
      final labels = (await rows(tester));
      final at = labels.indexOf(tr.slotLength2);
      expect(labels.sublist(at + 1, at + 4), [tr.tail, tr.fillerPool2, tr.offlineImage]);
      expect((await row(tester, 'offline-image')).value, tr.defaultCard);
      expect(focused(), tr.slotLength2);
      await tapRow(tester, 'slot-length');
      await pick(tester, 'slot-off');
      expect(current(h, ch).slotRule, isNull);
      expect((await rows(tester)), isNot(contains(tr.tail)));
      expect((await rows(tester)), isNot(contains(tr.fillerPool2)));
      expect((await rows(tester)), isNot(contains(tr.offlineImage)));
      expect(focused(), tr.slotLength2);
      await h.end(tester);
    });

    testWidgets('Filler pool picks a named pool; Tail Offline image takes Filler pool away', (tester) async {
      final h = await openEditor(tester);
      late CommercialPool pool;
      await tester.runAsync(() async {
        pool = await h.app.createPool();
        await h.app.renamePool(pool, 'Saturday ads');
      });
      final ch = showChannel(h);
      await tester.runAsync(() => h.app.setSlotRule(ch, SlotRule(length: const Duration(minutes: 30))));
      await settle(tester);
      await select(tester, h, ch);
      expect((await row(tester, 'filler-pool')).value, tr.allPools);
      await tapRow(tester, 'filler-pool');
      expect(find.byKey(const ValueKey('pool-all')), findsOneWidget);
      await pick(tester, 'pool-${pool.id}');
      expect(current(h, ch).slotRule?.poolId, pool.id);
      expect((await row(tester, 'filler-pool')).value, 'Saturday ads');
      await tapRow(tester, 'tail');
      await pick(tester, 'tail-offline');
      expect(current(h, ch).slotRule?.tail, TailMode.offline);
      expect((await rows(tester)), isNot(contains(tr.fillerPool2)));
      expect(focused(), tr.tail);
      await h.end(tester);
    });

    testWidgets('Offline image reads Your image while one is set; Use the default card clears it, focus on Offline image',
        (tester) async {
      final h = await openEditor(tester);
      final ch = showChannel(h);
      await tester.runAsync(
          () => h.app.setSlotRule(ch, SlotRule(length: const Duration(minutes: 30), offlineImage: 'card.png')));
      await settle(tester);
      await select(tester, h, ch);
      expect((await row(tester, 'offline-image')).value, tr.menuYourImage);
      final labels = await rows(tester);
      expect(labels.indexOf(tr.menuUseDefaultCard), labels.indexOf(tr.offlineImage) + 1);
      await tapRow(tester, 'default-card');
      expect(current(h, ch).slotRule?.offlineImage, isNull);
      // The setting is saved (real file work) before focus moves.
      await until(tester, () => focused() == tr.offlineImage);
      expect(focused(), tr.offlineImage);
      expect((await row(tester, 'offline-image')).value, tr.defaultCard);
      expect(await rows(tester), isNot(contains(tr.menuUseDefaultCard)));
      await h.end(tester);
    });

    testWidgets('Commercials: Main setting, Off, Automatic and Custom; Custom opens the break plan editor', (tester) async {
      final h = await openEditor(tester);
      final ch = showChannel(h);
      await select(tester, h, ch);
      expect((await row(tester, 'commercials')).value, tr.mainSetting(h.app.settings.commercialPlan.mode.label));
      await tapRow(tester, 'commercials');
      await pick(tester, 'commercials-automatic');
      expect(current(h, ch).commercialPlan?.mode, BreakMode.automatic);
      expect((await row(tester, 'commercials')).value, BreakMode.automatic.label);
      await tapRow(tester, 'commercials');
      await pick(tester, 'commercials-custom');
      expect(find.byType(BreakPlanEditorScreen), findsOneWidget);
      await h.end(tester);
    });

    testWidgets('Channel logo reads "Main setting (Now and then)" when following, and sets its own', (tester) async {
      final h = await openEditor(tester);
      final ch = showChannel(h);
      await select(tester, h, ch);
      expect((await row(tester, 'channel-logo')).value, tr.mainSetting(tr.nowAndThen));
      await tapRow(tester, 'channel-logo');
      expect(find.text(tr.theChannelLogo), findsOneWidget, reason: 'the help is in the picker');
      await pick(tester, 'logo-off');
      expect(current(h, ch).logoMode, LogoMode.off);
      expect((await row(tester, 'channel-logo')).value, LogoMode.off.label);
      expect(focused(), tr.channelLogo2);
      await tapRow(tester, 'channel-logo');
      await pick(tester, 'logo-main');
      expect(current(h, ch).logoMode, isNull);
      await h.end(tester);
    });
  });

  group('typing a number (6.4)', () {
    Future<void> openNumber(WidgetTester tester) async {
      await tapRow(tester, 'number');
      expect(find.text(tr.menuNumberTitle), findsOneWidget);
    }

    testWidgets('105 swaps with the channel that had 105', (tester) async {
      final h = await openEditor(tester);
      final a = h.app.allChannels[0], b = h.app.allChannels[1];
      await tester.runAsync(() => h.app.updateChannel(b, number: 105));
      await settle(tester);
      final was = current(h, a).number;
      await select(tester, h, a);
      await openNumber(tester);
      expect(find.text(tr.menuNumberSwap), findsOneWidget);
      final box = tester.widget<TvTextField>(find.descendant(of: find.byType(Dialog), matching: find.byType(TvTextField)));
      expect(box.controller.text, '$was', reason: 'the current number filled in');
      expect(box.autofocus, isTrue, reason: 'the keyboard opens');
      await tester.enterText(find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)), '105');
      await tester.tap(find.widgetWithText(TvButton, tr.save));
      await until(tester, () => find.byType(Dialog).evaluate().isEmpty);
      await settle(tester);
      expect(find.byType(Dialog), findsNothing);
      expect(current(h, a).number, 105);
      expect(current(h, b).number, was);
      expect(focused(), tr.number3);
      await h.end(tester);
    });

    testWidgets('0 shows the message and changes nothing; Back changes nothing', (tester) async {
      final h = await openEditor(tester);
      final a = h.app.allChannels.first;
      final was = a.number;
      await select(tester, h, a);
      await openNumber(tester);
      await tester.enterText(find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)), '0');
      await tester.tap(find.widgetWithText(TvButton, tr.save));
      await settle(tester);
      expect(find.text(tr.menuNumberTooLow), findsOneWidget);
      expect(current(h, a).number, was);
      await tester.enterText(find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)), '42');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byType(Dialog), findsNothing);
      expect(current(h, a).number, was);
      await h.end(tester);
    });

    testWidgets('OK, a click and a tap each open it', (tester) async {
      final h = await openEditor(tester);
      await select(tester, h, h.app.allChannels.first);
      Future<void> close() async {
        expect(find.text(tr.menuNumberTitle), findsOneWidget);
        await tester.tap(find.widgetWithText(TvButton, tr.cancel));
        await settle(tester);
        expect(find.byType(Dialog), findsNothing);
      }

      // OK on the focused row.
      final number = find.byKey(const ValueKey('editor-number'));
      await tester.ensureVisible(number);
      Focus.of(tester.element(find.descendant(of: number, matching: find.byType(Text)).first)).requestFocus();
      await settle(tester);
      expect(focused(), tr.number3);
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await settle(tester);
      await close();
      // A mouse click.
      final mouse = await tester.startGesture(tester.getCenter(number), kind: PointerDeviceKind.mouse);
      await mouse.up();
      await settle(tester);
      await close();
      // A tap.
      await tester.tap(number);
      await settle(tester);
      await close();
      await h.end(tester);
    });
  });

  group("a channel's retro look (6.5)", () {
    testWidgets('CRT effect → Arcade sets only that, and the row reads Set for this channel', (tester) async {
      final h = await openEditor(tester);
      final ch = showChannel(h);
      await select(tester, h, ch);
      expect((await row(tester, 'retro')).value, tr.menuMainSettingOnly);
      await tapRow(tester, 'retro');
      expect(find.byType(ChannelRetroPage), findsOneWidget);
      expect(find.text(retroExportNote), findsOneWidget);
      final main = h.app.settings.retro;
      SettingsRow retroRow(String id) => tester.widget<SettingsRow>(find.byKey(ValueKey('retro-$id')));
      expect(retroRow('shape').value, tr.mainSetting(main.shape.label));
      expect(retroRow('surround').value, tr.mainSetting(main.surround.label));
      expect(retroRow('crt').value, tr.mainSetting(main.crt.label));
      expect(retroRow('overlay').value, tr.mainSetting(main.overlay.label));
      await focus(tester, find.byKey(const ValueKey('retro-crt')));
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await settle(tester);
      expect(find.byKey(const ValueKey('retro-crt-main')), findsOneWidget);
      await pick(tester, 'retro-crt-arcade');
      final own = current(h, ch).retro;
      expect(own.crt, CrtStyle.arcade);
      expect((own.shape, own.surround, own.overlay), (null, null, null), reason: 'the others follow the main ones');
      expect(retroRow('crt').value, CrtStyle.arcade.label);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester, 10);
      expect(find.byType(ChannelRetroPage), findsNothing);
      expect((await row(tester, 'retro')).value, tr.menuSetForChannel);
      await h.end(tester);
    });
  });
}

Future<void> settle(WidgetTester tester, [int rounds = 4]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// HttpClients that reach the network (here, the fake Google server).
class _RealHttp extends HttpOverrides {}
