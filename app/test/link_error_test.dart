import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/views/link_error.dart';

void main() {
  final t0 = DateTime(2026, 12, 14, 12);

  bool show({int? status, bool hasScreen = true, int after = 0}) =>
      showRefreshError(
        status: status,
        hasScreen: hasScreen,
        failingSince: t0,
        now: t0.add(Duration(seconds: after)),
      );

  test('a short hiccup keeps the last screen, without an error', () {
    expect(show(), isFalse);
    expect(show(after: 9), isFalse);
  });

  test('failing for the whole grace shows the error', () {
    expect(show(after: 10), isTrue);
    expect(show(after: 60), isTrue);
  });

  test('an answer from the bridge shows at once', () {
    expect(show(status: 502), isTrue);
    expect(show(status: 404), isTrue);
  });

  test('with no screen yet there is nothing to keep: shown at once', () {
    expect(show(hasScreen: false), isTrue);
  });
}
