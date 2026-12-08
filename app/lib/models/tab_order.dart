// The phone's own tab order. cmux orders tabs only within a pane, and the
// phone's strip lists every pane's tabs one after another, so a drag on the
// phone reorders the phone only: the Mac's layout is never touched.

/// [macOrder] (the tab ids as cmux lists them) in the order the user saved,
/// [saved]. Closed tabs drop out; a tab the phone hasn't placed yet (new on
/// the Mac) goes right after the tab before it on the Mac, or first.
List<String> orderTabs(List<String> macOrder, List<String> saved) {
  final live = macOrder.toSet();
  final out = [
    for (final id in saved)
      if (live.contains(id)) id,
  ];
  final placed = out.toSet();
  for (var i = 0; i < macOrder.length; i++) {
    final id = macOrder[i];
    if (placed.contains(id)) continue;
    final at = i == 0 ? 0 : out.indexOf(macOrder[i - 1]) + 1;
    out.insert(at, id);
    placed.add(id);
  }
  return out;
}

/// [order] with the tab at [from] moved to [to], [to] counted in the list
/// without the moved tab.
List<String> moveTab(List<String> order, int from, int to) {
  final out = [...order];
  final id = out.removeAt(from);
  out.insert(to.clamp(0, out.length), id);
  return out;
}
