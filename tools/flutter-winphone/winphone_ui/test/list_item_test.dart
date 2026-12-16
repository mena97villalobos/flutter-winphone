import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

void main() {
  testWidgets('tapping calls onTap, and the title uses the ExtraLarge style', (WidgetTester tester) async {
    int taps = 0;
    await pumpApp(
      tester,
      ListView(
        children: <Widget>[WinPhoneListItem(title: 'inbox', subtitle: '3 new', onTap: () => taps++)],
      ),
    );
    expect(tester.widget<Text>(find.text('inbox')).style!.fontSize, WinPhoneFontSize.extraLarge);
    expect(tester.widget<Text>(find.text('3 new')).style!.color, WinPhoneThemeData.dark().subtle);
    await tester.tap(find.text('3 new'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('pressing tilts it without any color change', (WidgetTester tester) async {
    await pumpApp(
      tester,
      ListView(
        children: <Widget>[WinPhoneListItem(title: 'inbox', onTap: () {})],
      ),
    );
    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('inbox')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(transformUnder(tester, find.byType(WinPhoneTilt)), isNot(Matrix4.identity()));
    expect(
      find
          .byType(ColoredBox)
          .evaluate()
          .where((Element e) => e.findAncestorWidgetOfExactType<WinPhoneListItem>() != null),
      isEmpty,
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a disabled item is drawn at 0.4 opacity and ignores taps', (WidgetTester tester) async {
    int taps = 0;
    await pumpApp(
      tester,
      ListView(
        children: <Widget>[WinPhoneListItem(title: 'archive', enabled: false, onTap: () => taps++)],
      ),
    );
    expect(
      tester.widget<Opacity>(find.ancestor(of: find.text('archive'), matching: find.byType(Opacity)).first).opacity,
      0.4,
    );
    await tester.tap(find.text('archive'));
    await tester.pumpAndSettle();
    expect(taps, 0);
  });
  testWidgets('the layout is the WP8 data-bound item template', (WidgetTester tester) async {
    await pumpApp(
      tester,
      ListView(
        children: <Widget>[WinPhoneListItem(title: 'inbox', subtitle: '3 new', onTap: () {})],
      ),
    );
    final Rect item = tester.getRect(find.byType(WinPhoneListItem));
    final Rect title = tester.getRect(find.text('inbox'));
    final Rect subtitle = tester.getRect(find.text('3 new'));
    expect(title.left - item.left, 12);
    expect(subtitle.left - item.left, 12);
    expect(subtitle.top, moreOrLessEquals(title.bottom - 6), reason: 'the -6 top margin');
    expect(item.bottom - subtitle.bottom, moreOrLessEquals(17));
  });

  testWidgets('lifting a finger after the item was removed does nothing', (WidgetTester tester) async {
    bool shown = true;
    late StateSetter setOuter;
    await pumpApp(
      tester,
      StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          setOuter = setState;
          return ListView(
            children: <Widget>[if (shown) WinPhoneListItem(title: 'mark', onTap: () {})],
          );
        },
      ),
    );
    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('mark')));
    await tester.pump(const Duration(milliseconds: 600));
    setOuter(() => shown = false);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a rich subtitle starts in the subtle style and can mark words', (WidgetTester tester) async {
    final WinPhoneThemeData theme = WinPhoneThemeData.light(accent: WinPhoneAccent.red.color);
    await pumpApp(
      tester,
      ListView(
        children: <Widget>[
          WinPhoneListItem(
            title: 'mail',
            subtitleSpan: TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: 'Anna',
                  style: TextStyle(color: theme.accent),
                ),
                const TextSpan(text: ' lunch tomorrow?'),
              ],
            ),
          ),
        ],
      ),
      theme: theme,
    );
    final RichText text = tester.widget<RichText>(
      find.byWidgetPredicate((Widget w) => w is RichText && w.text.toPlainText() == 'Anna lunch tomorrow?'),
    );
    expect(text.text.style!.color, const Color(0x99000000));
    final TextSpan inner = (text.text as TextSpan).children!.single as TextSpan;
    expect((inner.children!.first as TextSpan).style!.color, WinPhoneAccent.red.color);
  });

  test('subtitle and subtitleSpan cannot both be given', () {
    expect(
      () => WinPhoneListItem(
        title: 'x',
        subtitle: 'a',
        subtitleSpan: const TextSpan(text: 'b'),
      ),
      throwsAssertionError,
    );
  });
}
