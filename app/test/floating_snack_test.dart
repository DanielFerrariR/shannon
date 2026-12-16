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

  Widget app({double keyboard = 0}) => MediaQuery(
    data: MediaQueryData(
      size: const Size(400, 900),
      viewPadding: const EdgeInsets.only(bottom: 24),
      padding: EdgeInsets.only(bottom: keyboard > 0 ? 0 : 24),
      viewInsets: EdgeInsets.only(bottom: keyboard),
    ),
    child: MaterialApp(
      theme: ThemeData(
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          insetPadding: kSnackMargin,
        ),
      ),
      home: Scaffold(
        body: SafeArea(
          child: Column(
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
                        duration: const Duration(minutes: 1),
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
    ),
  );

  void expectJustAbove(WidgetTester tester) {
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
  }

  for (final keyboard in [0.0, 300.0]) {
    testWidgets('shown from the composer, it floats just above it '
        '(keyboard $keyboard)', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(keyboard: keyboard));
      await tester.tap(find.text('show'));
      await tester.pumpAndSettle();
      expectJustAbove(tester);
    });
  }

  testWidgets('it stays above the composer when the keyboard closes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(keyboard: 300));
    await tester.tap(find.text('show'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expectJustAbove(tester);
  });
}
