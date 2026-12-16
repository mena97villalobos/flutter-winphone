import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui_gallery/motion_demo.dart';

void main() {
  testWidgets('the motion demo opens each transition and comes back', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(480, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MotionDemoApp());

    await tester.tap(find.text('feathered turnstile'));
    await tester.pumpAndSettle();
    expect(find.text('item 2'), findsOneWidget);
    await tester.tap(find.text('item 1'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('swivel'));
    await tester.pumpAndSettle();
    expect(find.text('ok'), findsOneWidget);
    await tester.tap(find.text('ok'));
    await tester.pumpAndSettle();
    expect(find.text('ok'), findsNothing);

    for (final String direction in <String>['up', 'down', 'left', 'right']) {
      await tester.tap(find.text('slide $direction'));
      await tester.pumpAndSettle();
      expect(find.text('go back'), findsOneWidget);
      await tester.tap(find.text('go back'));
      await tester.pumpAndSettle();
    }
    expect(find.text('motion'), findsOneWidget);
  });
}
