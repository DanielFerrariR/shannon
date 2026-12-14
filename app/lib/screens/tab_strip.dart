import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/models.dart';
import '../models/tab_fit.dart';
import '../theme.dart';
import '../widgets/agent_icon.dart';
import '../widgets/claude_mark.dart';
import '../widgets/dialogs.dart';
import '../widgets/hold_to_drag.dart';
import 'tab_actions.dart';
import 'tab_overflow_sheet.dart';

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
    final app = AppStateScope.read(context);
    try {
      await showNewTab(app, await app.client.newTerminal(ws.id), last: true);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }
}

/// A tab's icon, in the strip and in the list of every tab, as in cmux's tab
/// bar: the agent's logo from cmux on an agent's tab, else the kind of tab.
/// An agent waiting for input keeps its logo; its notification shows as the
/// unread dot, as in cmux.
Widget tabIcon(ThemeController t, WorkspaceInfo ws, SurfaceInfo s, bool on) {
  final agent = ws.agentFor(s.id);
  final kind = Icon(surfaceIcon(s.kind), size: 14, color: on ? t.fg : t.muted);
  // An older bridge sends no logo: Claude keeps the one drawn here.
  final fallback =
      (agent?.agentSource?.toLowerCase().contains('claude') ?? false)
      ? const SizedBox.square(
          dimension: 14,
          child: Center(child: ClaudeMark(size: kAgentLogoSize)),
        )
      : kind;
  final icon = agent?.agentIcon;
  if (icon == null) return fallback;
  return AgentIcon(name: icon, dark: t.isDark, slot: 14, fallback: fallback);
}

/// The unread dot: system blue, like cmux's tab bar, which doesn't follow
/// any accent.
Widget unreadDot(ThemeController t, {Color? color}) => Container(
  width: 7,
  height: 7,
  decoration: BoxDecoration(
    color: color ?? t.systemBlue,
    shape: BoxShape.circle,
  ),
);

const _tabTitleStyle = TextStyle(fontSize: 13);
const _tabTitleSelected = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
const _maxTitle = 160.0;

