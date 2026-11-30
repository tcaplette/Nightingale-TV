import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The licences of what the app bundles that Flutter's licence page
/// doesn't list by itself (smb-sources): libsmb2 and OpenSSL inside
/// dart_smb2's library, FFmpeg with x264, zimg and dav1d on Android, and
/// hls.js, which the server's web player loads (docker-web-player).
/// Their texts are in `assets/licenses`, and the Arabic font's next to the
/// font (arabic-language D7).
void registerBundledLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (packages, file) in const [
      (['dart_smb2'], 'dart_smb2'),
      (['libsmb2'], 'libsmb2'),
      (['OpenSSL'], 'openssl'),
      (['FFmpeg'], 'ffmpeg'),
      (['x264'], 'x264'),
      (['zimg'], 'zimg'),
      (['dav1d'], 'dav1d'),
      (['hls.js'], 'hls_js'),
    ]) {
      yield LicenseEntryWithLineBreaks(packages, await rootBundle.loadString('assets/licenses/$file.txt'));
    }
    yield LicenseEntryWithLineBreaks(const ['Noto Sans Arabic UI'], await rootBundle.loadString('assets/fonts/OFL-NotoSansArabic.txt'));
  });
}
