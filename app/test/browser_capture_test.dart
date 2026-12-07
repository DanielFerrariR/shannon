import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shannon/views/browser_capture.dart';

void main() {
  const page = Size(400, 800);

  test('a drag becomes the region of the page under it, in CSS pixels', () {
    expect(
      sectionClip(
        const Offset(100, 200),
        const Offset(20, 40),
        scale: 2,
        page: page,
      ),
      const Rect.fromLTRB(40, 80, 200, 400),
    );
  });

  test('a drag past the page is cut to it', () {
    expect(
      sectionClip(
        const Offset(-10, 700),
        const Offset(500, 900),
        scale: 1,
        page: page,
      ),
      const Rect.fromLTRB(0, 700, 400, 800),
    );
  });

  test('a tap or a sliver is no region', () {
    expect(
      sectionClip(Offset.zero, const Offset(5, 300), scale: 1, page: page),
      isNull,
    );
  });
}
