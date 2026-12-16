import 'package:flutter/widgets.dart';

/// Font sizes of the Windows Phone 8 type ramp, in logical pixels.
///
/// These are the `PhoneFontSize*` resources at the 480 x 800 base
/// (docs/design-language.md section 2.2, source S2, [verified: primary
/// source]). They come from points (px = pt x 4/3), hence the fractions.
/// Every Windows Phone Silverlight screen is 480 view pixels wide (S45,
/// [verified: primary source]), the width [WinPhoneScale] lays out at, so
/// the values map one to one.
abstract final class WinPhoneFontSize {
  /// Captions and subtle text (14 pt).
  static const double small = 18.667;

  /// Body text (15 pt).
  static const double normal = 20;

  /// Title3 (17 pt).
  static const double medium = 22.667;

  /// Text box content and similar (19 pt).
  static const double mediumLarge = 25.333;

  /// Title2 and group headers (24 pt).
  static const double large = 32;

  /// ExtraLarge (32 pt).
  static const double extraLarge = 42.667;

  /// Title1, the page title (54 pt). Also the WP8 pivot header size.
  static const double extraExtraLarge = 72;

  /// The Huge style (140 pt), used with the light weight. The panorama's
  /// title is 170, not this (S37).
  static const double huge = 186.667;
}

/// Font weights standing in for the four Segoe WP faces.
///
/// The faces' OS/2 weight classes are Light 300, Semilight 350, Regular 400,
/// Semibold 600 and Bold 700 (S40, C:\Windows\Fonts\SegoeWP*.ttf, [verified:
/// primary source]). Light and Semilight use those classes. On the 920
/// (2026-12-11), weights 300 and 325 draw the light face, 350 and 375 the
/// semilight one and 400 the regular one; asking for 'Segoe WP Semilight'
/// by family name draws the regular face [verified: frames from the phone].
abstract final class WinPhoneFontWeight {
  /// Segoe WP Light, used by the Huge style.
  static const FontWeight light = FontWeight(300);

  /// Segoe WP Semilight, used by titles and pivot headers.
  static const FontWeight semilight = FontWeight(350);

  /// Segoe WP (regular).
  static const FontWeight normal = FontWeight.w400;

  /// Segoe WP Semibold, used by buttons and the accent style.
  static const FontWeight semibold = FontWeight.w600;
}

/// The text styles of the Windows Phone 8 theme.
///
/// Each style follows the `PhoneText*Style` resources (docs/design-language.md
/// section 2.3, source S2, [verified: primary source]): family weight, size
/// and color. Every style has a line height of [lineHeight], Segoe WP's own:
/// its ascender 2210 plus descender 514 over 2048 units per em (S40, hhea
/// table, [verified: primary source]); that the phone lays lines out at the
/// font's height is [inference]. The styles carry no margin; the theme's
/// 12 px horizontal margin is [WinPhoneThemeData.margin].
///
/// [fontFamily] is null by default so the platform's default font is used.
/// Pass a family such as 'Segoe WP' to ask for the phone's system font.
@immutable
class WinPhoneTextTheme {
  /// Creates a text theme from explicit styles.
  const WinPhoneTextTheme({
    required this.normal,
    required this.subtle,
    required this.small,
    required this.title3,
    required this.large,
    required this.extraLarge,
    required this.title1,
    required this.groupHeader,
    required this.accent,
    required this.contrast,
    required this.huge,
    required this.pivotTitle,
    required this.pivotHeader,
  });

  /// Builds the WP8 ramp in the given colors and font family.
  factory WinPhoneTextTheme.from({
    required Color foreground,
    required Color subtle,
    required Color accent,
    required Color contrastForeground,
    String? fontFamily,
    List<String>? fontFamilyFallback,
  }) {
    TextStyle style(double size, FontWeight weight, Color color) {
      return TextStyle(
        inherit: false,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: lineHeight,
        decoration: TextDecoration.none,
      );
    }

    return WinPhoneTextTheme(
      normal: style(WinPhoneFontSize.normal, WinPhoneFontWeight.normal, foreground),
      subtle: style(WinPhoneFontSize.normal, WinPhoneFontWeight.normal, subtle),
      small: style(WinPhoneFontSize.small, WinPhoneFontWeight.normal, subtle),
      title3: style(WinPhoneFontSize.medium, WinPhoneFontWeight.semilight, foreground),
      large: style(WinPhoneFontSize.large, WinPhoneFontWeight.semilight, foreground),
      extraLarge: style(WinPhoneFontSize.extraLarge, WinPhoneFontWeight.semilight, foreground),
      title1: style(WinPhoneFontSize.extraExtraLarge, WinPhoneFontWeight.semilight, foreground),
      groupHeader: style(WinPhoneFontSize.large, WinPhoneFontWeight.semilight, subtle),
      accent: style(WinPhoneFontSize.normal, WinPhoneFontWeight.semibold, accent),
      contrast: style(WinPhoneFontSize.normal, WinPhoneFontWeight.semibold, contrastForeground),
      huge: style(WinPhoneFontSize.huge, WinPhoneFontWeight.light, foreground),
      // PivotTitleStyle and PivotHeaderFontSize of the WP8 theme files (S31).
      pivotTitle: style(WinPhoneFontSize.medium, WinPhoneFontWeight.semibold, foreground),
      pivotHeader: style(WinPhoneFontSize.extraExtraLarge, WinPhoneFontWeight.semilight, foreground),
    );
  }

  /// Line height of every style as a multiple of its size: (2210 + 514) /
  /// 2048, about 1.33 (S40, hhea table, [verified: primary source]).
  static const double lineHeight = (2210 + 514) / 2048;

  /// Body text: Normal size (20), foreground.
  final TextStyle normal;

  /// Body text in the subtle color.
  final TextStyle subtle;

  /// Small (18.667), subtle color. Captions.
  final TextStyle small;

  /// Title3: Semilight, Medium (22.667).
  final TextStyle title3;

  /// Title2 or Large: Semilight, Large (32).
  final TextStyle large;

  /// ExtraLarge: Semilight, 42.667.
  final TextStyle extraLarge;

  /// Title1, the page title: Semilight, 72.
  final TextStyle title1;

  /// Group header: Semilight, Large (32), subtle color.
  final TextStyle groupHeader;

  /// Accent: Semibold, Normal (20), accent color.
  final TextStyle accent;

  /// Contrast: Semibold, Normal (20), contrast foreground.
  final TextStyle contrast;

  /// Huge: Light, 186.667.
  final TextStyle huge;

  /// The application title above a pivot or page: Semibold, 22.667.
  final TextStyle pivotTitle;

  /// A pivot header: Semilight, 72.
  final TextStyle pivotHeader;

  @override
  bool operator ==(Object other) {
    return other is WinPhoneTextTheme &&
        other.normal == normal &&
        other.subtle == subtle &&
        other.small == small &&
        other.title3 == title3 &&
        other.large == large &&
        other.extraLarge == extraLarge &&
        other.title1 == title1 &&
        other.groupHeader == groupHeader &&
        other.accent == accent &&
        other.contrast == contrast &&
        other.huge == huge &&
        other.pivotTitle == pivotTitle &&
        other.pivotHeader == pivotHeader;
  }

  @override
  int get hashCode => Object.hash(
    normal,
    subtle,
    small,
    title3,
    large,
    extraLarge,
    title1,
    groupHeader,
    accent,
    contrast,
    huge,
    pivotTitle,
    pivotHeader,
  );
}
