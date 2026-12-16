import 'dart:math' as math;

import 'package:flutter/animation.dart';

/// The logarithmic ease Windows Phone uses for things that enter: fast at
/// first, with a soft landing.
///
/// The formula, log(t + 1) / log(2), is the LogarithmicEase of the Windows
/// Phone Toolkit's TiltEffect (S41, TiltEffect.cs:759-766, [verified: primary
/// source]; also in S14).
class WinPhoneLogarithmicCurve extends Curve {
  /// Creates the logarithmic curve.
  const WinPhoneLogarithmicCurve();

  @override
  double transformInternal(double t) => math.log(t + 1) / math.ln2;
}

/// Silverlight's ExponentialEase: (e^(a t) - 1) / (e^a - 1) for the
/// exponent a, and its mirror image for the ease out.
///
/// The Windows Phone Toolkit sets it on the turnstile and the toggle switch
/// (S41). Microsoft's page for the class shows the formula only as a
/// picture, so the form written here is [inference].
class WinPhoneExponentialCurve extends Curve {
  /// Creates the ease in, or with [easeOut] the ease out, for [exponent].
  const WinPhoneExponentialCurve(this.exponent, {this.easeOut = false}) : assert(exponent > 0);

  /// The exponent; larger is steeper.
  final double exponent;

  /// Whether this is the ease out, which is fast first and lands softly.
  final bool easeOut;

  double _easeIn(double t) => (math.exp(exponent * t) - 1) / (math.exp(exponent) - 1);

  @override
  double transformInternal(double t) => easeOut ? 1 - _easeIn(1 - t) : _easeIn(t);
}

/// Durations and curves shared by the widgets in this package.
///
/// Entering objects use a logarithmic ease and leaving objects an
/// exponential one (docs/design-language.md section 6.2, S9, [verified:
/// primary source]). The tilt, turnstile, feathering and toggle switch
/// numbers are the Windows Phone Toolkit's (S41), and so are the swivel and
/// slide numbers, from its Transitions/Storyboards files (last changed
/// 2012-10-30). The entrance numbers come from WinUI's phone code (S42); each
/// constant names its file and line. The app bar numbers are [inference].
abstract final class WinPhoneMotion {
  /// Ease for things that enter.
  static const Curve enter = WinPhoneLogarithmicCurve();

  /// Ease for things that leave (S9 calls it exponential; this stand-in is
  /// [inference]).
  static const Curve exit = Curves.easeInExpo;

  /// Ease for large moves where the logarithmic one feels abrupt (S9's
  /// S-curve; no source gives its shape, so this one is [inference]).
  static const Curve sCurve = Curves.easeInOutCubic;

  /// Tilt: largest rotation, 0.3 rad (S41, TiltEffect.cs:39, [verified:
  /// primary source]).
  static const double tiltMaxAngle = 0.3;

  /// Tilt: largest push into the screen, 25 px (S41, TiltEffect.cs:44,
  /// [verified: primary source]).
  static const double tiltMaxDepression = 25;

  /// Tilt: how long the element stays tilted after release, 200 ms (S41,
  /// TiltEffect.cs:50, [verified: primary source]).
  static const Duration tiltReturnDelay = Duration(milliseconds: 200);

  /// Tilt: how long the return to flat takes, 100 ms (S41, TiltEffect.cs:55,
  /// [verified: primary source]).
  static const Duration tiltReturnDuration = Duration(milliseconds: 100);

  /// Tilt: the return is linear unless the app opts in to the logarithmic
  /// ease (S41, TiltEffect.cs:96 and 560-565, [verified: primary source]).
  /// The Toolkit puts that ease on a Silverlight easing function, whose mode
  /// defaults to EaseOut and so flips it; the opt-in curve here is the
  /// flipped one [inference].
  static const Curve tiltLogarithmicReturn = FlippedCurve(WinPhoneLogarithmicCurve());

  /// Turnstile: the leaving page turns out over 250 ms, going forward and
  /// back (S41, TurnstileForwardOut.xaml and TurnstileBackwardOut.xaml,
  /// [verified: primary source]).
  static const Duration turnstileOutDuration = Duration(milliseconds: 250);

