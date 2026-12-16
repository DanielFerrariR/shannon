/// Snackbars float as a rounded card near the bottom of the screen (the
/// theme's `snackBarTheme`). One shown from the composer floats above it,
/// so it never covers what you're typing.
library;

import 'package:material_ui/material_ui.dart';

/// Space around a floating snackbar.
const kSnackMargin = EdgeInsets.fromLTRB(16, 0, 16, 12);

/// The bottom margin that keeps a snackbar [gap] above a bar whose top is
/// [barTop], in a scaffold whose body ends at [bodyBottom].
double snackBottomAbove({
  required double barTop,
  required double bodyBottom,
  double gap = 8,
}) {
  final lift = bodyBottom - barTop;
  return lift <= 0 ? kSnackMargin.bottom : lift + gap;
}

/// A snackbar's margin that floats it above the widget at [context] (one at
/// the bottom of the screen, like the composer).
EdgeInsets snackMarginAbove(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return kSnackMargin;
  // Measure against the scaffold itself: inside its body the keyboard's
  // inset is already taken out, which would lift the snackbar twice.
  final outer = Scaffold.maybeOf(context)?.context ?? context;
  final mq = MediaQuery.of(outer);
  return kSnackMargin.copyWith(
    bottom: snackBottomAbove(
      barTop: box.localToGlobal(Offset.zero).dy,
      // Where the scaffold floats a snackbar from: above the keyboard, or
      // else above the gesture bar.
      bodyBottom:
          mq.size.height -
          (mq.viewInsets.bottom > 0
              ? mq.viewInsets.bottom
              : mq.viewPadding.bottom),
    ),
  );
}
