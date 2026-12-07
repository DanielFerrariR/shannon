import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shannon/models/models.dart';
import 'package:shannon/theme.dart';
import 'package:shannon/views/chat_view.dart';
import 'package:shannon/widgets/legacy_material_bridge.dart';

void main() {
  final messages = [
    TranscriptMessage(role: 'user', text: 'first question'),
    for (var i = 0; i < 40; i++)
      TranscriptMessage(role: 'assistant', text: 'answer line $i'),
    TranscriptMessage(role: 'user', text: 'second question'),
    for (var i = 0; i < 40; i++)
      TranscriptMessage(role: 'assistant', text: 'more $i'),
  ];
  Widget app() => MaterialApp(
    builder: (context, c) => LegacyMaterialBridge(child: c!),
    home: Scaffold(
      body: CmuxTheme(
        controller: ThemeController(),
        child: ChatView(messages: messages),
      ),
    ),
  );
  // The bar is the one you can tap; the prompt itself is selectable text.
  final bar = find.widgetWithText(InkWell, '❯ first question');

  testWidgets('scrolled up, the bar shows the prompt of what you read', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pump();
    // At the bottom: no bar.
    expect(find.text('❯ second question'), findsNothing);

    // To the top, then a little down: into the first answer, with its
    // prompt just off screen.
    final list = find.byType(CustomScrollView);
    await tester.drag(list, const Offset(0, 300));
    await tester.pumpAndSettle();
    final pos = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position;
    pos.jumpTo(pos.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    await tester.drag(list, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(bar, findsOneWidget);

    // Tapping it brings the prompt itself to the top, and the bar goes.
    await tester.tap(bar);
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    final prompt = find.text('❯ first question');
    expect(prompt, findsOneWidget);
    expect(tester.getTopLeft(prompt).dy, lessThan(60));
  });
}
