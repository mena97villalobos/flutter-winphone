import 'dart:ui' show Color;

/// The 20 accent colors of Windows Phone 8 and 8.1.
///
/// Values are the `PhoneAccentColor` of each file in the Windows Phone SDK 8.0
/// `Design\AccentColors` folder (docs/design-language.md section 3.2, source
/// S31, [verified: primary source]). Operators could add one more accent on a
/// device, so [WinPhoneThemeData.accent] takes any [Color], not only these.
enum WinPhoneAccent {
  /// Lime, #A4C400.
  lime(Color(0xFFA4C400)),

  /// Green, #60A917.
  green(Color(0xFF60A917)),

  /// Emerald, #008A00.
  emerald(Color(0xFF008A00)),

  /// Teal, #00ABA9.
  teal(Color(0xFF00ABA9)),

  /// Cyan, #1BA1E2. The default accent ("blue" in the phone's settings).
  cyan(Color(0xFF1BA1E2)),

  /// Cobalt, #0050EF.
  cobalt(Color(0xFF0050EF)),

  /// Indigo, #6A00FF.
  indigo(Color(0xFF6A00FF)),

  /// Violet, #AA00FF.
  violet(Color(0xFFAA00FF)),

  /// Pink, #F472D0.
  pink(Color(0xFFF472D0)),

  /// Magenta, #D80073.
  magenta(Color(0xFFD80073)),

  /// Crimson, #A20025.
  crimson(Color(0xFFA20025)),

  /// Red, #E51400.
  red(Color(0xFFE51400)),

  /// Orange, #FA6800.
  orange(Color(0xFFFA6800)),

  /// Amber, #F0A30A.
  amber(Color(0xFFF0A30A)),

  /// Yellow, #E3C800.
  yellow(Color(0xFFE3C800)),

  /// Brown, #825A2C.
  brown(Color(0xFF825A2C)),

  /// Olive, #6D8764.
  olive(Color(0xFF6D8764)),

  /// Steel, #647687.
  steel(Color(0xFF647687)),

  /// Mauve, #76608A.
  mauve(Color(0xFF76608A)),

  /// Taupe, #87794E.
  taupe(Color(0xFF87794E));

  const WinPhoneAccent(this.color);

  /// The accent's color.
  final Color color;
}
