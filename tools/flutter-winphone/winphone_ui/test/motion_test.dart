import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

double ms(Duration duration) => duration.inMicroseconds / 1000;

final double outMs = ms(WinPhoneMotion.turnstileOutDuration);
final double inMs = ms(WinPhoneMotion.turnstileInDuration);

double delayed(double time, double delay) => delay <= 0 ? time : ((time - delay) / (1 - delay)).clamp(0.0, 1.0);

/// The Toolkit's stagger, squeezed into half the phase for long lists.
double featherDelay(int step, int lastStep, double phaseMs, Duration stagger) {
  if (step == 0) {
    return 0;
  }
  final double perStep = ms(stagger) / phaseMs;
  return math.min(step * perStep, WinPhoneMotion.turnstileFeatherSpread * step / lastStep);
}

/// Delay of an item on the upper page (turning in going forward, out going
/// back) and on the lower page.
double upperDelay(int step, int lastStep, double phaseMs) =>
    featherDelay(step, lastStep, phaseMs, WinPhoneMotion.turnstileFeatherInDelay);
double lowerDelay(int step, int lastStep, double phaseMs) =>
    featherDelay(step, lastStep, phaseMs, WinPhoneMotion.turnstileFeatherOutDelay);

/// The global matrix of the widget showing [text].
Matrix4 globalOf(WidgetTester tester, String text) => tester.renderObject(find.text(text)).getTransformTo(null);

/// The turnstile angle about the vertical axis in a matrix built as
/// perspective times rotateY, then translated.
double turnOf(WidgetTester tester, String text) => -math.asin(globalOf(tester, text).entry(2, 0));

/// The swivel angle about the horizontal axis.
double swivelOf(WidgetTester tester, String text) => math.asin(globalOf(tester, text).entry(2, 1));

double itemOpacity(WidgetTester tester, String text) =>
    tester.widget<Opacity>(find.ancestor(of: find.text(text), matching: find.byType(Opacity)).first).opacity;

Widget featherPage(String name, {List<int?> indexes = const <int?>[null, null, null], double height = 100}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      SizedBox(height: 60, child: Text('$name title')),
      for (int i = 0; i < indexes.length; i++)
        WinPhoneFeather(
          index: indexes[i],
          child: SizedBox(height: height, child: Text('$name $i')),
        ),
    ],
  );
}

NavigatorState navigator(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator));

Route<void> turnstile(Widget page) => WinPhoneTurnstilePageRoute<void>(builder: (_) => page);

