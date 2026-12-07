import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme.dart';

/// What the theme choice shows, in words, for the setting's subtitle.
String themeChoiceHint(
  ThemeChoice choice,
  MacThemes? themes, {
  bool unset = false,
}) {
  final follows = switch (themes == null ? ThemeChoice.mac : choice) {
    ThemeChoice.mac => 'Light or dark as the Mac, in your cmux theme.',
    ThemeChoice.system => 'Light or dark as this phone, in your cmux theme.',
    ThemeChoice.light => 'Always your cmux light theme.',
    ThemeChoice.dark => 'Always your cmux dark theme.',
  };
  if (themes == null) {
    return unset
        ? '$follows To choose here, set cmux\'s light and dark themes: '
              'cmux themes set --light … --dark …'
        : '$follows To choose here, update the bridge on your Mac.';
  }
  if (themes.same && choice != ThemeChoice.mac) {
    return '$follows cmux uses one theme for both; set a light one with '
        'cmux themes set --light …';
  }
  return follows;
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
