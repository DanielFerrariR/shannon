import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shannon/theme.dart';
import 'package:shannon/widgets/composer_card.dart';

const _button = SizedBox.square(dimension: 40);

Widget _card({required bool expanded, VoidCallback? onExpand}) => MaterialApp(
  home: Scaffold(
    body: Align(
      alignment: Alignment.bottomCenter,
      // A narrow phone.
      child: SizedBox(
        width: 280,
        child: CmuxTheme(
          controller: ThemeController(),
          child: ComposerCard(
            expanded: expanded,
            focused: expanded,
            field: const SizedBox(key: Key('field'), height: 30),
            hint: 'Message, / command, @ file',
            onExpand: onExpand,
            leading: const SizedBox.square(key: Key('plus'), dimension: 40),
            trailing: _button,
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('collapsed, it is one button-tall row and a tap opens it', (
    tester,
  ) async {
    var opened = false;
    await tester.pumpWidget(
      _card(expanded: false, onExpand: () => opened = true),
    );
    expect(find.byKey(const Key('field')), findsNothing);
    expect(
      tester.getSize(find.byType(ComposerCard)).height,
      40 + 2 * ComposerCard.pad,
    );
    await tester.tap(find.text('Message, / command, @ file'));
    expect(opened, isTrue);
  });

  testWidgets('expanded, the field is on top and the buttons below it', (
    tester,
  ) async {
    await tester.pumpWidget(_card(expanded: true));
    await tester.pumpAndSettle();
    final field = tester.getRect(find.byKey(const Key('field')));
    final plus = tester.getRect(find.byKey(const Key('plus')));
    expect(plus.top, greaterThanOrEqualTo(field.bottom));
    expect(field.width, greaterThan(250));
  });
}
