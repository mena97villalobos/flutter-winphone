import 'package:flutter/widgets.dart';

import 'motion.dart';

/// The Windows Phone press feedback: the child tilts toward the finger.
///
/// On pointer down the child turns toward the touch point and is pushed
/// into the screen, the way the Windows Phone Toolkit's TiltEffect does it
/// (S41, TiltEffect.cs:715-749, [verified: primary source]). With the touch
/// point at (x, y) as fractions of the child's size, it turns
/// [WinPhoneMotion.tiltMaxAngle] times |x - 0.5| about the vertical axis and
/// times |y - 0.5| about the horizontal one, so 0.15 rad at the middle of an
/// edge, and sinks (1 - |x - 0.5| - |y - 0.5|) times
/// [WinPhoneMotion.tiltMaxDepression]: 25 px at the center, none at a
/// corner.
///
/// Moving the finger inside the child follows it. On release, or when the
/// finger leaves the child, the child stays tilted for
/// [WinPhoneMotion.tiltReturnDelay] and then returns to flat over
/// [WinPhoneMotion.tiltReturnDuration]; a finger that comes back in tilts it
/// again (S41, TiltEffect.cs:593-597, 689-697 and 718). The return is linear
/// unless [useLogarithmicEase] is set. There is no touch slop, as in the
/// Toolkit.
///
/// The tilt only draws; it does not handle taps. Put a [GestureDetector] in
/// [child] or around this widget.
class WinPhoneTilt extends StatefulWidget {
  /// Wraps [child] in the tilt effect.
  const WinPhoneTilt({super.key, this.enabled = true, this.useLogarithmicEase = false, required this.child});

  /// Whether pressing tilts the child.
  final bool enabled;

  /// Whether the return to flat uses [WinPhoneMotion.tiltLogarithmicReturn]
  /// instead of a linear ease, like the Toolkit's UseLogarithmicEase.
  final bool useLogarithmicEase;

  /// The widget that tilts.
  final Widget child;

  @override
  State<WinPhoneTilt> createState() => _WinPhoneTiltState();
}

class _WinPhoneTiltState extends State<WinPhoneTilt> with SingleTickerProviderStateMixin {
  late final AnimationController _amount = AnimationController(vsync: this);
  int? _pointer;
  bool _returning = false;
  Offset _touch = const Offset(0.5, 0.5);

  @override
  void didUpdateWidget(WinPhoneTilt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && oldWidget.enabled) {
      _pointer = null;
      _returning = false;
      _amount.value = 0;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _handleDown(PointerDownEvent event) {
    if (!widget.enabled || _pointer != null) {
      return;
    }
    _pointer = event.pointer;
    _track(event.localPosition);
  }

  void _handleMove(PointerMoveEvent event) {
    if (mounted && event.pointer == _pointer) {
      _track(event.localPosition);
    }
  }

  // A pointer keeps reaching this Listener after a long press removed it from the tree.
  void _handleUp(PointerEvent event) {
    if (!mounted || event.pointer != _pointer) {
      return;
    }
    _pointer = null;
    _startReturn();
  }

  void _track(Offset local) {
    final Size? size = context.size;
    if (size == null || size.isEmpty) {
      return;
    }
    if (!(Offset.zero & size).contains(local)) {
      _startReturn();
      return;
    }
    _returning = false;
    _amount.stop();
    _amount.value = 1;
    setState(() {
      _touch = Offset(local.dx / size.width, local.dy / size.height);
    });
  }

  void _startReturn() {
    if (_returning || _amount.value == 0) {
      return;
    }
    _returning = true;
    const Duration delay = WinPhoneMotion.tiltReturnDelay;
    final Duration total = WinPhoneMotion.tiltReturnDelay + WinPhoneMotion.tiltReturnDuration;
    _amount.animateTo(
      0,
      duration: total,
      curve: Interval(
        delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: widget.useLogarithmicEase ? WinPhoneMotion.tiltLogarithmicReturn : Curves.linear,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handleDown,
      onPointerMove: _handleMove,
      onPointerUp: _handleUp,
      onPointerCancel: _handleUp,
      child: AnimatedBuilder(
        animation: _amount,
        child: widget.child,
        builder: (BuildContext context, Widget? child) {
          final double amount = _amount.value;
          if (amount == 0) {
            return Transform(transform: Matrix4.identity(), child: child);
          }
          final double dx = _touch.dx - 0.5;
          final double dy = _touch.dy - 0.5;
          final double depression = (1 - dx.abs() - dy.abs()) * WinPhoneMotion.tiltMaxDepression * amount;
          // The Toolkit's perspective is Silverlight's own; this strength is [inference].
          final Matrix4 transform = Matrix4.identity()
            ..setEntry(3, 2, WinPhoneMotion.perspective)
            ..translateByDouble(0, 0, depression, 1)
            ..rotateX(dy * WinPhoneMotion.tiltMaxAngle * amount)
            ..rotateY(-dx * WinPhoneMotion.tiltMaxAngle * amount);
          return Transform(alignment: Alignment.center, transform: transform, child: child);
        },
      ),
    );
  }
}