void main() {
  const double inAngle = WinPhoneMotion.turnstileInAngle;
  const double outAngle = WinPhoneMotion.turnstileOutAngle;
  const Curve turnIn = WinPhoneMotion.turnstileInCurve;
  const Curve turnOut = WinPhoneMotion.turnstileOutCurve;

  group('turnstile feathering', () {
    testWidgets('pushing: items of the new page turn in one after another, top first', (WidgetTester tester) async {
      await pumpApp(tester, const Text('home'));
      navigator(tester).push(turnstile(featherPage('b')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 285));
      expect(itemOpacity(tester, 'b 0'), 1);
      expect(itemOpacity(tester, 'b 1'), 0, reason: 'the second item waits 40 ms, hidden, for its turn');

      await tester.pump(const Duration(milliseconds: 140));
      const double time = 0.5;
      final double page = -inAngle * (1 - turnIn.transform(time));
      expect(turnOf(tester, 'b title'), closeTo(page, 1e-6), reason: 'unmarked parts keep the page turn');
      for (int i = 0; i < 3; i++) {
        final double expected = -inAngle * (1 - turnIn.transform(delayed(time, upperDelay(i, 2, inMs))));
        expect(turnOf(tester, 'b $i'), closeTo(expected, 1e-6), reason: 'item $i');
        expect(itemOpacity(tester, 'b $i'), 1);
      }
      expect(upperDelay(1, 2, inMs), closeTo(40 / 350, 1e-12), reason: "the Toolkit's 40 ms stagger");
      expect(turnOf(tester, 'b 0'), greaterThan(turnOf(tester, 'b 1')));
      expect(turnOf(tester, 'b 1'), greaterThan(turnOf(tester, 'b 2')));

      await tester.pumpAndSettle();
      for (final Element item in find.byType(WinPhoneFeather).evaluate()) {
        final Finder transform = find.descendant(of: find.byWidget(item.widget), matching: find.byType(Transform));
        expect(tester.widget<Transform>(transform.first).transform, Matrix4.identity());
      }
      expect(itemOpacity(tester, 'b 2'), 1);
    });

    testWidgets('pushing: items of the old page turn out one after another, top first', (WidgetTester tester) async {
      await pumpApp(tester, featherPage('a'));
      navigator(tester).push(turnstile(const Text('next')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      const double time = 150 / 250;
      expect(turnOf(tester, 'a title'), closeTo(outAngle * turnOut.transform(time), 1e-6));
      for (int i = 0; i < 3; i++) {
        final double expected = outAngle * turnOut.transform(delayed(time, lowerDelay(i, 2, outMs)));
        expect(turnOf(tester, 'a $i'), closeTo(expected, 1e-6), reason: 'item $i');
        expect(itemOpacity(tester, 'a $i'), 1, reason: 'a leaving item is never hidden');
      }
      expect(lowerDelay(1, 2, outMs), closeTo(50 / 250, 1e-12), reason: "the Toolkit's 50 ms stagger");
      expect(turnOf(tester, 'a 0'), greaterThan(turnOf(tester, 'a 1')));
      await tester.pumpAndSettle();
    });

    testWidgets('popping: the top page leaves top first, then the page below returns top first', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, featherPage('a'));
      navigator(tester).push(turnstile(featherPage('b')));
      await tester.pumpAndSettle();

      navigator(tester).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      const double outgoing = 150 / 250;
      expect(turnOf(tester, 'b title'), closeTo(-inAngle * turnOut.transform(outgoing), 1e-6));
      for (int i = 0; i < 3; i++) {
        final double expected = -inAngle * turnOut.transform(delayed(outgoing, upperDelay(i, 2, outMs)));
        expect(turnOf(tester, 'b $i'), closeTo(expected, 1e-6), reason: 'item $i');
      }
      expect(turnOf(tester, 'b 0'), lessThan(turnOf(tester, 'b 1')), reason: 'the top item is further away');

      await tester.pump(const Duration(milliseconds: 135));
      expect(itemOpacity(tester, 'a 0'), 1);
      expect(itemOpacity(tester, 'a 1'), 0, reason: 'a returning item waits 50 ms, hidden, for its turn');

      await tester.pump(const Duration(milliseconds: 140));
      const double returning = 0.5;
      expect(turnOf(tester, 'a title'), closeTo(outAngle * (1 - turnIn.transform(returning)), 1e-6));
      for (int i = 0; i < 3; i++) {
        final double expected = outAngle * (1 - turnIn.transform(delayed(returning, lowerDelay(i, 2, inMs))));
        expect(turnOf(tester, 'a $i'), closeTo(expected, 1e-6), reason: 'item $i');
        expect(itemOpacity(tester, 'a $i'), 1);
      }
      expect(turnOf(tester, 'a 0'), lessThan(turnOf(tester, 'a 1')), reason: 'the top item is flatter');

      await tester.pumpAndSettle();
      expect(find.text('b 0'), findsNothing);
      expect(turnOf(tester, 'a 2'), 0);
    });

    testWidgets('indexed items go first, in index order, then the rest top to bottom', (WidgetTester tester) async {
      await pumpApp(tester, const Text('home'));
      navigator(tester).push(turnstile(featherPage('b', indexes: const <int?>[7, null, 3])));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 425));
      double expected(int step) => -inAngle * (1 - turnIn.transform(delayed(0.5, upperDelay(step, 2, inMs))));
      expect(turnOf(tester, 'b 2'), closeTo(expected(0), 1e-6));
      expect(turnOf(tester, 'b 0'), closeTo(expected(1), 1e-6));
      expect(turnOf(tester, 'b 1'), closeTo(expected(2), 1e-6));
      await tester.pumpAndSettle();
    });

    testWidgets('a long list squeezes the delays into half the phase', (WidgetTester tester) async {
      await pumpApp(tester, const Text('home'));
      navigator(tester).push(turnstile(featherPage('b', indexes: List<int?>.filled(10, null), height: 60)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 425));
      expect(upperDelay(9, 9, inMs), WinPhoneMotion.turnstileFeatherSpread);
      expect(itemOpacity(tester, 'b 9'), 0, reason: 'the last item starts halfway through the phase');
      final double expected = -inAngle * (1 - turnIn.transform(delayed(0.5, upperDelay(8, 9, inMs))));
      expect(turnOf(tester, 'b 8'), closeTo(expected, 1e-6));
      await tester.pumpAndSettle();
      expect(itemOpacity(tester, 'b 9'), 1);
    });

    testWidgets('an item turns about an axis a fifth of its width to its left, with the page perspective', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, const Text('home'));
      navigator(tester).push(turnstile(Padding(padding: const EdgeInsets.only(left: 40), child: featherPage('b'))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 425));
      final double angle = -inAngle * (1 - turnIn.transform(delayed(0.5, upperDelay(1, 2, inMs))));
      const double axis = WinPhoneMotion.turnstileFeatherCenterOfRotationX * 440;
      expect(axis, closeTo(-88, 1e-9));
      final Matrix4 expected = Matrix4.translationValues(0, 400, 0)
        ..multiply(Matrix4.identity()..setEntry(3, 2, WinPhoneMotion.perspective))
        ..multiply(Matrix4.translationValues(0, -400, 0))
        ..multiply(Matrix4.translationValues(40 + axis, 160, 0))
        ..multiply(Matrix4.rotationY(angle))
        ..multiply(Matrix4.translationValues(-axis, 0, 0));
      expect(globalOf(tester, 'b 1'), matrixMoreOrLessEquals(expected, epsilon: 1e-9));
      await tester.pumpAndSettle();
    });

    testWidgets("items scrolled out of a list's view do not take a turn", (WidgetTester tester) async {
      final ScrollController controller = ScrollController();
      addTearDown(controller.dispose);
      await pumpApp(
        tester,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 200, child: Text('a title')),
            Expanded(
              child: ListView(
                controller: controller,
                children: <Widget>[
                  for (int i = 0; i < 20; i++) WinPhoneFeather(child: SizedBox(height: 100, child: Text('a $i'))),
                ],
              ),
            ),
          ],
        ),
      );
      controller.jumpTo(450);
      await tester.pump();
      navigator(tester).push(turnstile(const Text('next')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      const double time = 150 / 250;
      expect(turnOf(tester, 'a 4'), closeTo(turnOf(tester, 'a title'), 1e-9), reason: 'the first item in view');
      final double second = outAngle * turnOut.transform(delayed(time, lowerDelay(1, 6, outMs)));
      expect(turnOf(tester, 'a 5'), closeTo(second, 1e-6), reason: 'seven items in view, 4 to 10');
      await tester.pumpAndSettle();
    });

    testWidgets('outside a turnstile route, and inside another feather, it adds nothing', (WidgetTester tester) async {
      await pumpApp(tester, const Text('home'));
      navigator(tester)
          .push(WinPhoneEntrancePageRoute<void>(builder: (_) => const WinPhoneFeather(child: Text('plain'))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final Finder plain = find.byType(WinPhoneFeather);
      expect(find.descendant(of: plain, matching: find.byType(Transform)), findsNothing);
      expect(find.descendant(of: plain, matching: find.byType(Opacity)), findsNothing);
      await tester.pumpAndSettle();

      navigator(tester).push(
        turnstile(
          const WinPhoneFeather(
            child: WinPhoneFeather(key: Key('inner'), child: Text('nested')),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 425));
      expect(find.descendant(of: find.byKey(const Key('inner')), matching: find.byType(Transform)), findsNothing);
      await tester.pumpAndSettle();
    });
  });

  group('swivel', () {
    double rad(double degrees) => degrees * math.pi / 180;
    const Curve easeOut6 = WinPhoneExponentialCurve(6, easeOut: true);

    Widget dialog(BuildContext context) => const SizedBox(height: 200, width: 480, child: Text('dialog'));

    testWidgets('a swivel route turns the message box in and out with the Toolkit\'s backward pair', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, const Center(child: Text('page')));
      navigator(tester).push(WinPhoneSwivelRoute<void>(builder: dialog));
      await tester.pump();
      expect(itemOpacity(tester, 'dialog'), 0);

      await tester.pump(const Duration(milliseconds: 100));
      expect(itemOpacity(tester, 'dialog'), 0, reason: 'BackwardIn keeps it hidden for 200 ms');
      expect(swivelOf(tester, 'dialog'), closeTo(rad(-37.5), 1e-6), reason: 'linear from -45 to -30');

      await tester.pump(const Duration(milliseconds: 175));
      expect(itemOpacity(tester, 'dialog'), 1);
      expect(swivelOf(tester, 'dialog'), closeTo(rad(-30 * (1 - easeOut6.transform(75 / 150))), 1e-6));
      expect(globalOf(tester, 'page').entry(2, 1), 0, reason: 'the page below stays still');

      await tester.pumpAndSettle();
      expect(swivelOf(tester, 'dialog'), 0);
      expect(globalOf(tester, 'dialog').getTranslation().y, 0, reason: 'the route puts the dialog at the top');
      final ModalRoute<dynamic> route = ModalRoute.of(tester.element(find.text('dialog')))!;
      expect(route.barrierColor, const Color(0x99000000));
      expect(route.opaque, isFalse);

      navigator(tester).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 125));
      expect(swivelOf(tester, 'dialog'), closeTo(rad(60 * const WinPhoneExponentialCurve(6).transform(0.5)), 1e-6));
      expect(itemOpacity(tester, 'dialog'), 1);
      await tester.pump(const Duration(milliseconds: 120));
      expect(itemOpacity(tester, 'dialog'), closeTo(0.5, 1e-6), reason: 'gone between 240 and 250 ms');
      await tester.pumpAndSettle();
      expect(find.text('dialog'), findsNothing);
    });

    testWidgets('the dim follows the light theme, and a given color wins', (WidgetTester tester) async {
      await pumpApp(tester, const Text('page'), theme: WinPhoneThemeData.light());
      navigator(tester).push(WinPhoneSwivelRoute<void>(builder: dialog));
      await tester.pumpAndSettle();
      expect(ModalRoute.of(tester.element(find.text('dialog')))!.barrierColor, const Color(0x99FFFFFF));
      navigator(tester).pop();
      await tester.pumpAndSettle();

      navigator(tester).push(WinPhoneSwivelRoute<void>(builder: dialog, barrierColor: const Color(0x44000000)));
      await tester.pumpAndSettle();
      expect(ModalRoute.of(tester.element(find.text('dialog')))!.barrierColor, const Color(0x44000000));
    });

    for (final WinPhoneSwivelMode mode in <WinPhoneSwivelMode>[
      WinPhoneSwivelMode.forward,
      WinPhoneSwivelMode.fullScreen,
    ]) {
      testWidgets('${mode.name}: in from ${mode.inDegrees} degrees, shown throughout, out to ${mode.outDegrees}', (
        WidgetTester tester,
      ) async {
        await pumpApp(tester, const Text('page'));
        navigator(tester).push(WinPhoneSwivelRoute<void>(builder: dialog, mode: mode));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1));
        expect(itemOpacity(tester, 'dialog'), 1);
        await tester.pump(const Duration(milliseconds: 174));
        expect(swivelOf(tester, 'dialog'), closeTo(rad(mode.inDegrees * (1 - easeOut6.transform(0.5))), 1e-6));
        await tester.pumpAndSettle();
        navigator(tester).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 125));
        expect(
          swivelOf(tester, 'dialog'),
          closeTo(rad(mode.outDegrees * WinPhoneExponentialCurve(mode.outExponent).transform(0.5)), 1e-6),
        );
        await tester.pumpAndSettle();
      });
    }

    testWidgets('the transition widget turns any element about its own middle', (WidgetTester tester) async {
      await pumpApp(
        tester,
        const Padding(
          padding: EdgeInsets.only(top: 300),
          child: Align(
            alignment: Alignment.topLeft,
            child: WinPhoneSwivelTransition(
              animation: AlwaysStoppedAnimation<double>(0.5),
              mode: WinPhoneSwivelMode.forward,
              child: SizedBox(width: 200, height: 100, child: Text('flyout')),
            ),
          ),
        ),
      );
      expect(swivelOf(tester, 'flyout'), closeTo(rad(-45 * (1 - easeOut6.transform(0.5))), 1e-6));
      final Offset middle = MatrixUtils.transformPoint(globalOf(tester, 'flyout'), const Offset(100, 50));
      expect(middle.dx, closeTo(100, 1e-6), reason: 'the axis stays in place');
      expect(middle.dy, closeTo(350, 1e-6));
    });
  });

  group('slide', () {
    const Curve easeOut6 = WinPhoneExponentialCurve(6, easeOut: true);
    for (final WinPhoneSlideDirection direction in WinPhoneSlideDirection.values) {
      testWidgets('slide ${direction.name}: 200 px in as it fades in, back out as it fades out', (
        WidgetTester tester,
      ) async {
        final bool side = direction == WinPhoneSlideDirection.left || direction == WinPhoneSlideDirection.right;
        expect(direction.inDuration, Duration(milliseconds: side ? 500 : 350));
        expect(direction.outDuration, Duration(milliseconds: side ? 300 : 250));
        await pumpApp(tester, const Center(child: Text('first')));
        navigator(tester).push(
          WinPhoneSlidePageRoute<void>(
            direction: direction,
            builder: (_) => const Align(alignment: Alignment.topLeft, child: Text('slid')),
          ),
        );
        await tester.pump();
        await tester.pump(direction.inDuration ~/ 2);
        Offset at() {
          final Matrix4 m = globalOf(tester, 'slid');
          return Offset(m.entry(0, 3), m.entry(1, 3));
        }

        final double p = easeOut6.transform(0.5);
        final Offset expectedIn = direction.start * (200 * (1 - p));
        expect(at().dx, closeTo(expectedIn.dx, 1e-6));
        expect(at().dy, closeTo(expectedIn.dy, 1e-6));
        expect(itemOpacity(tester, 'slid'), closeTo(p, 1e-6));

        await tester.pumpAndSettle();
        expect(at(), Offset.zero);
        expect(itemOpacity(tester, 'slid'), 1);

        navigator(tester).pop();
        await tester.pump();
        await tester.pump(direction.outDuration ~/ 2);
        final Offset expectedOut = direction.start * (200 * p);
        expect(at().dx, closeTo(expectedOut.dx, 1e-6));
        expect(at().dy, closeTo(expectedOut.dy, 1e-6));
        expect(itemOpacity(tester, 'slid'), closeTo(1 - p, 1e-6));
        await tester.pumpAndSettle();
        expect(find.text('slid'), findsNothing);
      });
    }

    testWidgets('the page below a slide stays still', (WidgetTester tester) async {
      await pumpApp(tester, const Align(alignment: Alignment.topLeft, child: Text('first')));
      navigator(tester).push(WinPhoneSlidePageRoute<void>(builder: (_) => const Text('slid')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(globalOf(tester, 'first'), Matrix4.identity());
      await tester.pumpAndSettle();
    });
  });
}
