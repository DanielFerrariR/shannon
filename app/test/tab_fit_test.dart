import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/models/tab_fit.dart';

/// The numbers below are worked out for a 76 px narrowest tab.
TabFit fit(List<double> natural, int selected, double width) =>
    fitTabs(natural, selected, width, minTab: 76);

void main() {
  group('fitTabs', () {
    test('no tabs', () {
      final f = fit([], 0, 400);
      expect(f.visible, isEmpty);
      expect(f.hidden, 0);
    });

    test('all at natural width when they fit', () {
      final f = fit([100, 80, 120], 1, 400);
      expect(f.visible, [0, 1, 2]);
      expect(f.widths, [100, 80, 120]);
      expect(f.hidden, 0);
    });

    test('shrinks the others before hiding any', () {
      // Selected gets 40% of 400 = 160; three others share 240.
      final f = fit([200, 200, 200, 200], 0, 400);
      expect(f.visible, [0, 1, 2, 3]);
      expect(f.widths, [160, 80, 80, 80]);
      expect(f.hidden, 0);
    });

    test('a short selected title keeps its natural width', () {
      final f = fit([90, 200, 200, 200], 0, 400);
      expect(f.widths.first, 90);
      expect(f.widths.reduce((a, b) => a + b), closeTo(400, 0.001));
    });

    test('short tabs leave their room to long ones', () {
      final f = fit([200, 80, 200, 200], 0, 400);
      expect(f.widths, [160, 80, 80, 80]);
      final g = fit([200, 78, 300, 300], 0, 400);
      expect(g.widths[1], 78);
      expect(g.widths[2], 81);
    });

    test('short others give their room to the selected tab', () {
      final f = fit([500, 80, 80], 0, 400);
      expect(f.widths, [240, 80, 80]);
    });

    test('hides what does not fit behind the chip', () {
      // 400 - 44 chip - 160 selected = 196: two others at 76.
      final f = fit(List.filled(8, 200.0), 0, 400);
      expect(f.visible, [0, 1, 2]);
      expect(f.hidden, 5);
      expect(f.widths.reduce((a, b) => a + b), closeTo(356, 0.001));
    });

    test('a selected tab inside the run keeps its place', () {
      final f = fit(List.filled(8, 200.0), 2, 400);
      expect(f.visible, [0, 1, 2]);
      expect(f.widths[2], 160);
    });

    test('a selected tab past the run takes the last slot', () {
      final f = fit(List.filled(8, 200.0), 6, 400);
      expect(f.visible, [0, 1, 6]);
      expect(f.widths.last, 160);
      expect(f.hidden, 5);
    });

    test('one tab wider than the strip', () {
      final f = fit([500], 0, 300);
      expect(f.visible, [0]);
      expect(f.widths, [300]);
      expect(f.hidden, 0);
    });

    test('a strip too narrow for more than the selected tab', () {
      final f = fit([200, 200, 200], 1, 150);
      expect(f.visible, [1]);
      expect(f.hidden, 2);
    });
  });

  group('fullMove', () {
    test('contiguous run moves as in the strip', () {
      expect(fullMove([0, 1, 2], 0, 2), (0, 2));
      expect(fullMove([0, 1, 2], 2, 0), (2, 0));
    });

    test('dropping before the swapped-in selected tab', () {
      // Strip shows 0, 1, 6; drag 0 to just before 6.
      expect(fullMove([0, 1, 6], 0, 1), (0, 5));
    });

    test('dragging the swapped-in tab to the front', () {
      expect(fullMove([0, 1, 6], 2, 0), (6, 0));
    });

    test('dropping after the last tab', () {
      expect(fullMove([0, 1, 6], 0, 2), (0, 6));
    });
  });
}
