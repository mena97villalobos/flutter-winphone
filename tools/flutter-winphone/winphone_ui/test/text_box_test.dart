import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

Border _border(WidgetTester tester) {
  final Container container = tester.widget<Container>(
    find.descendant(of: find.byType(WinPhoneTextBox), matching: find.byType(Container)),
  );
  return (container.decoration! as BoxDecoration).border! as Border;
}

void main() {
  testWidgets('typing calls onChanged and hides the placeholder', (WidgetTester tester) async {
    String? changed;
    await pumpApp(
      tester,
      Column(
        children: <Widget>[
          WinPhoneTextBox(header: 'Name', placeholder: 'your name', onChanged: (String v) => changed = v),
        ],
      ),
    );
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('your name'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'ada');
    await tester.pump();
    expect(changed, 'ada');
    expect(find.text('your name'), findsNothing);
  });

  testWidgets('tapping focuses it and turns the border to the accent', (WidgetTester tester) async {
    final WinPhoneThemeData theme = WinPhoneThemeData.dark(accent: WinPhoneAccent.lime.color);
    final FocusNode focus = FocusNode();
    addTearDown(focus.dispose);
    await pumpApp(
      tester,
      Column(children: <Widget>[WinPhoneTextBox(focusNode: focus)]),
      theme: theme,
    );
    expect(_border(tester).top.color, theme.textBox);
    expect(_border(tester).top.width, 3);

    await tester.tap(find.byType(EditableText));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    expect(_border(tester).top.color, theme.accent);
  });

  testWidgets('pressing an unfocused box tilts it', (WidgetTester tester) async {
    await pumpApp(tester, const Column(children: <Widget>[WinPhoneTextBox()]));
    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.byType(EditableText)));
    await tester.pump();
    expect(transformUnder(tester, find.byType(WinPhoneTilt)), isNot(Matrix4.identity()));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a disabled box takes no input', (WidgetTester tester) async {
    await pumpApp(tester, const Column(children: <Widget>[WinPhoneTextBox(enabled: false)]));
    expect(tester.widget<EditableText>(find.byType(EditableText)).readOnly, isTrue);
    expect(_border(tester).top.color, WinPhoneThemeData.dark().disabled);
  });

  testWidgets('a read-only box keeps the box color and greys its text', (WidgetTester tester) async {
    final WinPhoneThemeData theme = WinPhoneThemeData.dark();
    final TextEditingController controller = TextEditingController(text: 'fixed');
    addTearDown(controller.dispose);
    await pumpApp(
      tester,
      Column(children: <Widget>[WinPhoneTextBox(controller: controller, readOnly: true)]),
      theme: theme,
    );
    final Container container = tester.widget<Container>(
      find.descendant(of: find.byType(WinPhoneTextBox), matching: find.byType(Container)),
    );
    expect((container.decoration! as BoxDecoration).color, theme.textBox);
    expect(_border(tester).top.color, theme.textBox);
    expect(tester.widget<EditableText>(find.byType(EditableText)).style.color, theme.textBoxReadOnly);
  });

  testWidgets('the sizes are the WP8 TextBox template', (WidgetTester tester) async {
    await pumpApp(tester, const Column(children: <Widget>[WinPhoneTextBox()]));
    final Rect outer = tester.getRect(find.byType(WinPhoneTextBox));
    final Rect box = tester.getRect(
      find.descendant(of: find.byType(WinPhoneTextBox), matching: find.byType(Container)),
    );
    expect(box.left - outer.left, 12);
    expect(box.top - outer.top, 12);
    expect(outer.right - box.right, 12);
    expect(outer.bottom - box.bottom, 12);
    final Rect text = tester.getRect(find.byType(EditableText));
    expect(text.left - box.left, 3 + 3, reason: 'border 3, padding 2, inner margin 1');
    expect(text.top - box.top, 3 + 4, reason: 'border 3, padding 2, inner margin 2');
    expect(tester.widget<EditableText>(find.byType(EditableText)).style.fontSize, WinPhoneFontSize.mediumLarge);
  });
}