  /// Turnstile: the entering page turns in over 350 ms, going forward and
  /// back (S41, TurnstileForwardIn.xaml and TurnstileBackwardIn.xaml,
  /// [verified: primary source]).
  static const Duration turnstileInDuration = Duration(milliseconds: 350);

  /// Turnstile: the whole transition, 600 ms. The Toolkit's frame starts the
  /// in storyboard when the out one ends (S41, TransitionFrame.cs:196 and
  /// 265-292, [verified: primary source]).
  static const Duration turnstileDuration = Duration(milliseconds: 600);

  /// Turnstile: the leaving page stays opaque for 240 ms and is gone at
  /// 250 ms (S41, Turnstile*Out.xaml opacity keyframes, [verified: primary
  /// source]).
  static const Duration turnstileOutOpacityHold = Duration(milliseconds: 240);

  /// Turnstile: the entering page goes from clear to opaque over its first
  /// 10 ms (S41, Turnstile*In.xaml opacity keyframes, [verified: primary
  /// source]).
  static const Duration turnstileInFade = Duration(milliseconds: 10);

  /// Turnstile: the leaving page eases in with exponent 6 (S41,
  /// Turnstile*Out.xaml, [verified: primary source]).
  static const Curve turnstileOutCurve = WinPhoneExponentialCurve(6);

  /// Turnstile: the entering page eases out with exponent 6 (S41,
  /// Turnstile*In.xaml, [verified: primary source]).
  static const Curve turnstileInCurve = WinPhoneExponentialCurve(6, easeOut: true);

  /// Turnstile: the upper page's angle, 80 degrees, in radians. Going
  /// forward it turns in from -80; going back it turns out to -80 (S41,
  /// TurnstileForwardIn.xaml and TurnstileBackwardOut.xaml, [verified:
  /// primary source]).
  static const double turnstileInAngle = 80 * math.pi / 180;

  /// Turnstile: the lower page's angle, 50 degrees, in radians. Going
  /// forward it turns out to 50; going back it turns in from 50 (S41,
  /// TurnstileForwardOut.xaml and TurnstileBackwardIn.xaml, [verified:
  /// primary source]).
  static const double turnstileOutAngle = 50 * math.pi / 180;

  /// Strength of the perspective in the turnstile and swivel, as the (3, 2)
  /// entry of the matrix [inference].
  static const double perspective = 0.001;

  /// Turnstile feathering: how much later each feathered item of the upper
  /// page starts than the one before it, 40 ms, forward in and back out
  /// (S41, TurnstileFeatherEffect.cs:48 and 102, [verified: primary
  /// source]).
  static const Duration turnstileFeatherInDelay = Duration(milliseconds: 40);

  /// Turnstile feathering: the same for the lower page, 50 ms, forward out
  /// and back in (S41, TurnstileFeatherEffect.cs:66 and 84, [verified:
  /// primary source]).
  static const Duration turnstileFeatherOutDelay = Duration(milliseconds: 50);

  /// Turnstile feathering: the largest share of a phase the stagger may take.
  /// The Toolkit gives every item its full 350 or 250 ms and lets the
  /// transition grow with the item count; a Flutter route has a fixed
  /// duration, so here later items turn faster and land with the page, and
  /// past this share the delays shrink to fit [inference].
  static const double turnstileFeatherSpread = 0.5;

  /// Turnstile feathering: the axis a feathered item turns about, as a share
  /// of its own width from its left edge: -0.2, a fifth of its width to its
  /// left (S41, TurnstileFeatherEffect.cs:30, [verified: primary source]).
  static const double turnstileFeatherCenterOfRotationX = -0.2;

  /// Swivel: every swivel turns in over 350 ms (S41, Swivel*In.xaml,
  /// [verified: primary source]).
  static const Duration swivelInDuration = Duration(milliseconds: 350);

  /// Swivel: every swivel turns out over 250 ms (S41, Swivel*Out.xaml,
  /// [verified: primary source]).
  static const Duration swivelOutDuration = Duration(milliseconds: 250);

