/// A browser tab, shown from the bridge's hidden phone-sized copy of the
/// page (bridge/phone-browser.mjs), so the Mac's own tab never changes.
///
/// Frames stream in as the page changes; the finger and the keyboard act on
/// the page directly. With a bridge from before streaming (or on the web,
/// which can't read a stream), frames are polled about once a second, taps
/// and flicks are sent on release, and a box types into the page.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../api/bridge_client.dart';
import '../app_state.dart';
import '../models/models.dart';
import '../theme.dart';
import 'active_polling.dart';
import 'browser_capture.dart';
import 'browser_input.dart';
import 'browser_toolbar.dart';

class BrowserTab extends StatefulWidget {
  const BrowserTab({super.key, required this.surface, required this.active});
  final SurfaceInfo surface;
  final bool active;

  @override
  State<BrowserTab> createState() => _BrowserTabState();
}

class _BrowserTabState extends State<BrowserTab> with ActivePolling {
  Uint8List? _frame;
  String? _url;
  String? _title;
  double? _cssWidth;
  double? _cssHeight;
  String? _error;

  /// Dragging a box for Screenshot section.
  bool _selecting = false;

  /// The area the page is shown in; the hidden browser renders at this size.
  Size? _size;

  /// Polled frames and tap-on-release input: an older bridge, or the web.
  bool _legacy = kIsWeb;

  StreamSubscription<BridgeEvent>? _stream;
  Size? _streamSize;
  Timer? _restart;

  final _input = InputQueue();
  final _keyboard = FocusNode();
  final _typeCtl = TextEditingController();

  String get _sid => widget.surface.id;
  BridgeClient get _client => AppStateScope.read(context).client;

  @override
  bool get isActive => widget.active && _legacy;
  @override
  Duration get interval => const Duration(milliseconds: 1200);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Rebuilt when the app goes to the background or comes back.
    AppStateScope.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void didUpdateWidget(covariant BrowserTab old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _sync();
  }

  @override
  void dispose() {
    _restart?.cancel();
    _stream?.cancel();
    _keyboard.dispose();
    _typeCtl.dispose();
    super.dispose();
  }

  /// Streams (or polls) while the tab is shown and the app is in front.
  void _sync() {
    if (!mounted) return;
    syncPolling();
    final want =
        widget.active &&
        !_legacy &&
        _size != null &&
        AppStateScope.read(context).isForeground;
    if (!want) {
      _restart?.cancel();
      _stream?.cancel();
      _stream = null;
      _streamSize = null;
      return;
    }
    if (_stream != null && _streamSize == _size) return;
    // The size settles over a few frames (the keyboard opening, say):
    // restart the stream once it has.
    _restart?.cancel();
    _restart = Timer(
      Duration(milliseconds: _stream == null ? 0 : 300),
      _openStream,
    );
  }

  void _openStream() {
    final size = _size;
    if (!mounted || size == null) return;
    _stream?.cancel();
    _streamSize = size;
    _stream = _client
        .browserStream(
          _sid,
          width: size.width,
          height: size.height,
          dpr: MediaQuery.devicePixelRatioOf(context),
        )
        .listen(_onEvent, onError: _onStreamError, onDone: _onStreamDone);
  }

  void _onEvent(BridgeEvent e) {
    if (!mounted) return;
    switch (e.event) {
      case 'frame':
        final b64 = e.data['jpeg_base64'] as String?;
        if (b64 == null) return;
        setState(() {
          _frame = base64Decode(b64);
          _cssWidth = (e.data['css_width'] as num?)?.toDouble();
          _cssHeight = (e.data['css_height'] as num?)?.toDouble();
          _error = null;
        });
      case 'info':
        setState(() {
          _url = e.data['url'] as String?;
          _title = e.data['title'] as String?;
        });
        // The page's field lost focus (a search sent, say): the keyboard goes.
        if (e.data['editable'] != true && _keyboard.hasFocus) {
          _keyboard.unfocus();
        }
      case 'error':
        setState(() => _error = e.data['message'] as String?);
    }
  }

  void _onStreamError(Object e) {
    if (!mounted) return;
    // A bridge from before streaming doesn't know the route.
    if (e is BridgeException && e.status == 404 && e.message == 'not found') {
      setState(() => _legacy = true);
      _stream = null;
      _sync();
      return;
    }
    setState(() => _error = '$e');
  }

  /// The stream ended or failed: try again shortly, if still wanted.
  void _onStreamDone() {
    if (!mounted || _legacy) return;
    _stream = null;
    _restart?.cancel();
    _restart = Timer(const Duration(seconds: 2), _sync);
  }

