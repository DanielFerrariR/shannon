import 'package:material_ui/material_ui.dart';

import '../app_state.dart';

/// An agent's logo as cmux shows it, served by the bridge from the cmux app
/// on the Mac; [fallback] while it loads or if the bridge has none.
class AgentIcon extends StatelessWidget {
  const AgentIcon({
    super.key,
    required this.name,
    required this.dark,
    required this.size,
    required this.fallback,
  });

  final String name;
  final bool dark;
  final double size;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final client = AppStateScope.read(context).client;
    final px = (size * MediaQuery.devicePixelRatioOf(context)).ceil();
    return SizedBox.square(
      dimension: size,
      child: Image.network(
        client.agentIconUrl(name, dark: dark, px: px).toString(),
        headers: client.authHeaders,
        width: size,
        height: size,
        frameBuilder: (_, child, frame, sync) =>
            frame == null && !sync ? fallback : child,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
