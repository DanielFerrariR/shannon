/// A browser tab's toolbar: back, forward, reload, the page's title and URL
/// (tap to go elsewhere), open on the phone, and the ⋮ screenshot menu.
library;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../theme.dart';

class BrowserToolbar extends StatelessWidget {
  const BrowserToolbar({
    super.key,
    required this.title,
    required this.url,
    required this.onNav,
    required this.onScreenshotPage,
    required this.onScreenshotSection,
  });

  final String? title;
  final String? url;

  /// back, forward, reload, or navigate with a URL.
  final void Function(String action, {String? url}) onNav;
  final VoidCallback onScreenshotPage;
  final VoidCallback onScreenshotSection;

  @override
  Widget build(BuildContext context) {
    final t = CmuxTheme.of(context);
    final title = this.title;
    return Container(
      color: t.surface,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, size: 20),
            style: kCompactIconButton,
            onPressed: () => onNav('back'),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.arrow_forward, size: 20),
            style: kCompactIconButton,
            onPressed: () => onNav('forward'),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.refresh, size: 20),
            style: kCompactIconButton,
            onPressed: () => onNav('reload'),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () => _navigateDialog(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (title != null && title.isNotEmpty)
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: t.fg),
                    ),
                  Text(
                    url ?? '…',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: t.muted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.open_in_new, size: 20),
            style: kCompactIconButton,
            tooltip: 'Open on phone',
            onPressed: () => _openOnPhone(context),
          ),
          const SizedBox(width: 4),
          PopupMenuButton<bool>(
            icon: const Icon(Icons.more_vert, size: 20),
            style: kCompactIconButton,
            tooltip: 'More',
            onSelected: (section) =>
                section ? onScreenshotSection() : onScreenshotPage(),
            itemBuilder: (c) => const [
              PopupMenuItem(value: false, child: Text('Screenshot page')),
              PopupMenuItem(value: true, child: Text('Screenshot section')),
            ],
          ),
        ],
      ),
    );
  }

  void _openOnPhone(BuildContext context) {
    final u = url;
    if (u == null) return;
    final uri = Uri.tryParse(u);
    if (uri == null) return;
    final host = uri.host;
    if (host == 'localhost' || host == '127.0.0.1' || host == '0.0.0.0') {
      showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Local URL'),
          content: Text(
            '$u only exists on the Mac. Open it through the Mac\'s Tailscale address instead? '
            'This only works if the dev server listens on all interfaces.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(c);
                final mac = AppStateScope.read(context).connection.host;
                launchUrl(
                  uri.replace(host: mac),
                  mode: LaunchMode.externalApplication,
                );
              },
              child: const Text('Open via Mac'),
            ),
          ],
        ),
      );
      return;
    }
    launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _navigateDialog(BuildContext context) async {
    final ctl = TextEditingController(text: url ?? '');
    final v = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Go to URL'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: TextInputType.url,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, ctl.text.trim()),
            child: const Text('Go'),
          ),
        ],
      ),
    );
    if (v == null || v.isEmpty) return;
    onNav('navigate', url: v.contains('://') ? v : 'https://$v');
  }
}
