import 'package:flutter/widgets.dart';

import 'theme.dart';
import 'tilt.dart';
import 'typography.dart';

/// A Windows Phone button: a square-cornered 3 px outline around Semibold
/// text, with the tilt effect.
///
/// Idle, it is a foreground border on a transparent fill. Pressed, it fills
/// with the accent and its text turns white. Text is Semibold 22.667 with 10,
/// 5, 10, 6 padding (the WP8 button template, docs/design-language.md section
/// 5.8, S31, [verified: primary source]). A 12 px touch margin surrounds it
/// (S2).
class WinPhoneButton extends StatefulWidget {
  /// Creates a button. A null [onPressed] disables it.
  const WinPhoneButton({super.key, required this.onPressed, required this.child});

  /// Called on tap. Null disables the button.
  final VoidCallback? onPressed;

  /// The label, usually a [Text].
  final Widget child;

  @override
  State<WinPhoneButton> createState() => _WinPhoneButtonState();
}

class _WinPhoneButtonState extends State<WinPhoneButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null;

  void _setPressed(bool value) {
    if (_pressed != value) {
      setState(() => _pressed = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final bool pressed = _enabled && _pressed;
    final Color border = !_enabled ? theme.disabled : (pressed ? theme.accent : theme.foreground);
    final Color text = !_enabled ? theme.disabled : (pressed ? theme.pressedForeground : theme.foreground);
    return Semantics(
      button: true,
      enabled: _enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapUp: _enabled ? (_) => _setPressed(false) : null,
        onTapCancel: _enabled ? () => _setPressed(false) : null,
        onTap: widget.onPressed,
        child: Padding(
          padding: const EdgeInsets.all(WinPhoneThemeData.margin),
          child: WinPhoneTilt(
            enabled: _enabled,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 5, 10, 6),
              decoration: BoxDecoration(
                color: pressed ? theme.accent : null,
                border: Border.all(color: border, width: WinPhoneThemeData.borderThickness),
              ),
              child: DefaultTextStyle(
                style: theme.textTheme.normal.copyWith(
                  fontSize: WinPhoneFontSize.medium,
                  fontWeight: WinPhoneFontWeight.semibold,
                  color: text,
                ),
                textAlign: TextAlign.center,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
