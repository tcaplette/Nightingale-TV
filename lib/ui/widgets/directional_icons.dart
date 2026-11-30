import 'package:flutter/widgets.dart';

/// Material icons that point one way, which Material mirrors right to left
/// but Flutter's [Icons] don't (arabic-language D3): the same glyphs, flipped
/// in Arabic. Use these instead of their `Icons` namesakes;
/// test/language_literal_scan_test.dart keeps it so. Media controls aren't
/// here: the transport bar stays left to right in every language.
abstract final class DirectionalIcons {
  static const login = IconData(0xe3b2, fontFamily: 'MaterialIcons', matchTextDirection: true);
  static const logout = IconData(0xe3b3, fontFamily: 'MaterialIcons', matchTextDirection: true);
  static const formatListNumbered = IconData(0xe2b9, fontFamily: 'MaterialIcons', matchTextDirection: true);
  static const playlistPlay = IconData(0xe4d4, fontFamily: 'MaterialIcons', matchTextDirection: true);
  static const checklist = IconData(0xe15b, fontFamily: 'MaterialIcons', matchTextDirection: true);
  static const viewTimelineOutlined = IconData(0xf0691, fontFamily: 'MaterialIcons', matchTextDirection: true);
}
