import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/channels/server_colors.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';

void main() {
  const g = GuideTheme.cableGuide;

  test('every colour, both shades, keeps 4.5:1 with white, dimmed and accent text', () {
    for (final c in ServerColor.palette) {
      for (final shade in [c.cell, c.alternate]) {
        for (final text in [g.text, g.textDim, g.accent]) {
          expect(ServerColor.contrast(text, shade), greaterThanOrEqualTo(4.5), reason: '${c.name} $text');
        }
      }
    }
  });

  test("none is the highlight, the now line or the guide's own blue", () {
    for (final c in ServerColor.palette) {
      for (final taken in [g.focus, g.nowLine, g.cell, g.cellAlt]) {
        // Told apart by colour, not only by lightness.
        final d = [(c.cell.r - taken.r), (c.cell.g - taken.g), (c.cell.b - taken.b)].fold<double>(0, (n, x) => n + x * x);
        expect(d, greaterThan(0.04), reason: '${c.name} against $taken');
      }
    }
    expect(ServerColor.palette.map((c) => c.name).toSet().length, 9);
  });

  test('defaults by kind, the next unused one for a second of a kind, and saved choices', () {
    final c = ServerColor.assign([
      (key: 'main', kind: ServerKind.jellyfin),
      (key: 's2', kind: ServerKind.plex),
      (key: 's3', kind: ServerKind.smb),
      (key: 's4', kind: ServerKind.smb),
      (key: 'live:a', kind: null),
      (key: 's5', kind: ServerKind.emby),
    ], const {});
    expect({for (final e in c.entries) e.key: e.value.name},
        {'main': 'purple', 's2': 'amber', 's3': 'teal', 's4': 'green', 'live:a': 'slate', 's5': 'magenta'});
    final saved = ServerColor.assign([(key: 'main', kind: ServerKind.jellyfin), (key: 's2', kind: ServerKind.plex)], {'s2': 'wine'});
    expect(saved['s2']!.name, 'wine');
    expect(saved['main']!.name, 'purple');
  });

  test('Default (servers-menu-default-colour): kept by name, drawn from the theme, and frees its kind\'s colour', () {
    expect(ServerColor.byName('default'), same(ServerColor.defaultColor));
    expect(ServerColor.defaultColor.label, 'Default');
    expect(ServerColor.palette, isNot(contains(ServerColor.defaultColor)), reason: 'never the next unused colour');
    final c = ServerColor.assign(
        [(key: 'main', kind: ServerKind.jellyfin), (key: 's2', kind: ServerKind.jellyfin)], {'main': 'default'});
    expect(c['main'], same(ServerColor.defaultColor));
    expect(c['s2']!.name, 'purple', reason: 'the Jellyfin colour is free for the second Jellyfin server');
    const other = GuideTheme(
        name: 'x', backgroundTop: Color(0xFF000001), backgroundBottom: Color(0xFF000002), panel: Color(0xFF000003),
        header: Color(0xFF000004), channelColumn: Color(0xFF000005), cell: Color(0xFF000006), cellAlt: Color(0xFF000007),
        cellBorder: Color(0xFF000008), focus: Color(0xFF000009), onFocus: Color(0xFF00000A), accent: Color(0xFF00000B),
        text: Color(0xFF00000C), textDim: Color(0xFF00000D), nowLine: Color(0xFF00000E), displayFont: 'a', bodyFont: 'b', radius: 4);
    final d = ServerColor.defaultColor;
    expect((d.cellIn(other), d.alternateIn(other), d.bandIn(other)), (other.cell, other.cellAlt, other.channelColumn));
    final purple = ServerColor.byName('purple')!;
    expect((purple.cellIn(other), purple.alternateIn(other), purple.bandIn(other)), (purple.cell, purple.alternate, purple.cell));
  });
}
