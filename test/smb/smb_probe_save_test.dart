import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/server/smb/smb_probe.dart';

/// How often the file info is saved (smb-probe-cache-memory D4).
void main() {
  test('files read one by one for 5 minutes with no batch: at most 3 saves', () {
    fakeAsync((clock) {
      var saves = 0;
      final later = SaveLater(() async => saves++);
      // A file read every 2 s, as the old 10 s timer would have saved 30 times.
      for (var s = 0; s < 300; s += 2) {
        later.changed();
        clock.elapse(const Duration(seconds: 2));
      }
      expect(saves, lessThanOrEqualTo(3));
      expect(saves, greaterThan(0));
    });
  });

  test('a batch saves at once; the timer starts again only on a later change', () {
    fakeAsync((clock) {
      var saves = 0;
      final later = SaveLater(() async => saves++);
      later.changed();
      clock.elapse(const Duration(seconds: 30));
      expect(later.pending, isTrue);
      later.now();
      clock.flushMicrotasks();
      expect((saves, later.pending), (1, false));
      // Nothing changed: the old timer doesn't save again.
      clock.elapse(const Duration(minutes: 5));
      expect(saves, 1);
      later.changed();
      expect(later.pending, isTrue);
      clock.elapse(const Duration(minutes: 1, seconds: 59));
      expect(saves, 1);
      clock.elapse(const Duration(seconds: 1));
      expect((saves, later.pending), (2, false));
    });
  });

  test('no change, no timer', () {
    fakeAsync((clock) {
      var saves = 0;
      final later = SaveLater(() async => saves++);
      clock.elapse(const Duration(minutes: 10));
      expect((saves, later.pending), (0, false));
    });
  });
}
