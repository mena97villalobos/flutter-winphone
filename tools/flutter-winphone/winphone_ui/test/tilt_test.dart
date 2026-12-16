import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

/// The tilt the Toolkit's formula gives for a touch at (x, y), as fractions
/// of the element's size.
Matrix4 expectedTilt(double x, double y) {
  final double dx = x - 0.5;
  final double dy = y - 0.5;
  return Matrix4.identity()
    ..setEntry(3, 2, WinPhoneMotion.perspective)
    ..translateByDouble(0, 0, (1 - dx.abs() - dy.abs()) * WinPhoneMotion.tiltMaxDepression, 1)
    ..rotateX(dy * WinPhoneMotion.tiltMaxAngle)
    ..rotateY(-dx * WinPhoneMotion.tiltMaxAngle);
}

void main() {
  Widget box({bool enabled = true, bool logarithmic = false}) {
    return Center(
      child: WinPhoneTilt(
        enabled: enabled,
        useLogarithmicEase: logarithmic,
        child: const SizedBox(key: Key('box'), width: 200, height: 100),
      ),
    );
  }

  Matrix4 tiltOf(WidgetTester tester) => transformUnder(tester, find.byType(WinPhoneTilt));

  testWidgets('pressing tilts the child, and it returns flat after the delay', (WidgetTester tester) async {
    await pumpApp(tester, box());
    expect(tiltOf(tester), Matrix4.identity());

    final Offset topLeft = tester.getTopLeft(find.byKey(const Key('box')));
    final TestGesture gesture = await tester.startGesture(topLeft + const Offset(170, 20));
    await tester.pump();
    final Matrix4 pressed = tiltOf(tester);
    expect(pressed, matrixMoreOrLessEquals(expectedTilt(0.85, 0.2), epsilon: 1e-9));

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(tiltOf(tester), pressed, reason: 'the tilt holds for 200 ms after release');
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tiltOf(tester).getTranslation().z,
      moreOrLessEquals(pressed.getTranslation().z / 2, epsilon: 1e-6),
      reason: 'halfway through a linear 100 ms return',
    );
    await tester.pumpAndSettle();
    expect(tiltOf(tester), Matrix4.identity());
  });

  testWidgets('the angle and depth follow the Toolkit formula at the center, an edge and a corner', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, box());
    final Offset topLeft = tester.getTopLeft(find.byKey(const Key('box')));
    final Map<Offset, Offset> touches = <Offset, Offset>{
      const Offset(100, 50): const Offset(0.5, 0.5),
      const Offset(0, 50): const Offset(0, 0.5),
      Offset.zero: Offset.zero,
    };
    for (final MapEntry<Offset, Offset> touch in touches.entries) {
      final TestGesture gesture = await tester.startGesture(topLeft + touch.key);
      await tester.pump();
      expect(
        tiltOf(tester),
        matrixMoreOrLessEquals(expectedTilt(touch.value.dx, touch.value.dy), epsilon: 1e-9),
        reason: 'touch at ${touch.value}',
      );
      await gesture.up();
      await tester.pumpAndSettle();
    }
    expect(expectedTilt(0.5, 0.5).getTranslation().z, 25, reason: 'full depth at the center');
    expect(expectedTilt(0, 0.5).getTranslation().z, 12.5);
    expect(expectedTilt(0, 0).getTranslation().z, 0, reason: 'no depth at a corner');
  });

  testWidgets('the finger leaving returns it to flat, and coming back tilts it again', (WidgetTester tester) async {
    await pumpApp(tester, box());
    final Offset center = tester.getCenter(find.byKey(const Key('box')));
    final TestGesture gesture = await tester.startGesture(center);
    await tester.pump();
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    expect(tiltOf(tester), matrixMoreOrLessEquals(expectedTilt(0.5, 0.8), epsilon: 1e-9), reason: 'no touch slop');

    await gesture.moveBy(const Offset(0, 100));
    await tester.pump(const Duration(milliseconds: 150));
    expect(tiltOf(tester), isNot(Matrix4.identity()), reason: 'the same 200 ms hold as a release');
    await tester.pumpAndSettle();
    expect(tiltOf(tester), Matrix4.identity());

    await gesture.moveTo(center);
    await tester.pump();
    expect(tiltOf(tester), matrixMoreOrLessEquals(expectedTilt(0.5, 0.5), epsilon: 1e-9));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tiltOf(tester), Matrix4.identity());
  });

  testWidgets('the logarithmic return is opt-in', (WidgetTester tester) async {
    await pumpApp(tester, box(logarithmic: true));
    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.byKey(const Key('box'))));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      tiltOf(tester).getTranslation().z,
      moreOrLessEquals(25 * (1 - WinPhoneMotion.tiltLogarithmicReturn.transform(0.5)), epsilon: 1e-6),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('a disabled tilt stays flat', (WidgetTester tester) async {
    await pumpApp(tester, box(enabled: false));
    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.byKey(const Key('box'))));
    await tester.pump();
    expect(tiltOf(tester), Matrix4.identity());
    await gesture.up();
  });
}
