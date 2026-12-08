import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/models/tab_order.dart';

void main() {
  group('orderTabs', () {
    test('nothing saved keeps the Mac order', () {
      expect(orderTabs(['a', 'b', 'c'], []), ['a', 'b', 'c']);
    });

    test('follows the saved order', () {
      expect(orderTabs(['a', 'b', 'c'], ['c', 'a', 'b']), ['c', 'a', 'b']);
    });

    test('closed tabs drop out', () {
      expect(orderTabs(['a', 'c'], ['c', 'b', 'a']), ['c', 'a']);
    });

    test('a new tab goes after the tab before it on the Mac', () {
      expect(orderTabs(['a', 'b', 'n', 'c'], ['c', 'b', 'a']), [
        'c',
        'b',
        'n',
        'a',
      ]);
    });

    test('a new first tab goes first', () {
      expect(orderTabs(['n', 'a', 'b'], ['b', 'a']), ['n', 'b', 'a']);
    });
  });

  group('moveTab', () {
    test('moves right, [to] counted without the moved tab', () {
      expect(moveTab(['a', 'b', 'c'], 0, 2), ['b', 'c', 'a']);
    });

    test('moves left', () {
      expect(moveTab(['a', 'b', 'c'], 2, 0), ['c', 'a', 'b']);
    });
  });
}
