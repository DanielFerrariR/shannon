import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/hold_to_drag.dart';
import '../widgets/tap_margin.dart';
import 'notifications_sheet.dart';
import 'settings_screen.dart';
import 'sidebar_order.dart';
import 'workspace_actions.dart';
import 'workspace_card.dart';

class Sidebar extends StatefulWidget {
  const Sidebar({super.key});

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  bool _busy = false;

  /// The order just dropped, shown until the Mac has it.
  List<TopItem>? _dropped;

  // Hold a row: move to drag it (it lifts once it moves), or let go
  // without moving for its menu.
  final _hold = HoldToDrag();

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppStateScope.of(context);
    final t = CmuxTheme.of(context);
    return Drawer(
      width: MediaQuery.of(context).size.width * 0.86,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
              child: Row(
                children: [
                  Image.asset('assets/images/mark.png', width: 24, height: 24),
                  const SizedBox(width: 8),
                  Text(
                    'Shannon',
                    style: TextStyle(
                      fontFamily: kMonoFont,
                      fontFamilyFallback: kMonoFallback,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: t.accent,
                    ),
                  ),
                  // The Mac's address is in Settings: Shannon pairs with
                  // one Mac, so it would only repeat itself here.
                  const Spacer(),
                  // The Mac's bell, which sits over its sidebar too.
                  IconButton(
                    icon: Badge(
                      isLabelVisible:
                          app.state?.notifications.any((n) => !n.isRead) ??
                          false,
                      backgroundColor: t.attention,
                      smallSize: 8,
                      child: const Icon(Icons.notifications_none, size: 20),
                    ),
                    tooltip: 'Notifications',
                    onPressed: () => showNotifications(context),
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings_outlined, size: 20),
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('New workspace'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: t.fg,
                        side: BorderSide(color: t.divider),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => _newWorkspace(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.fg,
                      side: BorderSide(color: t.divider),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => _newGroup(context),
                    child: const Tooltip(
                      message: 'New group',
                      child: Icon(Icons.create_new_folder_outlined, size: 20),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            if (_busy) LinearProgressIndicator(minHeight: 2, color: t.accent),
            Expanded(
              child: app.state != null
                  ? RefreshIndicator(onRefresh: app.refresh, child: _list(app))
                  : const SizedBox(),
            ),
          ],
        ),
      ),
    );
  }

  /// Workspaces in sidebar order. Like cmux, a group shows as a folder header
  /// (its anchor workspace) with its members indented under it.
  ///
  /// Hold a row to drag it: drop a workspace under a group's header or
  /// between its members to put it in the group, outside to take it out;
  /// a header moves the whole group. Let go without moving for the menu.
  Widget _list(AppState app) {
    final s = app.state!;
    final rows = sidebarRows(s, app.groupCollapsed, top: _dropped);
    return _hold.watch(
      ReorderableListView.builder(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
        physics: const AlwaysScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: rows.length,
        onReorderStart: (_) => HapticFeedback.mediumImpact(),
        // The card lifts, not the whole row: a grouped workspace's indent
        // stays behind.
        proxyDecorator: (child, i, _) =>
            _hold.proxy(child, build: (lift) => _row(s, rows[i], lift: lift)),
        onReorderEnd: (i) {
          if (_hold.moved || i >= rows.length) return;
          final r = rows[i];
          if (r.isHeader) {
            _groupActions(context, r.header!);
          } else {
            final ws = s.workspace(r.workspace);
            if (ws != null) showWorkspaceActions(context, ws);
          }
        },
        // [to] is already the index in the list without the dragged row.
        onReorderItem: (from, to) async {
          if (_busy || to == from || !_hold.moved) return;
          final want = dropResult(s, app.groupCollapsed, from, to);
          final messenger = ScaffoldMessenger.of(context);
          setState(() {
            _busy = true;
            _dropped = want;
          });
          try {
            await applyOrder(app, want);
          } catch (e) {
            messenger.showSnackBar(SnackBar(content: Text('$e')));
            await app.refresh(force: true);
          } finally {
            if (mounted) {
              setState(() {
                _busy = false;
                _dropped = null;
              });
            }
          }
        },
        itemBuilder: (context, i) {
          final r = rows[i];
          return ReorderableDelayedDragStartListener(
            key: ValueKey(
              r.isHeader ? 'g:${r.header!.id}' : 'w:${r.workspace}',
            ),
            index: i,
            child: _row(s, r),
          );
        },
      ),
    );
  }

  /// A sidebar row: a group's header, or a workspace's card, indented in a
  /// group; [lift] while dragged.
  Widget _row(CmuxState s, SidebarRow r, {double lift = 0}) {
    if (r.isHeader) return _GroupHeader(group: r.header!, lift: lift);
    return Padding(
      padding: EdgeInsets.only(left: r.group != null ? 16 : 0),
      child: WorkspaceCard(ws: s.workspace(r.workspace)!, lift: lift),
    );
  }

  /// An empty group (cmux gives it its own workspace), in the folder of the
  /// workspace you're looking at.
  Future<void> _newGroup(BuildContext context) async {
    final app = AppStateScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = await promptText(context, 'New group');
    if (name == null || name.isEmpty) return;
    try {
      await app.client.createGroup(name, cwd: app.selectedWorkspace?.cwd);
      await app.refresh(force: true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  /// Like cmux's + button: no questions. The new workspace starts in the
  /// folder of the one you're looking at (cmux's "inherit working
  /// directory") and takes its name from the terminal.
  Future<void> _newWorkspace(BuildContext context) async {
    final app = AppStateScope.read(context);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final current = app.selectedWorkspace;
      final r = await app.client.createWorkspace(
        cwd: current?.cwd,
        after: current?.id,
        groupId: current?.groupId,
      );
      final id = (r is Map) ? (r['workspace_id'] ?? r['id']) as String? : null;
      // The new workspace can take a moment to show up in the list.
      for (var i = 0; i < 10; i++) {
        await app.refresh(force: true);
        if (id == null || app.state?.workspace(id) != null) break;
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      if (id != null) app.selectWorkspace(id);
      if (nav.mounted) nav.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}

/// Long-press on a group header: rename it or dissolve it.
Future<void> _groupActions(BuildContext from, WorkspaceGroup g) async {
  final context = Navigator.of(from).context;
  final app = AppStateScope.read(context);
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text(g.name)),
          ListTile(
            leading: const Icon(Icons.edit),
            title: const Text('Rename group'),
            onTap: () => Navigator.pop(c, 'rename'),
          ),
          ListTile(
            leading: const Icon(Icons.folder_off_outlined),
            title: const Text('Ungroup'),
            subtitle: const Text('Its workspaces stay open'),
            onTap: () => Navigator.pop(c, 'ungroup'),
          ),
        ],
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  try {
    if (action == 'rename') {
      final name = await promptText(context, 'Rename group', initial: g.name);
      if (name != null && name.isNotEmpty) {
        await app.client.renameGroup(g.id, name);
      }
    } else if (action == 'ungroup') {
      await app.client.ungroup(g.id);
    }
    await app.refresh();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}

/// "⌄ 📁 Group 1": tap to open the group's own workspace, chevron to fold.
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group, this.lift = 0});
  final WorkspaceGroup group;

  /// While dragged, as [WorkspaceCard.lift].
  final double lift;

  /// Taps this close to the left edge count as the chevron's, a bit wider
  /// than the 30 dp it takes so it's easy to hit.
  static const _chevronWidth = 36.0;

  @override
  Widget build(BuildContext context) {
    final app = AppStateScope.of(context);
    final t = CmuxTheme.of(context);
    final selected =
        group.anchorId != null && group.anchorId == app.selectedWorkspaceId;
    final collapsed = app.groupCollapsed(group);
    var tapX = double.infinity;
    // On the chevron it folds the group, elsewhere it opens the group's own
    // workspace (or folds, when it has none).
    void tap(double x) {
      if (group.anchorId == null || x < _chevronWidth) {
        app.toggleGroup(group);
        return;
      }
      HapticFeedback.selectionClick();
      app.selectWorkspace(group.anchorId!);
      Navigator.pop(context);
    }

    // Like cmux: a selected group header gets a quiet grey fill, not the
    // workspace highlight color.
    final color = t.fg;
    final unread = group.anchorId == null
        ? 0
        : app.state?.notifications
                  .where((n) => !n.isRead && n.workspaceId == group.anchorId)
                  .length ??
              0;
    // The row is about 32 dp tall; the space around it takes taps too.
    return TapMargin(
      padding: const EdgeInsets.symmetric(vertical: 4),
      onTapAt: (p) => tap(p.dx),
      child: Material(
        color: selected || lift > 0 ? t.surfaceHigh : Colors.transparent,
        elevation: lift,
        borderRadius: BorderRadius.circular(10),
        // One target, so a tap anywhere ripples across the whole row.
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTapDown: (d) => tapX = d.localPosition.dx,
          onTap: () => tap(tapX),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 6, 10, 6),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    collapsed ? Icons.chevron_right : Icons.expand_more,
                    size: 18,
                    color: t.muted,
                  ),
                ),
                Icon(Icons.folder, size: 16, color: t.muted),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: color,
                    ),
                  ),
                ),
                // The header stands for the group's own workspace, so its
                // unread count goes here, after the name as in cmux.
                if (unread > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: t.attention,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '$unread',
                      style: TextStyle(
                        fontSize: 11,
                        color: t.onAttention,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
