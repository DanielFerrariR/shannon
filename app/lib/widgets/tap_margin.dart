import 'package:material_ui/material_ui.dart';

/// [padding] around a control drawn smaller than 40 dp tall (a key, a chip,
/// a group header) that also takes taps, so the control keeps its look but
/// is as easy to hit as a 40 dp one.
///
/// A tap on the control itself goes to the control (with its ripple): the
/// innermost tap wins Flutter's gesture arena. A tap in the margin calls
/// [onTapAt] with the position relative to the control, without a ripple.
class TapMargin extends StatelessWidget {
  const TapMargin({
    super.key,
    required this.padding,
    required this.onTapAt,
    required this.child,
  });

  final EdgeInsets padding;
  final void Function(Offset local) onTapAt;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapUp: (d) =>
        onTapAt(d.localPosition - Offset(padding.left, padding.top)),
    child: Padding(padding: padding, child: child),
  );
}
