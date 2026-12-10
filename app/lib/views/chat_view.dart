import 'dart:math';

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/line_selection.dart';

/// A Claude Code conversation rendered natively for the phone's width, from
/// the session transcript, so the Mac terminal keeps its own size.
///
/// At the bottom it follows new messages. Scrolled up, it holds still while
/// you read: new messages go below, out of view, and a button jumps to them.
class ChatView extends StatefulWidget {
  const ChatView({super.key, required this.messages, this.fontSize = 13});

  final List<TranscriptMessage> messages;
  final double fontSize;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final _scroll = ScrollController();
  final _centerKey = UniqueKey();

  /// Messages before this index sit in the list anchored at the bottom; the
  /// ones after it arrived while you were reading, and go below them. Null
  /// while following the bottom.
  int? _pivot;
  double? _height;

  /// How many messages have fallen off the front since this view opened, so
  /// each message keeps its key (and an opened tool line stays open) as the
  /// list slides.
  int _dropped = 0;

  bool get _following => _pivot == null;

  /// The built messages, by key, to find which one is at the top of the
  /// screen; and the prompt the bar at the top shows (an index), if any.
  final _built = <int, BuildContext>{};
  final _viewKey = GlobalKey();
  int? _prompt;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant ChatView old) {
    super.didUpdateWidget(old);
    if (identical(old.messages, widget.messages)) return;
    final k = droppedFromFront(old.messages, widget.messages);
    if (k == null) {
      // Another conversation: new keys; the pivot is clamped in build.
      _dropped += old.messages.length;
    } else if (k > 0) {
      // A long conversation: the bridge sends its tail, so new messages push
      // old ones out of the front. Keep the pivot on the same message, or
      // what you're reading would slide by one message per update.
      _dropped += k;
      if (_pivot != null) _pivot = max(0, _pivot! - k);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The message at the top of the screen, and whether its top is cut off.
  (int, bool)? _topMessage() {
    final view = _viewKey.currentContext?.findRenderObject() as RenderBox?;
    if (view == null || !view.hasSize) return null;
    (int, bool)? top;
    double? topY;
    for (final e in _built.entries) {
      final box = e.value.findRenderObject() as RenderBox?;
      if (box == null || !box.attached || !box.hasSize) continue;
      final y = box.localToGlobal(Offset.zero, ancestor: view).dy;
      if (y + box.size.height <= 0 || y >= view.size.height) continue;
      if (topY == null || y < topY) {
        topY = y;
        top = (e.key - _dropped, y < 0);
      }
    }
    return top;
  }

  /// Like Claude Code's sticky prompt: scrolled up, the bar at the top shows
  /// the prompt of the reply you're reading, while it's off screen.
  void _updatePrompt() {
    if (!mounted) return;
    final top = _following ? null : _topMessage();
    final i = top == null
        ? null
        : promptAbove(widget.messages, top.$1, topCut: top.$2);
    if (i != _prompt) setState(() => _prompt = i);
  }

  /// Measures once the frame has laid out: a scroll moves the messages only
  /// at the next layout.
  bool _promptScheduled = false;
  void _schedulePrompt() {
    if (_promptScheduled) return;
    _promptScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _promptScheduled = false;
      _updatePrompt();
    });
  }

  /// Scrolls the prompt in the bar to the top of the screen. Far above, it
  /// isn't built yet: go up a screen at a time until it is.
  Future<void> _jumpToPrompt() async {
    final i = _prompt;
    if (i == null) return;
    for (var n = 0; n < 40 && mounted && _scroll.hasClients; n++) {
      final p = _scroll.position;
      final view = _viewKey.currentContext?.findRenderObject() as RenderBox?;
      final box = _built[_dropped + i]?.findRenderObject() as RenderBox?;
      if (view != null && box != null && box.attached && box.hasSize) {
        final y = box.localToGlobal(Offset.zero, ancestor: view).dy;
        // Reversed: more offset moves the content down.
        await _scroll.animateTo(
          min(p.maxScrollExtent, p.pixels - y),
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
        return;
      }
      if (p.pixels >= p.maxScrollExtent) return;
      _scroll.jumpTo(min(p.maxScrollExtent, p.pixels + p.viewportDimension));
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  void _onScroll() {
    _schedulePrompt();
    final p = _scroll.position;
    final atBottom = p.pixels <= p.minScrollExtent + 24;
    if (_following && !atBottom) {
      setState(() => _pivot = widget.messages.length);
    } else if (!_following && atBottom && !p.isScrollingNotifier.value) {
      // Back at the bottom: everything joins the anchored list again. Shift
      // the offset by what was below, so nothing moves on screen.
      p.correctPixels(p.pixels - p.minScrollExtent);
      setState(() => _pivot = null);
    }
  }

  Widget _promptBar(ThemeController t, TranscriptMessage m) {
    final mono = TextStyle(
      fontFamily: kMonoFont,
      fontFamilyFallback: kMonoFallback,
      fontSize: widget.fontSize,
      height: 1.4,
    );
    return Material(
      color: t.surfaceHigh,
      child: InkWell(
        onTap: _jumpToPrompt,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 7),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.divider)),
          ),
          child: Text.rich(
            TextSpan(
              children: [
                ...promptSpans(
                  m.text.replaceAll(RegExp(r'\s+'), ' ').trim(),
                  mono,
                  t,
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  void _jumpToBottom() {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    // Already there (the button can outlive a scroll that ended at the
    // bottom): just follow again.
    if (p.pixels <= p.minScrollExtent + 24) {
      _scroll.jumpTo(p.minScrollExtent);
      _onScroll();
      return;
    }
    _scroll
        .animateTo(
          p.minScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        )
        .then((_) {
          if (mounted && _scroll.hasClients) _onScroll();
        });
  }

  @override
  Widget build(BuildContext context) {
    final t = CmuxTheme.of(context);
    final sheet = chatMarkdownSheet(context, t, widget.fontSize);
    final messages = widget.messages;
    // The transcript can also shrink (compaction, a new session).
    if (_pivot != null && _pivot! > messages.length) _pivot = messages.length;
    final pivot = _pivot ?? messages.length;
    final newer = messages.length - pivot;

    Widget item(int index) => _Tracked(
      key: ValueKey(_dropped + index),
      id: _dropped + index,
      registry: _built,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: LineSelection(
          child: _message(context, t, sheet, messages[index]),
        ),
      ),
    );
    // New messages and a changing layout move what's at the top too.
    _schedulePrompt();
    final prompt = _prompt != null && _prompt! < messages.length
        ? messages[_prompt!]
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        // The live area under the chat grows and shrinks; anchored at the
        // bottom, that would move what you're reading. Make up for it.
        final h = constraints.maxHeight;
        final old = _height;
        _height = h;
        // In this same layout, before the list lays out: a frame later, it
        // would show one frame shifted, a flick.
        if (old != null && old != h && !_following && _scroll.hasClients) {
          final p = _scroll.position;
          p.correctPixels(p.pixels + (old - h));
          _schedulePrompt();
        }
        return Stack(
          children: [
            // Re-anchoring waits for a fling to end, so check again then.
            NotificationListener<ScrollEndNotification>(
              onNotification: (_) {
                Future.delayed(Duration.zero, () {
                  if (mounted && _scroll.hasClients) _onScroll();
                });
                return false;
              },
              child: CustomScrollView(
                key: _viewKey,
                controller: _scroll,
                reverse: true, // newest at the bottom, like the terminal
                center: _centerKey,
                slivers: [
                  // Below the anchor: messages that came in while reading.
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, i) => item(pivot + i),
                        childCount: newer,
                      ),
                    ),
                  ),
                  SliverPadding(
                    key: _centerKey,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, i) => item(pivot - 1 - i),
                        childCount: pivot,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (prompt != null && !_following)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SelectionContainer.disabled(
                  child: _promptBar(t, prompt),
                ),
              ),
            if (!_following)
              Positioned(
                right: 12,
                bottom: 12,
                child: SelectionContainer.disabled(
                  child: Material(
                    color: t.surfaceHigh,
                    shape: StadiumBorder(side: BorderSide(color: t.divider)),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: _jumpToBottom,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.arrow_downward, size: 16, color: t.fg),
                            if (newer > 0) ...[
                              const SizedBox(width: 6),
                              Text(
                                newer == 1 ? '1 new' : '$newer new',
                                style: TextStyle(color: t.fg, fontSize: 12),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _message(
    BuildContext context,
    ThemeController t,
    MarkdownStyleSheet sheet,
    TranscriptMessage m,
  ) {
    final mono = TextStyle(
      fontFamily: kMonoFont,
      fontFamilyFallback: kMonoFallback,
      fontSize: widget.fontSize,
      height: 1.4,
    );
    switch (m.role) {
      case 'user':
        final images = {
          for (final x in _uploadedImage.allMatches(m.text)) x.group(0)!,
        };
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: t.surfaceHigh,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(TextSpan(children: [...promptSpans(m.text, mono, t)])),
              if (images.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final path in images) _UploadThumb(path: path),
                  ],
                ),
              ],
            ],
          ),
        );
      case 'assistant':
        return MarkdownBody(
          data: stackTables(m.text),
          styleSheet: sheet,
          onTapLink: (text, href, title) {
            if (href != null &&
                (href.startsWith('http://') || href.startsWith('https://'))) {
              launchUrl(Uri.parse(href), mode: LaunchMode.externalApplication);
            }
          },
        );
      case 'tool':
        return _ToolLine(message: m, style: mono, theme: t);
      default:
        return Row(
          children: [
            Expanded(child: Divider(color: t.divider)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                m.text,
                style: mono.copyWith(
                  color: t.muted,
                  fontSize: widget.fontSize - 2,
                ),
              ),
            ),
            Expanded(child: Divider(color: t.divider)),
          ],
        );
    }
  }
}

/// A user message as the Mac shows it: `❯ text`, or for a shell command
/// sent with `!` (the bridge sends `! command`), the `!` in red instead.
List<TextSpan> promptSpans(String text, TextStyle mono, ThemeController t) {
  final shell = text.startsWith('! ');
  return [
    TextSpan(
      text: shell ? '! ' : '❯ ',
      style: mono.copyWith(color: shell ? t.red : t.muted),
    ),
    TextSpan(
      text: shell ? text.substring(2) : text,
      style: mono.copyWith(color: t.termFg),
    ),
  ];
}

/// The prompt behind what's at the top of the screen: the last user message
/// at or before [top] (the message there), unless it's that message and
/// fully on screen. Null when there's none.
int? promptAbove(
  List<TranscriptMessage> messages,
  int top, {
  required bool topCut,
}) {
  for (var i = min(top, messages.length - 1); i >= 0; i--) {
    if (messages[i].role != 'user') continue;
    return i == top && !topCut ? null : i;
  }
  return null;
}

/// Keeps [registry] pointing at the messages that are built, by [id].
class _Tracked extends StatefulWidget {
  const _Tracked({
    super.key,
    required this.id,
    required this.registry,
    required this.child,
  });

  final int id;
  final Map<int, BuildContext> registry;
  final Widget child;

  @override
  State<_Tracked> createState() => _TrackedState();
}

class _TrackedState extends State<_Tracked> {
  @override
  void initState() {
    super.initState();
    widget.registry[widget.id] = context;
  }

  @override
  void dispose() {
    if (widget.registry[widget.id] == context) {
      widget.registry.remove(widget.id);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// "● Bash  npm test": one line, tap to see the whole summary.
class _ToolLine extends StatefulWidget {
  const _ToolLine({
    required this.message,
    required this.style,
    required this.theme,
  });

  final TranscriptMessage message;
  final TextStyle style;
  final ThemeController theme;

  @override
  State<_ToolLine> createState() => _ToolLineState();
}

class _ToolLineState extends State<_ToolLine> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final m = widget.message;
    final small = widget.style.copyWith(
      fontSize: (widget.style.fontSize ?? 13) - 1,
    );
    return InkWell(
      onTap: () => setState(() => _open = !_open),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '● ',
              style: small.copyWith(color: m.error ? t.red : t.green),
            ),
            TextSpan(
              text: m.name,
              style: small.copyWith(
                color: t.termFg,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (m.summary.isNotEmpty)
              TextSpan(
                text: '  ${m.summary}',
                style: small.copyWith(color: t.muted),
              ),
          ],
        ),
        maxLines: _open ? null : 1,
        overflow: _open ? TextOverflow.visible : TextOverflow.ellipsis,
      ),
    );
  }
}

MarkdownStyleSheet chatMarkdownSheet(
  BuildContext context,
  ThemeController t,
  double fontSize,
) {
  final body = TextStyle(
    fontFamily: kMonoFont,
    fontFamilyFallback: kMonoFallback,
    fontSize: fontSize,
    height: 1.4,
    color: t.termFg,
  );
  final bold = body.copyWith(fontWeight: FontWeight.bold);
  return MarkdownStyleSheet(
    p: body,
    listBullet: body.copyWith(color: t.muted),
    // Task-list boxes; unset, the package colors them the old theme's
    // primaryColor, which is the background in a dark theme.
    checkbox: body.copyWith(color: t.muted),
    strong: const TextStyle(fontWeight: FontWeight.bold),
    em: const TextStyle(fontStyle: FontStyle.italic),
    h1: bold.copyWith(fontSize: fontSize + 3),
    h2: bold.copyWith(fontSize: fontSize + 2),
    h3: bold.copyWith(fontSize: fontSize + 1),
    h4: bold,
    h5: bold,
    h6: bold,
    a: body.copyWith(color: t.claudeCode, decoration: TextDecoration.underline),
    code: body.copyWith(
      color: t.claudeCode,
      backgroundColor: Colors.transparent,
    ),
    codeblockPadding: const EdgeInsets.all(8),
    codeblockDecoration: BoxDecoration(
      color: t.surface,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: t.divider),
    ),
    blockquote: body.copyWith(color: t.muted),
    blockquoteDecoration: BoxDecoration(
      border: Border(left: BorderSide(color: t.divider, width: 3)),
    ),
    blockquotePadding: const EdgeInsets.only(left: 10),
    tableBody: body,
    tableHead: bold,
    tableBorder: TableBorder.all(color: t.divider),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: t.termFg.withValues(alpha: 0.5))),
    ),
    pPadding: EdgeInsets.zero,
    blockSpacing: fontSize * 0.8,
  );
}

