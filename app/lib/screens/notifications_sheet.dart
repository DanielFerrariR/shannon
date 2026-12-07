import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/menu_logic.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/menu_sheet.dart';
import 'settings_screen.dart';

/// The Mac's notifications panel (its bell): every notification, newest
/// first, or only [workspace]'s (the workspace menu's Notifications). A tap
/// opens its tab; a swipe clears it.
Future<void> showNotifications(
  BuildContext context, {
  WorkspaceInfo? workspace,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (c) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.85),
    child: _NotificationsSheet(workspace: workspace),
  ),
);

class _NotificationsSheet extends StatefulWidget {
  const _NotificationsSheet({this.workspace});
  final WorkspaceInfo? workspace;

  @override
  State<_NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<_NotificationsSheet> {
  /// Swiped away, until the next state no longer lists them.
  final _gone = <String>{};

  @override
  Widget build(BuildContext context) {
    final app = AppStateScope.of(context);
    final ws = widget.workspace;
    final list = newestFirst([
      for (final n in app.state?.notifications ?? const <CmuxNotification>[])
        if ((ws == null || n.workspaceId == ws.id) && !_gone.contains(n.id)) n,
    ]);
    final latest = newestUnread(list);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    ws == null ? 'Notifications' : ws.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.arrow_downward, size: 18),
                  label: const Text('Jump to latest'),
                  onPressed: latest == null ? null : () => _open(latest),
                ),
                TextButton(
                  onPressed: list.isEmpty ? null : () => _clearAll(list),
                  child: const Text('Clear all'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: list.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'No notifications',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: CmuxTheme.of(context).muted),
                    ),
                  )
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final n in list)
                        Dismissible(
                          key: ValueKey(n.id),
                          onDismissed: (_) => _dismiss(n),
                          child: NotificationRow(n, onTap: () => _open(n)),
                        ),
                    ],
                  ),
          ),
          if (ws == null) ...[
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Notification settings'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _open(CmuxNotification n) {
    final app = AppStateScope.read(context);
    final nav = Navigator.of(context)..popUntil((r) => r.isFirst);
    // From the workspace menu the sidebar is still open: close it too (it
    // is the home route's own history, so this never leaves home).
    nav.maybePop();
    app.openTarget(workspaceId: n.workspaceId, surfaceId: n.surfaceId);
  }

  Future<void> _dismiss(CmuxNotification n) async {
    setState(() => _gone.add(n.id));
    final app = AppStateScope.read(context);
    try {
      await app.client.dismissNotification(n.id);
      await app.refresh(force: true);
    } catch (e) {
      if (mounted) setState(() => _gone.remove(n.id));
      if (mounted) showMenuError(context, e);
    }
  }

  /// Clears them workspace by workspace, as clicking each one's tabs would.
  Future<void> _clearAll(List<CmuxNotification> list) async {
    final app = AppStateScope.read(context);
    setState(() => _gone.addAll(list.map((n) => n.id)));
    try {
      for (final id in {for (final n in list) ?n.workspaceId}) {
        await app.client.clearWorkspaceNotifications(id);
      }
      for (final n in list.where((n) => n.workspaceId == null)) {
        await app.client.dismissNotification(n.id);
      }
      await app.refresh(force: true);
    } catch (e) {
      if (mounted) setState(_gone.clear);
      if (mounted) showMenuError(context, e);
    }
  }
}

/// One notification, laid out like a row of the Mac's panel: the tab in
/// bold with the time, the source, then two lines of the message.
class NotificationRow extends StatelessWidget {
  const NotificationRow(this.n, {super.key, required this.onTap});
  final CmuxNotification n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = CmuxTheme.of(context);
    final heading = n.tabTitle ?? n.subtitle ?? n.title ?? 'Notification';
    final source = heading == n.title ? null : n.title;
    final time = n.createdAt;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    heading,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: t.fg,
                    ),
                  ),
                ),
                if (time != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      _when(context, time),
                      style: TextStyle(fontSize: 12, color: t.muted),
                    ),
                  ),
                // Unread, as on the tab strip: system blue.
                if (!n.isRead)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.only(left: 8),
                    decoration: BoxDecoration(
                      color: t.systemBlue,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
            if (source != null)
              Text(source, style: TextStyle(fontSize: 13, color: t.muted)),
            if (n.body != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  n.body!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: t.muted),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The time today, like the Mac's panel; the date on other days.
  static String _when(BuildContext context, DateTime time) {
    final l = MaterialLocalizations.of(context);
    final now = DateTime.now();
    final today =
        time.year == now.year && time.month == now.month && time.day == now.day;
    return today
        ? l.formatTimeOfDay(TimeOfDay.fromDateTime(time))
        : l.formatShortMonthDay(time);
  }
}
