import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/claude_mark.dart';
import '../widgets/dialogs.dart';
import 'tab_actions.dart';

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
  Offset? _downAt;
  double _moved = 0;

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
          _tabs(context, app, t, ws, selected),
        ],
      ),
    );
  }

  /// Like the sidebar: hold a tab and it lifts; move to drag it (the
  /// phone's order only, ADR-0015), or let go without moving for its menu
  /// (the Mac's right-click menu).
  Widget _tabs(
    BuildContext context,
    AppState app,
    ThemeController t,
    WorkspaceInfo ws,
    String? selected,
  ) {
    final tabs = app.tabsOf(ws);
    return Listener(
      onPointerDown: (e) {
        _downAt = e.position;
        _moved = 0;
      },
      onPointerMove: (e) {
        final d = _downAt == null ? 0.0 : (e.position - _downAt!).distance;
        if (d > _moved) _moved = d;
      },
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        itemCount: tabs.length,
        onReorderStart: (_) => HapticFeedback.mediumImpact(),
        onReorderEnd: (i) {
          if (_moved > 10 || i >= tabs.length) return;
          showTabActions(context, ws, tabs[i]);
        },
        // [to] is already the index in the list without the dragged tab.
        onReorderItem: (from, to) {
          if (to == from || _moved <= 10) return;
          app.moveTabOnPhone(ws, from, to);
        },
        itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
          key: ValueKey(tabs[i].id),
          index: i,
          child: _chip(context, app, t, ws, tabs[i], tabs[i].id == selected),
        ),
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
        // Like cmux, tapping the selected tab does nothing. Holding it is
        // the strip's: drag, or its menu.
        onTap: selected ? null : () => app.selectSurface(s.id),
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

/// Asks for a URL; a bare host gets http:// for localhost, else https://.
Future<String?> promptUrl(BuildContext context) async {
  final v = await promptText(
    context,
    'New browser tab',
    hint: 'URL, e.g. localhost:3000',
  );
  if (v == null || v.isEmpty) return null;
  return v.contains('://')
      ? v
      : RegExp(r'^(localhost|127\.0\.0\.1)(:|/|$)').hasMatch(v)
      ? 'http://$v'
      : 'https://$v';
}

/// Shows the new tab [id] once the state lists it.
Future<void> showNewTab(AppState app, String? id) async {
  for (var i = 0; i < 10 && id != null; i++) {
    await app.refresh(force: true);
    if (app.selectedWorkspace?.surfaces.any((x) => x.id == id) ?? false) {
      app.selectSurface(id);
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
}

/// Asks for a URL and opens it in a new browser tab, then shows it.
Future<void> newBrowserTab(BuildContext context, WorkspaceInfo ws) async {
  final app = AppStateScope.read(context);
  final url = await promptUrl(context);
  if (url == null) return;
  try {
    await showNewTab(app, await app.client.newBrowser(ws.id, url));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}

Future<void> confirmClose(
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
    await confirmClose(context, app, s);
    await app.refresh();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}
