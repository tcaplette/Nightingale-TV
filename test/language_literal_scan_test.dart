import 'dart:io';

import 'package:flutter/material.dart' show Icons;
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/ui/widgets/directional_icons.dart';

/// Hard-coded user-facing text in screens fails here (design D12).
const _allowed = {'Nightingale TV', 'TV', 'OK', 'M3U', 'JSON'};

final _patterns = [
  RegExp(r'''\bText\(\s*r?(['"])([A-Z][^'"]*)\1'''),
  RegExp(r'''\b(?:label|title|message|hint|hints|action|tooltip|labelText|helperText|hintText|semanticLabel|allLabel|rowLabel|text)\s*:\s*r?(['"])([A-Z][^'"]*)\1'''),
  // A word added to something shown: `'${name} (you)'`.
  RegExp(r'''(['"])(\s+\([a-z][a-z ]*\))\1'''),
];

List<String> scan(String root) {
  final found = <String>[];
  for (final file in Directory(root).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
    final lines = file.readAsLinesSync();
    for (final (i, line) in lines.indexed) {
      if (line.trimLeft().startsWith('//')) continue;
      for (final p in _patterns) {
        for (final m in p.allMatches(line)) {
          if (!_allowed.contains(m[2])) found.add('${file.path}:${i + 1}: ${m[2]}');
        }
      }
    }
  }
  return found;
}

/// Physical sides in UI code (arabic-language D3): each needs its directional
/// form, or a `// physical: <reason>` comment on its line or the one above.
final _physical = [
  RegExp(r'\bEdgeInsets\.only\([^)]*\b(left|right)\s*:'),
  RegExp(r'\bEdgeInsets\.fromLTRB\('),
  RegExp(r'\bAlignment\.(center|top|bottom)(Left|Right)\b'),
  RegExp(r'\bPositioned\([^)]*\b(left|right)\s*:'),
  RegExp(r'\bTextAlign\.(left|right)\b'),
  RegExp(r'\bBorderRadius\.only\([^)]*\b(top|bottom)(Left|Right)\s*:'),
  RegExp(r'\bTextDirection\.ltr\b'),
];

/// `Positioned(` and `EdgeInsets.only(` calls often run over several lines:
/// each is read from its opening to its closing bracket.
String _call(List<String> lines, int at, int column) {
  final out = StringBuffer();
  var depth = 0;
  for (var i = at; i < lines.length && i < at + 12; i++) {
    final line = i == at ? lines[i].substring(column) : lines[i];
    for (final c in line.split('')) {
      out.write(c);
      if (c == '(') depth++;
      if (c == ')' && --depth == 0) return out.toString();
    }
    out.write(' ');
  }
  return out.toString();
}

List<String> scanPhysicalSides(String root) {
  final found = <String>[];
  final opening = RegExp(r'\b(EdgeInsets\.only|Positioned|BorderRadius\.only)\(');
  for (final file in Directory(root).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
    final lines = file.readAsLinesSync();
    for (final (i, line) in lines.indexed) {
      final code = line.split('//').first;
      if (code.trim().isEmpty) continue;
      if (line.contains('// physical:') || (i > 0 && lines[i - 1].contains('// physical:'))) continue;
      final calls = [for (final m in opening.allMatches(code)) _call(lines, i, m.start)];
      final text = [code, ...calls].join(' ');
      for (final p in _physical) {
        final m = p.firstMatch(text);
        if (m != null) {
          found.add('${file.path}:${i + 1}: ${m[0]}');
          break;
        }
      }
    }
  }
  return found;
}

void main() {
  for (final root in ['lib/ui', 'lib/web_admin', 'lib/export']) {
    test('no physical left or right in $root without a reason', () {
      final found = scanPhysicalSides(root);
      expect(found, isEmpty, reason: '${found.length} places: use EdgeInsetsDirectional, AlignmentDirectional, '
          'PositionedDirectional, TextAlign.start/end or BorderRadiusDirectional, or say why with // physical: <reason>');
    });
  }

  test('no hard-coded text in the screens', () {
    expect(scan('lib/ui'), isEmpty);
  });

  test('no hard-coded text in the web admin', () {
    expect(scan('lib/web_admin'), isEmpty);
  });

  test('icons that point a way mirror right to left (DirectionalIcons, not Icons)', () {
    final pointing = RegExp(r'\bIcons\.(login|logout|format_list_numbered|playlist_play|checklist|view_timeline_outlined)\b');
    final found = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        for (final (i, line) in f.readAsLinesSync().indexed)
          if (pointing.hasMatch(line)) '${f.path}:${i + 1}',
    ];
    expect(found, isEmpty);
    for (final icon in [
      DirectionalIcons.login,
      DirectionalIcons.logout,
      DirectionalIcons.formatListNumbered,
      DirectionalIcons.playlistPlay,
      DirectionalIcons.checklist,
      DirectionalIcons.viewTimelineOutlined,
    ]) {
      expect(icon.matchTextDirection, isTrue);
    }
    // The same glyphs as their Icons namesakes.
    expect(DirectionalIcons.login.codePoint, Icons.login.codePoint);
    expect(DirectionalIcons.logout.codePoint, Icons.logout.codePoint);
    expect(DirectionalIcons.formatListNumbered.codePoint, Icons.format_list_numbered.codePoint);
    expect(DirectionalIcons.playlistPlay.codePoint, Icons.playlist_play.codePoint);
    expect(DirectionalIcons.checklist.codePoint, Icons.checklist.codePoint);
    expect(DirectionalIcons.viewTimelineOutlined.codePoint, Icons.view_timeline_outlined.codePoint);
  });

  test('the scan finds a word added to a name', () {
    final dir = Directory.systemTemp.createTempSync('literal_scan');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/page.dart').writeAsStringSync(r"""title: ServerText('${u['name']}${u['id'] == me ? ' (you)' : ''}'),""");
    expect(scan(dir.path), [endsWith(':  (you)')]);
  });
}
