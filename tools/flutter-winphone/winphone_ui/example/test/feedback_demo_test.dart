import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';
import 'package:winphone_ui_gallery/feedback_demo.dart';

void main() {
  testWidgets('the feedback demo steps the bar, runs the dots and answers a dialog', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(480, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FeedbackDemoApp());

    expect(find.text('downloading 30%'), findsOneWidget);
    await tester.tap(find.text('step'));
    await tester.pump();
    expect(find.text('downloading 40%'), findsOneWidget);

    await tester.tap(find.text('start dots'));
    await tester.pump();
    expect(find.byType(WinPhoneProgressDots), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('stop dots'));
    await tester.pump();
    expect(find.byType(WinPhoneProgressDots), findsNothing);

    await tester.tap(find.text('ask'));
    await tester.pumpAndSettle();
    expect(find.text('delete this message?'), findsOneWidget);
    await tester.tap(find.text('delete'));
    await tester.pumpAndSettle();
    expect(find.text('delete this message?'), findsNothing);
    expect(find.byWidgetPredicate((Widget w) => w is WinPhoneListItem && w.subtitle == 'delete'), findsOneWidget);
  });
}
