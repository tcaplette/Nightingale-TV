import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/backup/backup_archive.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/ondemand/on_demand_history.dart';

import 'backup_fixtures.dart';
import 'fixtures.dart';

/// The on-demand history and Continue watching (on-demand D5).
void main() {
  final library = fakeLibrary(shows: {'Cheers': 4, 'Frasier': 3}, movies: 2);
  MediaEntry e(String id) => library[id]!;
  final t = DateTime(2026, 11, 27, 20);
  Duration pct(MediaEntry m, double p) => m.runtime * p;

  test('newest first, at most 20, one entry per item', () {
    final h = OnDemandHistory();
    for (var i = 0; i < 25; i++) {
      h.record(e('Cheers-e1'), Duration(seconds: i), t.add(Duration(minutes: i)));
      h.record(MediaEntry(id: 'x$i', kind: MediaKind.movie, title: 'x', runtime: const Duration(hours: 1)), Duration.zero, t);
    }
    expect(h.marks, hasLength(OnDemandHistory.limit));
    h.record(e('Cheers-e1'), const Duration(minutes: 1), t);
    expect(h.marks.first.itemId, 'Cheers-e1');
    expect(h.marks.where((m) => m.itemId == 'Cheers-e1'), hasLength(1));
  });

  test('Continue watching: a part-watched episode resumes; one per show, newest first', () {
    final h = OnDemandHistory()
      ..record(e('Frasier-e1'), const Duration(minutes: 2), t)
      ..record(e('Cheers-e2'), const Duration(minutes: 3), t)
      ..record(e('Cheers-e3'), const Duration(minutes: 10, seconds: 5), t);
    final row = h.continueWatching(library);
    expect([for (final c in row) c.item.id], ['Cheers-e3', 'Frasier-e1']);
    expect(row.first.position, const Duration(minutes: 10, seconds: 5));
  });

  test('a show stays at its next episode until its last is watched', () {
    final h = OnDemandHistory()..record(e('Cheers-e2'), pct(e('Cheers-e2'), 0.95), t);
    expect(h.continueWatching(library).single.item.id, 'Cheers-e3');
    expect(h.continueWatching(library).single.position, Duration.zero);
    h.record(e('Cheers-e4'), pct(e('Cheers-e4'), 0.95), t);
    expect(h.continueWatching(library), isEmpty, reason: 'the last episode is watched');
  });

  test('a movie leaves the row at 90%', () {
    final h = OnDemandHistory()..record(e('movie-1'), pct(e('movie-1'), 0.5), t);
    expect(h.continueWatching(library).single.item.id, 'movie-1');
    h.record(e('movie-1'), pct(e('movie-1'), 0.9), t);
    expect(h.continueWatching(library), isEmpty);
  });

  test('saved with the profile settings', () {
    final s = AppSettings.fresh()..onDemandHistory.record(e('Cheers-e3'), const Duration(minutes: 10, seconds: 5), t);
    final back = AppSettings.fromJson(s.toJson());
    final m = back.onDemandHistory.markOf('Cheers-e3')!;
    expect(m.position, const Duration(minutes: 10, seconds: 5));
    expect(m.seriesKey, e('Cheers-e3').seriesKey);
    expect(AppSettings.fromJson(AppSettings.fresh().toJson()).onDemandHistory.isEmpty, isTrue);
  });

  test('backup round trip carries it', () async {
    final dir = await Directory.systemTemp.createTemp('ntv_od_backup');
    addTearDown(() => dir.delete(recursive: true));
    await writeHousehold(dir, momAndKids(), fakeLibrary());
    final mom = momAndKids().first.id;
    final storage = AppStorage.existing(Directory('${dir.path}/profiles/$mom'));
    final saved = await storage.readRaw('settings.json') as Map<String, Object?>;
    final settings = AppSettings.fromJson(saved)..onDemandHistory.record(e('Cheers-e3'), const Duration(minutes: 10, seconds: 5), t);
    await storage.writeJson('settings.json', settings.toJson());
    await storage.flush();
    final built = await BackupArchive.build(dir, reason: BackupReason.manual, device: 'Test TV');
    final restored = AppSettings.fromJson({...BackupArchive.check(built.bytes).profiles[mom]!.settings!, 'installId': 'x'});
    expect(restored.onDemandHistory.markOf('Cheers-e3')!.position, const Duration(minutes: 10, seconds: 5));
  });
}
