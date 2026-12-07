import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shannon/widgets/line_selection.dart';

void main() {
  test('a piece selected to its end ends its line', () {
    expect(
      joinSelectedLines([
        (text: 'lo', toEnd: true),
        (text: '', toEnd: true),
        (text: 'wor', toEnd: false),
      ]),
      'lo\n\nwor',
    );
  });

  testWidgets('selecting across texts copies them as lines', (tester) async {
    String? copied;
    await tester.pumpWidget(
      MaterialApp(
        home: SelectionArea(
          onSelectionChanged: (c) => copied = c?.plainText,
          child: const Column(
            children: [
              LineSelection(child: Text('one')),
              LineSelection(
                child: Column(children: [Text('two'), Text('three')]),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(); // the containers register a frame late
    final region = tester.state<SelectableRegionState>(
      find.byType(SelectableRegion),
    );
    region.selectAll();
    await tester.pump();
    expect(copied, 'one\ntwo\nthree\n');
  });
}
