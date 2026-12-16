import 'package:flutter/widgets.dart';

import 'margin.dart';
import 'motion.dart';
import 'theme.dart';
import 'tilt.dart';
import 'typography.dart';

/// A Windows Phone toggle switch: an optional header, the word On or Off,
/// and a switch with a square thumb at the right.
///
/// Tap the control or drag the thumb to change it. When on, the accent
/// shows in the track behind the thumb. Everything follows the Windows Phone
/// Toolkit's WP8 ToggleSwitch template, in WP8 pixels (S41, Toolkit.WP8
/// Generic.xaml:111-310, [verified: primary source]):
///
/// * a 12, 5, 12, 42 margin around the control;
/// * the header in the Normal size and the subtle color, margin -1, 0, 0, 0;
/// * On or Off in Segoe WP Light at the Large size (32), margin -1, 1, 0, -7;
/// * an 89 x 34 track with a 3 px foreground border, a 4 px background
///   border inside it, and the accent inside that, covered by a 77 x 20
///   background bar that slides 69 px right when on;
/// * a 20 x 38 thumb in the foreground color with 4 px background strips
///   either side, which slides 69 px;
/// * 50 ms moves with an exponential ease out, exponent 15
///   ([WinPhoneMotion.toggleCurve]);
/// * disabled: everything at 0.3 opacity, with the foreground in place of
///   the accent.
///
/// The switch sits 1.5 px into its 90 px column and its bottom lines up with
/// the bottom of On or Off less 7 px, as the template's -22, -29, -24, -28
/// margin on a 136 x 95 button places it.
///
/// Do not put a toggle switch inside a [WinPhonePivot]: the drag fights the
/// pivot's swipe (S5).
class WinPhoneToggleSwitch extends StatefulWidget {
  /// Creates a toggle switch. A null [onChanged] disables it.
  const WinPhoneToggleSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.header,
    this.onLabel = 'On',
    this.offLabel = 'Off',
  });

  /// Whether the switch is on.
  final bool value;

  /// Called with the new value. Null disables the switch.
  final ValueChanged<bool>? onChanged;

  /// Text above the switch, one or two words.
  final String? header;

  /// Shown when on.
  final String onLabel;

  /// Shown when off.
  final String offLabel;

  /// Width of the track, 89 (S41, Generic.xaml:193).
  static const double switchWidth = 89;

  /// Height of the switch, the thumb's 38 (S41, Generic.xaml:216).
  static const double switchHeight = 38;

  /// How far the thumb moves between off and on, 69 (S41,
  /// Generic.xaml:159 and 168).
  static const double thumbTravel = 69;

  @override
  State<WinPhoneToggleSwitch> createState() => _WinPhoneToggleSwitchState();
}

class _WinPhoneToggleSwitchState extends State<WinPhoneToggleSwitch> with SingleTickerProviderStateMixin {
  late final AnimationController _position = AnimationController(
    vsync: this,
    duration: WinPhoneMotion.toggleDuration,
    value: widget.value ? 1 : 0,
  );

  bool get _enabled => widget.onChanged != null;

  @override
  void didUpdateWidget(WinPhoneToggleSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _position.animateTo(widget.value ? 1 : 0, curve: WinPhoneMotion.toggleCurve);
    }
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  void _handleTap() {
    widget.onChanged?.call(!widget.value);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    _position.value += details.primaryDelta! / WinPhoneToggleSwitch.thumbTravel;
  }

  void _handleDragEnd(DragEndDetails details) {
    final double velocity = details.primaryVelocity ?? 0;
    final bool next = velocity.abs() > 200 ? velocity > 0 : _position.value >= 0.5;
    if (next != widget.value) {
      widget.onChanged?.call(next);
    } else {
      _position.animateTo(next ? 1 : 0, curve: WinPhoneMotion.toggleCurve);
    }
  }

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    Widget control = XamlMargin(
      margin: const EdgeInsets.fromLTRB(12, 5, 12, 42),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (widget.header != null)
                  XamlMargin(
                    margin: const EdgeInsets.only(left: -1),
                    child: Text(widget.header!, style: theme.textTheme.subtle),
                  ),
                XamlMargin(
                  margin: const EdgeInsets.fromLTRB(-1, 1, 0, -7),
                  child: Text(
                    widget.value ? widget.onLabel : widget.offLabel,
                    style: theme.textTheme.large.copyWith(fontWeight: WinPhoneFontWeight.light),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 1.5),
            child: AnimatedBuilder(
              animation: _position,
              builder: (BuildContext context, Widget? _) {
                return CustomPaint(
                  size: const Size(WinPhoneToggleSwitch.switchWidth, WinPhoneToggleSwitch.switchHeight),
                  painter: _SwitchPainter(
                    position: _position.value,
                    stroke: theme.foreground,
                    fill: _enabled ? theme.accent : theme.foreground,
                    thumb: theme.foreground,
                    background: theme.background,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
    if (!_enabled) {
      control = Opacity(opacity: 0.3, child: control);
    }
    return Semantics(
      toggled: widget.value,
      enabled: _enabled,
      label: widget.header,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _enabled ? _handleTap : null,
        onHorizontalDragUpdate: _enabled ? _handleDragUpdate : null,
        onHorizontalDragEnd: _enabled ? _handleDragEnd : null,
        child: WinPhoneTilt(enabled: _enabled, child: control),
      ),
    );
  }
}

class _SwitchPainter extends CustomPainter {
  _SwitchPainter({
    required this.position,
    required this.stroke,
    required this.fill,
    required this.thumb,
    required this.background,
  });

  final double position;
  final Color stroke;
  final Color fill;
  final Color thumb;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    final double travel = WinPhoneToggleSwitch.thumbTravel * position.clamp(0.0, 1.0);
    final Rect track = Rect.fromLTWH(0, (size.height - 34) / 2, size.width, 34);
    canvas.drawRect(track, Paint()..color = fill);
    canvas.save();
    canvas.clipRect(track);
    canvas.drawRect(
      Rect.fromCenter(center: track.center, width: 77, height: 20).translate(travel, 0),
      Paint()..color = background,
    );
    canvas.restore();
    canvas.drawRect(
      track.deflate(1.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = stroke,
    );
    canvas.drawRect(
      track.deflate(5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = background,
    );
    canvas.drawRect(Rect.fromLTWH(travel - 4, 0, 28, size.height), Paint()..color = background);
    canvas.drawRect(Rect.fromLTWH(travel, 0, 20, size.height), Paint()..color = thumb);
  }

  @override
  bool shouldRepaint(_SwitchPainter oldDelegate) {
    return oldDelegate.position != position ||
        oldDelegate.stroke != stroke ||
        oldDelegate.fill != fill ||
        oldDelegate.thumb != thumb ||
        oldDelegate.background != background;
  }
}
