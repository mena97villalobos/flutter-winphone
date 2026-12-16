import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A simple one-color line drawing for an app bar button.
///
/// The glyphs here are drawn with paths in the style docs/design-language.md
/// section 7 describes (flat, one color, thin strokes); none is Microsoft
/// artwork. Subclass it to draw your own.
abstract class WinPhoneGlyph {
  /// Lets subclasses be const.
  const WinPhoneGlyph();

  /// A plus sign.
  static const WinPhoneGlyph add = _AddGlyph();

  /// A minus sign.
  static const WinPhoneGlyph minus = _MinusGlyph();

  /// A check mark.
  static const WinPhoneGlyph check = _CheckGlyph();

  /// A cross.
  static const WinPhoneGlyph close = _CloseGlyph();

  /// A magnifying glass.
  static const WinPhoneGlyph search = _SearchGlyph();

  /// A circular arrow.
  static const WinPhoneGlyph refresh = _RefreshGlyph();

  /// An arrow pointing left.
  static const WinPhoneGlyph back = _ArrowGlyph(left: true);

  /// An arrow pointing right.
  static const WinPhoneGlyph next = _ArrowGlyph(left: false);

  /// A cog wheel, for settings.
  static const WinPhoneGlyph settings = _SettingsGlyph();

  /// An arrow pointing down onto a line, for downloads.
  static const WinPhoneGlyph download = _DownloadGlyph();

  /// Draws the glyph inside [box] with [paint], which is set up as a
  /// stroke in the glyph's color.
  void paint(Canvas canvas, Rect box, Paint paint);
}

class _AddGlyph extends WinPhoneGlyph {
  const _AddGlyph();

  @override
  void paint(Canvas canvas, Rect box, Paint paint) {
    canvas.drawLine(box.centerLeft, box.centerRight, paint);
    canvas.drawLine(box.topCenter, box.bottomCenter, paint);
  }
}

class _MinusGlyph extends WinPhoneGlyph {
  const _MinusGlyph();

  @override
  void paint(Canvas canvas, Rect box, Paint paint) {
    canvas.drawLine(box.centerLeft, box.centerRight, paint);
  }
}

class _CheckGlyph extends WinPhoneGlyph {
  const _CheckGlyph();

  @override
  void paint(Canvas canvas, Rect box, Paint paint) {
    final Path path = Path()
      ..moveTo(box.left, box.top + box.height * 0.55)
      ..lineTo(box.left + box.width * 0.38, box.top + box.height * 0.88)
      ..lineTo(box.right, box.top + box.height * 0.15);
    canvas.drawPath(path, paint);
  }
}

class _CloseGlyph extends WinPhoneGlyph {
  const _CloseGlyph();

  @override
  void paint(Canvas canvas, Rect box, Paint paint) {
    final Rect r = box.deflate(box.width * 0.1);
    canvas.drawLine(r.topLeft, r.bottomRight, paint);
    canvas.drawLine(r.topRight, r.bottomLeft, paint);
  }
}

class _SearchGlyph extends WinPhoneGlyph {
  const _SearchGlyph();

  @override
  void paint(Canvas canvas, Rect box, Paint paint) {
    final double radius = box.width * 0.3;
    final Offset center = Offset(box.left + box.width * 0.6, box.top + box.height * 0.4);
    canvas.drawCircle(center, radius, paint);
    final Offset handleStart = center + Offset.fromDirection(math.pi * 0.75, radius);
    canvas.drawLine(handleStart, box.bottomLeft, paint);
  }
}

class _RefreshGlyph extends WinPhoneGlyph {
  const _RefreshGlyph();

  @override
  void paint(Canvas canvas, Rect box, Paint paint) {
    final Rect arc = box.deflate(box.width * 0.1);
    canvas.drawArc(arc, -math.pi * 0.35, math.pi * 1.6, false, paint);
    final Offset tip = arc.center + Offset.fromDirection(math.pi * 1.25, arc.width / 2);
    final double head = box.width * 0.28;
    canvas.drawLine(tip, tip + Offset(-head, 0), paint);
    canvas.drawLine(tip, tip + Offset(0, head), paint);
  }
}

class _ArrowGlyph extends WinPhoneGlyph {
  const _ArrowGlyph({required this.left});

  final bool left;

  @override
  void paint(Canvas canvas, Rect box, Paint paint) {
    final Offset tip = left ? box.centerLeft : box.centerRight;
    final double head = box.width * 0.4 * (left ? 1 : -1);
    canvas.drawLine(box.centerLeft, box.centerRight, paint);
    canvas.drawLine(tip, tip + Offset(head, -box.height * 0.4), paint);
    canvas.drawLine(tip, tip + Offset(head, box.height * 0.4), paint);
  }
}

class _SettingsGlyph extends WinPhoneGlyph {
  const _SettingsGlyph();

  @override
  void paint(Canvas canvas, Rect box, Paint paint) {
    final Offset center = box.center;
    final double ring = box.width * 0.3;
    canvas.drawCircle(center, ring, paint);
    canvas.drawCircle(center, box.width * 0.1, paint);
    for (int i = 0; i < 8; i++) {
      final double angle = i * math.pi / 4;
      canvas.drawLine(
        center + Offset.fromDirection(angle, ring),
        center + Offset.fromDirection(angle, box.width * 0.48),
        paint,
      );
    }
  }
}

class _DownloadGlyph extends WinPhoneGlyph {
  const _DownloadGlyph();

  @override
  void paint(Canvas canvas, Rect box, Paint paint) {
    final double tipY = box.top + box.height * 0.72;
    final double head = box.width * 0.3;
    canvas.drawLine(box.topCenter, Offset(box.center.dx, tipY), paint);
    canvas.drawLine(Offset(box.center.dx, tipY), Offset(box.center.dx - head, tipY - head), paint);
    canvas.drawLine(Offset(box.center.dx, tipY), Offset(box.center.dx + head, tipY - head), paint);
    canvas.drawLine(box.bottomLeft, box.bottomRight, paint);
  }
}
