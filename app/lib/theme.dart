import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/models.dart';
import 'widgets/floating_snack.dart';

const kMonoFont = 'JetBrainsMono';

/// Symbols JetBrains Mono lacks (Claude Code's ⏵ ⏺ ⎿ ✻ …). On the Mac,
/// macOS fills these in from its system fonts; the phone bundles Noto's
/// symbol fonts (trimmed to the symbol blocks) to do the same.
/// Claude's orange, used for the Claude mark on agent tabs as cmux does.
const kClaudeOrange = Color(0xFFD97757);

/// Icon buttons that sit together (toolbars, the tab bar): a 40 dp circle
/// that is the whole tap target, rather than Material's 40 dp circle padded
/// out to 48 dp. Put 4 dp between neighbours, so their ripples are 4 dp
/// apart. The same convention as Liquify's compact icon buttons; not
/// VisualDensity.compact, which squashes the ripple into an oval.
final kCompactIconButton = IconButton.styleFrom(
  shape: const CircleBorder(),
  padding: EdgeInsets.zero,
  minimumSize: const Size.square(40),
  fixedSize: const Size.square(40),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

/// Shannon's own color for "Claude is asking you something": the logo's
/// amber, the same on every theme (not cmux's Pane Flash color).
const kAskColor = Color(0xFFF0965A);

const kMonoFallback = ['NotoSansSymbols2', 'NotoSansSymbols'];

/// Which terminal theme the app shows.
enum ThemeChoice {
  /// Whatever the Mac shows now, live.
  mac,

  /// cmux's light or dark theme, following the phone's appearance.
  system,

  /// cmux's light theme.
  light,

  /// cmux's dark theme.
  dark,
}

/// Holds the live cmux theme and turns it into the app's ThemeData.
///
/// Every terminal replay and every bridge `theme` event feeds [update]; when the
/// colors differ from what we show, the whole app re-themes. The last theme is
/// cached so the app opens in your colors before it connects.
class ThemeController extends ChangeNotifier with WidgetsBindingObserver {
  TerminalTheme _theme = TerminalTheme.fallback;
  String _signature = '';
  Map<String, dynamic>? _rawJson;

  ThemeChoice _choice = ThemeChoice.mac;
  MacThemes? _macThemes;

  ThemeChoice get choice => _choice;

  /// cmux's light and dark themes; null until a bridge that sends them.
  MacThemes? get macThemes => _macThemes;

  /// The theme shown instead of the Mac's live one, or null to show that.
  TerminalTheme? get chosen {
    final m = _macThemes;
    if (m == null) return null;
    final dark = switch (_choice) {
      ThemeChoice.mac => null,
      ThemeChoice.light => false,
      ThemeChoice.dark => true,
      ThemeChoice.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark,
    };
    if (dark == null) return null;
    final t = dark ? m.dark : m.light;
    return t.signature == _signature ? null : t;
  }

  /// The terminal theme the app is drawn in.
  TerminalTheme get terminal => chosen ?? _theme;

  static const _prefsKey = 'cached_theme_v1';
  static const _appearanceKey = 'cached_appearance_v1';
  static const _choiceKey = 'theme_choice';
  static const _macThemesKey = 'cached_mac_themes_v1';

  SidebarAppearance _appearance = const SidebarAppearance();

  /// Applies cmux's sidebar colors (from /state).
  void setAppearance(SidebarAppearance a) {
    if (a.signature == _appearance.signature) return;
    _appearance = a;
    notifyListeners();
    SharedPreferences.getInstance().then(
      (p) => p.setString(_appearanceKey, jsonEncode(a.toJson())),
    );
  }

  bool _noMacThemes = false;

  /// The bridge sends themes, but cmux has no light and dark themes set.
  bool get noMacThemes => _noMacThemes;

  /// Keeps cmux's light and dark themes (from /state). A bridge that doesn't
  /// send them ([sent] false) leaves the last ones known.
  void setMacThemes(MacThemes? m, {bool sent = true}) {
    if (m == null) {
      if (!sent || (_noMacThemes && _macThemes == null)) return;
      _noMacThemes = true;
      _macThemes = null;
      notifyListeners();
      SharedPreferences.getInstance().then((p) => p.remove(_macThemesKey));
      return;
    }
    final json = jsonEncode(m.toJson());
    final changed =
        _macThemes == null || json != jsonEncode(_macThemes!.toJson());
    if (!changed && !_noMacThemes) return;
    _noMacThemes = false;
    _macThemes = m;
    notifyListeners();
    SharedPreferences.getInstance().then(
      (p) => p.setString(_macThemesKey, json),
    );
  }

  Future<void> setChoice(ThemeChoice c) async {
    if (c == _choice) return;
    _choice = c;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_choiceKey, c.name);
  }

  @override
  void didChangePlatformBrightness() {
    if (_choice == ThemeChoice.system) notifyListeners();
  }

  Future<void> loadCached() async {
    WidgetsBinding.instance.addObserver(this);
    final prefs = await SharedPreferences.getInstance();
    _choice =
        ThemeChoice.values.asNameMap()[prefs.getString(_choiceKey)] ??
        ThemeChoice.mac;
    final rawMac = prefs.getString(_macThemesKey);
    if (rawMac != null) {
      try {
        _macThemes = MacThemes.fromJson(jsonDecode(rawMac));
      } catch (_) {}
    }
    final rawAppearance = prefs.getString(_appearanceKey);
    if (rawAppearance != null) {
      try {
        _appearance = SidebarAppearance.fromJson(jsonDecode(rawAppearance));
      } catch (_) {}
    }
    final raw = prefs.getString(_prefsKey);
    if (raw == null) return;
    try {
      final t = TerminalTheme.fromJson(jsonDecode(raw));
      if (t != null) {
        _theme = t;
        _signature = t.signature;
      }
    } catch (_) {}
  }

  void updateFromJson(Object? json) {
    final t = TerminalTheme.fromJson(json);
    if (t == null) return;
    if (json is Map) _rawJson = json.cast<String, dynamic>();
    update(t);
  }

  void update(TerminalTheme t) {
    if (t.signature == _signature) return;
    _theme = t;
    _signature = t.signature;
    notifyListeners();
    _persist();
  }

  Future<void> _persist() async {
    final json = _rawJson ?? _theme.toJson();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(json));
  }

  // Derived UI colors -----------------------------------------------------------

  // cmux applies the terminal theme only inside terminals. The app chrome
  // (bars, sidebar text, buttons) stays neutral on the theme's background, and
  // the theme color only marks the selected workspace.

  Color get bg => terminal.background;
  bool get isDark => bg.computeLuminance() < 0.4;
  Color get _ink => isDark ? Colors.white : Colors.black;

  /// Neutral chrome text and controls.
  Color get fg => isDark ? const Color(0xFFEDEDED) : const Color(0xFF1C1C1E);
  Color get accent => fg;
  Color get muted => isDark ? const Color(0xFF98989F) : const Color(0xFF6E6E73);

  /// Text that mirrors terminal content (the chat view).
  Color get termFg => terminal.foreground;

  /// cmux's app accent: what the colors below
  /// fall back to. Unset, it is cmux blue.
  Color get cmuxAccent =>
      _appearance.accent ??
      (isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF));

  /// macOS's system blue: cmux's tab bar draws unread dots in it, whatever
  /// the accents.
  Color get systemBlue =>
      isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);

  /// The macOS accent: cmux's tab bar marks the selected tab with it.
  /// Unset (or an older bridge), it is macOS blue.
  Color get macAccent => _appearance.system ?? systemBlue;

  /// The workspace folder icon, as macOS draws folders: sky blue with
  /// Multicolor. Null from an older bridge: the icon keeps the text color.
  Color? get folder => _appearance.folder;

  /// The selected workspace fill: cmux's Selection Highlight, exactly.
  Color get highlight => _appearance.selection ?? cmuxAccent;
  Color get onHighlight => _onColor(highlight);

  /// Unread badges and dots: cmux's Notification Badge color.
  Color get attention => _appearance.badge ?? cmuxAccent;
  Color get onAttention => _onColor(attention);

  /// Ring around a pane that needs you, and its flash: cmux's Pane Flash
  /// color.
  Color get flash => _appearance.flash ?? cmuxAccent;
  Color get success =>
      isDark ? const Color(0xFF30D158) : const Color(0xFF34C759);
  Color get danger =>
      isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
  Color get warning =>
      isDark ? const Color(0xFFFF9F0A) : const Color(0xFFFF9500);

  /// Slightly lifted surface (sidebar cards, bars).
  Color get surface => Color.lerp(bg, _ink, isDark ? 0.06 : 0.04)!;
  Color get surfaceHigh => Color.lerp(bg, _ink, isDark ? 0.11 : 0.08)!;
  Color get divider => Color.lerp(bg, _ink, isDark ? 0.14 : 0.12)!;

  /// The tab strip's hairlines: as faint as cmux's tab bar draws them
  /// (#1B1B1B on #0D0D0D), so the tabs read as one bar, not a grid.
  Color get tabDivider => Color.lerp(bg, _ink, isDark ? 0.06 : 0.08)!;

  /// The message box: like Liquify's glass input, a step lighter than the
  /// [surface] panel it sits on, never darker (that reads as a hole). Light
  /// themes use [bg], already lighter than the panel.
  Color get inputFill => isDark ? Color.lerp(bg, _ink, 0.09)! : bg;
  Color get inputBorder => Color.lerp(bg, _ink, isDark ? 0.24 : 0.14)!;

  /// Buttons inside the message box: a step stronger than [inputFill].
  Color get inputChip => Color.lerp(inputFill, _ink, isDark ? 0.10 : 0.08)!;

  /// Claude Code's own color for inline code and links. It's fixed by Claude
  /// Code, not taken from the terminal palette.
  Color get claudeCode =>
      isDark ? const Color(0xFFB1B9F9) : const Color(0xFF5769F7);

  /// ANSI colors from the palette, with fallbacks.
  Color get red => terminal.paletteAt(1, const Color(0xFFE5534B));
  Color get green => terminal.paletteAt(2, const Color(0xFF57AB5A));
  Color get yellow => terminal.paletteAt(3, const Color(0xFFC69026));
  Color get blue => terminal.paletteAt(4, const Color(0xFF539BF5));

  ThemeData get themeData {
    final scheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: accent,
      onPrimary: _onColor(accent),
      secondary: accent,
      onSecondary: _onColor(accent),
      error: red,
      onError: _onColor(red),
      surface: bg,
      onSurface: fg,
      surfaceContainerLowest: bg,
      surfaceContainerLow: surface,
      surfaceContainer: surface,
      surfaceContainerHigh: surfaceHigh,
      surfaceContainerHighest: surfaceHigh,
      outline: divider,
      outlineVariant: divider,
    );
    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: bg,
    );
    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      drawerTheme: DrawerThemeData(backgroundColor: bg),
      dividerColor: divider,
      textTheme: base.textTheme.apply(bodyColor: fg, displayColor: fg),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accent),
        ),
        hintStyle: TextStyle(color: muted),
      ),
      // A floating card in the opposite shade, so it stands out from the
      // bars around it (see widgets/floating_snack.dart).
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        insetPadding: kSnackMargin,
        backgroundColor: fg,
        contentTextStyle: TextStyle(
          color: bg,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        actionTextColor: bg,
        closeIconColor: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        modalBackgroundColor: surface,
      ),
      dialogTheme: DialogThemeData(backgroundColor: surface),
      popupMenuTheme: PopupMenuThemeData(color: surfaceHigh),
    );
  }

  static Color _onColor(Color c) =>
      c.computeLuminance() > 0.45 ? Colors.black : Colors.white;
}

/// Gives widgets access to the ThemeController.
class CmuxTheme extends InheritedNotifier<ThemeController> {
  const CmuxTheme({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CmuxTheme>()!.notifier!;
}
