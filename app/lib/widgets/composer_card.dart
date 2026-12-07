import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The compose box, like Liquify's Bento chat. Collapsed, it is one row:
/// [leading], a stand-in for the field showing [hint], and [trailing]; a tap
/// on the hint calls [onExpand]. Expanded, the real [field] takes the whole
/// width on top and grows with the draft, and the buttons sit on a row below.
class ComposerCard extends StatelessWidget {
  const ComposerCard({
    super.key,
    required this.expanded,
    required this.focused,
    required this.field,
    required this.hint,
    required this.onExpand,
    required this.leading,
    required this.trailing,
    this.clear,
  });

  final bool expanded;
  final bool focused;
  final Widget field;
  final String hint;
  final VoidCallback? onExpand;
  final Widget leading;
  final Widget trailing;

  /// Shown before [trailing] when expanded: the button that empties the
  /// draft.
  final Widget? clear;

  /// Space between the card's edge and its buttons' 40dp tap areas; the
  /// border is drawn inside it. The 36dp circles in them add 2dp, so 8dp
  /// show between the edge and a circle.
  static const pad = 6.0;

  @override
  Widget build(BuildContext context) {
    final theme = CmuxTheme.of(context);
    return AnimatedSize(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      alignment: Alignment.bottomCenter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.inputFill,
          // Around the buttons' 40dp tap areas, so the corner is concentric with
          // their circles.
          borderRadius: BorderRadius.circular(20 + pad),
          border: Border.all(
            color: focused ? theme.accent : theme.inputBorder,
            width: focused ? 1.5 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(pad),
          child: expanded ? _expanded() : _collapsed(theme),
        ),
      ),
    );
  }

  Widget _collapsed(ThemeController theme) => Row(
    children: [
      leading,
      Expanded(
        child: Semantics(
          button: true,
          label: hint,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onExpand,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: kMonoFont,
                  fontFamilyFallback: kMonoFallback,
                  fontSize: 14,
                  color: theme.muted,
                ),
              ),
            ),
          ),
        ),
      ),
      trailing,
    ],
  );

  Widget _expanded() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      field,
      Row(
        children: [
          leading,
          const Spacer(),
          if (clear != null) ...[clear!, const SizedBox(width: 4)],
          trailing,
        ],
      ),
    ],
  );
}
