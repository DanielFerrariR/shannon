import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/claude_mark.dart';
import '../widgets/dialogs.dart';

/// cmux status icons are SF Symbol names; these are the Material look-alikes.
IconData sfSymbolIcon(String? name) {
  final n = name ?? '';
  if (n.startsWith('bolt')) return Icons.bolt;
  if (n.startsWith('pause')) return Icons.pause_circle_filled;
  if (n.startsWith('hourglass')) return Icons.hourglass_bottom;
  if (n.startsWith('hand')) return Icons.front_hand;
  if (n.startsWith('checkmark')) return Icons.check_circle;
  if (n.startsWith('exclamationmark') || n.startsWith('xmark')) {
    return Icons.error;
  }
  if (n.startsWith('bell')) return Icons.notifications;
  if (n.startsWith('questionmark')) return Icons.help;
  if (n.startsWith('play')) return Icons.play_circle_filled;
  if (n.startsWith('stop')) return Icons.stop_circle;
  return Icons.circle;
}

IconData surfaceIcon(String kind) {
  switch (kind) {
    case 'terminal':
      return Icons.terminal;
    case 'browser':
      return Icons.public;
    case 'markdown':
      return Icons.article_outlined;
    case 'diff':
      return Icons.difference_outlined;
    case 'simulator':
      return Icons.phone_iphone;
    default:
      return Icons.insert_drive_file_outlined;
  }
}

