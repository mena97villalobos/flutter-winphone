import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// An image that the Windows Phone runner draws under the Flutter frame and
/// moves on the GPU, for backgrounds too slow to draw on the phone's software
/// renderer.
///
/// One widget at a time owns it. Flutter must leave the pixels over it
/// transparent: see [WinPhoneClearBox]. Positions are in view pixels, the
/// logical pixels of the root of the render tree.
abstract final class WinPhoneNativeBackground {
  static const MethodChannel _channel = MethodChannel('winphone/background', JSONMethodCodec());

  static final ValueNotifier<Object?> _owner = ValueNotifier<Object?>(null);

  /// The widget state that showed the image last and has not hidden it.
  static ValueListenable<Object?> get owner => _owner;

  /// Loads [asset] for [owner], which takes the image from any earlier owner.
  /// Completes with the image's size in pixels once the runner has loaded it,
  /// and with null when it failed, a later call replaced it, or no runner
  /// answers, as in tests or on other platforms.
  static Future<Size?> show(Object owner, String asset) async {
    _owner.value = owner;
    try {
      final List<Object?>? size = await _channel.invokeListMethod<Object?>('set', <String, Object>{'asset': asset});
      if (size == null || size.length != 2 || _owner.value != owner) {
        return null;
      }
      return Size((size[0]! as num).toDouble(), (size[1]! as num).toDouble());
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Draws the image of [owner] stretched over [rect], in view pixels.
  static void place(Object owner, Rect rect) {
    if (_owner.value != owner) {
      return;
    }
    _channel
        .invokeMethod<void>('place', <double>[rect.left, rect.top, rect.width, rect.height])
        .catchError((Object _) {});
  }

  /// Hides the image if [owner] still owns it.
  static void hide(Object owner) {
    if (_owner.value != owner) {
      return;
    }
    _channel.invokeMethod<void>('clear').catchError((Object _) {});
    // Hide runs from dispose, while the tree is locked, so other owners hear of it later.
    scheduleMicrotask(() {
      if (_owner.value == owner) {
        _owner.value = null;
      }
    });
  }
}

/// The rect that an image of [image] pixels fills when it covers [box] and is
/// centred on it, as [BoxFit.cover] draws it.
Rect winPhoneCoverRect(Size image, Rect box) {
  final double scale = image.isEmpty ? 1 : math.max(box.width / image.width, box.height / image.height);
  return Rect.fromCenter(center: box.center, width: image.width * scale, height: image.height * scale);
}

/// Clears its area to transparent, including what was painted below it in the
/// same layer, so an image under the Flutter frame shows through.
class WinPhoneClearBox extends StatelessWidget {
  /// Creates a box that clears its area.
  const WinPhoneClearBox({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(painter: _ClearPainter(), size: Size.infinite);
}

class _ClearPainter extends CustomPainter {
  const _ClearPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..blendMode = BlendMode.clear);
  }

  @override
  bool shouldRepaint(_ClearPainter oldDelegate) => false;
}
