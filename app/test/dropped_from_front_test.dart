import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/models/models.dart';

List<TranscriptMessage> msgs(Iterable<int> ids) => [
  for (final i in ids) TranscriptMessage(role: 'assistant', text: 'm$i'),
];

void main() {
  test('appending drops nothing', () {
    expect(droppedFromFront(msgs([1, 2, 3]), msgs([1, 2, 3, 4])), 0);
  });

  test('a sliding tail drops from the front', () {
    final prev = msgs(List.generate(400, (i) => i));
    final next = msgs(List.generate(400, (i) => i + 3));
    expect(droppedFromFront(prev, next), 3);
  });

  test('the newest old message may change', () {
    final prev = msgs([1, 2, 3]);
    final next = [
      ...msgs([2]),
      TranscriptMessage(role: 'assistant', text: 'answered'),
      ...msgs([4]),
    ];
    expect(droppedFromFront(prev, next), 1);
  });

  test('another conversation does not line up', () {
    expect(droppedFromFront(msgs([1, 2, 3]), msgs([7, 8, 9])), isNull);
  });

  test('empty lists', () {
    expect(droppedFromFront(const [], msgs([1])), 0);
    expect(droppedFromFront(msgs([1]), const []), 0);
  });
}
