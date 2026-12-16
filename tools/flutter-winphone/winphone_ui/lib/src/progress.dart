import 'package:flutter/widgets.dart';

import 'theme.dart';

/// The Windows Phone determinate progress bar: a 4 px accent bar that fills
/// a 4 px track from the left.
///
/// The track is the WP8 PhoneProgressBarBackgroundColor, the foreground at
/// 10 percent (#19FFFFFF dark, #19000000 light), and the bar keeps 12 px
/// clear at each end (WP8 ProgressBar template, docs/design-language.md
/// section 5.9, S31, [verified: primary source]).
class WinPhoneProgressBar extends StatelessWidget {
  /// Creates a progress bar at [value], from 0 (empty) to 1 (full). Values
  /// outside that range are clamped.
  const WinPhoneProgressBar({super.key, required this.value, this.semanticsLabel});

  /// How far along the work is, from 0 to 1.
  final double value;

  /// What the bar measures, for screen readers, such as "downloading".
  final String? semanticsLabel;

  /// The bar's height: 4 px (S31).
  static const double height = 4;

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final double fraction = value.isNaN ? 0 : value.clamp(0.0, 1.0);
    return Semantics(
      label: semanticsLabel,
      value: '${(fraction * 100).round()}%',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: WinPhoneThemeData.margin),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _BarPainter(
              fraction: fraction,
              track: theme.isDark ? const Color(0x19FFFFFF) : const Color(0x19000000),
              fill: theme.accent,
            ),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({required this.fraction, required this.track, required this.fill});

  final double fraction;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = track);
    if (fraction > 0) {
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width * fraction, size.height), Paint()..color = fill);
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.fraction != fraction || old.track != track || old.fill != fill;
}

/// The Windows Phone indeterminate progress indicator: five small accent
/// squares that run in from the left, gather and slow down in the middle,
/// and run out to the right, one after another.
///
/// The five 4 x 4 accent squares are the WP8 ProgressBar's (S31). WP8 runs
/// the animation in code inside Microsoft.Phone.dll, so the timing here is the
/// WP8.1 ProgressBar storyboard (docs/design-language.md section 5.9, S34,
/// [verified: primary source]): each dot reaches the middle in 1 s, holds
/// until 2 s and leaves by 3 s on the spline 0.4, 0, 0.6, 1; dots start
/// 0.167 s apart; the whole cycle repeats every 3.917 s. The gap between the
/// dots and the slow drift of the group while it holds are [inference].
///
/// One painter draws all five squares and repaints from one controller inside
/// a [RepaintBoundary], so a running indicator redraws only its own strip.
/// It runs until removed; tests should pump fixed durations rather than wait
/// for it to settle.
class WinPhoneProgressDots extends StatefulWidget {
  /// Creates the indicator. [color] defaults to the theme's accent.
  const WinPhoneProgressDots({super.key, this.color, this.semanticsLabel});

  /// The dots' color; null for the accent.
  final Color? color;

  /// What is in progress, for screen readers.
  final String? semanticsLabel;

  /// One full cycle of the animation (S34).
  static const Duration cycle = Duration(microseconds: 3917000);

  /// The delay between one dot's start and the next (S34).
  static const Duration stagger = Duration(microseconds: 167000);

  /// The number of dots (S31, S34).
  static const int count = 5;

  /// A dot's side and the indicator's height: 4 px (S31).
  static const double dotSize = 4;

  @override
  State<WinPhoneProgressDots> createState() => _WinPhoneProgressDotsState();
}

class _WinPhoneProgressDotsState extends State<WinPhoneProgressDots> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: WinPhoneProgressDots.cycle)
    ..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color color = widget.color ?? WinPhoneTheme.of(context).accent;
    return Semantics(
      label: widget.semanticsLabel,
      child: RepaintBoundary(
        child: SizedBox(
          height: WinPhoneProgressDots.dotSize,
          width: double.infinity,
          child: CustomPaint(
            painter: WinPhoneProgressDotsPainter(animation: _controller, color: color),
          ),
        ),
      ),
    );
  }
}

/// Paints the five dots of [WinPhoneProgressDots] for the cycle position in
/// [animation], from 0 to 1. Public so a test can check where the dots are.
class WinPhoneProgressDotsPainter extends CustomPainter {
  /// Creates the painter; it repaints whenever [animation] changes.
  WinPhoneProgressDotsPainter({required this.animation, required this.color}) : super(repaint: animation);

  /// The cycle position, from 0 to 1.
  final Animation<double> animation;

  /// The dots' color.
  final Color color;

  static const Cubic _ease = Cubic(0.4, 0, 0.6, 1);

  // Gap between dots in the group [inference].
  static const double _gap = 8;

  /// The left edge of each visible dot for a strip [width] wide at cycle
  /// position [t] (0 to 1). Hidden dots are left out.
  static List<double> dotPositions(double width, double t) {
    final double cycleMs = WinPhoneProgressDots.cycle.inMicroseconds / 1000;
    final double staggerMs = WinPhoneProgressDots.stagger.inMicroseconds / 1000;
    final double ms = t * cycleMs;
    const double pitch = WinPhoneProgressDots.dotSize + _gap;
    // The group drifts by a twentieth of the width across the cycle, so it creeps while the dots hold.
    final double drift = (t - 0.5) * width / 20;
    final List<double> positions = <double>[];
    for (int i = 0; i < WinPhoneProgressDots.count; i++) {
      final double local = ms - i * staggerMs;
      if (local < 0 || local >= 3000) {
        continue;
      }
      // The first dot leads, so it holds rightmost in the middle.
      final double well = width / 2 + (2 - i) * pitch - WinPhoneProgressDots.dotSize / 2 + drift;
      const double start = -WinPhoneProgressDots.dotSize;
      final double end = width;
      double x;
      if (local < 1000) {
        x = start + (well - start) * _ease.transform(local / 1000);
      } else if (local < 2000) {
        x = well;
      } else {
        x = well + (end - well) * _ease.transform((local - 2000) / 1000);
      }
      positions.add(x);
    }
    return positions;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = color;
    for (final double x in dotPositions(size.width, animation.value)) {
      canvas.drawRect(Rect.fromLTWH(x, 0, WinPhoneProgressDots.dotSize, WinPhoneProgressDots.dotSize), paint);
    }
  }

  @override
  bool shouldRepaint(WinPhoneProgressDotsPainter old) => old.animation != animation || old.color != color;
}
