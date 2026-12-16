import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

class _Host extends StatefulWidget {
  const _Host({this.enabled = true});

  final bool enabled;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  bool value = false;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: WinPhoneToggleSwitch(
        header: 'Wi-Fi',
        value: value,
        onChanged: widget.enabled ? (bool v) => setState(() => value = v) : null,
      ),
    );
  }
}

void main() {
  testWidgets('tapping switches it on and off', (WidgetTester tester) async {
    await pumpApp(tester, const _Host());
    expect(find.text('Wi-Fi'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
    await tester.tap(find.byType(WinPhoneToggleSwitch));
    await tester.pumpAndSettle();
    expect(find.text('On'), findsOneWidget);
    await tester.tap(find.byType(WinPhoneToggleSwitch));
    await tester.pumpAndSettle();
    expect(find.text('Off'), findsOneWidget);
  });

  testWidgets('dragging the thumb right switches it on', (WidgetTester tester) async {
    await pumpApp(tester, const _Host());
    final Finder switchPaint = find.descendant(
      of: find.byType(WinPhoneToggleSwitch),
      matching: find.byWidgetPredicate((Widget w) => w is CustomPaint && w.size == const Size(89, 38)),
    );
    await tester.drag(switchPaint, const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(find.text('On'), findsOneWidget);
  });

  testWidgets('a null onChanged disables it and dims it to 0.3', (WidgetTester tester) async {
    await pumpApp(tester, const _Host(enabled: false));
    await tester.tap(find.byType(WinPhoneToggleSwitch));
    await tester.pumpAndSettle();
    expect(find.text('Off'), findsOneWidget);
    final Opacity dim = tester.widget<Opacity>(
      find.ancestor(of: find.text('Off'), matching: find.byType(Opacity)).first,
    );
    expect(dim.opacity, 0.3);
  });

  testWidgets("follows the Toolkit's template: margins, text and a 50 ms move", (WidgetTester tester) async {
    await pumpApp(tester, const _Host());
    final Rect control = tester.getRect(find.byType(WinPhoneToggleSwitch));
    expect(tester.getTopLeft(find.text('Wi-Fi')), Offset(control.left + 11, control.top + 5));
    final Text label = tester.widget<Text>(find.text('Off'));
    expect(label.style!.fontSize, WinPhoneFontSize.large);
    expect(label.style!.fontWeight, WinPhoneFontWeight.light);
    expect(tester.getTopLeft(find.text('Off')).dx, control.left + 11);
    expect(tester.getTopLeft(find.text('Off')).dy, moreOrLessEquals(tester.getBottomLeft(find.text('Wi-Fi')).dy + 1));
    final Rect track = tester.getRect(
      find.byWidgetPredicate((Widget w) => w is CustomPaint && w.size == const Size(89, 38)),
    );
    expect(track.right, control.right - 12);
    expect(control.bottom - track.bottom, moreOrLessEquals(42));
    expect(tester.getBottomLeft(find.text('Off')).dy - track.bottom, moreOrLessEquals(7), reason: 'the -7 margin');
    expect(WinPhoneMotion.toggleDuration, const Duration(milliseconds: 50));
    expect(
      WinPhoneMotion.toggleCurve.transform(0.2),
      closeTo(1 - (math.exp(15 * 0.8) - 1) / (math.exp(15) - 1), 1e-12),
    );
  });

  testWidgets('pressing it tilts', (WidgetTester tester) async {
    await pumpApp(tester, const _Host());
    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('Off')));
    await tester.pump();
    expect(transformUnder(tester, find.byType(WinPhoneTilt)), isNot(Matrix4.identity()));
    await gesture.up();
    await tester.pumpAndSettle();
  });
}
