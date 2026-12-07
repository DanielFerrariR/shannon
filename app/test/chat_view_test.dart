import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shannon/models/models.dart';
import 'package:shannon/theme.dart';
import 'package:shannon/views/chat_view.dart';
import 'package:shannon/widgets/legacy_material_bridge.dart';

void main() {
  test('stacks markdown tables like Claude Code does on a narrow terminal', () {
    const md = '''Intro

| Content | Phone |
|---|:--|
| Messages | Read well |
| Tables | Messy |

After''';
    final out = stackTables(md);
    expect(out, contains('**Content:** Messages'));
    expect(out, contains('**Phone:** Read well'));
    expect(out, contains('**Content:** Tables'));
    expect(out, contains('---'));
    expect(out, isNot(contains('|')));
    expect(out, startsWith('Intro'));
    expect(out.trimRight(), endsWith('After'));
  });

  test('leaves tables inside code fences alone', () {
    const md = '```\n| a | b |\n|---|---|\n| 1 | 2 |\n```';
    expect(stackTables(md), md);
  });

  testWidgets('task-list boxes are drawn in a visible color', (tester) async {
    final theme = ThemeController();
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, c) => LegacyMaterialBridge(child: c!),
        home: Scaffold(
          body: CmuxTheme(
            controller: theme,
            child: ChatView(
              messages: [
                TranscriptMessage(role: 'assistant', text: '- [x] a\n- [ ] b'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final boxes = tester
        .widgetList<Icon>(find.byType(Icon))
        .where((i) => i.size == 13);
    expect(boxes, hasLength(2));
    for (final b in boxes) {
      expect(b.color, theme.muted);
    }
  });
}
