import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/models/models.dart';

StatusEntry entry(Map<String, dynamic> j) =>
    StatusEntry.fromJson({'key': 'claude_code', 'value': 'x', ...j});

void main() {
  test('cmux draws #4C8DFF in its accent: Running, Waiting, Needs input', () {
    expect(entry({'color': '#4C8DFF', 'work': 'waiting'}).inAccent, isTrue);
    expect(entry({'color': '#4C8DFF', 'icon': 'bell.fill'}).inAccent, isTrue);
    expect(entry({'color': '#4c8dff'}).inAccent, isTrue);
  });

  test('and an agent at work or needing input, whatever its color', () {
    expect(entry({'color': '#FF0000', 'work': 'running'}).inAccent, isTrue);
    expect(entry({'work': 'needsInput'}).inAccent, isTrue);
  });

  test('other colors stay their own', () {
    expect(entry({'color': '#8E8E93', 'work': 'idle'}).inAccent, isFalse);
    expect(entry({}).inAccent, isFalse);
  });
}
