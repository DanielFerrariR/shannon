import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/widgets/claude_mark.dart';

void main() {
  test('reads absolute and relative commands', () {
    final p = parseSvgPath('M1 1h2v2l-2-2Z');
    expect(p.getBounds(), const Rect.fromLTRB(1, 1, 3, 3));
  });

  test('numbers run together the way minified paths write them', () {
    // 1.5.5 is 1.5 then .5; -1-1 is -1 then -1.
    final p = parseSvgPath('m2 2 1.5.5-1-1z');
    expect(p.getBounds(), const Rect.fromLTRB(2, 1.5, 3.5, 2.5));
  });
}
