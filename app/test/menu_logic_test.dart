import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shannon/models/menu_logic.dart';
import 'package:shannon/models/models.dart';

SurfaceInfo _tab(String id) => SurfaceInfo(id: id, kind: 'terminal', title: id);

CmuxNotification _note(String id, {int? minute, bool read = false}) =>
    CmuxNotification.fromJson({
      'id': id,
      'is_read': read,
      if (minute != null)
        'created_at': DateTime.utc(2026, 12, 7, 9, minute).toIso8601String(),
    });

void main() {
  test('tabsBeside lists the tabs on each side, in order', () {
    final tabs = [_tab('a'), _tab('b'), _tab('c')];
    List<List<String>> sides(String id) {
      final b = tabsBeside(tabs, id);
      return [b.left, b.right];
    }

    expect(sides('a'), [
      <String>[],
      ['b', 'c'],
    ]);
    expect(sides('b'), [
      ['a'],
      ['c'],
    ]);
    expect(sides('c'), [
      ['a', 'b'],
      <String>[],
    ]);
    expect(sides('gone'), [<String>[], <String>[]]);
  });

  test('workspacesBeside counts the workspaces above and below', () {
    final list = [
      for (final id in ['x', 'y'])
        WorkspaceInfo.fromJson({'id': id, 'title': id}, null),
    ];
    expect(workspacesBeside(list, 'x'), (above: 0, below: 1));
    expect(workspacesBeside(list, 'y'), (above: 1, below: 0));
  });

  test('newestFirst sorts by time and keeps undated ones last, in order', () {
    final sorted = newestFirst([
      _note('u1'),
      _note('old', minute: 1),
      _note('u2'),
      _note('new', minute: 30),
    ]);
    expect(sorted.map((n) => n.id), ['new', 'old', 'u1', 'u2']);
  });

  test('newestUnread skips read notifications', () {
    final list = [
      _note('read', minute: 30, read: true),
      _note('unread', minute: 10),
      _note('older', minute: 5),
    ];
    expect(newestUnread(list)?.id, 'unread');
    expect(newestUnread([_note('r', minute: 1, read: true)]), isNull);
  });

  test('a notification time parses ISO strings and Unix seconds', () {
    final iso = _note('a', minute: 22).createdAt!;
    expect(iso.toUtc(), DateTime.utc(2026, 12, 7, 9, 22));
    final secs = CmuxNotification.fromJson({
      'id': 'b',
      'created_at': 1796635320,
    }).createdAt!;
    expect(secs.toUtc(), DateTime.utc(2026, 12, 7, 9, 22));
  });

  test('copyIdsText lists the workspace, then the tab', () {
    expect(copyIdsText('W'), 'workspace_id: W');
    expect(copyIdsText('W', 'S'), 'workspace_id: W\nsurface_id: S');
  });

  test('workspaceColorName knows cmux colors only', () {
    expect(workspaceColorName(const Color(0xFF1565C0)), 'Blue');
    expect(workspaceColorName(const Color(0xFF123456)), isNull);
    expect(workspaceColorName(null), isNull);
  });

  test('hex colors read and write as #RRGGBB', () {
    expect(hexColor(const Color(0xFF1565C0)), '#1565C0');
    expect(hexColor(null), isNull);
    expect(normalizeHex(' 1565c0 '), '#1565C0');
    expect(normalizeHex('#C0392B'), '#C0392B');
    expect(normalizeHex('#C039'), isNull);
    expect(normalizeHex('blue'), isNull);
  });
}
