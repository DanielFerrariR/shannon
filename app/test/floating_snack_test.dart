import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shannon/widgets/floating_snack.dart';

void main() {
  test('a snackbar floats a gap above the composer', () {
    expect(snackBottomAbove(barTop: 700, bodyBottom: 860), 168);
  });

  test('with nothing under it, it keeps the usual margin', () {
    expect(snackBottomAbove(barTop: 860, bodyBottom: 860), kSnackMargin.bottom);
  });

  testWidgets('shown from the composer, it floats above it', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          snackBarTheme: const SnackBarThemeData(
            behavior: SnackBarBehavior.floating,
            insetPadding: kSnackMargin,
          ),
        ),
        home: Scaffold(
          body: Column(
            children: [
              const Expanded(child: SizedBox()),
              Builder(
                builder: (c) => SizedBox(
                  key: const Key('bar'),
                  height: 120,
                  child: TextButton(
                    onPressed: () => ScaffoldMessenger.of(c).showSnackBar(
                      SnackBar(
                        content: const Text('Hi'),
                        margin: snackMarginAbove(c),
                      ),
                    ),
                    child: const Text('show'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('show'));
    await tester.pumpAndSettle();
    final bar = tester.getRect(find.byKey(const Key('bar')));
    final snack = tester.getRect(
      find
          .descendant(
            of: find.byType(SnackBar),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(snack.bottom, lessThanOrEqualTo(bar.top));
    expect(bar.top - snack.bottom, lessThan(20));
  });
}
