import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/views/browser_input.dart';

void main() {
  group('the keyboard field to the page', () {
    const s = keyboardSentinel;

    test('typing inserts what was added', () {
      expect(keyboardEdit('${s}hel', '${s}hello'), (
        backspaces: 0,
        insert: 'lo',
      ));
    });

    test('deleting sends Backspaces', () {
      expect(keyboardEdit('${s}hello', '${s}he'), (backspaces: 3, insert: ''));
    });

    test('Backspace in an empty field still reaches the page', () {
      expect(keyboardEdit(s, ''), (backspaces: 1, insert: ''));
    });

    test('a corrected word is deleted and typed again', () {
      expect(keyboardEdit('${s}teh', '${s}the '), (
        backspaces: 2,
        insert: 'he ',
      ));
    });
  });

  test(
    'input goes in order, and waiting finger moves collapse to the last',
    () async {
      final q = InputQueue();
      final sent = <String>[];
      final gate = Completer<void>();
      q.add(() async {
        sent.add('start');
        await gate.future;
      });
      for (final m in ['move 1', 'move 2', 'move 3']) {
        q.add(move: true, () async => sent.add(m));
      }
      q.add(() async => sent.add('end'));
      gate.complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(sent, ['start', 'move 3', 'end']);
    },
  );
}
