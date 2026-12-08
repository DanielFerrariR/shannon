import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/models.dart';
import '../theme.dart';
import 'tab_strip.dart';

class WorkspaceCard extends StatelessWidget {
  const WorkspaceCard({super.key, required this.ws, this.lift = 0});
  final WorkspaceInfo ws;

  /// While dragged: the card's elevation, its own rounded shape lifted (an
  /// unselected card also gets a fill to lift).
  final double lift;

  @override
  Widget build(BuildContext context) {
    final app = AppStateScope.of(context);
    final t = CmuxTheme.of(context);
    final selected = ws.id == app.selectedWorkspaceId;
    final unread =
        app.state?.notifications
            .where((n) => !n.isRead && n.workspaceId == ws.id)
            .length ??
        ws.unreadCount;
    // Like cmux: the selected workspace is filled with the theme color.
    final onFill = selected ? t.onHighlight : null;
    final titleColor = onFill ?? t.fg;
    final mutedColor = onFill?.withValues(alpha: 0.72) ?? t.muted;
    final status = ws.agentStatus;
    final branch = ws.gitBranches.isNotEmpty ? ws.gitBranches.first : null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        // Like cmux, only the selected workspace is filled.
        color: selected
            ? t.highlight
            : lift > 0
            ? t.surfaceHigh
            : Colors.transparent,
        elevation: lift,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            HapticFeedback.selectionClick();
            app.selectWorkspace(ws.id);
            Navigator.pop(context);
          },
          // No ring, like cmux: the status line shows what needs you, and
          // only the selected workspace gets a fill.
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 4,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: ws.customColor ?? Colors.transparent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _titleRow(t, unread, titleColor, mutedColor),
                        if (ws.description != null)
                          _line(t, ws.description!, mutedColor),
                        // Like cmux: the latest notification first, then one
                        // line per status entry, then the
                        // branch, then the folder.
                        ?_lastMessage(t, unread, onFill, mutedColor),
                        if (ws.statusEntries.isNotEmpty)
                          for (final e in ws.statusEntries)
                            _status(
                              sfSymbolIcon(e.icon),
                              e.value,
                              // Like cmux: #4C8DFF, running and needs-input in its accent.
                              onFill != null
                                  ? titleColor
                                  : e.inAccent
                                  ? t.cmuxAccent
                                  : (e.color ?? mutedColor),
                              onFill ??
                                  (e.inAccent ? t.cmuxAccent : mutedColor),
                            )
                        else if (status != null)
                          _status(
                            // cmux's bell, in its accent like Running.
                            ws.anyNeedsInput ? Icons.notifications : Icons.bolt,
                            status,
                            onFill ?? t.cmuxAccent,
                            onFill ?? mutedColor,
                          ),
                        if (branch != null || ws.pullRequests.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              children: [
                                if (branch != null)
                                  _meta(
                                    t,
                                    mutedColor,
                                    null,
                                    '${branch.branch}${branch.dirty ? '*' : ''}',
                                  ),
                                if (ws.pullRequests.isNotEmpty)
                                  _meta(
                                    t,
                                    mutedColor,
                                    null,
                                    'PR ${_prLabel(ws.pullRequests.first)}',
                                  ),
                              ],
                            ),
                          ),
                        if (ws.cwd != null)
                          _line(
                            t,
                            ws.cwd!.replaceFirst(RegExp(r'^/Users/[^/]+'), '~'),
                            mutedColor,
                            mono: true,
                          ),
                        // Every listening port, underlined, under the path
                        // as in cmux.
                        if (ws.ports.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              children: [
                                for (final p in ws.ports)
                                  Text(
                                    ':$p',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: mutedColor,
                                      fontFamily: kMonoFont,
                                      fontFamilyFallback: kMonoFallback,
                                      decoration: TextDecoration.underline,
                                      decorationColor: mutedColor,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Pin, unread count and title, as on cmux's cards.
  Widget _titleRow(
    ThemeController t,
    int unread,
    Color titleColor,
    Color mutedColor,
  ) {
    return Row(
      children: [
        // Like cmux: a pin before the title, in the title's color.
        if (ws.isPinned)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Icon(Icons.push_pin, size: 15, color: titleColor),
          ),
        // Like cmux: the unread count leads the title.
        if (unread > 0) ...[UnreadPill(unread), const SizedBox(width: 8)],
        Expanded(
          child: Text(
            ws.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: titleColor,
            ),
          ),
        ),
      ],
    );
  }

  static String _prLabel(String url) {
    final m = RegExp(r'/pull/(\d+)').firstMatch(url);
    return m != null ? '#${m.group(1)}' : '';
  }

  /// Like cmux: the latest message, unread in full color, and once read
  /// kept as a softer preview, over a few lines.
  Widget? _lastMessage(
    ThemeController t,
    int unread,
    Color? onFill,
    Color muted,
  ) {
    final note = ws.latestNotification;
    if (unread > 0 && note != null) {
      return _line(t, note, onFill ?? t.fg, maxLines: 5);
    }
    final preview = ws.preview;
    if (preview == null) return null;
    return _line(
      t,
      preview,
      onFill ?? Color.lerp(muted, t.fg, 0.4)!,
      maxLines: 5,
    );
  }

  Widget _line(
    ThemeController t,
    String text,
    Color color, {
    bool italic = false,
    bool mono = false,
    int maxLines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(top: 3),
    child: Text(
      text.replaceAll('\n', ' '),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 12,
        color: color,
        fontStyle: italic ? FontStyle.italic : null,
        fontFamily: mono ? kMonoFont : null,
      ),
    ),
  );

  Widget _status(IconData icon, String text, Color iconColor, Color color) =>
      Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Row(
          children: [
            Icon(icon, size: 12, color: iconColor),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                text.replaceAll('\n', ' '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: color),
              ),
            ),
          ],
        ),
      );

  Widget _meta(ThemeController t, Color color, IconData? icon, String text) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              color: color,
              fontFamily: kMonoFont,
              fontFamilyFallback: kMonoFallback,
            ),
          ),
        ],
      );
}

/// cmux's unread count: a pill in the notification badge color.
class UnreadPill extends StatelessWidget {
  const UnreadPill(this.count, {super.key});
  final int count;

  @override
  Widget build(BuildContext context) {
    final t = CmuxTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: t.attention,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 11,
          color: t.onAttention,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
