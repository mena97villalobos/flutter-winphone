import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

BoxDecoration _decoration(WidgetTester tester) {
  final Container container = tester.widget<Container>(
    find.descendant(of: find.byType(WinPhoneButton), matching: find.byType(Container)),
  );
  return container.decoration! as BoxDecoration;
}

void main() {
  testWidgets('tapping calls onPressed', (WidgetTester tester) async {
    int taps = 0;
    await pumpApp(
      tester,
      Center(
        child: WinPhoneButton(onPressed: () => taps++, child: const Text('save')),
      ),
    );
    await tester.tap(find.text('save'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('idle it is a 3 px foreground outline; pressed it fills with the accent and tilts', (
    WidgetTester tester,
  ) async {
    final WinPhoneThemeData theme = WinPhoneThemeData.dark(accent: WinPhoneAccent.orange.color);
    await pumpApp(
      tester,
      Center(
        child: WinPhoneButton(onPressed: () {}, child: const Text('go')),
      ),
      theme: theme,
    );
    BoxDecoration decoration = _decoration(tester);
    expect(decoration.color, isNull);
    expect((decoration.border! as Border).top.width, 3);
    expect((decoration.border! as Border).top.color, theme.foreground);

    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('go')));
    await tester.pump();
    decoration = _decoration(tester);
    expect(decoration.color, theme.accent);
    final DefaultTextStyle label = tester.widget<DefaultTextStyle>(
      find.ancestor(of: find.text('go'), matching: find.byType(DefaultTextStyle)).first,
    );
    expect(label.style.color, theme.pressedForeground);
    expect(transformUnder(tester, find.byType(WinPhoneTilt)), isNot(Matrix4.identity()));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_decoration(tester).color, isNull);
  });

  testWidgets('a null onPressed disables it', (WidgetTester tester) async {
    await pumpApp(tester, const Center(child: WinPhoneButton(onPressed: null, child: Text('off'))));
    final BoxDecoration decoration = _decoration(tester);
    expect((decoration.border! as Border).top.color, WinPhoneThemeData.dark().disabled);
    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('off')));
    await tester.pump();
    expect(_decoration(tester).color, isNull);
    await gesture.up();
  });
}
