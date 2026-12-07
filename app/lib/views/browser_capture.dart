/// Screenshots of a browser tab, like cmux's Screenshot Page and Screenshot
/// Section: the bridge saves a PNG of its phone-sized copy on the Mac, and
/// its path goes to the clipboard. Pasted into a message, it becomes an
/// image attachment (see `adoptPastedPaths`).
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/bridge_client.dart';
import '../app_state.dart';
import '../theme.dart';

/// The region of the page, in CSS pixels, under a drag from [a] to [b] on the
/// phone, where one phone pixel is [scale] CSS pixels and the page shown is
/// [page] CSS pixels; null when it is too small to mean anything.
Rect? sectionClip(
  Offset a,
  Offset b, {
  required double scale,
  required Size page,
}) {
  final r = Rect.fromPoints(a * scale, b * scale).intersect(Offset.zero & page);
  if (r.width < 8 || r.height < 8) return null;
  return r;
}

/// Takes the screenshot and copies its path, saying how it went.
Future<void> copyBrowserShot(
  BuildContext context,
  String surfaceId, {
  Rect? clip,
}) async {
  final app = AppStateScope.read(context);
  final messenger = ScaffoldMessenger.of(context);
  void say(String m) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));
  say(
    clip == null ? 'Taking a screenshot of the page…' : 'Taking a screenshot…',
  );
  try {
    final path = await app.client.browserCapture(surfaceId, clip: clip);
    await Clipboard.setData(ClipboardData(text: path));
    app.copiedShots.add(path);
    say('Copied to clipboard');
  } on BridgeException catch (e) {
    // A bridge from before screenshots doesn't know the action.
    say(
      e.status == 404 && e.message == 'unknown phone browser action'
          ? 'Update the bridge on your Mac to take screenshots: see Settings → Mac bridge.'
          : 'Screenshot failed: ${e.message}',
    );
  } catch (e) {
    say('Screenshot failed: $e');
  }
}

/// Over the page: drag a box around the part to copy.
class SectionPicker extends StatefulWidget {
  const SectionPicker({
    super.key,
    required this.onPicked,
    required this.onCancel,
  });

  /// The box, in this widget's pixels.
  final void Function(Offset a, Offset b) onPicked;
  final VoidCallback onCancel;

  @override
  State<SectionPicker> createState() => _SectionPickerState();
}

class _SectionPickerState extends State<SectionPicker> {
  Offset? _a, _b;

  @override
  Widget build(BuildContext context) {
    final t = CmuxTheme.of(context);
    final a = _a, b = _b;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (d) => setState(() {
              _a = d.localPosition;
              _b = d.localPosition;
            }),
            onPanUpdate: (d) => setState(() => _b = d.localPosition),
            onPanEnd: (_) {
              final a = _a, b = _b;
              setState(() => _a = _b = null);
              if (a != null && b != null) widget.onPicked(a, b);
            },
            child: CustomPaint(
              painter: _BoxPainter(
                a == null || b == null ? null : Rect.fromPoints(a, b),
                t.accent,
              ),
            ),
          ),
        ),
        if (a == null)
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: Center(
              child: Material(
                color: t.surfaceHigh,
                shape: StadiumBorder(side: BorderSide(color: t.divider)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Drag to select',
                        style: TextStyle(color: t.fg, fontSize: 13),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        style: kCompactIconButton,
                        tooltip: 'Cancel',
                        onPressed: widget.onCancel,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Dims the page outside the box, and outlines the box.
class _BoxPainter extends CustomPainter {
  _BoxPainter(this.box, this.color);
  final Rect? box;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = const Color(0x66000000);
    final all = Offset.zero & size;
    final box = this.box;
    if (box == null) {
      canvas.drawRect(all, dim);
      return;
    }
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(all),
        Path()..addRect(box),
      ),
      dim,
    );
    canvas.drawRect(
      box,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_BoxPainter old) => old.box != box || old.color != color;
}
