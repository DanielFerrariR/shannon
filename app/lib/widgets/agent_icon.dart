import 'package:material_ui/material_ui.dart';

import '../app_state.dart';

/// An agent logo's size in a 14-point icon slot. A logo fills its box, while
/// an icon's glyph leaves a margin: this smaller, it is as tall as the icons
/// beside it, as in cmux's tab bar.
const double kAgentLogoSize = 11;

/// An agent's logo as cmux shows it, served by the bridge from the cmux app
/// on the Mac, centered in a [slot]-point square; [fallback] while it loads
/// or if the bridge has none.
class AgentIcon extends StatelessWidget {
  const AgentIcon({
    super.key,
    required this.name,
    required this.dark,
    required this.slot,
    required this.fallback,
  });

  final String name;
  final bool dark;
  final double slot;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final client = AppStateScope.read(context).client;
    const size = kAgentLogoSize;
    final px = (size * MediaQuery.devicePixelRatioOf(context)).ceil();
    return SizedBox.square(
      dimension: slot,
      child: Image.network(
        client.agentIconUrl(name, dark: dark, px: px).toString(),
        headers: client.authHeaders,
        width: size,
        height: size,
        frameBuilder: (_, child, frame, sync) =>
            frame == null && !sync ? fallback : Center(child: child),
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