/// A tab's width with its whole title (up to [_maxTitle]): what [fitTabs]
/// shares the strip from. Matches [_TabStripState._chip]'s padding.
double _naturalWidth(
  SurfaceInfo s,
  bool selected,
  bool unread,
  TextStyle base,
  TextScaler scaler,
) {
  final p = TextPainter(
    text: TextSpan(
      text: s.title,
      style: base.merge(selected ? _tabTitleSelected : _tabTitleStyle),
    ),
    maxLines: 1,
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();
  final title = p.width.ceilToDouble().clamp(0, _maxTitle);
  p.dispose();
  // left pad + icon + gap + title + (dot) + right pad or close button +
  // the hairline on the right, and a pixel or two for rounding.
  return 12 +
      14 +
      6 +
      title +
      (unread && !selected ? 13 : 0) +
      (selected ? 2 + 40 : 12) +
      1 +
      2;
}

class TabStrip extends StatefulWidget {
  const TabStrip({super.key, required this.workspace});
  final WorkspaceInfo workspace;

  @override
  State<TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<TabStrip> {
  final _hold = HoldToDrag();

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = CmuxTheme.of(context);
    // The hairlines above and under the bar run behind the tabs, so the
    // selected tab, filled with the content's background, opens onto the
    // content as on the Mac, and its accent strip covers the top one. As
    // on the Mac, a sliver of background keeps the content off it (see
    // HomeScreen), or a grey box below would look like part of the tab.
    return SizedBox(
      height: 40,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Container(height: 1, color: t.tabDivider),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(height: 1, color: t.tabDivider),
          ),
          LayoutBuilder(builder: (context, c) => _tabs(context, c.maxWidth)),
        ],
      ),
    );
  }

  /// As many tabs as fit, and a "+N" chip for the rest, drawn as selected
  /// when the selected tab is behind it (ADR-0016). Like the sidebar: hold a tab and move to
  /// drag it (the phone's order only, ADR-0015), lifting once it moves, or
  /// let go without moving for its menu (the Mac's right-click menu).
  Widget _tabs(BuildContext context, double width) {
    final app = AppStateScope.of(context);
    final t = CmuxTheme.of(context);
    final ws = widget.workspace;
    final tabs = app.tabsOf(ws);
    final selectedId = app.selectedSurfaceId;
    final sel = tabs.indexWhere((s) => s.id == selectedId);
    bool unread(SurfaceInfo s) => (app.state?.unreadForSurface(s.id) ?? 0) > 0;
    // Measured as the tabs draw it: each tab's Material gives its text
    // bodyMedium (letter spacing included).
    final base =
        Theme.of(context).textTheme.bodyMedium ??
        DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    final fit = fitTabs(
      [
        for (final (i, s) in tabs.indexed)
          _naturalWidth(s, i == sel, unread(s), base, scaler),
      ],
      sel < 0 ? 0 : sel,
      width,
    );
    final shown = [for (final i in fit.visible) tabs[i]];
    final hidden = [
      for (final (i, s) in tabs.indexed)
        if (!fit.visible.contains(i)) s,
    ];
    return Row(
      children: [
        Expanded(
          child: _hold.watch(
            ReorderableListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: shown.length,
              onReorderStart: (_) => HapticFeedback.mediumImpact(),
              proxyDecorator: (child, _, _) => _hold.proxy(child),
              onReorderEnd: (i) {
                if (_hold.moved || i >= shown.length) return;
                showTabActions(context, ws, shown[i]);
              },
              // [to] is already the index in the list without the dragged
              // tab; the strip may skip tabs, so map it to the full order.
              onReorderItem: (from, to) {
                if (to == from || !_hold.moved) return;
                final (a, b) = fullMove(fit.visible, from, to);
                app.moveTabOnPhone(ws, a, b);
              },
              itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
                key: ValueKey(shown[i].id),
                index: i,
                child: SizedBox(
                  width: fit.widths[i],
                  child: _chip(
                    context,
                    app,
                    t,
                    ws,
                    shown[i],
                    shown[i].id == selectedId,
                    unread(shown[i]),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (hidden.isNotEmpty)
          _OverflowChip(
            workspace: ws,
            count: hidden.length,
            needsInput: hidden.any(
              (s) => ws.agentFor(s.id)?.needsInput ?? false,
            ),
            unread: hidden.any(unread),
            selected: sel >= 0 && !fit.visible.contains(sel),
          ),
      ],
    );
  }

  Widget _chip(
    BuildContext context,
    AppState app,
    ThemeController t,
    WorkspaceInfo ws,
    SurfaceInfo s,
    bool selected,
    bool unread,
  ) {
    // Like cmux's tab bar: flat tabs split by hairlines; the selected one
    // has the content's background, open to it below, with a strip in the
    // macOS accent along its top edge and an x to close it.
    // The tab's fill is Ink on its own transparent Material, so the ripple
    // shows over the selected tab's background, and the tab still covers
    // the strip's hairlines.
    return Material(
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
              right: BorderSide(color: t.tabDivider),
            ),
          ),
          child: Row(
            children: [
              tabIcon(t, ws, s, selected),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: (selected ? _tabTitleSelected : _tabTitleStyle)
                      .copyWith(color: selected ? t.fg : t.muted),
                ),
              ),
              // On the Mac, a pane with unread notifications gets a ring, and
              // the panes sit side by side. The phone shows one tab at a time,
              // so a tab also carries a dot until it is read.
              if (unread && !selected) ...[
                const SizedBox(width: 6),
                unreadDot(t),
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

/// "+N" at the end of the strip: the tabs that don't fit. Its dot says one
/// of them waits for input (cmux's accent) or is unread (system blue). When
/// the selected tab is among them, the chip is drawn as the selected tab.
class _OverflowChip extends StatelessWidget {
  const _OverflowChip({
    required this.workspace,
    required this.count,
    required this.needsInput,
    required this.unread,
    required this.selected,
  });
  final WorkspaceInfo workspace;
  final int count;
  final bool needsInput;
  final bool unread;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = CmuxTheme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => showTabOverflow(context, workspace),
        child: Tooltip(
          message: 'All tabs',
          child: Ink(
            width: 44,
            height: 40,
            decoration: BoxDecoration(
              color: selected ? t.bg : Colors.transparent,
              border: Border(
                top: BorderSide(
                  color: selected ? t.macAccent : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '+$count',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected ? t.fg : t.muted,
                  ),
                ),
                if (needsInput || unread)
                  Positioned(
                    top: 8,
                    right: 6,
                    child: unreadDot(
                      t,
                      color: needsInput ? t.cmuxAccent : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows the new tab [id] once the state lists it; [last] also puts it at
/// the end of the phone's strip.
Future<void> showNewTab(AppState app, String? id, {bool last = false}) async {
  for (var i = 0; i < 10 && id != null; i++) {
    await app.refresh(force: true);
    final ws = app.selectedWorkspace;
    if (ws != null && ws.surfaces.any((x) => x.id == id)) {
      if (last) app.placeTabLast(ws, id);
      app.selectSurface(id);
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
}

/// Opens a blank browser tab and shows it, as cmux does: its address bar
/// takes the URL.
Future<void> newBrowserTab(BuildContext context, WorkspaceInfo ws) async {
  final app = AppStateScope.read(context);
  try {
    await showNewTab(app, await app.client.newBrowser(ws.id), last: true);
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
