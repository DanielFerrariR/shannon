// Builds a cmux `terminal.replay` result from readable text, for the mock
// Mac. Each line may carry style tags, closed by {/}:
//   {1}..{15}   palette foreground       {bg1}..{bg15}  palette background
//   {#rrggbb}   exact RGB foreground     {bg#rrggbb}    exact RGB background
//   {b} bold    {dim} faint    {i} italic
// Tags stack until {/}. Every character takes one cell, so keep fixtures to
// characters that are one cell wide in the terminal.

const TAG = /\{(\/|b|dim|i|bg#[0-9a-fA-F]{6}|#[0-9a-fA-F]{6}|bg\d{1,2}|\d{1,2})\}/g;

function parseLine(line) {
  const segs = [];
  let style = {};
  let last = 0;
  for (const m of line.matchAll(TAG)) {
    if (m.index > last) segs.push({ text: line.slice(last, m.index), style });
    last = m.index + m[0].length;
    const t = m[1];
    if (t === '/') style = {};
    else if (t === 'b') style = { ...style, bold: true };
    else if (t === 'dim') style = { ...style, faint: true };
    else if (t === 'i') style = { ...style, italic: true };
    else if (t.startsWith('bg#')) style = { ...style, bg: { rgb: '#' + t.slice(3).toUpperCase() } };
    else if (t.startsWith('bg')) style = { ...style, bg: { palette: Number(t.slice(2)) } };
    else if (t.startsWith('#')) style = { ...style, fg: { rgb: t.toUpperCase() } };
    else style = { ...style, fg: { palette: Number(t) } };
  }
  if (last < line.length) segs.push({ text: line.slice(last), style });
  return segs;
}

/** The plain text of a fixture line, without its tags. */
export function plainText(line) {
  return line.replace(TAG, '');
}

/**
 * A replay result for [lines] drawn in [theme] (a TerminalTheme JSON: hex
 * background, foreground, cursor, palette of 16). [cursor] is {row, column}
 * or null to hide it.
 */
export function replay(
  surfaceId,
  lines,
  theme,
  { columns = 100, rows = 40, cursor = null, revision = 1 } = {},
) {
  const styles = [];
  const styleIds = new Map();
  const styleId = (s) => {
    const key = JSON.stringify(s);
    if (styleIds.has(key)) return styleIds.get(key);
    const id = styles.length;
    const fg = s.fg?.rgb ?? (s.fg ? theme.palette[s.fg.palette] : theme.foreground);
    const bg = s.bg?.rgb ?? (s.bg ? theme.palette[s.bg.palette] : theme.background);
    styles.push({
      id,
      foreground: fg,
      foreground_source: s.fg?.rgb ? 'rgb' : s.fg ? 'palette' : 'default',
      ...(s.fg && !s.fg.rgb ? { foreground_palette_index: s.fg.palette } : {}),
      background: bg,
      background_source: s.bg?.rgb ? 'rgb' : s.bg ? 'palette' : 'default',
      ...(s.bg && !s.bg.rgb ? { background_palette_index: s.bg.palette } : {}),
      bold: !!s.bold,
      faint: !!s.faint,
      italic: !!s.italic,
      underline: false,
      strikethrough: false,
      inverse: false,
      invisible: false,
      blink: false,
      overline: false,
    });
    styleIds.set(key, id);
    return id;
  };
  styleId({});

  // The last [rows] lines are the screen; the rest is scrollback.
  const shown = lines.slice(-rows);
  const back = lines.slice(0, Math.max(0, lines.length - rows));
  const spansOf = (ls) =>
    ls.flatMap((line, row) => {
      let column = 0;
      return parseLine(line).map(({ text, style }) => {
        const span = { row, column, text, style_id: styleId(style), cell_width: [...text].length };
        column += span.cell_width;
        return span;
      });
    });

  return {
    surface_id: surfaceId,
    columns,
    rows,
    render_grid: {
      format: 'cmux.render_grid.v1',
      columns,
      rows,
      full: true,
      active_screen: 'primary',
      render_revision: revision,
      row_spans: spansOf(shown),
      scrollback_spans: spansOf(back),
      scrollback_rows: back.length,
      styles,
      cursor: cursor
        ? { row: cursor.row, column: cursor.column, visible: true, style: 'block' }
        : { row: 0, column: 0, visible: false },
      terminal_theme: theme,
      terminal_config_theme: theme,
      terminal_background: theme.background,
      terminal_foreground: theme.foreground,
      terminal_theme_revision: 1,
    },
  };
}
