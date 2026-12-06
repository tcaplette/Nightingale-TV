// On demand from an SMB share in the Linux app (on-demand-browse 6.6),
// against the Samba test shares (tool/test_servers, `up samba`):
//
//   SMB_PASSWORD=… flutter test integration_test/on_demand_smb_live_test.dart -d linux
//
// A profile signed in to the media share (the test library: episodes of 6
// to 8 minutes) plays an episode on demand from 1:55 and stops it at 2:00,
// well short of watched. The history is on the device and on the share; a
// second profile with the same history name, on another device, sees 2:00 as
// the resume point after a refresh.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:media_kit/media_kit.dart' hide AudioTrack;
import 'package:nightingale_tv/app_scope.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/ondemand/on_demand_schedule.dart';
import 'package:nightingale_tv/main.dart';
import 'package:nightingale_tv/ondemand/show_progress.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/server/sign_in_flow.dart';
import 'package:nightingale_tv/server/smb/smb_library.dart';
import 'package:nightingale_tv/ui/tv_screen.dart';

final _env = Platform.environment;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('stopped on demand at 2:00: the history file, and a second profile after refresh', (tester) async {
    final password = _env['SMB_PASSWORD'];
    if (password == null) {
      markTestSkipped('Set SMB_PASSWORD, with the Samba shares up.');
      return;
    }
    MediaKit.ensureInitialized();
    // A history name of its own, so nothing another check wrote counts.
    final historyName = 'On demand ${DateTime.now().millisecondsSinceEpoch}';

    Future<void> wait(Duration d) async {
      final end = DateTime.now().add(d);
      do {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      } while (DateTime.now().isBefore(end));
    }

    Future<T> io<T>(Future<T> Function() f) async => (await tester.runAsync(f)) as T;

    Future<Household> signedIn(Directory dir) async {
      final household = Household(await AppStorage.at(dir));
      await io(() async {
        await household.start();
        final flow = SignInFlow(household.app!);
        await flow.smbConnect('smb://127.0.0.1:1445/media');
        if (flow.step.stage == SignInStage.smbSignIn) await flow.smbSignIn('smbtest', password);
        expect(flow.step.stage, SignInStage.smbFolders, reason: flow.step.error ?? '');
        flow.mapSmbFolder('TV', SmbFolderType.tvShows);
        await flow.finishSmb(historyName: historyName);
        if (flow.step.stage == SignInStage.color) await flow.keepColor();
        expect(flow.finished, isTrue, reason: flow.step.error ?? '');
        flow.dispose();
      });
      final app = household.app!;
      await wait(const Duration(milliseconds: 300));
      for (var i = 0; i < 2400 && (app.refreshing || app.phase != AppPhase.ready); i++) {
        await wait(const Duration(milliseconds: 250));
      }
      expect(app.phase, AppPhase.ready, reason: app.syncError ?? '');
      return household;
    }

    final tv = await Directory.systemTemp.createTemp('ntv_od_smb_tv');
    final phone = await Directory.systemTemp.createTemp('ntv_od_smb_phone');
    addTearDown(() async {
      await tv.delete(recursive: true);
      await phone.delete(recursive: true);
    });

    // ---- The TV plays an episode on demand from 1:55, and stops at 2:00 ----
    final tvHousehold = await signedIn(tv);
    final app = tvHousehold.app!;
    final episode = app.library.episodes.firstWhere((e) => e.runtime >= const Duration(minutes: 6));
    debugPrint('OD-SMB episode ${episode.id} ${episode.title} (${episode.runtime})');
    expect(app.settings.playback.reportPlayback, isTrue);
    // The TV screen's own tuner: media_kit sets its properties once the
    // picture's Video widget is built.
    await tester.pumpWidget(NightingaleTvApp(household: tvHousehold));
    await wait(const Duration(seconds: 3));
    final tuner = AppScope.tunerOf(tester.element(find.byType(TvScreen)));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await io(() => tuner.playOnDemand(OnDemandSchedule(items: OnDemandSchedule.itemsFrom(app.library, episode), anchor: DateTime.now()),
        at: const Duration(minutes: 1, seconds: 55)));
    for (var i = 0; i < 200 && tuner.status != TunerStatus.playing; i++) {
      await wait(const Duration(milliseconds: 100));
    }
    expect(tuner.status, TunerStatus.playing, reason: tuner.error ?? '');
    // Until 2:00 on the picture.
    for (var i = 0; i < 300 && tuner.itemPosition < const Duration(minutes: 2); i++) {
      await wait(const Duration(milliseconds: 100));
    }
    final stoppedAt = tuner.itemPosition;
    debugPrint('OD-SMB stopped at $stoppedAt');
    await io(() async {
      await tuner.stop();
      await tuner.flushReports();
    });
    expect(stoppedAt.inSeconds, inInclusiveRange(119, 122));

    // ---- The history file, on the device and on the share ----
    final server = app.servers.main.key;
    final local = Directory('${app.storage.root.path}/smb_history').listSync().whereType<File>().toList();
    expect(local, isNotEmpty, reason: 'the device keeps it first');
    // `mine`: each title as [plays, last played, resume ms, resume saved].
    final mine = [
      for (final f in local)
        for (final e in ((jsonDecode(f.readAsStringSync()) as Map)['mine'] as Map).values) (e as List).cast<int>(),
    ];
    expect(mine.any((e) => e[0] == 0 && (e[2] - stoppedAt.inMilliseconds).abs() < 1500), isTrue, reason: '$mine');
    // Written to the share (at once, on a stopped viewing).
    await wait(const Duration(seconds: 3));
    expect(app.onDemandHistory.markOf(episode.id)!.position.inSeconds, closeTo(stoppedAt.inSeconds, 1));

    // ---- A second profile of the same history name, after a refresh ----
    final other = (await signedIn(phone)).app!;
    final same = other.library.episodes.firstWhere((e) => e.title == episode.title && e.season == episode.season && e.episode == episode.episode);
    final resume = await io(() => other.clientOf(same.id)!.resumePoint(same.id));
    debugPrint('OD-SMB second profile resume $resume');
    expect(resume.inSeconds, closeTo(stoppedAt.inSeconds, 1));
    final marks = await io(() => serverShowProgress(other, same.seriesKey!));
    expect(marks[same.id]!.resume.inSeconds, closeTo(stoppedAt.inSeconds, 1));
    expect(marks[same.id]!.played, isFalse);
    debugPrint('OD-SMB ok: server $server');
    // The screens go before the households close, as when the app quits.
    await tester.pumpWidget(const SizedBox.shrink());
    await wait(const Duration(seconds: 1));
    await io(tvHousehold.closeAll);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
