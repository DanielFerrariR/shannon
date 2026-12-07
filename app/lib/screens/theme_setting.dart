import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme.dart';

/// What the theme choice shows, in words, for the setting's subtitle.
String themeChoiceHint(
  ThemeChoice choice,
  MacThemes? themes, {
  bool unset = false,
}) {
  const mac = 'Follows the Mac: cmux\'s colors, light or dark as the Mac is.';
  if (themes == null && unset) {
    return '$mac To pick light or dark here, set both in cmux on the Mac: '
        'cmux themes set --light "Catppuccin Latte" --dark "Catppuccin Mocha"';
  }
  if (themes == null) {
    return '$mac To pick light or dark here, update the bridge on your Mac.';
  }
  if (choice == ThemeChoice.mac) return mac;
  if (themes.same) {
    return 'cmux uses ${themes.lightName} for both light and dark. To set a '
        'light one, run on the Mac: cmux themes set --light "Catppuccin Latte"';
  }
  return switch (choice) {
    ThemeChoice.light => 'Always light: cmux\'s ${themes.lightName}.',
    ThemeChoice.dark => 'Always dark: cmux\'s ${themes.darkName}.',
    _ =>
      'Follows the phone: cmux\'s ${themes.lightName} when light, '
          '${themes.darkName} when dark.',
  };
}

/// Settings > Theme: the Mac's live theme, or cmux's light or dark one.
class ThemeSetting extends StatelessWidget {
  const ThemeSetting({super.key});

  @override
  Widget build(BuildContext context) {
    final t = CmuxTheme.of(context);
    final themes = t.macThemes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: const Text('Theme'),
          subtitle: Text(
            themeChoiceHint(t.choice, themes, unset: t.noMacThemes),
          ),
          trailing: _swatches(t),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SegmentedButton<ThemeChoice>(
            showSelectedIcon: false,
            segments: [
              const ButtonSegment(value: ThemeChoice.mac, label: Text('Mac')),
              for (final (c, label) in [
                (ThemeChoice.system, 'System'),
                (ThemeChoice.light, 'Light'),
                (ThemeChoice.dark, 'Dark'),
              ])
                ButtonSegment(
                  value: c,
                  label: Text(label),
                  enabled: themes != null,
                ),
            ],
            selected: {themes == null ? ThemeChoice.mac : t.choice},
            onSelectionChanged: (s) => t.setChoice(s.first),
          ),
        ),
      ],
    );
  }

  Widget _swatches(ThemeController t) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final c in [t.bg, t.termFg, t.highlight, t.red, t.green, t.blue])
        Container(
          width: 14,
          height: 14,
          margin: const EdgeInsets.only(left: 3),
          decoration: BoxDecoration(
            color: c,
            border: Border.all(color: t.divider),
            shape: BoxShape.circle,
          ),
        ),
    ],
  );
}