/// New terminal and new browser, as the app bar's actions: on the Mac they
/// end the tab bar, but a phone's tab strip needs the width for tabs.
class NewTabButtons extends StatelessWidget {
  const NewTabButtons({super.key, required this.workspace});
  final WorkspaceInfo workspace;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.terminal),
          tooltip: 'New terminal tab',
          onPressed: () => _newTerminal(context, workspace),
        ),
        IconButton(
          icon: const Icon(Icons.public),
          tooltip: 'New browser tab',
          onPressed: () => newBrowserTab(context, workspace),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Future<void> _newTerminal(BuildContext context, WorkspaceInfo ws) async {
    final app = AppStateScope.of(context);
    try {
      await app.client.newTerminal(ws.id);
      await app.refresh();
      final last = app.selectedWorkspace?.surfaces.lastOrNull;
      if (last != null) app.selectSurface(last.id);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }
}

class TabStrip extends StatefulWidget {
  const TabStrip({super.key, required this.workspace});
  final WorkspaceInfo workspace;

  @override
  State<TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<TabStrip> {
  final _keys = <String, GlobalKey>{};
  String? _lastSelected;

  @override
  Widget build(BuildContext context) {
    final app = AppStateScope.of(context);
    final t = CmuxTheme.of(context);
    final ws = widget.workspace;
    final selected = app.selectedSurfaceId;
    if (selected != _lastSelected) {
      _lastSelected = selected;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[selected]?.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 200),
            alignment: 0.5,
          );
        }
      });
    }
    // The hairlines above and under the bar run behind the tabs, so the
    // selected tab, filled with the content's background, opens onto the
    // content as on the Mac, and its accent strip covers the top one.
    return SizedBox(
      height: 40,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Container(height: 1, color: t.divider),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(height: 1, color: t.divider),
          ),
          ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final s in ws.surfaces)
                _chip(context, app, t, ws, s, s.id == selected),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    AppState app,
    ThemeController t,
    WorkspaceInfo ws,
    SurfaceInfo s,
    bool selected,
  ) {
    final key = _keys.putIfAbsent(s.id, GlobalKey.new);
    final agent = ws.agentFor(s.id);
    final unread = (app.state?.unreadForSurface(s.id) ?? 0) > 0;
    // Like cmux's tab bar: flat tabs split by hairlines; the selected one
    // has the content's background, open to it below, with a strip in the
    // macOS accent along its top edge and an x to close it.
    // The tab's fill is Ink on its own transparent Material, so the ripple
    // shows over the selected tab's background, and the tab still covers
    // the strip's hairlines.
    return Material(
      key: key,
      type: MaterialType.transparency,
      child: InkWell(
        // The selected tab opens its menu (the Mac's right-click menu).
        onTap: () =>
            selected ? showTabActions(context, ws, s) : app.selectSurface(s.id),
        onLongPress: () => showTabActions(context, ws, s),
        child: Ink(
          padding: EdgeInsets.only(left: 12, right: selected ? 2 : 12),
          decoration: BoxDecoration(
            color: selected ? t.bg : Colors.transparent,
            border: Border(
              top: BorderSide(
                color: selected ? t.macAccent : Colors.transparent,
                width: 2,
              ),
              right: BorderSide(color: t.divider),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Like cmux: a Claude tab shows Claude's mark instead of the
              // terminal icon.
              if (agent?.agentSource?.toLowerCase().contains('claude') ?? false)
                const ClaudeMark(size: 14)
              else
                Icon(
                  surfaceIcon(s.kind),
                  size: 14,
                  color: selected ? t.fg : t.muted,
                ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(
                  s.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: selected ? t.fg : t.muted,
                    fontWeight: selected ? FontWeight.w600 : null,
                  ),
                ),
              ),
              // On the Mac, a pane with unread notifications gets a ring, and
              // the panes sit side by side. The phone shows one tab at a time,
              // so a tab also carries a dot until it is read: system blue,
              // like cmux's tab bar, which doesn't follow any accent.
              if (unread && !selected) ...[
                const SizedBox(width: 6),
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: t.systemBlue,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
              if (selected)
                IconButton(
                  icon: Icon(Icons.close, size: 16, color: t.muted),
                  tooltip: 'Close tab',
                  style: kCompactIconButton,
                  onPressed: () => closeTab(context, s),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showTabActions(
  BuildContext from,
  WorkspaceInfo ws,
  SurfaceInfo s,
) async {
  // The tab chip that opened this can be rebuilt by the next refresh while
  // the menu is open, which would end the flow silently. The navigator stays.
  final context = Navigator.of(from).context;
  final app = AppStateScope.read(context);
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(s.kind),
          ),
          // Not for a tab showing Claude's conversation: that is laid out
          // for the phone already.
          if (s.isTerminal &&
              (!app.agentConversations ||
                  app.transcripts[s.id]?.available != true))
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
          ListTile(
            leading: const Icon(Icons.edit),
            title: const Text('Rename tab'),
            onTap: () => Navigator.pop(c, 'rename'),
          ),
          ListTile(
            leading: const Icon(Icons.close),
            title: const Text('Close tab'),
            onTap: () => Navigator.pop(c, 'close'),
          ),
          if (ws.surfaces.length > 1)
            ListTile(
              leading: const Icon(Icons.clear_all),
              title: const Text('Close other tabs'),
              onTap: () => Navigator.pop(c, 'close-others'),
            ),
          ListTile(
            leading: const Icon(Icons.open_in_new),
            title: const Text('Move to new workspace'),
            onTap: () => Navigator.pop(c, 'move'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted || action == null) return;
  try {
    if (action == 'rename') {
      final name = await promptText(context, 'Rename tab', initial: s.title);
      if (name != null && name.isNotEmpty) {
        await app.client.renameSurface(s.id, name);
      }
    } else if (action == 'close-others') {
      final n = ws.surfaces.length - 1;
      final ok = await confirm(
        context,
        n == 1 ? 'Close the other tab?' : 'Close the other $n tabs?',
        'This closes them on the Mac too, ending anything running in them.',
      );
      if (ok) await app.client.tabAction(s.id, 'close-others', force: true);
    } else if (action == 'move') {
      final r = await app.client.tabAction(s.id, 'move-to-new-workspace');
      final id = r is Map ? r['created_workspace_id'] as String? : null;
      await app.refresh(force: true);
      // Follow the tab to its new workspace.
      if (id != null) app.selectWorkspace(id);
      return;
    } else if (action == 'close') {
      await _confirmClose(context, app, s);
    }
    await app.refresh();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}

/// Asks for a URL and opens it in a new browser tab, then shows it.
Future<void> newBrowserTab(BuildContext context, WorkspaceInfo ws) async {
  final app = AppStateScope.read(context);
  final v = await promptText(
    context,
    'New browser tab',
    hint: 'URL, e.g. localhost:3000',
  );
  if (v == null || v.isEmpty) return;
  final url = v.contains('://')
      ? v
      : RegExp(r'^(localhost|127\.0\.0\.1)(:|/|$)').hasMatch(v)
      ? 'http://$v'
      : 'https://$v';
  try {
    final id = await app.client.newBrowser(ws.id, url);
    // Show it once the next state has it.
    for (var i = 0; i < 10 && id != null; i++) {
      await app.refresh(force: true);
      if (app.selectedWorkspace?.surfaces.any((x) => x.id == id) ?? false) {
        app.selectSurface(id);
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}

Future<void> _confirmClose(
  BuildContext context,
  AppState app,
  SurfaceInfo s,
) async {
  final ok = await confirm(
    context,
    'Close "${s.title}"?',
    'This closes the tab on the Mac too, ending anything running in it.',
  );
  if (ok) await app.client.closeSurface(s.id);
}

/// The selected tab's x, as on the Mac; it asks first.
Future<void> closeTab(BuildContext context, SurfaceInfo s) async {
  final app = AppStateScope.read(context);
  try {
    await _confirmClose(context, app, s);
    await app.refresh();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}
