import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';
import 'package:winphone_ui_gallery/main.dart';

void main() {
  testWidgets('the gallery opens on the pivot, switches theme and opens the controls page', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(480, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GalleryApp());
    expect(find.text('WINPHONE_UI GALLERY'), findsOneWidget);
    expect(find.text('samples'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('theme'));
    await tester.pumpAndSettle();
    expect(WinPhoneTheme.of(tester.element(find.text('samples'))).isDark, isFalse);

    await tester.tap(find.text('controls').first);
    await tester.pumpAndSettle();
    expect(find.text('remember me'), findsOneWidget);
    await tester.tap(find.text('remember me'));
    await tester.enterText(find.byType(EditableText), 'ada');
    await tester.tap(find.text('save').first);
    await tester.pumpAndSettle();
    expect(find.text('saved "ada"'), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('entrance'));
    await tester.pumpAndSettle();
    expect(find.text('go back'), findsOneWidget);
  });

  testWidgets('the type and accents pages build, and an accent tile changes the accent', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(480, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GalleryApp());
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('title1, 72.0'), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('cyan *'), findsOneWidget);
    await tester.tap(find.text('lime'));
    await tester.pumpAndSettle();
    expect(WinPhoneTheme.of(tester.element(find.text('lime *'))).accent, WinPhoneAccent.lime.color);
  });
}
