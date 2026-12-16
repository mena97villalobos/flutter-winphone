import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'motion.dart';
import 'theme.dart';

/// The three swivels of the Windows Phone Toolkit (S41,
/// Transitions/Storyboards/Swivel*.xaml, last changed 2012-10-30, [verified:
/// primary source]). The angles are PlaneProjection RotationX, which turns the
/// same way as [Matrix4.rotateX]: negative tips the top away.
enum WinPhoneSwivelMode {
  /// In from -45 degrees; out to 90 degrees, easing in with exponent 15.
  forward(inDegrees: -45, outDegrees: 90, outExponent: 15),

  /// The message box's pair: hidden for its first 200 ms in, while it turns
  /// from -45 to -30 degrees, then shown and eased flat; out to 60 degrees,
  /// easing in with exponent 6. The Toolkit's CustomMessageBox swivels with
  /// it (S41, CustomMessageBox.cs, [verified: primary source]).
  backward(inDegrees: -45, outDegrees: 60, outExponent: 6),

  /// For full-screen content: in from -30 degrees; out to 30 degrees, easing
  /// in with exponent 1.
  fullScreen(inDegrees: -30, outDegrees: 30, outExponent: 1);

  const WinPhoneSwivelMode({required this.inDegrees, required this.outDegrees, required this.outExponent});

  /// The angle the content turns in from, in degrees.
  final double inDegrees;

  /// The angle the content turns out to, in degrees.
  final double outDegrees;

  /// The exponent of the exponential ease in on the way out.
  final double outExponent;
}

/// The Windows Phone swivel: [child] turns in about its horizontal middle,
/// from tipped back to flat, and turns on out the other way.
///
/// The Windows Phone Toolkit used the swivel for partial and transient UI such
/// as dialogs, flyouts and message boxes (docs/design-language.md section 6.3,
/// S12, [community claim]). The angles, times and eases are the Toolkit's
/// storyboards for [mode] (S41, [verified: primary source]). The Toolkit sets
/// no rotation centre; the WP8.1 docs give the default as the element's middle
/// (S47, PlaneProjection.CenterOfRotationY), and that Silverlight 8.0 has the
/// same default is [inference].
///
/// The swivel draws with one transform. Like the Toolkit, it shows the child
/// fully opaque except for 10 ms steps at the ends: on the way out it vanishes
/// at 240-250 ms, and [WinPhoneSwivelMode.backward] appears at 200-210 ms.
/// Use it for a flyout's own panel, or let [WinPhoneSwivelRoute] apply it.
class WinPhoneSwivelTransition extends AnimatedWidget {
  /// Swivels [child] as [animation] runs from 0 (out) to 1 (in). The animation
  /// should take [WinPhoneMotion.swivelInDuration] forward and
  /// [WinPhoneMotion.swivelOutDuration] in reverse.
  const WinPhoneSwivelTransition({
    super.key,
    required Animation<double> animation,
    this.mode = WinPhoneSwivelMode.backward,
    required this.child,
  }) : super(listenable: animation);

  /// The animation that drives the swivel.
  Animation<double> get animation => listenable as Animation<double>;

  /// Which of the Toolkit's swivels to draw.
  final WinPhoneSwivelMode mode;

  /// The widget that swivels.
  final Widget child;

  static double _ms(Duration duration) => duration.inMicroseconds / 1000;

