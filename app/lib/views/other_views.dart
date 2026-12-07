import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/line_selection.dart';
import 'active_polling.dart';

// -----------------------------------------------------------------------------
// Markdown
// -----------------------------------------------------------------------------

class MarkdownTab extends StatefulWidget {
  const MarkdownTab({super.key, required this.surface, required this.active});
  final SurfaceInfo surface;
  final bool active;

  @override
  State<MarkdownTab> createState() => _MarkdownTabState();
}

class _MarkdownTabState extends State<MarkdownTab> with ActivePolling {
  String? _content;
  String? _path;
  num? _mtime;
  String? _error;

  @override
  bool get isActive => widget.active;
  @override
  Duration get interval => const Duration(seconds: 2);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => syncPolling());
  }

  @override
  void didUpdateWidget(covariant MarkdownTab old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) syncPolling();
  }

  @override
  Future<void> poll() async {
    try {
      final r = await AppStateScope.read(context).client
          .markdown(widget.surface.id);
      final mtime = r['mtime_ms'] as num?;
      if (mtime != _mtime || _content == null) {
        setState(() {
          _content = r['content'] as String? ?? '';
          _path = r['path'] as String?;
          _mtime = mtime;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = CmuxTheme.of(context);
    if (_content == null) {
      return Center(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, style: TextStyle(color: t.muted)),
              )
            : CircularProgressIndicator(color: t.accent),
      );
    }
    final base = Theme.of(context).textTheme;
    final sheet = MarkdownStyleSheet(
      p: base.bodyMedium?.copyWith(color: t.fg, height: 1.45),
      h1: base.headlineSmall?.copyWith(
        color: t.fg,
        fontWeight: FontWeight.w700,
      ),
      h2: base.titleLarge?.copyWith(color: t.fg, fontWeight: FontWeight.w700),
      h3: base.titleMedium?.copyWith(color: t.fg, fontWeight: FontWeight.w600),
      a: TextStyle(color: t.attention, decoration: TextDecoration.underline),
      code: TextStyle(
        fontFamily: kMonoFont,
        fontFamilyFallback: kMonoFallback,
        fontSize: 13,
        color: t.fg,
        backgroundColor: t.surfaceHigh,
      ),
      codeblockDecoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.divider),
      ),
      blockquoteDecoration: BoxDecoration(
        border: Border(left: BorderSide(color: t.divider, width: 3)),
      ),
      tableBorder: TableBorder.all(color: t.divider),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.divider)),
      ),
      listBullet: TextStyle(color: t.muted),
      // Task-list boxes; unset, they'd be the background color (see chat).
      checkbox: TextStyle(color: t.muted, fontSize: base.bodyMedium?.fontSize),
    );
    return Column(
      children: [
        if (_path != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            color: t.surface,
            child: Text(
              _path!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: kMonoFont,
                fontFamilyFallback: kMonoFallback,
                fontSize: 11,
                color: t.muted,
              ),
            ),
          ),
        Expanded(
          // One selection across the whole file, copied as lines; the
          // package's own `selectable` stops at each paragraph.
          child: SelectionArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              child: LineSelection(
                child: MarkdownBody(
                  data: _content!,
                  fitContent: false,
                  styleSheet: sheet,
                  onTapLink: (text, href, title) {
                    if (href != null &&
                        (href.startsWith('http://') ||
                            href.startsWith('https://'))) {
                      launchUrl(
                        Uri.parse(href),
                        mode: LaunchMode.externalApplication,
                      );
                    }
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Anything else: a screenshot of the cmux window
// -----------------------------------------------------------------------------

class SnapshotTab extends StatefulWidget {
  const SnapshotTab({super.key, required this.surface, required this.active});
  final SurfaceInfo surface;
  final bool active;

  @override
  State<SnapshotTab> createState() => _SnapshotTabState();
}

class _SnapshotTabState extends State<SnapshotTab> {
  Uint8List? _img;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.active) _load();
    });
  }

  @override
  void didUpdateWidget(covariant SnapshotTab old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final b64 = await AppStateScope.read(context).client.windowShot();
      if (mounted) {
        setState(() => _img = b64 == null ? null : base64Decode(b64));
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = CmuxTheme.of(context);
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: t.surface,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${widget.surface.kind} tab · snapshot of the cmux window',
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                style: kCompactIconButton,
                onPressed: _load,
              ),
            ],
          ),
        ),
        Expanded(
          child: _img != null
              ? InteractiveViewer(
                  maxScale: 5,
                  child: Center(
                    child: Image.memory(_img!, gaplessPlayback: true),
                  ),
                )
              : Center(
                  child: _loading
                      ? CircularProgressIndicator(color: t.accent)
                      : Text(
                          _error ?? 'No snapshot',
                          style: TextStyle(color: t.muted),
                        ),
                ),
        ),
      ],
    );
  }
}
