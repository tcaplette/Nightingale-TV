import 'package:flutter/foundation.dart';

import '../reporting/session_record.dart';

/// Whether Android says the app is short of memory, so background SMB work
/// (reading files, speed checks) waits (smb-probe-cache-memory D5).
///
/// A RUNNING_LOW, RUNNING_CRITICAL, MODERATE or COMPLETE memory trim starts
/// it. Android sends no "recovered" trim, so it ends on the first memory
/// sample that isn't low, taken at least [settle] after the last such trim.
/// RUNNING_MODERATE comes during ordinary use on 1 GB TVs, so it doesn't
/// count.
class MemoryPressure {
  MemoryPressure({DateTime Function()? clock, this.onCrumb}) : _clock = clock ?? DateTime.now;

  /// The app's, fed by error reporting's trim listener and memory samples.
  static final instance = MemoryPressure();

  static const engaging = {'RUNNING_LOW', 'RUNNING_CRITICAL', 'MODERATE', 'COMPLETE'};
  static const settle = Duration(seconds: 60);

  static const pausedCrumb = 'SMB reading paused: memory short';
  static const resumedCrumb = 'SMB reading resumed';

  final DateTime Function() _clock;

  /// Says when the hold starts and ends (a `memory` crumb).
  void Function(String message, Map<String, Object?> data)? onCrumb;

  /// True while memory is short.
  final short = ValueNotifier(false);

  DateTime? _lastTrim;

  /// An Android memory-trim level, by name.
  void trim(String level) {
    if (!engaging.contains(level)) return;
    _lastTrim = _clock();
    if (short.value) return;
    short.value = true;
    onCrumb?.call(pausedCrumb, {'level': level});
  }

  /// A memory sample (every 30 s while the app is in front).
  void sample(MemorySample s) {
    if (!short.value || (s.lowMemory ?? false)) return;
    final last = _lastTrim;
    if (last != null && _clock().difference(last) < settle) return;
    short.value = false;
    onCrumb?.call(resumedCrumb, s.toContext());
  }

  /// Back to no hold and no crumbs (error reporting's reset in tests).
  void debugReset() {
    _lastTrim = null;
    short.value = false;
    onCrumb = null;
  }
}
