import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

void main() {
  testWidgets('the bar is 4 px high, 12 px in from each side, and clamps its value', (WidgetTester tester) async {
    await pumpApp(tester, const Center(child: WinPhoneProgressBar(value: 1.5)));
    final Finder paint = find.descendant(of: find.byType(WinPhoneProgressBar), matching: find.byType(CustomPaint));
    expect(tester.getSize(paint), const Size(480 - 24, 4));
    expect(tester.getTopLeft(paint).dx, 12);
    expect(tester.getSemantics(find.byType(WinPhoneProgressBar)).value, '100%');
  });

  testWidgets('the bar fills with the accent over a 10 percent foreground track', (WidgetTester tester) async {
    for (final WinPhoneThemeData theme in <WinPhoneThemeData>[
      WinPhoneThemeData.dark(accent: WinPhoneAccent.red.color),
      WinPhoneThemeData.light(accent: WinPhoneAccent.red.color),
    ]) {
      await pumpApp(tester, const Center(child: WinPhoneProgressBar(value: 0.25)), theme: theme);
      final Finder paint = find.descendant(of: find.byType(WinPhoneProgressBar), matching: find.byType(CustomPaint));
      final Rect box = tester.getRect(paint);
      final Color track = theme.isDark ? const Color(0x19FFFFFF) : const Color(0x19000000);
      expect(
        paint,
        paints
          ..rect(rect: Offset.zero & box.size, color: track)
          ..rect(rect: Rect.fromLTWH(0, 0, box.width * 0.25, 4), color: WinPhoneAccent.red.color),
      );
    }
  });

  testWidgets('an empty bar draws only the track, and a negative value counts as empty', (WidgetTester tester) async {
    await pumpApp(tester, const Center(child: WinPhoneProgressBar(value: -1)));
    final Finder paint = find.descendant(of: find.byType(WinPhoneProgressBar), matching: find.byType(CustomPaint));
    expect(paint, paints..rect());
    expect(
      paint,
      isNot(
        paints
          ..rect()
          ..rect(),
      ),
    );
  });

  test('dots start 167 ms apart, gather in the middle and leave to the right', () {
    const double width = 456;
    final double cycleMs = WinPhoneProgressDots.cycle.inMicroseconds / 1000;
    double at(double ms) => ms / cycleMs;

    expect(WinPhoneProgressDotsPainter.dotPositions(width, 0), hasLength(1));
    expect(WinPhoneProgressDotsPainter.dotPositions(width, at(700)), hasLength(5));

    final List<double> holding = WinPhoneProgressDotsPainter.dotPositions(width, at(1700));
    expect(holding, hasLength(5));
    for (int i = 1; i < holding.length; i++) {
      expect(holding[i - 1] - holding[i], closeTo(12, 0.001));
    }
    expect(holding[2] + WinPhoneProgressDots.dotSize / 2, closeTo(width / 2, width / 40));

    final List<double> leaving = WinPhoneProgressDotsPainter.dotPositions(width, at(2900));
    expect(leaving.first, greaterThan(width * 0.9));
    expect(WinPhoneProgressDotsPainter.dotPositions(width, at(3800)), isEmpty);
  });

  testWidgets('the dots repaint as time passes and stop with the widget', (WidgetTester tester) async {
    await pumpApp(tester, const Center(child: WinPhoneProgressDots()));
    expect(find.ancestor(of: find.byType(CustomPaint).last, matching: find.byType(RepaintBoundary)), findsWidgets);
    final Finder paint = find.descendant(of: find.byType(WinPhoneProgressDots), matching: find.byType(CustomPaint));
    expect(tester.getSize(paint).height, 4);
    await tester.pump(const Duration(milliseconds: 1700));
    expect(
      paint,
      paints
        ..rect(color: WinPhoneAccent.cyan.color)
        ..rect()
        ..rect()
        ..rect()
        ..rect(),
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox());
    expect(tester.binding.transientCallbackCount, 0);
  });
}
