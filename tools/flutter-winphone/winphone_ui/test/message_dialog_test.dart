import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

void main() {
  testWidgets('the title is Semibold 32 and the body 20 on the chrome color', (WidgetTester tester) async {
    await pumpApp(
      tester,
      WinPhoneMessageDialog(
        title: 'delete?',
        content: const Text('The message goes for good.'),
        actions: <Widget>[WinPhoneButton(onPressed: () {}, child: const Text('ok'))],
      ),
      theme: WinPhoneThemeData.light(),
    );
    final Text title = tester.widget<Text>(find.text('delete?'));
    expect(title.style!.fontSize, 32);
    expect(title.style!.fontWeight, WinPhoneFontWeight.semibold);
    final RichText body = tester.widget<RichText>(
      find.descendant(of: find.text('The message goes for good.'), matching: find.byType(RichText)),
    );
    expect(body.text.style!.fontSize, 20);
    expect(
      tester
          .widget<ColoredBox>(
            find.descendant(of: find.byType(WinPhoneMessageDialog), matching: find.byType(ColoredBox)).first,
          )
          .color,
      const Color(0xFFDDDDDD),
    );
  });

  testWidgets('one button sits at the left; several share the width', (WidgetTester tester) async {
    await pumpApp(
      tester,
      WinPhoneMessageDialog(
        actions: <Widget>[WinPhoneButton(onPressed: () {}, child: const Text('ok'))],
      ),
    );
    expect(tester.getTopLeft(find.byType(WinPhoneButton)).dx, 12);
    expect(tester.getSize(find.byType(WinPhoneButton)).width, lessThan(200));

    await pumpApp(
      tester,
      WinPhoneMessageDialog(
        actions: <Widget>[
          WinPhoneButton(onPressed: () {}, child: const Text('ok')),
          WinPhoneButton(onPressed: () {}, child: const Text('cancel')),
        ],
      ),
    );
    final Rect ok = tester.getRect(find.widgetWithText(WinPhoneButton, 'ok'));
    final Rect cancel = tester.getRect(find.widgetWithText(WinPhoneButton, 'cancel'));
    expect(ok.width, cancel.width);
    expect(ok.left, 12);
    expect(cancel.right, 480 - 12);
  });

  testWidgets('showWinPhoneMessageDialog swivels in over a 60 percent dim and returns the result', (
    WidgetTester tester,
  ) async {
    String? result;
    await pumpApp(
      tester,
      Builder(
        builder: (BuildContext context) => WinPhoneButton(
          onPressed: () async {
            result = await showWinPhoneMessageDialog<String>(
              context,
              title: 'sign out?',
              content: const Text('You can sign in again later.'),
              actions: (BuildContext context) => <Widget>[
                WinPhoneButton(onPressed: () => Navigator.of(context).pop('yes'), child: const Text('sign out')),
                WinPhoneButton(onPressed: () => Navigator.of(context).pop('no'), child: const Text('cancel')),
              ],
            );
          },
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(WinPhoneSwivelTransition), findsOneWidget);
    expect(find.text('sign out?'), findsOneWidget);
    final ModalBarrier barrier = tester.widget<ModalBarrier>(find.byType(ModalBarrier).last);
    expect(barrier.color, const Color(0x99000000));
    await tester.tap(find.text('sign out'));
    await tester.pumpAndSettle();
    expect(result, 'yes');
    expect(find.text('sign out?'), findsNothing);
  });
}
