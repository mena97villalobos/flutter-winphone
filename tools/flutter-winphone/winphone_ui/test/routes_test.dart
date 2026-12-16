import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

void main() {
  Widget home(Route<void> Function() route) {
    return Builder(
      builder: (BuildContext context) {
        return GestureDetector(
          onTap: () => Navigator.of(context).push(route()),
          child: const SizedBox.expand(child: Text('first')),
        );
      },
    );
  }

  Matrix4 transformOf(WidgetTester tester, String text) {
    return tester
        .widget<Transform>(find.ancestor(of: find.text(text), matching: find.byType(Transform)).first)
        .transform;
  }

  double opacityOf(WidgetTester tester, String text) {
    return tester.widget<Opacity>(find.ancestor(of: find.text(text), matching: find.byType(Opacity)).first).opacity;
  }

  double turnOf(WidgetTester tester, String text) => -math.asin(transformOf(tester, text).entry(2, 0));

  NavigatorState navigator(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator));

  testWidgets("turnstile: the Toolkit's out phase, then its in phase, in 600 ms", (WidgetTester tester) async {
    await pumpApp(
      tester,
      home(() => WinPhoneTurnstilePageRoute<void>(builder: (_) => const Center(child: Text('second')))),
    );
    await tester.tap(find.text('first'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      turnOf(tester, 'first'),
      closeTo(WinPhoneMotion.turnstileOutAngle * WinPhoneMotion.turnstileOutCurve.transform(100 / 250), 1e-6),
      reason: 'old page turning out to 50 degrees over 250 ms',
    );
    expect(opacityOf(tester, 'first'), 1);
    expect(opacityOf(tester, 'second'), 0, reason: 'new page waits for the out phase');

    await tester.pump(const Duration(milliseconds: 145));
    expect(opacityOf(tester, 'first'), closeTo(0.5, 1e-6), reason: 'the old page is cut from 240 to 250 ms');
    expect(opacityOf(tester, 'second'), 0);

    await tester.pump(const Duration(milliseconds: 10));
    expect(opacityOf(tester, 'second'), closeTo(0.5, 1e-6), reason: 'the new page shows over 10 ms');

    await tester.pump(const Duration(milliseconds: 170));
    expect(
      turnOf(tester, 'second'),
      closeTo(-WinPhoneMotion.turnstileInAngle * (1 - WinPhoneMotion.turnstileInCurve.transform(0.5)), 1e-6),
      reason: 'new page turning in from -80 degrees over 350 ms',
    );
    expect(opacityOf(tester, 'second'), 1);
    expect(WinPhoneMotion.turnstileDuration, const Duration(milliseconds: 600));

    await tester.pumpAndSettle();
    expect(find.text('first'), findsNothing);
    expect(transformOf(tester, 'second'), Matrix4.identity());
    expect(opacityOf(tester, 'second'), 1);

    navigator(tester).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    expect(
      turnOf(tester, 'second'),
      closeTo(-WinPhoneMotion.turnstileInAngle * WinPhoneMotion.turnstileOutCurve.transform(0.5), 1e-6),
      reason: 'going back, the top page turns out to -80 degrees',
    );
    expect(opacityOf(tester, 'first'), 0);

    await tester.pump(const Duration(milliseconds: 300));
    expect(
      turnOf(tester, 'first'),
      closeTo(WinPhoneMotion.turnstileOutAngle * (1 - WinPhoneMotion.turnstileInCurve.transform(0.5)), 1e-6),
      reason: 'and the page below turns in from 50 degrees',
    );
    await tester.pumpAndSettle();
    expect(find.text('second'), findsNothing);
    expect(transformOf(tester, 'first'), Matrix4.identity());
  });

  test('the turnstile eases are exponential with exponent 6', () {
    double easeIn(double t) => (math.exp(6 * t) - 1) / (math.exp(6) - 1);
    for (final double t in <double>[0.1, 0.25, 0.5, 0.9]) {
      expect(WinPhoneMotion.turnstileOutCurve.transform(t), closeTo(easeIn(t), 1e-12));
      expect(WinPhoneMotion.turnstileInCurve.transform(t), closeTo(1 - easeIn(1 - t), 1e-12));
    }
  });

  testWidgets('entrance: the old page fades out, then the new one appears 175 px down and slides up', (
    WidgetTester tester,
  ) async {
    await pumpApp(
      tester,
      home(() => WinPhoneEntrancePageRoute<void>(builder: (_) => const Center(child: Text('second')))),
    );
    Color cover() {
      final Finder stack = find.ancestor(of: find.text('second'), matching: find.byType(Stack)).first;
      return tester.widget<ColoredBox>(find.descendant(of: stack, matching: find.byType(ColoredBox)).first).color;
    }

    double offset() => transformOf(tester, 'second').getTranslation().y;
    final Color background = WinPhoneThemeData.dark().background;
    expect(WinPhoneMotion.entranceOffset, 175, reason: "WinUI's 140 times 1.25");

    await tester.tap(find.text('first'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(cover().a, closeTo(background.a * WinPhoneMotion.entranceOutCurve.transform(0.5), 1e-6));
    expect(opacityOf(tester, 'second'), 0, reason: 'nothing of the new page shows during the fade');
    expect(transformOf(tester, 'first'), Matrix4.identity(), reason: 'the old page does not move');

    await tester.pump(const Duration(milliseconds: 75));
    expect(opacityOf(tester, 'second'), 1, reason: 'at 150 ms the new page appears with no fade');
    expect(offset(), closeTo(175, 1e-6));

    await tester.pump(const Duration(milliseconds: 150));
    expect(offset(), closeTo(175 * (1 - WinPhoneMotion.entranceInCurve.transform(0.5)), 1e-6));

    await tester.pumpAndSettle();
    expect(opacityOf(tester, 'second'), 1);
    expect(offset(), 0);

    navigator(tester).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(offset(), closeTo(175 * WinPhoneMotion.entranceOutCurve.transform(0.5), 1e-6), reason: 'drops back');
    expect(opacityOf(tester, 'second'), 1);

    await tester.pump(const Duration(milliseconds: 225));
    expect(opacityOf(tester, 'second'), 0, reason: 'gone after 150 ms');
    expect(cover().a, closeTo(background.a * (1 - WinPhoneMotion.entranceInCurve.transform(0.5)), 1e-6));
    await tester.pumpAndSettle();
    expect(find.text('second'), findsNothing);
  });

  testWidgets('WinPhoneApp opens named routes with the turnstile', (WidgetTester tester) async {
    await tester.pumpWidget(
      WinPhoneApp(routes: <String, WidgetBuilder>{'/': (_) => const Text('root'), '/next': (_) => const Text('next')}),
    );
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/next');
    await tester.pump();
    expect(ModalRoute.of(tester.element(find.text('next'))), isA<WinPhoneTurnstilePageRoute<dynamic>>());
    await tester.pumpAndSettle();
  });
}
