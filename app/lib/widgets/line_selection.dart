/// Selection that copies as lines: inside a [SelectionArea], Flutter copies
/// separate texts run together ("onetwo"). Under a [LineSelection], a text
/// selected to its end is followed by a newline, so a selection across
/// terminal rows or Markdown paragraphs copies the way it reads.
library;

import 'package:flutter/rendering.dart' show SelectedContent;
import 'package:material_ui/material_ui.dart';

/// One selected piece: its text, and whether the selection reaches its end.
typedef SelectedPiece = ({String text, bool toEnd});

/// The pieces as copied: a piece selected to its end ends its line.
String joinSelectedLines(Iterable<SelectedPiece> pieces) {
  final b = StringBuffer();
  for (final p in pieces) {
    b.write(p.text);
    if (p.toEnd) b.write('\n');
  }
  return b.toString();
}

/// Groups the selectable texts under it so that, copied, each one selected
/// to its end ends a line. Put one around each row or message.
class LineSelection extends StatefulWidget {
  const LineSelection({super.key, required this.child});
  final Widget child;

  @override
  State<LineSelection> createState() => _LineSelectionState();
}

class _LineSelectionState extends State<LineSelection> {
  final _delegate = _LinesDelegate();

  @override
  void dispose() {
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SelectionContainer(delegate: _delegate, child: widget.child);
}

class _LinesDelegate extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final pieces = <SelectedPiece>[];
    for (final s in selectables) {
      final content = s.getSelectedContent();
      final range = s.getSelection();
      if (content == null || range == null) continue;
      final end = range.startOffset > range.endOffset
          ? range.startOffset
          : range.endOffset;
      pieces.add((text: content.plainText, toEnd: end >= s.contentLength));
    }
    if (pieces.isEmpty) return null;
    return SelectedContent(plainText: joinSelectedLines(pieces));
  }
}
