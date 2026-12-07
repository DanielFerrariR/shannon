import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/models/models.dart';
import 'package:shannon/screens/theme_setting.dart';
import 'package:shannon/theme.dart';

Map<String, dynamic> _theme(String bg, String fg) => {
  'background': bg,
  'foreground': fg,
  'palette': ['#000000', '#AA0000', '#00AA00'],
};

final _json = {
  'light': {'name': 'Day', 'theme': _theme('#FFFFFF', '#111111')},
  'dark': {'name': 'Night', 'theme': _theme('#000000', '#EEEEEE')},
};

RenderGrid _grid(List<Map<String, dynamic>> styles) => RenderGrid.fromReplay({
  'render_grid': {
    'columns': 10,
    'rows': 1,
    'styles': styles,
    'row_spans': const <Object>[],
    'terminal_background': '#0D0D0D',
    'terminal_foreground': '#45EB45',
  },
})!;

void main() {
  test('reads both themes, and nothing from an older bridge', () {
    final m = MacThemes.fromJson(_json)!;
    expect(m.lightName, 'Day');
    expect(m.dark.background, const Color(0xFF000000));
    expect(m.same, isFalse);
    expect(MacThemes.fromJson(m.toJson())!.light.signature, m.light.signature);
    expect(MacThemes.fromJson(null), isNull);
    expect(MacThemes.fromJson({'light': _json['light']}), isNull);
  });

  test('recolors default and palette colors, keeps exact RGB', () {
    final grid = _grid([
      {
        'id': 0,
        'foreground': '#45EB45',
        'foreground_source': 'default',
        'background': '#0D0D0D',
        'background_source': 'default',
      },
      {
        'id': 1,
        'foreground': '#DE5454',
        'foreground_source': 'palette',
        'foreground_palette_index': 1,
        'background': '#45EB45',
        'background_source': 'palette',
        'background_palette_index': 2,
      },
      {
        'id': 2,
        'foreground': '#0A141E',
        'foreground_source': 'rgb',
        'background': '#123456',
        'background_source': 'rgb',
      },
    ]);
    final day = MacThemes.fromJson(_json)!.light;
    final out = recolorGrid(grid, day);
    expect(out.background, const Color(0xFFFFFFFF));
    expect(out.foreground, const Color(0xFF111111));
    expect(out.styles[0]!.foreground, const Color(0xFF111111));
    expect(out.styles[0]!.backgroundIsDefault, isTrue);
    expect(out.styles[1]!.foreground, const Color(0xFFAA0000));
    expect(out.styles[1]!.background, const Color(0xFF00AA00));
    expect(out.styles[2]!.foreground, const Color(0xFF0A141E));
    expect(out.styles[2]!.background, const Color(0xFF123456));
  });

  test('the hint says what each choice shows', () {
    final m = MacThemes.fromJson(_json)!;
    expect(
      themeChoiceHint(ThemeChoice.light, null),
      contains('update the bridge'),
    );
    expect(themeChoiceHint(ThemeChoice.mac, m), startsWith('Follows the Mac'));
    expect(themeChoiceHint(ThemeChoice.dark, m), "Always dark: cmux's Night.");
    expect(
      themeChoiceHint(ThemeChoice.system, m),
      "Follows the phone: cmux's Day when light, Night when dark.",
    );
    expect(
      themeChoiceHint(ThemeChoice.mac, null, unset: true),
      contains('cmux themes set --light'),
    );
    final same = MacThemes.fromJson({..._json, 'dark': _json['light']})!;
    expect(
      themeChoiceHint(ThemeChoice.light, same),
      contains('cmux themes set --light'),
    );
  });
}