  @override
  Widget build(BuildContext context) {
    final Animation<double> animation = this.animation;
    final double value = animation.value;
    double degrees;
    double opacity;
    if (value <= 0) {
      degrees = mode.inDegrees;
      opacity = 0;
    } else if (animation.status == AnimationStatus.reverse) {
      final double outMs = _ms(WinPhoneMotion.swivelOutDuration);
      final double ms = (1 - value) * outMs;
      degrees = mode.outDegrees * WinPhoneExponentialCurve(mode.outExponent).transform(ms / outMs);
      final double holdMs = _ms(WinPhoneMotion.swivelOutOpacityHold);
      opacity = 1 - ((ms - holdMs) / (outMs - holdMs)).clamp(0.0, 1.0);
    } else {
      final double inMs = _ms(WinPhoneMotion.swivelInDuration);
      final double ms = value * inMs;
      if (mode == WinPhoneSwivelMode.backward) {
        // BackwardIn: linear from -45 to -30 over 200 ms while hidden, shown over the next 10 ms, then
        // eased flat by 350 ms.
        const double holdMs = 200;
        const double holdDegrees = -30;
        degrees = ms < holdMs
            ? mode.inDegrees + (holdDegrees - mode.inDegrees) * ms / holdMs
            : holdDegrees * (1 - WinPhoneMotion.swivelInCurve.transform((ms - holdMs) / (inMs - holdMs)));
        opacity = ((ms - holdMs) / 10).clamp(0.0, 1.0);
      } else {
        degrees = mode.inDegrees * (1 - WinPhoneMotion.swivelInCurve.transform(ms / inMs));
        opacity = 1;
      }
    }
    final double angle = degrees * math.pi / 180;
    return Opacity(
      opacity: opacity,
      child: Transform(
        alignment: Alignment.center,
        transform: angle == 0
            ? Matrix4.identity()
            : (Matrix4.identity()
                ..setEntry(3, 2, WinPhoneMotion.perspective)
                ..rotateX(angle)),
        child: child,
      ),
    );
  }
}

/// Builds the swivel for [child]; usable as the `transitionsBuilder` of a
/// [PageRouteBuilder] or a [RawDialogRoute].
Widget winPhoneSwivelTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  return WinPhoneSwivelTransition(animation: animation, child: child);
}

/// A popup route for dialogs, flyouts and message boxes: the content sits at
/// the top of the screen and swivels in over a dimmed page, and swivels out.
///
/// [builder] builds the dialog itself, which the route puts at the top, as
/// Windows Phone message boxes are, and swivels about its own middle with
/// [mode]: [WinPhoneSwivelMode.backward] by default, as the Toolkit's message
/// box does (S41, CustomMessageBox.cs, [verified: primary source]). Give a
/// full-screen widget and [WinPhoneSwivelMode.fullScreen] for full-screen
/// content. The page below stays still. The default
/// dim is the WP8.1 ContentDialog's, #99000000 on the dark theme and #99FFFFFF
/// on the light one (docs/design-language.md section 5.10, S33, S34, [verified:
/// primary source]); it fades in as a color, with no offscreen layer.
class WinPhoneSwivelRoute<T> extends PopupRoute<T> {
  /// Creates a swivel route around [builder].
  WinPhoneSwivelRoute({
    required this.builder,
    this.barrierDismissible = false,
    this.barrierLabel,
    Color? barrierColor,
    this.mode = WinPhoneSwivelMode.backward,
    super.settings,
  }) : _customBarrierColor = barrierColor;

  /// Builds the dialog.
  final WidgetBuilder builder;

  /// Which of the Toolkit's swivels to draw.
  final WinPhoneSwivelMode mode;

  final Color? _customBarrierColor;

  @override
  final bool barrierDismissible;

  @override
  final String? barrierLabel;

  @override
  Color? get barrierColor {
    final Color? color = _customBarrierColor;
    if (color != null) {
      return color;
    }
    final BuildContext? context = navigator?.context;
    final bool dark = context?.getInheritedWidgetOfExactType<WinPhoneTheme>()?.data.isDark ?? true;
    return dark ? const Color(0x99000000) : const Color(0x99FFFFFF);
  }

  @override
  Duration get transitionDuration => WinPhoneMotion.swivelInDuration;

  @override
  Duration get reverseTransitionDuration => WinPhoneMotion.swivelOutDuration;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) {
    return builder(context);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return Align(
      alignment: Alignment.topCenter,
      child: WinPhoneSwivelTransition(animation: animation, mode: mode, child: child),
    );
  }
}
