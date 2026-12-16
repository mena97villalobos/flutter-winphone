import 'package:flutter/widgets.dart';

import 'theme.dart';
import 'tilt.dart';
import 'typography.dart';

/// A Windows Phone check box: a 32 px square outline with a 3 px border, a
/// check mark, and a label, with the tilt effect.
///
/// The fill is transparent; the border and mark use the foreground color.
/// Pressed, the box fills with the accent and the mark turns white. The
/// label is Normal weight at 22.667. Sizes are the WP8 template
/// (docs/design-language.md section 5.8, S31, [verified: primary source]),
/// and so is the 12 px gap between box and label (S31,
/// System.Windows.xaml:304, the label's margin 12, 0, 0, 0).
///
/// With [tristate] true, a null [value] shows the 16 px indeterminate square
/// and a tap cycles false, true, null.
class WinPhoneCheckBox extends StatefulWidget {
  /// Creates a check box. A null [onChanged] disables it.
  const WinPhoneCheckBox({super.key, required this.value, required this.onChanged, this.label, this.tristate = false})
    : assert(tristate || value != null);

  /// Checked, unchecked, or null for indeterminate when [tristate] is true.
  final bool? value;

  /// Called with the new value. Null disables the check box.
  final ValueChanged<bool?>? onChanged;

  /// Text to the right of the box.
  final String? label;

  /// Whether null is a third state.
  final bool tristate;

  @override
  State<WinPhoneCheckBox> createState() => _WinPhoneCheckBoxState();
}

class _WinPhoneCheckBoxState extends State<WinPhoneCheckBox> {
  bool _pressed = false;

  bool get _enabled => widget.onChanged != null;

  void _setPressed(bool value) {
    if (_pressed != value) {
      setState(() => _pressed = value);
    }
  }

  void _handleTap() {
    final bool? next = switch (widget.value) {
      false => true,
      true => widget.tristate ? null : false,
      null => false,
    };
    widget.onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final bool pressed = _enabled && _pressed;
    final Color stroke = _enabled ? theme.foreground : theme.disabled;
    return Semantics(
      checked: widget.value ?? false,
      mixed: widget.tristate && widget.value == null,
      enabled: _enabled,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapUp: _enabled ? (_) => _setPressed(false) : null,
        onTapCancel: _enabled ? () => _setPressed(false) : null,
        onTap: _enabled ? _handleTap : null,
        child: WinPhoneTilt(
          enabled: _enabled,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: WinPhoneThemeData.margin, vertical: 20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CustomPaint(
                  size: const Size.square(32),
                  painter: _CheckPainter(
                    value: widget.value,
                    border: pressed ? theme.accent : stroke,
                    fill: pressed ? theme.accent : null,
                    mark: pressed ? theme.pressedForeground : stroke,
                  ),
                ),
                if (widget.label != null) ...<Widget>[
                  const SizedBox(width: WinPhoneThemeData.margin),
                  Flexible(
                    child: Text(
                      widget.label!,
                      style: theme.textTheme.normal.copyWith(fontSize: WinPhoneFontSize.medium, color: stroke),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter({required this.value, required this.border, required this.fill, required this.mark});

  final bool? value;
  final Color border;
  final Color? fill;
  final Color mark;

  @override
  void paint(Canvas canvas, Size size) {
    const double t = WinPhoneThemeData.borderThickness;
    final Rect box = Offset.zero & size;
    if (fill != null) {
      canvas.drawRect(box, Paint()..color = fill!);
    }
    canvas.drawRect(
      box.deflate(t / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = t
        ..color = border,
    );
    if (value == null) {
      canvas.drawRect(Rect.fromCenter(center: box.center, width: 16, height: 16), Paint()..color = mark);
    } else if (value!) {
      // The WP8 check path is 23 x 21; this one fits that box.
      final Rect m = Rect.fromCenter(center: box.center, width: 23, height: 21);
      final Path path = Path()
        ..moveTo(m.left, m.top + m.height * 0.55)
        ..lineTo(m.left + m.width * 0.38, m.bottom - 1)
        ..lineTo(m.right, m.top + 1);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = t
          ..strokeCap = StrokeCap.square
          ..strokeJoin = StrokeJoin.miter
          ..color = mark,
      );
    }
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.border != border ||
        oldDelegate.fill != fill ||
        oldDelegate.mark != mark;
  }
}
