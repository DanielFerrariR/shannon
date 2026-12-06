import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shannon/models/models.dart';
import 'package:shannon/theme.dart';
import 'package:shannon/views/chat_view.dart';
import 'package:shannon/widgets/legacy_material_bridge.dart';

List<TranscriptMessage> window(int from) => [
  for (var i = from; i < from + 400; i++)
    TranscriptMessage(role: 'user', text: 'message $i'),
];

void main() {
  // The bridge sends a conversation's last 400 messages, so in a long one
  // each new message pushes the oldest out of the front.
  testWidgets('scrolled up, a sliding tail does not move what you read', (
    tester,
  ) async {
    final theme = ThemeController();
    Widget app(List<TranscriptMessage> m) => MaterialApp(
      builder: (context, c) => LegacyMaterialBridge(child: c!),
      home: Scaffold(
        body: CmuxTheme(
          controller: theme,
          child: ChatView(messages: m),
        ),
      ),
    );

    await tester.pumpWidget(app(window(0)));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
    await tester.pumpAndSettle();
    final reading = find.text('❯ message 390');
    expect(reading, findsOneWidget);
    final before = tester.getTopLeft(reading);

    for (var from = 1; from <= 3; from++) {
      await tester.pumpWidget(app(window(from)));
      await tester.pump();
    }
    expect(tester.getTopLeft(find.text('❯ message 390')), before);
    expect(find.text('3 new'), findsOneWidget);
  });
}
