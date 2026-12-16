import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

// The Lumia 920 under Windows 10 Mobile: 768 x 1280 pixels at a pixel ratio of 2.25.
Future<void> pumpOn920(WidgetTester tester, Widget home, {double? designWidth = 480, double keyboard = 0}) async {
  tester.view.physicalSize = const Size(768, 1280);
  tester.view.devicePixelRatio = 2.25;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(WinPhoneApp(debugShowCheckedModeBanner: false, designWidth: designWidth, home: home));
}

const Key body = Key('body');

void main() {
  testWidgets('pages see the 480-wide design space at a ratio of 1.6', (WidgetTester tester) async {
    late MediaQueryData media;
    await pumpOn920(
      tester,
      Builder(
        builder: (BuildContext context) {
          media = MediaQuery.of(context);
          return const SizedBox.expand(key: body);
        },
      ),
    );
    expect(media.size.width, moreOrLessEquals(480));
    expect(media.size.height, moreOrLessEquals(800));
    expect(media.devicePixelRatio, moreOrLessEquals(1.6));
    expect(tester.getSize(find.byKey(body)).width, moreOrLessEquals(480));
    expect(tester.getSize(find.byKey(body)).height, moreOrLessEquals(800));
    // On screen the page still fills the 341-wide view.
    expect(tester.getBottomRight(find.byKey(body)).dx, moreOrLessEquals(768 / 2.25));
  });

  testWidgets('a null design width keeps the screen\'s own pixels', (WidgetTester tester) async {
    await pumpOn920(tester, const SizedBox.expand(key: body), designWidth: null);
    expect(tester.getSize(find.byKey(body)).width, moreOrLessEquals(768 / 2.25));
  });

  testWidgets('taps reach controls through the scale', (WidgetTester tester) async {
    int presses = 0;
    await pumpOn920(
      tester,
      Center(
        child: WinPhoneButton(onPressed: () => presses++, child: const Text('go')),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(presses, 1);
  });

  testWidgets('taps reach the bottom-right corner of the screen', (WidgetTester tester) async {
    int presses = 0;
    await pumpOn920(
      tester,
      Align(
        alignment: Alignment.bottomRight,
        child: WinPhoneButton(onPressed: () => presses++, child: const Text('corner')),
      ),
    );
    await tester.tap(find.text('corner'));
    await tester.pumpAndSettle();
    expect(presses, 1);
  });

  testWidgets('a pivot changes page on a swipe', (WidgetTester tester) async {
    await pumpOn920(
      tester,
      WinPhonePivot(
        title: 'app',
        items: const <WinPhonePivotItem>[
          WinPhonePivotItem(header: 'one', child: Text('first page')),
          WinPhonePivotItem(header: 'two', child: Text('second page')),
        ],
      ),
    );
    await tester.flingFrom(const Offset(320, 400), const Offset(-280, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text('second page').hitTestable(), findsOneWidget);
  });

  testWidgets('the visible page stops at the keyboard', (WidgetTester tester) async {
    await pumpOn920(
      tester,
      WinPhonePage(
        title: 'page',
        body: const SizedBox.expand(key: body),
        appBar: WinPhoneAppBar(
          buttons: <WinPhoneAppBarButton>[
            WinPhoneAppBarButton(glyph: WinPhoneGlyph.check, label: 'ok', onPressed: () {}),
          ],
        ),
      ),
      keyboard: 612,
    );
    // 612 of 1280 pixels: the visible page ends at pixel 668, 296.9 view pixels down.
    final Finder visible = find.descendant(of: find.byType(WinPhonePage), matching: find.byType(SingleChildScrollView));
    expect(tester.getBottomLeft(visible).dy, moreOrLessEquals((1280 - 612) / 2.25, epsilon: 0.01));
  });

  testWidgets('without a keyboard the content stops above the app bar', (WidgetTester tester) async {
    await pumpOn920(
      tester,
      WinPhonePage(
        title: 'page',
        body: const SizedBox.expand(key: body),
        appBar: WinPhoneAppBar(
          buttons: <WinPhoneAppBarButton>[
            WinPhoneAppBarButton(glyph: WinPhoneGlyph.check, label: 'ok', onPressed: () {}),
          ],
        ),
      ),
    );
    final double scale = (768 / 2.25) / 480;
    expect(
      tester.getBottomLeft(find.byKey(body)).dy,
      moreOrLessEquals((800 - WinPhoneThemeData.appBarHeight) * scale, epsilon: 0.01),
    );
  });
}
