import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/models/models.dart';

void main() {
  test('unknown state is not asking', () {
    expect(claudeIsAsking(null), isFalse);
  });

  test('a dialog on screen is asking', () {
    expect(claudeIsAsking({'state': 'dialog'}), isTrue);
    expect(
      claudeIsAsking({'state': 'empty', 'waiting_on_human': true}),
      isTrue,
    );
  });

  test('a lingering hook status alone is not asking', () {
    expect(
      claudeIsAsking({
        'state': 'empty',
        'waiting_on_human': false,
        'lifecycle': 'needsInput',
      }),
      isFalse,
    );
  });
}