  /// Swivel: the content turning out stays opaque for 240 ms and is gone at
  /// 250 ms (S41, Swivel*Out.xaml opacity keyframes, [verified: primary
  /// source]).
  static const Duration swivelOutOpacityHold = Duration(milliseconds: 240);

  /// Swivel: the content turning in eases out with exponent 6 (S41,
  /// Swivel*In.xaml, [verified: primary source]).
  static const Curve swivelInCurve = WinPhoneExponentialCurve(6, easeOut: true);

  /// Slide: up and down slide in over 350 ms (S41, SlideUpFadeIn.xaml and
  /// SlideDownFadeIn.xaml, [verified: primary source]).
  static const Duration slideInDuration = Duration(milliseconds: 350);

  /// Slide: up and down slide out over 250 ms (S41, SlideUpFadeOut.xaml and
  /// SlideDownFadeOut.xaml, [verified: primary source]).
  static const Duration slideOutDuration = Duration(milliseconds: 250);

  /// Slide: left and right slide in over 500 ms (S41, SlideLeftFadeIn.xaml
  /// and SlideRightFadeIn.xaml, [verified: primary source]).
  static const Duration slideSideInDuration = Duration(milliseconds: 500);

  /// Slide: left and right slide out over 300 ms (S41, SlideLeftFadeOut.xaml
  /// and SlideRightFadeOut.xaml, [verified: primary source]).
  static const Duration slideSideOutDuration = Duration(milliseconds: 300);

  /// Slide: every slide moves 200 px (S41, Slide*.xaml, [verified: primary
  /// source]).
  static const double slideDistance = 200;

  /// Slide: the move and the fade, in and out, ease out with exponent 6 (S41,
  /// Slide*.xaml, [verified: primary source]).
  static const Curve slideCurve = WinPhoneExponentialCurve(6, easeOut: true);

  /// Entrance: the old page fades out over the first 150 ms; going back, the
  /// top page drops away over the same time (S42, ThemeTransitions.cpp:3185,
  /// [verified: primary source]).
  static const Duration entranceOutDuration = Duration(milliseconds: 150);

  /// Entrance: the new page slides up over the next 300 ms; going back, the
  /// page below fades in over the same time (S42, ThemeTransitions.cpp:3186,
  /// [verified: primary source]).
  static const Duration entranceInDuration = Duration(milliseconds: 300);

  /// Entrance: the whole transition, 450 ms (S42,
  /// ThemeTransitions.cpp:3185-3186, [verified: primary source]).
  static const Duration entranceDuration = Duration(milliseconds: 450);

  /// Entrance: how far below its place the new page starts: 140 WinRT view
  /// pixels (S42, ThemeTransitions.cpp:3180, [verified: primary source])
  /// times 1.25 for this package's 480-wide space (S45), so 175.
  static const double entranceOffset = 140 * 1.25;

  /// Entrance: the ease of the fade out, and of the drop on the way back:
  /// spline 0.7,0 1,0.5 (S42, ThemeTransitions.cpp:3183-3184, [verified:
  /// primary source]).
  static const Curve entranceOutCurve = Cubic(0.7, 0, 1, 0.5);

  /// Entrance: the ease of the slide up, and of the fade in on the way back:
  /// spline 0.1,0.9 0.2,1 (S42, ThemeTransitions.cpp:3181-3182, [verified:
  /// primary source]).
  static const Curve entranceInCurve = Cubic(0.1, 0.9, 0.2, 1);

  /// Toggle switch: the thumb and fill move in 50 ms (S41, Toolkit.WP8
  /// Generic.xaml:150-151, [verified: primary source]).
  static const Duration toggleDuration = Duration(milliseconds: 50);

  /// Toggle switch: exponential ease out, exponent 15 (S41, Toolkit.WP8
  /// Generic.xaml:161, [verified: primary source]).
  static const Curve toggleCurve = WinPhoneExponentialCurve(15, easeOut: true);

  /// App bar expanding to show labels and menu items. No source gives the
  /// time [inference].
  static const Duration appBarDuration = Duration(milliseconds: 200);
}
