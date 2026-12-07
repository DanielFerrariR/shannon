import 'package:material_ui/material_ui.dart';

import '../api/bridge_client.dart';

/// One row of a [showMenuSheet]: what it returns when tapped.
class MenuEntry<T> {
  const MenuEntry(
    this.value,
    this.label, {
    this.icon,
    this.leading,
    this.enabled = true,
    this.more = false,
    this.checked = false,
  });
  final T value;
  final String label;
  final IconData? icon;

  /// In place of [icon], such as a color dot.
  final Widget? leading;

  /// Shown dimmed and not tappable, like the Mac's menus.
  final bool enabled;

  /// Opens another list (a chevron, like the Mac's submenus).
  final bool more;

  /// The current choice, with a check like the Mac's.
  final bool checked;
}

/// The phone's form of a Mac context menu: a bottom sheet of [sections],
/// split by dividers as the Mac splits its menu, under a [title] (and
/// [subtitle]) and any [top] rows. It scrolls when it is taller than the
/// screen allows.
Future<T?> showMenuSheet<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  List<Widget> Function(BuildContext sheet)? top,
  required List<List<MenuEntry<T>>> sections,
}) {
  final shown = [
    for (final s in sections)
      if (s.isNotEmpty) s,
  ];
  return showModalBottomSheet<T>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(c).height * 0.85,
      ),
      child: SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: subtitle == null ? null : Text(subtitle),
            ),
            ...?top?.call(c),
            for (final (i, section) in shown.indexed) ...[
              if (i > 0 || top != null)
                const Divider(height: 9, indent: 16, endIndent: 16),
              for (final e in section)
                ListTile(
                  enabled: e.enabled,
                  visualDensity: VisualDensity.compact,
                  leading: e.leading ?? (e.icon == null ? null : Icon(e.icon)),
                  title: Text(e.label),
                  trailing: e.more
                      ? const Icon(Icons.chevron_right)
                      : e.checked
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.pop(c, e.value),
                ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// What a menu action that failed tells the user. A bridge from before an
/// action refuses its method with 403: ask for an update, not a raw error.
String menuErrorText(Object e) => e is BridgeException && e.status == 403
    ? 'Update the bridge on your Mac to use this: see Settings → Mac bridge.'
    : '$e';

void showMenuError(BuildContext context, Object e) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(menuErrorText(e))));
}
