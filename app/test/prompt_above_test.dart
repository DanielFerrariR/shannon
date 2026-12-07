import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/models/models.dart';
import 'package:shannon/views/chat_view.dart';

// u = user, a = assistant, t = tool
List<TranscriptMessage> chat(String roles) => [
  for (final r in roles.split(''))
    TranscriptMessage(
      role: {'u': 'user', 'a': 'assistant', 't': 'tool'}[r]!,
      text: r,
    ),
];

void main() {
  final m = chat('uatauata'); // prompts at 0 and 4

  test('reading a reply shows its prompt', () {
    expect(promptAbove(m, 2, topCut: false), 0);
    expect(promptAbove(m, 6, topCut: true), 4);
  });

  test('a prompt fully on screen at the top needs no bar', () {
    expect(promptAbove(m, 4, topCut: false), isNull);
  });

  test('a prompt cut off at the top gets the bar', () {
    expect(promptAbove(m, 4, topCut: true), 4);
  });

  test('no prompt above: no bar', () {
    expect(promptAbove(chat('aatu'), 2, topCut: false), isNull);
    expect(promptAbove(<TranscriptMessage>[], 0, topCut: false), isNull);
  });

  test('a top past the end uses the last message', () {
    expect(promptAbove(m, 99, topCut: false), 4);
  });
}
