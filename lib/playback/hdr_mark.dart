import 'package:flutter/foundation.dart';

import '../data/app_storage.dart';

/// Whether this device's decoder was seen ignoring the request to turn HDR
/// into SDR (hdr-sdr-fallback D3). Saved in the app's data folder beside the
/// profiles, so it belongs to this device: never to a profile, a backup or
/// Household sync. Never cleared on its own, since the decoder doesn't
/// change; clearing the app's data clears it.
class HdrMark extends ChangeNotifier {
  HdrMark._();

  static final instance = HdrMark._();

  static const file = 'device_playback.json';

  AppStorage? _storage;
  bool _marked = false;

  bool get marked => _marked;

  Future<void> load(AppStorage storage) async {
    _storage = storage;
    final saved = await storage.readJson(file);
    _marked = saved is Map && saved['hdrToSdrIgnored'] == true;
  }

  /// Marks the device; true the first time, false when it already was.
  /// Listeners (the tuner) then have the playing item decided again.
  Future<bool> mark() async {
    if (_marked) return false;
    _marked = true;
    notifyListeners();
    await _storage?.writeJson(file, {'hdrToSdrIgnored': true});
    return true;
  }

  @visibleForTesting
  void reset() {
    _storage = null;
    _marked = false;
  }
}
