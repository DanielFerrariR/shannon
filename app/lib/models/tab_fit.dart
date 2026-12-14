// How the phone's tab strip shares its width (ADR-0016). The Mac's tab bar
// scrolls; a phone fits about two Mac-sized tabs, so the strip shows as many
// as fit, gives the selected one more room, and lists the rest behind a
// "+N" chip.

/// Which tabs the strip shows ([visible], the start of the phone's order), how
/// wide each is ([widths]), and how many wait behind the chip ([hidden]).
class TabFit {
  const TabFit(this.visible, this.widths, this.hidden);
  final List<int> visible;
  final List<double> widths;
  final int hidden;
}

/// Fits tabs of [natural] widths (each one's width with its whole title) into
/// [width]. All of them at natural width when they fit. Otherwise the
/// [selected] tab keeps up to [selectedShare] of the strip and the others
/// shrink alike, down to [minTab]; past that the chip takes [chip] and the
/// tabs that don't fit go behind it, the selected one included.
TabFit fitTabs(
  List<double> natural,
  int selected,
  double width, {
  double minTab = 96,
  double chip = 44,
  double selectedShare = 0.4,
}) {
  final n = natural.length;
  if (n == 0) return const TabFit([], [], 0);
  final sel = selected.clamp(0, n - 1);
  final all = [for (var i = 0; i < n; i++) i];
  if (natural.fold(0.0, (a, b) => a + b) <= width) {
    return TabFit(all, [...natural], 0);
  }
  final cap = width * selectedShare;
  final selW = natural[sel] < cap
      ? natural[sel]
      : (cap < minTab ? minTab : cap);
  if (selW + (n - 1) * minTab <= width) {
    return TabFit(all, _share(natural, all, sel, selW, width), 0);
  }
  // How many show leaves room for a selected tab at its widest, whichever
  // tab is selected: selecting a tab never moves others behind the chip.
  final room = width - chip - (cap < minTab ? minTab : cap);
  final others = room <= 0 ? 0 : (room / minTab).floor();
  final visible = [for (var i = 0; i <= others && i < n; i++) i];
  if (sel > others) {
    // The selected tab is behind the chip, which shows as selected.
    final each = (width - chip) / visible.length;
    return TabFit(visible, [
      for (final i in visible) natural[i] < each ? natural[i] : each,
    ], n - visible.length);
  }
  return TabFit(
    visible,
    _share(natural, visible, sel, selW, width - chip),
    n - visible.length,
  );
}

/// The widths of [visible]: the selected one [selW], the others sharing the
/// rest of [width] alike, none wider than its own title needs. Short ones
/// leave their room to the long ones, or, when all of them are short, to
/// the selected one, so the row ends flush.
List<double> _share(
  List<double> natural,
  List<int> visible,
  int sel,
  double selW,
  double width,
) {
  final out = <int, double>{};
  var left = width - selW;
  var open = [
    for (final i in visible)
      if (i != sel) i,
  ];
  while (open.isNotEmpty) {
    final each = left / open.length;
    final small = {
      for (final i in open)
        if (natural[i] <= each) i,
    };
    if (small.isEmpty) {
      for (final i in open) {
        out[i] = each;
      }
      break;
    }
    for (final i in small) {
      out[i] = natural[i];
      left -= natural[i];
    }
    open = [
      for (final i in open)
        if (!small.contains(i)) i,
    ];
  }
  // Room the others didn't need goes back to the selected tab.
  final slack = open.isEmpty ? left : 0.0;
  final grown = selW + slack;
  out[sel] = grown < natural[sel] ? grown : natural[sel];
  return [for (final i in visible) out[i]!];
}

/// A drag in the strip from slot [from] to slot [to] (counted without the
/// dragged tab), as `moveTab`'s indices in the full order: the tab lands
/// right before the tab it was dropped before, or right after the last one.
(int, int) fullMove(List<int> visible, int from, int to) {
  final moved = visible[from];
  final rest = [...visible]..removeAt(from);
  int without(int i) => i > moved ? i - 1 : i;
  if (rest.isEmpty) return (moved, moved);
  if (to < rest.length) return (moved, without(rest[to]));
  return (moved, without(rest.last) + 1);
}
