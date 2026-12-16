import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';
import 'package:winphone_ui_gallery/nav_demo.dart';

void main() {
  testWidgets('the navigation demo opens the pivot, panorama and hub', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(480, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const WinPhoneApp(debugShowCheckedModeBanner: false, home: NavDemoPage()));
    final NavigatorState navigator = tester.state<NavigatorState>(find.byType(Navigator));

    await tester.tap(find.text('pivot'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Swipe left to wrap to the first page.'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('panorama'));
    await tester.pumpAndSettle();
    expect(find.text('gallery'), findsOneWidget);
    expect(tester.getSize(find.byType(WinPhoneAppBar)).height, WinPhoneAppBar.minimizedHeight);
    navigator.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('hub'));
    await tester.pumpAndSettle();
    expect(find.text('people'), findsOneWidget);
    expect(find.text('RECENT'), findsOneWidget);
  });
}