  @override
  Future<void> poll() async {
    try {
      final size = _size;
      if (size == null) return; // laid out on the next frame
      final r = await _client.browserShot(
        _sid,
        width: size.width,
        height: size.height,
        dpr: MediaQuery.devicePixelRatioOf(context),
      );
      final b64 = r['jpeg_base64'] as String?;
      if (!mounted) return;
      setState(() {
        if (b64 != null) _frame = base64Decode(b64);
        _url = r['url'] as String?;
        _title = r['title'] as String?;
        _cssWidth = (r['css_width'] as num?)?.toDouble();
        _cssHeight = (r['css_height'] as num?)?.toDouble();
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// Runs a toolbar or legacy action; a polled tab looks again right after.
  Future<void> _act(Future<dynamic> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
    if (!_legacy) return;
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (mounted) unawaited(poll());
  }

  // ---------------------------------------------------------------------------
  // Input

  void _touch(String type, Offset at) {
    _input.add(move: type == 'move', () async {
      final editable = await _client.browserTouch(_sid, type, at.dx, at.dy);
      if (type != 'end' || !mounted) return;
      // A tap on a text field opens the keyboard, elsewhere closes it.
      if (editable) {
        _keyboard.requestFocus();
      } else if (_keyboard.hasFocus) {
        _keyboard.unfocus();
      }
    });
  }

  void _press(String key, [int times = 1]) {
    for (var i = 0; i < times; i++) {
      _input.add(() => _client.browserPress(_sid, key));
    }
  }

  void _sendType() {
    final text = _typeCtl.text;
    if (text.isEmpty) return;
    _act(() => _client.browserType(_sid, text));
    _typeCtl.clear();
  }

  void _pickedSection(Offset a, Offset b, BoxConstraints c) {
    final cssW = _cssWidth ?? c.maxWidth;
    final scale = cssW / c.maxWidth;
    final clip = sectionClip(
      a,
      b,
      scale: scale,
      page: Size(cssW, _cssHeight ?? c.maxHeight * scale),
    );
    if (clip == null) return; // too small: keep selecting
    setState(() => _selecting = false);
    copyBrowserShot(context, _sid, clip: clip);
  }

  // ---------------------------------------------------------------------------
  // Layout

  @override
  Widget build(BuildContext context) {
    final t = CmuxTheme.of(context);
    return Column(
      children: [
        BrowserToolbar(
          title: _title,
          url: _url,
          onNav: (action, {url}) =>
              _act(() => _client.browserNav(_sid, action, url: url)),
          onScreenshotPage: () => copyBrowserShot(context, _sid),
          onScreenshotSection: () => setState(() => _selecting = true),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              final size = Size(c.maxWidth, c.maxHeight);
              if (size != _size) {
                _size = size;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_legacy && widget.active) poll();
                  _sync();
                });
              }
              if (_frame == null) {
                return Center(
                  child: _error != null
                      ? Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            _error!,
                            style: TextStyle(color: t.muted),
                          ),
                        )
                      : CircularProgressIndicator(color: t.accent),
                );
              }
              return Stack(
                children: [
                  Positioned.fill(child: _page(t, c)),
                  if (_selecting)
                    Positioned.fill(
                      child: SectionPicker(
                        onCancel: () => setState(() => _selecting = false),
                        onPicked: (a, b) => _pickedSection(a, b, c),
                      ),
                    ),
                  if (!_legacy)
                    Positioned(
                      left: 0,
                      bottom: 0,
                      child: PageKeyboard(
                        focusNode: _keyboard,
                        onType: (text) =>
                            _input.add(() => _client.browserType(_sid, text)),
                        onBackspaces: (n) => _press('Backspace', n),
                        onEnter: () => _press('Enter'),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        if (_legacy) _typeBar(t),
      ],
    );
  }

  /// The frame, fit to the width, with the finger going to the page.
  Widget _page(ThemeController t, BoxConstraints c) {
    final scale = (_cssWidth ?? c.maxWidth) / c.maxWidth;
    final image = Container(
      color: t.bg,
      alignment: Alignment.topCenter,
      child: Image.memory(
        _frame!,
        gaplessPlayback: true,
        fit: BoxFit.fitWidth,
        width: c.maxWidth,
      ),
    );
    if (!_legacy) {
      return PageTouches(scale: scale, onTouch: _touch, child: image);
    }
    return GestureDetector(
      onTapUp: (d) {
        if (_cssWidth == null || _cssWidth == 0) return;
        final at = d.localPosition * scale;
        _act(() => _client.browserTap(_sid, at.dx, at.dy));
      },
      onVerticalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        final dy = (-v / 3).clamp(-1500.0, 1500.0) * scale;
        _act(() => _client.browserScroll(_sid, 0, dy));
      },
      child: image,
    );
  }

  /// With an older bridge: type here, then send it to the page's field.
  Widget _typeBar(ThemeController t) => Container(
    color: t.surface,
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
    child: SafeArea(
      top: false,
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _typeCtl,
              decoration: const InputDecoration(
                hintText: 'Type into the focused field',
              ),
              onSubmitted: (_) => _sendType(),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.keyboard_return),
            style: kCompactIconButton,
            tooltip: 'Enter',
            onPressed: () => _act(() => _client.browserPress(_sid, 'Enter')),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: Icon(Icons.send, color: t.accent),
            style: kCompactIconButton,
            onPressed: _sendType,
          ),
        ],
      ),
    ),
  );
}
