/// A browser tab's toolbar, like a phone browser's: back, the address field
/// (the site while reading, the whole URL to edit, reload at its end), and ⋮
/// with forward, open on the phone, copy link and the screenshots.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../theme.dart';

/// What the address field shows while reading: the site, without `www.`
/// (and with its port, for a local server).
String addressLabel(String? url) {
  final uri = url == null ? null : Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) return url ?? '';
  final host = uri.host.startsWith('www.') ? uri.host.substring(4) : uri.host;
  return uri.hasPort ? '$host:${uri.port}' : host;
}

/// The URL to open for what was typed: `https://` unless a scheme is
/// given, `http://` for a server on the Mac itself.
String addressToUrl(String typed) {
  final v = typed.trim();
  if (v.contains('://')) return v;
  final local = RegExp(r'^(localhost|127\.0\.0\.1|0\.0\.0\.0)(:|/|$)');
  return '${local.hasMatch(v) ? 'http' : 'https'}://$v';
}

enum _More { forward, openOnPhone, copyLink, screenshotPage, screenshotSection }

class BrowserToolbar extends StatefulWidget {
  const BrowserToolbar({
    super.key,
    required this.url,
    required this.onNav,
    required this.onScreenshotPage,
    required this.onScreenshotSection,
  });

  final String? url;

  /// back, forward, reload, or navigate with a URL.
  final void Function(String action, {String? url}) onNav;
  final VoidCallback onScreenshotPage;
  final VoidCallback onScreenshotSection;

  @override
  State<BrowserToolbar> createState() => _BrowserToolbarState();
}

class _BrowserToolbarState extends State<BrowserToolbar> {
  final _ctl = TextEditingController();
  final _focus = FocusNode();
  bool _editing = false;

  /// A blank tab (cmux opens new ones at about:blank) starts with its
  /// address bar open, once, as a browser's new tab does.
  bool _editedBlank = false;

  bool get _blank => widget.url == 'about:blank';

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && _editing) setState(() => _editing = false);
    });
    _editIfBlank();
  }

  @override
  void didUpdateWidget(BrowserToolbar old) {
    super.didUpdateWidget(old);
    _editIfBlank();
  }

  void _editIfBlank() {
    if (!_blank || _editedBlank) return;
    _editedBlank = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_editing) _edit();
    });
  }

  @override
  void dispose() {
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _edit() {
    final url = _blank ? '' : widget.url ?? '';
    _ctl.value = TextEditingValue(
      text: url,
      selection: TextSelection(baseOffset: 0, extentOffset: url.length),
    );
    setState(() => _editing = true);
    _focus.requestFocus();
  }

  void _go(String typed) {
    _focus.unfocus();
    if (typed.trim().isEmpty) return;
    widget.onNav('navigate', url: addressToUrl(typed));
  }

  void _more(_More m) {
    switch (m) {
      case _More.forward:
        widget.onNav('forward');
      case _More.openOnPhone:
        _openOnPhone();
      case _More.copyLink:
        final url = widget.url;
        if (url == null) return;
        Clipboard.setData(ClipboardData(text: url));
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Link copied')));
      case _More.screenshotPage:
        widget.onScreenshotPage();
      case _More.screenshotSection:
        widget.onScreenshotSection();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = CmuxTheme.of(context);
    return Container(
      color: t.surface,
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, size: 20),
            style: kCompactIconButton,
            tooltip: 'Back',
            onPressed: () => widget.onNav('back'),
          ),
          const SizedBox(width: 4),
          Expanded(child: _address(t)),
          const SizedBox(width: 4),
          PopupMenuButton<_More>(
            icon: const Icon(Icons.more_vert, size: 20),
            style: kCompactIconButton,
            tooltip: 'More',
            onSelected: _more,
            itemBuilder: (c) => const [
              PopupMenuItem(value: _More.forward, child: Text('Forward')),
              PopupMenuItem(
                value: _More.openOnPhone,
                child: Text('Open on phone'),
              ),
              PopupMenuItem(value: _More.copyLink, child: Text('Copy link')),
              PopupMenuDivider(),
              PopupMenuItem(
                value: _More.screenshotPage,
                child: Text('Screenshot page'),
              ),
              PopupMenuItem(
                value: _More.screenshotSection,
                child: Text('Screenshot section'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The field: the site and reload while reading, the URL while editing.
  Widget _address(ThemeController t) {
    final secure = widget.url?.startsWith('https://') ?? false;
    return Container(
      height: 40,
      decoration: ShapeDecoration(
        color: t.inputFill,
        shape: StadiumBorder(side: BorderSide(color: t.inputBorder)),
      ),
      padding: const EdgeInsets.only(left: 14),
      child: Row(
        children: [
          if (!_editing) ...[
            Icon(
              secure ? Icons.lock_outline : Icons.public,
              size: 16,
              color: t.muted,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: _editing
                ? TextField(
                    controller: _ctl,
                    focusNode: _focus,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.go,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: TextStyle(fontSize: 14, color: t.fg),
                    decoration: const InputDecoration(
                      isCollapsed: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      hintText: 'Type a URL',
                    ),
                    onSubmitted: _go,
                    onTapOutside: (_) => _focus.unfocus(),
                  )
                : GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _edit,
                    child: Text(
                      widget.url == null
                          ? '…'
                          : _blank
                          ? 'Type a URL'
                          : addressLabel(widget.url),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        color: _blank ? t.muted : t.fg,
                      ),
                    ),
                  ),
          ),
          IconButton(
            icon: Icon(_editing ? Icons.close : Icons.refresh, size: 18),
            style: kCompactIconButton,
            tooltip: _editing ? 'Clear' : 'Reload',
            onPressed: _editing ? _ctl.clear : () => widget.onNav('reload'),
          ),
        ],
      ),
    );
  }

  void _openOnPhone() {
    final u = widget.url;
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
}
