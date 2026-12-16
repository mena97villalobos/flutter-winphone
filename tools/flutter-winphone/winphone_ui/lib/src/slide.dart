import 'package:flutter/widgets.dart';

import 'motion.dart';

/// The way content moves as it slides in.
enum WinPhoneSlideDirection {
  /// Moves up, in from below.
  up(Offset(0, 1), WinPhoneMotion.slideInDuration, WinPhoneMotion.slideOutDuration),

  /// Moves down, in from above.
  down(Offset(0, -1), WinPhoneMotion.slideInDuration, WinPhoneMotion.slideOutDuration),

  /// Moves left, in from the right.
  left(Offset(1, 0), WinPhoneMotion.slideSideInDuration, WinPhoneMotion.slideSideOutDuration),

  /// Moves right, in from the left.
  right(Offset(-1, 0), WinPhoneMotion.slideSideInDuration, WinPhoneMotion.slideSideOutDuration);

  const WinPhoneSlideDirection(this.start, this.inDuration, this.outDuration);

  /// The way to where the content starts, as a unit vector.
  final Offset start;

  /// How long sliding in takes.
  final Duration inDuration;

  /// How long sliding back out takes.
  final Duration outDuration;
}

/// The Windows Phone slide: [child] slides [WinPhoneMotion.slideDistance] in
/// [direction] as it fades in, and back the way it came as it fades out.
///
/// The Windows Phone Toolkit's slide kept the user in context, and Windows 10
/// Mobile slides between sibling pages (docs/design-language.md section 6.3:
/// S12, [community claim]; S24, [verified: primary source]). The distance,
/// times and ease are the Toolkit's SlideUpFadeIn, SlideDownFadeIn,
/// SlideLeftFadeIn and SlideRightFadeIn storyboards, and for the way out the
/// opposite direction's FadeOut storyboard: up goes back out with
/// SlideDownFadeOut (S41, Transitions/Storyboards/Slide*.xaml, last changed
/// 2012-10-30, [verified: primary source]).
///
/// The fade covers the child's whole area, so on the phone's software
/// renderer a full-screen slide costs as much a frame as any full-screen fade.
class WinPhoneSlideTransition extends AnimatedWidget {
  /// Slides [child] as [animation] runs from 0 (out) to 1 (in). The animation
  /// should take [WinPhoneSlideDirection.inDuration] forward and
  /// [WinPhoneSlideDirection.outDuration] in reverse.
  const WinPhoneSlideTransition({
    super.key,
    required Animation<double> animation,
    this.direction = WinPhoneSlideDirection.up,
    required this.child,
  }) : super(listenable: animation);

  /// The animation that drives the slide.
  Animation<double> get animation => listenable as Animation<double>;

  /// The way [child] moves as it slides in.
  final WinPhoneSlideDirection direction;

  /// The widget that slides.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Animation<double> animation = this.animation;
    final bool back = animation.status == AnimationStatus.reverse;
    final double progress = WinPhoneMotion.slideCurve.transform(back ? 1 - animation.value : animation.value);
    final double shown = back ? 1 - progress : progress;
    final double away = back ? progress : 1 - progress;
    return Opacity(
      opacity: animation.value <= 0 ? 0 : shown,
      child: Transform.translate(offset: direction.start * (WinPhoneMotion.slideDistance * away), child: child),
    );
  }
}

/// A page route where the new page slides in over a still page, up by
/// default, and slides back out when popped. See [WinPhoneSlideTransition].
class WinPhoneSlidePageRoute<T> extends PageRouteBuilder<T> {
  /// Creates a slide route around [builder].
  WinPhoneSlidePageRoute({
    required WidgetBuilder builder,
    this.direction = WinPhoneSlideDirection.up,
    super.settings,
    super.fullscreenDialog,
  }) : super(
         pageBuilder: (BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
             builder(context),
         transitionDuration: direction.inDuration,
         reverseTransitionDuration: direction.outDuration,
         transitionsBuilder: (
           BuildContext context,
           Animation<double> animation,
           Animation<double> secondaryAnimation,
           Widget child,
         ) => WinPhoneSlideTransition(animation: animation, direction: direction, child: child),
       );

  /// The way the new page moves as it slides in.
  final WinPhoneSlideDirection direction;

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) => false;
}
