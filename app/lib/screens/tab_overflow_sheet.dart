import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/hold_to_drag.dart';
import 'tab_actions.dart';
import 'tab_strip.dart';

/// Every tab of [ws], behind the strip's "+N" chip (ADR-0016): whole titles,
/// what needs you, and the phone's order, opened at the selected tab. As in the strip: tap to show a
/// tab; hold it and move to reorder, or let go without moving for its menu.
Future<void> showTabOverflow(BuildContext context, WorkspaceInfo ws) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(c).height * 0.85,
      ),
      child: SafeArea(child: _TabList(workspace: ws)),
    ),
  );
}

class _TabList extends StatefulWidget {
  const _TabList({required this.workspace});
  final WorkspaceInfo workspace;

  @override
  State<_TabList> createState() => _TabListState();
}

class _TabListState extends State<_TabList> {
  final _hold = HoldToDrag();

  /// The selected tab's row, scrolled into view when the sheet opens.
  final _selectedRow = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _selectedRow.currentContext;
      if (row != null && row.mounted) {
        Scrollable.ensureVisible(row, alignment: 0.5);
      }
    });
  }

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppStateScope.of(context);
    final t = CmuxTheme.of(context);
    // The sheet outlives a refresh: follow the workspace as it is now.
    final ws =
        app.state?.workspaces
            .where((w) => w.id == widget.workspace.id)
            .firstOrNull ??
        widget.workspace;
    final tabs = app.tabsOf(ws);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          title: Text(ws.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${tabs.length} tabs'),
        ),
        Flexible(
          child: _hold.watch(
            ReorderableListView.builder(
              shrinkWrap: true,
              buildDefaultDragHandles: false,
              itemCount: tabs.length,
              onReorderStart: (_) => HapticFeedback.mediumImpact(),
              // Lifted a step lighter than the sheet: the page's color,
              // Flutter's default, is darker and seemed to sink.
              proxyDecorator: (child, _, _) =>
                  _hold.proxy(child, color: t.surfaceHigh),
              onReorderEnd: (i) {
                if (_hold.moved || i >= tabs.length) return;
                showTabActions(context, ws, tabs[i]);
              },
              onReorderItem: (from, to) {
                if (to != from && _hold.moved) {
                  app.moveTabOnPhone(ws, from, to);
                }
              },
              itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
                key: ValueKey(tabs[i].id),
                index: i,
                child: KeyedSubtree(
                  key: tabs[i].id == app.selectedSurfaceId
                      ? _selectedRow
                      : null,
                  child: _row(context, app, t, ws, tabs[i]),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    AppState app,
    ThemeController t,
    WorkspaceInfo ws,
    SurfaceInfo s,
  ) {
    final selected = s.id == app.selectedSurfaceId;
    final unread = (app.state?.unreadForSurface(s.id) ?? 0) > 0;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () {
          Navigator.pop(context);
          if (!selected) app.selectSurface(s.id);
        },
        child: Container(
          // The selected tab: the strip's accent, down its leading edge,
          // on a lighter row.
          decoration: BoxDecoration(
            color: selected ? t.surfaceHigh : null,
            border: Border(
              left: BorderSide(
                color: selected ? t.macAccent : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(17, 6, 4, 6),
          child: Row(
            children: [
              tabIcon(t, ws, s, selected),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  s.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    color: t.fg,
                    fontWeight: selected ? FontWeight.w600 : null,
                  ),
                ),
              ),
              if (unread && !selected) ...[
                const SizedBox(width: 8),
                unreadDot(t),
              ],
              IconButton(
                icon: Icon(Icons.close, size: 18, color: t.muted),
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
