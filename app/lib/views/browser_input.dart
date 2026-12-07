/// Touch and typing for a browser tab: the finger goes to the page as it
/// moves, and the phone's keyboard types into the page's focused field.
library;

import 'dart:async';
import 'dart:collection';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// The keyboard field's text starts with this, so a Backspace in an empty
/// field still changes it (and reaches the page).
const keyboardSentinel = '​';

/// What to send the page when the keyboard field went from [before] to
/// [after]: Backspaces for what was removed, then the text to insert.
({int backspaces, String insert}) keyboardEdit(String before, String after) {
  var same = 0;
  final n = before.length < after.length ? before.length : after.length;
  while (same < n && before.codeUnitAt(same) == after.codeUnitAt(same)) {
    same++;
  }
  return (backspaces: before.length - same, insert: after.substring(same));
}

/// Sends input to the page one request at a time, in order. While one is
/// on its way, finger moves collapse to the latest.
class InputQueue {
  final _queue = Queue<({Future<void> Function() send, bool move})>();
  bool _busy = false;

  void add(Future<void> Function() send, {bool move = false}) {
    if (move && _queue.isNotEmpty && _queue.last.move) _queue.removeLast();
    _queue.add((send: send, move: move));
    if (!_busy) unawaited(_drain());
  }

  Future<void> _drain() async {
    _busy = true;
    while (_queue.isNotEmpty) {
      try {
        await _queue.removeFirst().send();
      } catch (_) {
        // A lost touch or key isn't worth stopping the rest for.
      }
    }
    _busy = false;
  }
}

/// Over the page: one finger's touches, in the page's CSS pixels. It wins
/// every drag, so the page scrolls instead of the tabs swiping.
class PageTouches extends StatefulWidget {
  const PageTouches({
    super.key,
    required this.scale,
    required this.onTouch,
    required this.child,
  });

  /// CSS pixels per logical pixel.
  final double scale;
  final void Function(String type, Offset at) onTouch;
  final Widget child;

  @override
  State<PageTouches> createState() => _PageTouchesState();
}

class _PageTouchesState extends State<PageTouches> {
  /// The finger being followed; others are ignored.
  int? _finger;

  void _send(PointerEvent e, String type) {
    if (_finger != e.pointer) return;
    widget.onTouch(type, e.localPosition * widget.scale);
    if (type == 'end' || type == 'cancel') _finger = null;
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    gestures: {
      EagerGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
            EagerGestureRecognizer.new,
            (_) {},
          ),
    },
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_finger != null) return;
        _finger = e.pointer;
        _send(e, 'start');
      },
      onPointerMove: (e) => _send(e, 'move'),
      onPointerUp: (e) => _send(e, 'end'),
      onPointerCancel: (e) => _send(e, 'cancel'),
      child: widget.child,
    ),
  );
}

/// An invisible field that holds the phone's keyboard for the page: what is
/// typed goes to the page as it changes, and the keyboard's Enter presses
/// Enter there.
class PageKeyboard extends StatefulWidget {
  const PageKeyboard({
    super.key,
    required this.focusNode,
    required this.onType,
    required this.onBackspaces,
    required this.onEnter,
  });

  final FocusNode focusNode;
  final void Function(String text) onType;
  final void Function(int count) onBackspaces;
  final VoidCallback onEnter;

  @override
  State<PageKeyboard> createState() => _PageKeyboardState();
}

class _PageKeyboardState extends State<PageKeyboard> {
  final _ctl = TextEditingController(text: keyboardSentinel);
  String _sent = keyboardSentinel;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_reset);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_reset);
    _ctl.dispose();
    super.dispose();
  }

  /// Each field on the page starts afresh.
  void _reset() {
    _sent = keyboardSentinel;
    _ctl.value = const TextEditingValue(
      text: keyboardSentinel,
      selection: TextSelection.collapsed(offset: 1),
    );
  }

  void _changed(String text) {
    final edit = keyboardEdit(_sent, text);
    if (edit.backspaces > 0) widget.onBackspaces(edit.backspaces);
    if (edit.insert.isNotEmpty) widget.onType(edit.insert);
    if (text.isEmpty) {
      _reset(); // the sentinel went: put it back
    } else {
      _sent = text;
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 1,
    height: 1,
    child: Opacity(
      opacity: 0,
      child: TextField(
        controller: _ctl,
        focusNode: widget.focusNode,
        autocorrect: false,
        enableSuggestions: false,
        showCursor: false,
        textInputAction: TextInputAction.go,
        onChanged: _changed,
        // Enter goes to the page; the keyboard stays until the page's field
        // loses focus.
        onEditingComplete: () {},
        onSubmitted: (_) {
          widget.onEnter();
          _reset();
        },
      ),
    ),
  );
}
