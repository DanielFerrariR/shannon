import 'dart:ui' show Color;

import 'models.dart';

/// cmux's light and dark terminal themes, from the bridge's /state.
class MacThemes {
  const MacThemes({
    required this.lightName,
    required this.light,
    required this.darkName,
    required this.dark,
  });

  final String lightName;
  final TerminalTheme light;
  final String darkName;
  final TerminalTheme dark;

  /// cmux uses one theme for both appearances.
  bool get same => lightName == darkName;

  static MacThemes? fromJson(Object? json) {
    if (json is! Map) return null;
    final l = json['light'], d = json['dark'];
    if (l is! Map || d is! Map) return null;
    final light = TerminalTheme.fromJson(l['theme']);
    final dark = TerminalTheme.fromJson(d['theme']);
    if (light == null || dark == null) return null;
    return MacThemes(
      lightName: '${l['name'] ?? ''}',
      light: light,
      darkName: '${d['name'] ?? ''}',
      dark: dark,
    );
  }

  Map<String, dynamic> toJson() => {
    'light': {'name': lightName, 'theme': light.toJson()},
    'dark': {'name': darkName, 'theme': dark.toJson()},
  };
}

/// [grid] as it looks in [theme] instead of the Mac's: default colors and
/// palette entries come from [theme]; exact RGB colors stay as they are.
RenderGrid recolorGrid(RenderGrid grid, TerminalTheme theme) {
  Color? palette(int? i, Color? was) =>
      i == null ? was : theme.paletteAt(i, was ?? theme.foreground);
  return RenderGrid(
    columns: grid.columns,
    rows: grid.rows,
    spans: grid.spans,
    scrollbackSpans: grid.scrollbackSpans,
    scrollbackRows: grid.scrollbackRows,
    styles: {
      for (final MapEntry(:key, value: s) in grid.styles.entries)
        key: CellStyle(
          foreground: s.foregroundIsDefault
              ? theme.foreground
              : palette(s.foregroundPalette, s.foreground),
          background: s.backgroundIsDefault
              ? theme.background
              : palette(s.backgroundPalette, s.background),
          backgroundIsDefault: s.backgroundIsDefault,
          bold: s.bold,
          italic: s.italic,
          faint: s.faint,
          underline: s.underline,
          strikethrough: s.strikethrough,
          inverse: s.inverse,
          invisible: s.invisible,
          foregroundIsDefault: s.foregroundIsDefault,
          foregroundPalette: s.foregroundPalette,
          backgroundPalette: s.backgroundPalette,
        ),
    },
    renderRevision: grid.renderRevision,
    cursor: grid.cursor,
    theme: theme,
    background: theme.background,
    foreground: theme.foreground,
    activeScreen: grid.activeScreen,
  );
}
