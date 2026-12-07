// lineup-rewrite 3.8 (design D12): the allocator places the large library
// with 60,000 songs in under 2 seconds on the desktop, and a refresh gets
// the same lineup through Isolate.run as on the main isolate.
//
// A wall-clock budget: a wide parallel run starves it of CPU, so it runs
// apart from one (dart_test.yaml).
@Tags(['realtime'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/channels/lineup_allocator.dart';

import 'lineup_fixture.dart';

void main() {
  final library = syntheticHugeMusic();

  test('the large library and 60,000 songs: under 2 seconds', () {
    // Once to warm the VM up, then the fastest of three timed runs, so other
    // tests sharing the machine (the suite runs 12 at once) don't count.
    LineupAllocator(library).allocate();
    var fastest = const Duration(days: 1);
    for (var i = 0; i < 3; i++) {
      final watch = Stopwatch()..start();
      final allocation = LineupAllocator(library).allocate();
      watch.stop();
      expect(allocation.channels, isNotEmpty);
      if (watch.elapsed < fastest) fastest = watch.elapsed;
    }
    expect(fastest, lessThan(const Duration(seconds: 2)), reason: 'took ${fastest.inMilliseconds} ms');
  });

  test('a refresh gets the same lineup with and without the isolate', () async {
    final first = LineupAllocator(library).allocate();
    final current = {for (final c in first.channels) c.id: (shows: c.shows, items: c.items)};
    String text(LineupAllocation a) =>
        [for (final c in a.channels) '${c.id} ${c.shows.join(',')} ${c.items.join(',')} ${c.evening.join(',')}'].join('\n');
    final inline = await LineupAllocator(library, current: current).allocateInBackground(background: false);
    final isolate = await LineupAllocator(library, current: current).allocateInBackground(background: true);
    expect(text(isolate), text(inline));
    expect(isolate.capacity, inline.capacity);
    expect(library.songs.length, greaterThan(LineupAllocator.backgroundTitles), reason: 'a refresh runs it in the background');
  });
}
