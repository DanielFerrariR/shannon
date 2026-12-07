import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/menu_logic.dart';
import '../models/models.dart';
import '../widgets/dialogs.dart';
import '../widgets/menu_sheet.dart';
import 'notifications_sheet.dart';

/// The Mac's workspace context menu, in its order and groups. Left out on
/// purpose (ADR-0014): Mute notifications (cmux has no socket method for
/// it), Move workspace to window, Show in Finder, and Copy
/// workspace link (a link only the Mac can open).
Future<void> showWorkspaceActions(BuildContext from, WorkspaceInfo ws) async {
  // Same as showTabActions: don't depend on the card staying mounted.
  final context = Navigator.of(from).context;
  final app = AppStateScope.read(context);
  final all = app.state?.workspaces ?? const <WorkspaceInfo>[];
  final beside = workspacesBeside(all, ws.id);
  final notes = [
    for (final n in app.state?.notifications ?? const <CmuxNotification>[])
      if (n.workspaceId == ws.id) n,
  ];
  final unread = notes.any((n) => !n.isRead) || ws.hasUnread;
  final action = await showMenuSheet<String>(
    context,
    title: ws.title,
    sections: _sections(ws, beside, all.length, unread, notes.isNotEmpty),
  );
  if (action == null || !context.mounted) return;
  try {
    await _run(context, app, ws, action, beside, notes);
  } catch (e) {
    if (context.mounted) showMenuError(context, e);
  }
}

/// The menu's items, grouped as on the Mac.
List<List<MenuEntry<String>>> _sections(
  WorkspaceInfo ws,
  ({int above, int below}) beside,
  int count,
  bool unread,
  bool hasNotes,
) => [
  [
    ws.isPinned
        ? const MenuEntry('unpin', 'Unpin workspace', icon: Icons.push_pin)
        : const MenuEntry(
            'pin',
            'Pin workspace',
            icon: Icons.push_pin_outlined,
          ),
    const MenuEntry(
      'new-group',
      'New group from workspace',
      icon: Icons.create_new_folder_outlined,
    ),
    const MenuEntry(
      'group',
      'Move to group',
      icon: Icons.drive_file_move_outline,
      more: true,
    ),
    if (ws.groupId != null)
      const MenuEntry(
        'ungroup',
        'Remove from group',
        icon: Icons.folder_off_outlined,
      ),
  ],
  [
    const MenuEntry('rename', 'Rename workspace…', icon: Icons.edit),
    const MenuEntry('description', 'Edit description…', icon: Icons.notes),
    MenuEntry(
      'color',
      'Workspace color',
      leading: ws.customColor == null
          ? const Icon(Icons.palette_outlined)
          : Icon(Icons.circle, color: ws.customColor),
      more: true,
    ),
  ],
  [
    MenuEntry(
      'move-up',
      'Move up',
      icon: Icons.arrow_upward,
      enabled: beside.above > 0,
    ),
    MenuEntry(
      'move-down',
      'Move down',
      icon: Icons.arrow_downward,
      enabled: beside.below > 0,
    ),
    MenuEntry(
      'move-top',
      'Move to top',
      icon: Icons.vertical_align_top,
      enabled: beside.above > 0,
    ),
  ],
  [
    const MenuEntry('close', 'Close workspace', icon: Icons.close),
    MenuEntry(
      'close-others',
      'Close other workspaces',
      icon: Icons.clear_all,
      enabled: count > 1,
    ),
    MenuEntry(
      'close-below',
      'Close workspaces below',
      icon: Icons.vertical_align_bottom,
      enabled: beside.below > 0,
    ),
    MenuEntry(
      'close-above',
      'Close workspaces above',
      icon: Icons.vertical_align_top,
      enabled: beside.above > 0,
    ),
  ],
  [
    MenuEntry(
      'mark-read',
      'Mark workspace as read',
      icon: Icons.mark_email_read_outlined,
      enabled: unread,
    ),
    MenuEntry(
      'mark-unread',
      'Mark workspace as unread',
      icon: Icons.mark_email_unread_outlined,
      enabled: !unread,
    ),
    MenuEntry(
      'clear-latest',
      'Clear latest notification',
      icon: Icons.notifications_off_outlined,
      enabled: hasNotes,
    ),
    MenuEntry(
      'notifications',
      'Notifications',
      icon: Icons.notifications_none,
      enabled: hasNotes,
      more: true,
    ),
  ],
  [
    const MenuEntry('copy-id', 'Copy workspace ID', icon: Icons.copy),
    const MenuEntry('select', 'Show on Mac', icon: Icons.desktop_mac_outlined),
  ],
];

