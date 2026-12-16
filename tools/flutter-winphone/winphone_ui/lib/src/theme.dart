import 'package:flutter/widgets.dart';

import 'colors.dart';
import 'typography.dart';

/// Colors, text styles and metrics of a Windows Phone theme.
///
/// A theme is a dark or light background plus one accent color; fonts and sizes
/// do not change with it (docs/design-language.md section 3.1, S3 and S4,
/// [verified: primary source]). The colors are the WP8 `Phone*Color` resources
/// from the SDK 8.0 theme files (docs/design-language.md section 3.1, S31,
/// [verified: primary source]).
@immutable
class WinPhoneThemeData {
  /// Creates a theme from explicit values. Most apps use
  /// [WinPhoneThemeData.dark] or [WinPhoneThemeData.light].
  const WinPhoneThemeData.raw({
    required this.brightness,
    required this.accent,
    required this.background,
    required this.foreground,
    required this.contrastBackground,
    required this.contrastForeground,
    required this.chrome,
    required this.subtle,
    required this.disabled,
    required this.semitransparent,
    required this.textBox,
    required this.textBoxForeground,
    required this.textBoxEditBackground,
    required this.textBoxReadOnly,
    required this.pressedForeground,
    required this.pivotUnselectedOpacity,
    required this.textTheme,
    this.fontFamily,
    this.fontFamilyFallback,
  });

  /// Creates the dark or light base theme with the given accent.
  ///
  /// [fontFamily] and [fontFamilyFallback] go into every text style. Both are
  /// null by default, which means the platform's default font.
  factory WinPhoneThemeData({
    Brightness brightness = Brightness.dark,
    Color? accent,
    String? fontFamily,
    List<String>? fontFamilyFallback,
  }) {
    final bool dark = brightness == Brightness.dark;
    final Color accentColor = accent ?? WinPhoneAccent.cyan.color;
    final Color foreground = dark ? const Color(0xFFFFFFFF) : const Color(0xDE000000);
    final Color subtle = dark ? const Color(0x99FFFFFF) : const Color(0x99000000);
    final Color contrastForeground = dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
    return WinPhoneThemeData.raw(
      brightness: brightness,
      accent: accentColor,
      background: dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      foreground: foreground,
      contrastBackground: dark ? const Color(0xFFFFFFFF) : const Color(0xDE000000),
      contrastForeground: contrastForeground,
      chrome: dark ? const Color(0xFF1F1F1F) : const Color(0xFFDDDDDD),
      subtle: subtle,
      disabled: dark ? const Color(0x66FFFFFF) : const Color(0x4D000000),
      semitransparent: dark ? const Color(0xAA000000) : const Color(0xAAFFFFFF),
      textBox: dark ? const Color(0xBFFFFFFF) : const Color(0x26000000),
      textBoxForeground: dark ? const Color(0xFF000000) : const Color(0xDE000000),
      textBoxEditBackground: dark ? const Color(0xFFFFFFFF) : const Color(0x00000000),
      textBoxReadOnly: dark ? const Color(0x77000000) : const Color(0x2E000000),
      pressedForeground: const Color(0xFFFFFFFF),
      pivotUnselectedOpacity: dark ? 0.4 : 0.23144,
      textTheme: WinPhoneTextTheme.from(
        foreground: foreground,
        subtle: subtle,
        accent: accentColor,
        contrastForeground: contrastForeground,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
      ),
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
    );
  }

  /// The dark base theme: black background, white text. The phone's default.
  factory WinPhoneThemeData.dark({Color? accent, String? fontFamily, List<String>? fontFamilyFallback}) =>
      WinPhoneThemeData(accent: accent, fontFamily: fontFamily, fontFamilyFallback: fontFamilyFallback);

  /// The light base theme: white background, 87 percent black text.
  factory WinPhoneThemeData.light({Color? accent, String? fontFamily, List<String>? fontFamilyFallback}) =>
      WinPhoneThemeData(
        brightness: Brightness.light,
        accent: accent,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
      );

  /// The page margin and the spacing unit: 12 px (PhoneMargin, S2).
  static const double margin = 12;

  /// Border and stroke thickness of buttons, check boxes and text boxes:
  /// 3 px (PhoneBorderThickness, S2).
  static const double borderThickness = 3;

  /// Height of the app bar in portrait: 72 px (S7).
  static const double appBarHeight = 72;

  /// Space to leave under scrolling content so it clears the app bar: 95 px
  /// (docs/design-language.md section 4, S12, [community claim]). No SDK
  /// file or template has it, so the value stays [inference].
  static const double bottomPadding = 95;

