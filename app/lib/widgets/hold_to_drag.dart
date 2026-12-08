import 'package:material_ui/material_ui.dart';

/// The strip's, the sidebar's and the tab list's hold: hold a row, then
/// move to drag it, or let go without moving for its menu. A
/// [ReorderableListView] starts its drag on the hold itself; this tells the
/// two apart, and keeps the row in place (not lifted) until it moves.
class HoldToDrag {
  final _lifted = ValueNotifier(false);
  Offset? _downAt;
  double _moved = 0;

  /// The finger moved far enough to be a drag, not a hold for the menu.
  bool get moved => _moved > 10;

  /// Watches [list]'s pointer to measure how far a hold moved.
  Widget watch(Widget list) => Listener(
    onPointerDown: (e) {
      _downAt = e.position;
      _moved = 0;
      _lifted.value = false;
    },
    onPointerMove: (e) {
      final d = _downAt == null ? 0.0 : (e.position - _downAt!).distance;
      if (d > _moved) _moved = d;
      if (moved) _lifted.value = true;
    },
    child: list,
  );

  /// For [ReorderableListView.proxyDecorator]: the held row as it was
  /// until it moves, then lifted over [color] (the page's by default), or
  /// as [build] draws it at an elevation (a card lifting its own shape).
  Widget proxy(
    Widget child, {
    Color? color,
    Widget Function(double elevation)? build,
  }) => ValueListenableBuilder(
    valueListenable: _lifted,
    builder: (context, lifted, _) => TweenAnimationBuilder<double>(
      tween: Tween(end: lifted ? 6 : 0),
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      builder: (context, e, _) => build != null
          ? build(e)
          : Material(
              color: e == 0
                  ? Colors.transparent
                  : color ?? Theme.of(context).canvasColor,
              elevation: e,
              child: child,
            ),
    ),
  );

  void dispose() => _lifted.dispose();
}