Future<void> _run(
  BuildContext context,
  AppState app,
  WorkspaceInfo ws,
  String action,
  ({int above, int below}) beside,
  List<CmuxNotification> notes,
) async {
  final c = app.client;
  switch (action) {
    case 'pin' ||
        'unpin' ||
        'move-up' ||
        'move-down' ||
        'move-top' ||
        'mark-read' ||
        'mark-unread':
      await c.workspaceAction(ws.id, action);
    case 'new-group':
      final name = await promptText(context, 'New group');
      if (name == null || name.isEmpty) return;
      await c.createGroup(name, workspaceIds: [ws.id]);
    case 'group':
      await moveToGroup(context, app, ws);
    case 'ungroup':
      await c.removeFromGroup(ws.id);
    case 'rename':
      final name = await promptText(
        context,
        'Rename workspace',
        initial: ws.title,
      );
      if (name == null || name.isEmpty) return;
      await c.renameWorkspace(ws.id, name);
    case 'description':
      final text = await promptText(
        context,
        'Workspace description',
        initial: ws.description ?? '',
        multiline: true,
      );
      if (text == null) return;
      await (text.isEmpty
          ? c.workspaceAction(ws.id, 'clear-description')
          : c.workspaceAction(ws.id, 'set-description', description: text));
    case 'color':
      var color = await _pickColor(context, ws);
      if (color == 'custom' && context.mounted) {
        color = await _customColor(context, ws);
      }
      if (color == null) return;
      await (color.isEmpty
          ? c.workspaceAction(ws.id, 'clear-color')
          : c.workspaceAction(ws.id, 'set-color', color: color));
    case 'close':
      final ok = await confirm(
        context,
        'Close "${ws.title}"?',
        'This closes the workspace and its tabs on the Mac too, ending '
            'anything running in them.',
      );
      if (ok) await c.closeWorkspace(ws.id);
    case 'close-others' || 'close-below' || 'close-above':
      final n = switch (action) {
        'close-below' => beside.below,
        'close-above' => beside.above,
        _ => (app.state?.workspaces.length ?? 1) - 1,
      };
      final which = switch (action) {
        'close-below' => n == 1 ? 'the workspace below' : '$n workspaces below',
        'close-above' => n == 1 ? 'the workspace above' : '$n workspaces above',
        _ => n == 1 ? 'the other workspace' : 'the other $n workspaces',
      };
      final ok = await confirm(
        context,
        'Close $which?',
        'This closes them and their tabs on the Mac too, ending anything '
            'running in them.',
      );
      if (ok) await c.workspaceAction(ws.id, action, force: true);
    case 'clear-latest':
      await c.dismissNotification(newestFirst(notes).first.id);
    case 'notifications':
      await showNotifications(context, workspace: ws);
      return;
    case 'copy-id':
      await Clipboard.setData(ClipboardData(text: copyIdsText(ws.id)));
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Copied the ID')));
      }
      return;
    case 'select':
      await c.selectWorkspaceOnMac(ws.id);
  }
  await app.refresh();
}

/// The Mac's Workspace Color submenu: clear, a custom hex, or a named
/// color. Returns the name, 'custom', '' to clear, or null when dismissed.
Future<String?> _pickColor(BuildContext context, WorkspaceInfo ws) {
  final current = workspaceColorName(ws.customColor);
  return showMenuSheet<String>(
    context,
    title: 'Workspace color',
    sections: [
      [
        if (ws.customColor != null)
          const MenuEntry('', 'Clear color', icon: Icons.highlight_off),
        const MenuEntry(
          'custom',
          'Choose custom color…',
          icon: Icons.palette_outlined,
        ),
      ],
      [
        for (final (name, color) in workspaceColors)
          MenuEntry(
            name,
            name,
            leading: Icon(Icons.circle, color: color),
            checked: name == current,
          ),
      ],
    ],
  );
}

/// The Mac's Custom Workspace Color: a hex color, checked as the Mac
/// checks it.
Future<String?> _customColor(BuildContext context, WorkspaceInfo ws) async {
  final v = await promptText(
    context,
    'Custom workspace color',
    initial: hexColor(ws.customColor) ?? '',
    hint: '#RRGGBB',
  );
  if (v == null || v.isEmpty) return null;
  final hex = normalizeHex(v);
  if (hex == null && context.mounted) {
    showMenuError(context, 'Enter a hex color in the format #RRGGBB.');
  }
  return hex;
}

/// Picks a group for [ws], or makes a new one around it.
Future<void> moveToGroup(
  BuildContext context,
  AppState app,
  WorkspaceInfo ws,
) async {
  final groups = [
    for (final g in app.state?.groups ?? const <WorkspaceGroup>[])
      if (g.id != ws.groupId) g,
  ];
  final choice = await showMenuSheet<String>(
    context,
    title: 'Move "${ws.title}" to',
    sections: [
      [for (final g in groups) MenuEntry(g.id, g.name, icon: Icons.folder)],
      [
        const MenuEntry(
          '',
          'New group…',
          icon: Icons.create_new_folder_outlined,
        ),
      ],
    ],
  );
  if (choice == null || !context.mounted) return;
  if (choice.isNotEmpty) {
    await app.client.addToGroup(choice, ws.id);
    return;
  }
  final name = await promptText(context, 'New group');
  if (name == null || name.isEmpty) return;
  await app.client.createGroup(name, workspaceIds: [ws.id]);
}
