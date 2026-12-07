import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/menu_logic.dart';
import '../models/models.dart';
import '../widgets/dialogs.dart';
import '../widgets/menu_sheet.dart';
import 'tab_strip.dart';

/// The Mac's tab context menu, in its order and groups. Left out on
/// purpose (ADR-0014): Move to left/right pane, Fork conversation, Full
/// width tab: the phone shows one tab at a time, not panes side by side.
Future<void> showTabActions(
  BuildContext from,
  WorkspaceInfo ws,
  SurfaceInfo s,
) async {
  // The tab chip that opened this can be rebuilt by the next refresh while
  // the menu is open, which would end the flow silently. The navigator stays.
  final context = Navigator.of(from).context;
  final app = AppStateScope.read(context);
  final beside = tabsBeside(ws.surfaces, s.id);
  final unread = (app.state?.unreadForSurface(s.id) ?? 0) > 0;
  final pinned = app.pinnedTabs[s.id] ?? false;
  final action = await showMenuSheet<String>(
    context,
    title: s.title,
    subtitle: s.kind,
    // Not for a tab showing Claude's conversation: that is laid out for the
    // phone already.
    top:
        s.isTerminal &&
            (!app.agentConversations ||
                app.transcripts[s.id]?.available != true)
        ? (c) => [
            SwitchListTile(
              secondary: const Icon(Icons.fit_screen),
              value: app.fitToPhone(s.id),
              title: const Text('Fit to phone'),
              subtitle: const Text(
                'Size the Mac terminal to the phone while you view it here, '
                'so programs lay out for the phone. It gets its size back '
                'when you leave.',
              ),
              onChanged: (v) {
                app.setFitToPhone(s.id, v);
                Navigator.pop(c);
              },
            ),
          ]
        : null,
    sections: [
      [const MenuEntry('rename', 'Rename tab…', icon: Icons.edit)],
      [
        const MenuEntry('close', 'Close tab', icon: Icons.close),
        MenuEntry(
          'close-left',
          'Close tabs to the left',
          icon: Icons.first_page,
          enabled: beside.left > 0,
        ),
        MenuEntry(
          'close-right',
          'Close tabs to the right',
          icon: Icons.last_page,
          enabled: beside.right > 0,
        ),
        MenuEntry(
          'close-others',
          'Close other tabs',
          icon: Icons.clear_all,
          enabled: ws.surfaces.length > 1,
        ),
        const MenuEntry(
          'move',
          'Move tab',
          icon: Icons.drive_file_move_outline,
          more: true,
        ),
      ],
      [
        const MenuEntry(
          'new-terminal',
          'New terminal tab to the right',
          icon: Icons.terminal,
        ),
        const MenuEntry(
          'new-browser',
          'New browser tab to the right',
          icon: Icons.public,
        ),
      ],
      [
        pinned
            ? const MenuEntry('unpin', 'Unpin tab', icon: Icons.push_pin)
            : const MenuEntry('pin', 'Pin tab', icon: Icons.push_pin_outlined),
        unread
            ? const MenuEntry(
                'mark-read',
                'Mark tab as read',
                icon: Icons.mark_email_read_outlined,
              )
            : const MenuEntry(
                'mark-unread',
                'Mark tab as unread',
                icon: Icons.mark_email_unread_outlined,
              ),
      ],
      [const MenuEntry('copy-ids', 'Copy IDs', icon: Icons.copy)],
    ],
  );
  if (!context.mounted || action == null) return;
  try {
    await _run(context, app, ws, s, action, beside);
  } catch (e) {
    if (context.mounted) showMenuError(context, e);
  }
}

Future<void> _run(
  BuildContext context,
  AppState app,
  WorkspaceInfo ws,
  SurfaceInfo s,
  String action,
  ({int left, int right}) beside,
) async {
  switch (action) {
    case 'rename':
      final name = await promptText(context, 'Rename tab', initial: s.title);
      if (name == null || name.isEmpty) return;
      await app.client.renameSurface(s.id, name);
    case 'close':
      await confirmClose(context, app, s);
    case 'close-left' || 'close-right' || 'close-others':
      final n = switch (action) {
        'close-left' => beside.left,
        'close-right' => beside.right,
        _ => ws.surfaces.length - 1,
      };
      final which = switch (action) {
        'close-left' => n == 1 ? 'the tab to the left' : 'the tabs to the left',
        'close-right' =>
          n == 1 ? 'the tab to the right' : 'the tabs to the right',
        _ => n == 1 ? 'the other tab' : 'the other $n tabs',
      };
      final ok = await confirm(
        context,
        'Close $which?',
        'This closes them on the Mac too, ending anything running in them.',
      );
      if (!ok) return;
      await app.client.tabAction(s.id, action, force: true);
    case 'move':
      if (context.mounted) await _moveTab(context, app, ws, s);
      return;
    case 'new-terminal':
      final r = await app.client.tabAction(s.id, 'new-terminal-right');
      await showNewTab(
        app,
        r is Map ? r['created_surface_id'] as String? : null,
      );
      return;
    case 'new-browser':
      final url = await promptUrl(context);
      if (url == null) return;
      final r = await app.client.tabAction(s.id, 'new-browser-right', url: url);
      await showNewTab(
        app,
        r is Map ? r['created_surface_id'] as String? : null,
      );
      return;
    case 'pin' || 'unpin':
      final r = await app.client.tabAction(s.id, action);
      final now = r is Map ? r['pinned'] : null;
      app.pinnedTabs[s.id] = now is bool ? now : action == 'pin';
    case 'mark-read':
      await app.client.clearSurfaceNotifications(ws.id, s.id);
    case 'mark-unread':
      await app.client.tabAction(s.id, 'mark-unread');
    case 'copy-ids':
      await Clipboard.setData(ClipboardData(text: copyIdsText(ws.id, s.id)));
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Copied the IDs')));
      }
      return;
  }
  await app.refresh();
}

/// The Mac's Move Tab submenu: a new workspace, or any other one. The phone
/// follows the tab there.
Future<void> _moveTab(
  BuildContext context,
  AppState app,
  WorkspaceInfo ws,
  SurfaceInfo s,
) async {
  final others = [
    for (final w in app.state?.workspaces ?? const <WorkspaceInfo>[])
      if (w.id != ws.id) w,
  ];
  final target = await showMenuSheet<String>(
    context,
    title: 'Move "${s.title}" to',
    sections: [
      [const MenuEntry('', 'New workspace', icon: Icons.add)],
      [
        for (final w in others)
          MenuEntry(
            w.id,
            w.title,
            leading: Icon(Icons.folder, color: w.customColor),
          ),
      ],
    ],
  );
  if (target == null) return;
  String? to = target;
  if (target.isEmpty) {
    final r = await app.client.tabAction(s.id, 'move-to-new-workspace');
    to = r is Map ? r['created_workspace_id'] as String? : null;
  } else {
    await app.client.moveSurface(s.id, target);
  }
  await app.refresh(force: true);
  if (to == null) return;
  app.selectWorkspace(to);
  app.selectSurface(s.id);
}
