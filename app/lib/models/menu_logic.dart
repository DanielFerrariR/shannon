import 'package:material_ui/material_ui.dart';

import 'models.dart';

/// The tab and workspace menus' decisions, kept out of the widgets so they
/// can be tested.

/// The tabs left and right of [id] in the phone's strip, in the phone's
/// order (ADR-0015), for "Close tabs to the left / right". The phone closes
/// them itself, so they are the tabs the user sees beside it, not cmux's
/// within the tab's pane.
({List<String> left, List<String> right}) tabsBeside(
  List<SurfaceInfo> tabs,
  String id,
) {
  final ids = [for (final t in tabs) t.id];
  final i = ids.indexOf(id);
  if (i < 0) return (left: const [], right: const []);
  return (left: ids.sublist(0, i), right: ids.sublist(i + 1));
}

/// How many workspaces sit above and below [id] in cmux's order.
({int above, int below}) workspacesBeside(
  List<WorkspaceInfo> workspaces,
  String id,
) {
  final i = workspaces.indexWhere((w) => w.id == id);
  if (i < 0) return (above: 0, below: 0);
  return (above: i, below: workspaces.length - 1 - i);
}

/// Newest first, like the Mac's list; ones without a time keep cmux's order
/// after the dated ones.
List<CmuxNotification> newestFirst(Iterable<CmuxNotification> list) {
  final indexed = list.indexed.toList()
    ..sort((a, b) {
      final ta = a.$2.createdAt, tb = b.$2.createdAt;
      if (ta != null && tb != null && ta != tb) return tb.compareTo(ta);
      if (ta != null && tb == null) return -1;
      if (ta == null && tb != null) return 1;
      return a.$1.compareTo(b.$1);
    });
  return [for (final e in indexed) e.$2];
}

/// What "Jump to latest" opens: the newest unread notification.
CmuxNotification? newestUnread(Iterable<CmuxNotification> list) {
  for (final n in newestFirst(list)) {
    if (!n.isRead) return n;
  }
  return null;
}

/// What Copy IDs puts on the clipboard: the ids cmux's CLI and socket take.
String copyIdsText(String workspaceId, [String? surfaceId]) => [
  'workspace_id: $workspaceId',
  if (surfaceId != null) 'surface_id: $surfaceId',
].join('\n');

/// cmux's named workspace colors, with the color it stores for each.
const workspaceColors = <(String, Color)>[
  ('Red', Color(0xFFC0392B)),
  ('Crimson', Color(0xFF922B21)),
  ('Orange', Color(0xFFA04000)),
  ('Amber', Color(0xFF7D6608)),
  ('Olive', Color(0xFF4A5C18)),
  ('Green', Color(0xFF196F3D)),
  ('Teal', Color(0xFF006B6B)),
  ('Aqua', Color(0xFF0E6B8C)),
  ('Blue', Color(0xFF1565C0)),
  ('Navy', Color(0xFF1A5276)),
  ('Indigo', Color(0xFF283593)),
  ('Purple', Color(0xFF6A1B9A)),
  ('Magenta', Color(0xFFAD1457)),
  ('Rose', Color(0xFF880E4F)),
  ('Brown', Color(0xFF7B3F00)),
  ('Charcoal', Color(0xFF3E4B5E)),
];

/// The named color [c] is, if it is one of cmux's.
String? workspaceColorName(Color? c) {
  if (c == null) return null;
  for (final (name, color) in workspaceColors) {
    if (color.toARGB32() == c.toARGB32()) return name;
  }
  return null;
}

/// [c] as cmux writes colors: #RRGGBB.
String? hexColor(Color? c) => c == null
    ? null
    : '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// What the user typed as #RRGGBB, or null when it isn't a hex color. The #
/// is optional, as typing it on a phone keyboard takes a detour.
String? normalizeHex(String text) {
  final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(text.trim());
  return m == null ? null : '#${m.group(1)!.toUpperCase()}';
}
