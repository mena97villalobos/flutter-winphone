import 'package:flutter/widgets.dart';

/// Lays [child] out in the Windows Phone design space, where the short side
/// of a phone screen is [designWidth] pixels wide, and scales it to fit.
///
/// Every size in this package is in WP8 pixels on the 480-wide base
/// (docs/design-language.md section 2.4 [verified: primary source via blog,
/// S12]), which are Silverlight's view pixels: every phone is 480 of them
/// wide (S45, [verified: primary source]). Sizes taken from WP8.1 WinRT
/// sources are multiplied by [winRtToWp8].
///
/// Windows 10 Mobile gives a Lumia 920 a pixel ratio of 2.25, a 341-wide
/// screen, so without this scale the sizes come out 1.41 times too large.
///
/// Below this widget, [MediaQuery] describes the design space: its size,
/// padding and insets are divided by the factor and its pixel ratio is
/// multiplied by it (1.6 on the 920). A null [designWidth] turns it off.
class WinPhoneScale extends StatelessWidget {
  /// Creates a scale.
  const WinPhoneScale({super.key, this.designWidth = 480, required this.child});

  /// The factor from WinRT view pixels (WP8.1) to this package's WP8 pixels:
  /// 1.25, the inverse of Microsoft's "multiply by 0.8" for porting
  /// Silverlight markup to a Windows Phone Store app (S45, [verified: primary
  /// source] for the 0.8; using its inverse is [inference]).
  static const double winRtToWp8 = 1.25;

  /// Width of the screen's short side in the design space, or null for none.
  final double? designWidth;

  /// The scaled content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final double? width = designWidth;
    if (width == null || media.size.isEmpty) return child;
    final double factor = media.size.shortestSide / width;
    if ((factor - 1).abs() < 0.001) return child;
    final Size size = media.size / factor;
    return MediaQuery(
      data: media.copyWith(
        size: size,
        devicePixelRatio: media.devicePixelRatio * factor,
        padding: media.padding / factor,
        viewPadding: media.viewPadding / factor,
        viewInsets: media.viewInsets / factor,
        systemGestureInsets: media.systemGestureInsets / factor,
      ),
      // The box is screen-sized and the transform inside it is design-sized, so a touch
      // anywhere on the screen passes both hit tests.
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: size.width,
        maxWidth: size.width,
        minHeight: size.height,
        maxHeight: size.height,
        child: Transform.scale(scale: factor, alignment: Alignment.topLeft, child: child),
      ),
    );
  }
}
