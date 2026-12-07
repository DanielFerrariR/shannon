import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme.dart';

/// What the theme choice shows, in words, for the setting's subtitle.
String themeChoiceHint(ThemeChoice choice, MacThemes? themes) {
  if (themes == null) {
    return 'Same as the Mac, live. To choose light or dark, update the '
        'bridge on your Mac.';
  }
  if (choice == ThemeChoice.mac) return 'Same as the Mac, live.';
  if (themes.same) {
    return 'cmux uses ${themes.lightName} for both light and dark. Set a '
        'light theme on the Mac, for example: '
        'cmux themes set --light "Catppuccin Latte"';
  }
  final which = switch (choice) {
    ThemeChoice.light => 'cmux\'s light theme, ${themes.lightName}.',
    ThemeChoice.dark => 'cmux\'s dark theme, ${themes.darkName}.',
    _ =>
      '${themes.lightName} or ${themes.darkName}, following the phone\'s '
          'appearance.',
  };
  return '$which Some of Claude Code\'s own colors follow its setting on '
      'the Mac.';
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
          subtitle: Text(themeChoiceHint(t.choice, themes)),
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
