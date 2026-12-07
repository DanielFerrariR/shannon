import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shannon/widgets/tap_margin.dart';

void main() {
  testWidgets('the margin takes taps, the control still gets its own', (
    tester,
  ) async {
    var control = 0;
    final margin = <Offset>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: TapMargin(
              padding: const EdgeInsets.all(10),
              onTapAt: margin.add,
              child: Material(
                child: InkWell(
                  onTap: () => control++,
                  child: const SizedBox(width: 60, height: 30),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byType(InkWell));

    // On the control: only the control, once.
    await tester.tapAt(box.center);
    await tester.pumpAndSettle();
    expect(control, 1);
    expect(margin, isEmpty);

    // Just above it, in the margin: the margin, relative to the control.
    await tester.tapAt(box.topLeft + const Offset(5, -6));
    await tester.pumpAndSettle();
    expect(control, 1);
    expect(margin, [const Offset(5, -6)]);
  });
}