/// Rewrites markdown tables as stacked "**Header:** value" blocks separated by
/// rules, which is how Claude Code lays tables out on a narrow terminal.
String stackTables(String md) {
  final lines = md.split('\n');
  final out = <String>[];
  var inFence = false;
  bool isRow(String l) => l.trimLeft().startsWith('|');
  bool isSep(String l) =>
      RegExp(r'^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?\s*$').hasMatch(l);
  List<String> cells(String l) {
    var s = l.trim();
    if (s.startsWith('|')) s = s.substring(1);
    if (s.endsWith('|')) s = s.substring(0, s.length - 1);
    return s.split('|').map((c) => c.trim()).toList();
  }

  for (var i = 0; i < lines.length; i++) {
    final l = lines[i];
    if (l.trimLeft().startsWith('```')) inFence = !inFence;
    if (!inFence && isRow(l) && i + 1 < lines.length && isSep(lines[i + 1])) {
      final head = cells(l);
      i += 2;
      final rows = <List<String>>[];
      while (i < lines.length && isRow(lines[i])) {
        rows.add(cells(lines[i]));
        i++;
      }
      i--;
      for (var r = 0; r < rows.length; r++) {
        if (r > 0) out.add('\n---\n');
        for (var c = 0; c < head.length; c++) {
          final v = c < rows[r].length ? rows[r][c] : '';
          final h = head[c].isEmpty ? '' : '**${head[c]}:** ';
          out.add('$h$v  ');
        }
      }
      out.add('');
      continue;
    }
    out.add(l);
  }
  return out.join('\n');
}

/// A photo sent from the phone: the bridge keeps them in this folder.
final _uploadedImage = RegExp(
  r'/\S*/\.local/share/shannon/uploads/\S+?\.(?:png|jpe?g|gif|webp)',
  caseSensitive: false,
);

class _UploadThumb extends StatelessWidget {
  const _UploadThumb({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    final client = AppStateScope.of(context).client;
    final t = CmuxTheme.of(context);
    Widget image(BoxFit fit) => Image.network(
      client.uploadUrl(path).toString(),
      headers: client.authHeaders,
      fit: fit,
      errorBuilder: (_, _, _) => Container(
        color: t.surface,
        alignment: Alignment.center,
        child: Icon(Icons.broken_image_outlined, color: t.muted, size: 20),
      ),
    );
    return GestureDetector(
      onTap: () => showDialog<void>(
        context: context,
        builder: (c) => Dialog(
          insetPadding: const EdgeInsets.all(12),
          backgroundColor: Colors.black,
          child: GestureDetector(
            onTap: () => Navigator.pop(c),
            child: InteractiveViewer(child: image(BoxFit.contain)),
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(width: 96, height: 96, child: image(BoxFit.cover)),
      ),
    );
  }
}