  /// Dark or light.
  final Brightness brightness;

  /// The accent color, the one loud color of the theme.
  final Color accent;

  /// Page background: black or white.
  final Color background;

  /// Main text and stroke color.
  final Color foreground;

  /// Background for content drawn against the page in reverse.
  final Color contrastBackground;

  /// Text drawn on [contrastBackground].
  final Color contrastForeground;

  /// Color of the status bar, app bar and dialogs.
  final Color chrome;

  /// Secondary text: #99FFFFFF on dark, as in S31, and #99000000 on light.
  /// S31's light value, #66000000, gives gray text at about 2.8:1 on white;
  /// #99000000 gives about 5.7:1, above the 4.5:1 WCAG asks of body text.
  /// The light value is the package's contrast decision, not a source value.
  final Color subtle;

  /// Disabled text and strokes.
  final Color disabled;

  /// A translucent page-colored veil.
  final Color semitransparent;

  /// Idle text box fill and border.
  final Color textBox;

  /// Text inside a text box.
  final Color textBoxForeground;

  /// Text box fill while it has focus.
  final Color textBoxEditBackground;

  /// Read-only text box fill.
  final Color textBoxReadOnly;

  /// Text and marks on an accent-filled pressed control.
  final Color pressedForeground;

  /// Opacity of the pivot headers that are not selected.
  final double pivotUnselectedOpacity;

  /// The text styles, already in this theme's colors and font family.
  final WinPhoneTextTheme textTheme;

  /// The font family every text style asks for, or null for the platform
  /// default.
  final String? fontFamily;

  /// Fallback families every text style asks for.
  final List<String>? fontFamilyFallback;

  /// Whether this is the dark theme.
  bool get isDark => brightness == Brightness.dark;

  /// Returns the same base theme with a different accent, brightness or font.
  WinPhoneThemeData copyWith({
    Brightness? brightness,
    Color? accent,
    String? fontFamily,
    List<String>? fontFamilyFallback,
  }) {
    return WinPhoneThemeData(
      brightness: brightness ?? this.brightness,
      accent: accent ?? this.accent,
      fontFamily: fontFamily ?? this.fontFamily,
      fontFamilyFallback: fontFamilyFallback ?? this.fontFamilyFallback,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is WinPhoneThemeData &&
        other.brightness == brightness &&
        other.accent == accent &&
        other.background == background &&
        other.foreground == foreground &&
        other.contrastBackground == contrastBackground &&
        other.contrastForeground == contrastForeground &&
        other.chrome == chrome &&
        other.subtle == subtle &&
        other.disabled == disabled &&
        other.semitransparent == semitransparent &&
        other.textBox == textBox &&
        other.textBoxForeground == textBoxForeground &&
        other.textBoxEditBackground == textBoxEditBackground &&
        other.textBoxReadOnly == textBoxReadOnly &&
        other.pressedForeground == pressedForeground &&
        other.pivotUnselectedOpacity == pivotUnselectedOpacity &&
        other.textTheme == textTheme &&
        other.fontFamily == fontFamily &&
        _listEquals(other.fontFamilyFallback, fontFamilyFallback);
  }

  @override
  int get hashCode => Object.hash(
    brightness,
    accent,
    background,
    foreground,
    chrome,
    subtle,
    disabled,
    textTheme,
    fontFamily,
    Object.hashAll(fontFamilyFallback ?? const <String>[]),
  );

  static bool _listEquals(List<String>? a, List<String>? b) {
    if (identical(a, b)) {
      return true;
    }
    if (a == null || b == null || a.length != b.length) {
      return false;
    }
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}

/// Puts a [WinPhoneThemeData] in the tree for the widgets below it.
class WinPhoneTheme extends InheritedWidget {
  /// Provides [data] to [child] and its descendants.
  const WinPhoneTheme({super.key, required this.data, required super.child});

  /// The theme for this subtree.
  final WinPhoneThemeData data;

  /// The nearest theme above [context], or the dark theme with the cyan
  /// accent if there is none.
  static WinPhoneThemeData of(BuildContext context) {
    return maybeOf(context) ?? _fallback;
  }

  /// The nearest theme above [context], or null.
  static WinPhoneThemeData? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<WinPhoneTheme>()?.data;
  }

  static final WinPhoneThemeData _fallback = WinPhoneThemeData.dark();

  @override
  bool updateShouldNotify(WinPhoneTheme oldWidget) => data != oldWidget.data;
}
