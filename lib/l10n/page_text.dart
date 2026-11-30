import 'dart:convert';

import 'tr.dart';

/// Fills an HTML page's `@@key@@` text and gives its scripts the text as
/// `T`, with `LANG`, at the `/*TEXTS*/` marker (design D9). The page declares
/// its language and direction (arabic-language D2).
String fillPage(String template, Map<String, String> texts) {
  final script = 'const T = ${jsonEncode(texts).replaceAll('<', r'<')}; '
      'const LANG = ${jsonEncode(currentLanguage)};';
  return template
      .replaceFirst('<html lang="en">', '<html lang="$currentLanguage" dir="${isRtl(currentLanguage) ? 'rtl' : 'ltr'}">')
      .replaceFirst('/*TEXTS*/', script)
      .replaceAllMapped(RegExp(r'@@(\w+)@@'), (m) => const HtmlEscape(HtmlEscapeMode.element).convert(texts[m[1]]!));
}
