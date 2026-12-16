import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

const Key _body = Key('body');
const Key _ellipsis = ValueKey<String>('winphone-app-bar-ellipsis');

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  required Size physical,
  double ratio = 1,
  double keyboard = 0,
}) async {
  tester.view.physicalSize = physical;
  tester.view.devicePixelRatio = ratio;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(WinPhoneApp(debugShowCheckedModeBanner: false, home: home));
}

Widget _page({WinPhoneAppBarMode mode = WinPhoneAppBarMode.standard, List<String>? log}) {
  return WinPhonePage(
    title: 'page',
    body: const SizedBox.expand(key: _body),
    appBar: WinPhoneAppBar(
      mode: mode,
      buttons: <WinPhoneAppBarButton>[
        WinPhoneAppBarButton(glyph: WinPhoneGlyph.check, label: 'ok', onPressed: () => log?.add('ok')),
        WinPhoneAppBarButton(glyph: WinPhoneGlyph.close, label: 'cancel', onPressed: () => log?.add('cancel')),
      ],
      menuItems: <WinPhoneAppBarMenuItem>[WinPhoneAppBarMenuItem(text: 'Help', onPressed: () => log?.add('help'))],
    ),
  );
}

/// Where the part of the page that the keyboard leaves visible ends.
Offset _visibleBottomRight(WidgetTester tester) =>
    tester.getBottomRight(find.descendant(of: find.byType(WinPhonePage), matching: find.byType(SingleChildScrollView)));

void _expectSize(Size actual, double width, double height) {
  expect(actual.width, moreOrLessEquals(width, epsilon: 0.01));
  expect(actual.height, moreOrLessEquals(height, epsilon: 0.01));
}

// The 920's view is 341.33 logical pixels on its short side; the design space is 480.
const double _scale920 = (768 / 2.25) / 480;

void main() {
  group('portrait, minimized bar', () {
    testWidgets('the content stops above the 30 px strip', (WidgetTester tester) async {
      await _pump(tester, _page(mode: WinPhoneAppBarMode.minimized), physical: const Size(480, 800));
      expect(tester.getBottomLeft(find.byKey(_body)).dy, 800 - WinPhoneAppBar.minimizedHeight);
      expect(tester.getTopLeft(find.byType(WinPhoneAppBar)).dy, 800 - WinPhoneAppBar.minimizedHeight);
    });

    testWidgets('a keyboard shorter than 72 but taller than the strip ends the visible page', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _page(mode: WinPhoneAppBarMode.minimized), physical: const Size(480, 800), keyboard: 50);
      expect(_visibleBottomRight(tester).dy, 750);
    });

    testWidgets('a tall keyboard ends the visible page, and the page keeps its height under it', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _page(mode: WinPhoneAppBarMode.minimized), physical: const Size(480, 800), keyboard: 300);
      expect(_visibleBottomRight(tester).dy, 500);
      expect(tester.getBottomLeft(find.byKey(_body)).dy, 800 - WinPhoneAppBar.minimizedHeight);
    });

    testWidgets('on the 920 a short keyboard ends the visible page too', (WidgetTester tester) async {
      // 100 of 1280 pixels is 62.5 design pixels: between the strip and a full bar.
      await _pump(
        tester,
        _page(mode: WinPhoneAppBarMode.minimized),
        physical: const Size(768, 1280),
        ratio: 2.25,
        keyboard: 100,
      );
      expect(_visibleBottomRight(tester).dy, moreOrLessEquals((1280 - 100) / 2.25, epsilon: 0.01));
    });

    testWidgets('a standard bar still keeps 72 px with the same keyboard', (WidgetTester tester) async {
      await _pump(tester, _page(), physical: const Size(480, 800), keyboard: 50);
      expect(tester.getBottomLeft(find.byKey(_body)).dy, 800 - WinPhoneThemeData.appBarHeight);
    });
  });

  group('landscape', () {
    testWidgets('the bar is a 72 px column down the right edge and the content stops beside it', (
      WidgetTester tester,
    ) async {
      await _pump(tester, _page(), physical: const Size(800, 480));
      expect(tester.getSize(find.byType(WinPhoneAppBar)), const Size(72, 480));
      expect(tester.getTopLeft(find.byType(WinPhoneAppBar)), const Offset(800 - 72, 0));
      expect(tester.getBottomRight(find.byKey(_body)), const Offset(800 - 72 - 12, 480));
    });

    testWidgets('a minimized bar is full size in landscape', (WidgetTester tester) async {
      await _pump(tester, _page(mode: WinPhoneAppBarMode.minimized), physical: const Size(800, 480));
      expect(tester.getSize(find.byType(WinPhoneAppBar)), const Size(72, 480));
      expect(find.bySemanticsLabel('ok'), findsOneWidget);
      expect(tester.getBottomRight(find.byKey(_body)).dx, 800 - 72 - 12);
    });

    testWidgets('buttons stack in the column and the menu slides out toward the page', (WidgetTester tester) async {
      final List<String> log = <String>[];
      await _pump(tester, _page(log: log), physical: const Size(800, 480));
      final Offset ok = tester.getCenter(find.bySemanticsLabel('ok'));
      final Offset cancel = tester.getCenter(find.bySemanticsLabel('cancel'));
      expect(ok.dx, moreOrLessEquals(800 - 36));
      expect(cancel.dx, moreOrLessEquals(800 - 36));
      expect(cancel.dy, greaterThan(ok.dy));
      expect(find.text('help').hitTestable(), findsNothing);

      await tester.tap(find.byKey(_ellipsis));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(WinPhoneAppBar)).width, greaterThan(72));
      expect(tester.getTopRight(find.text('help')).dx, lessThan(800 - 72));
      await tester.tap(find.text('help'));
      await tester.pumpAndSettle();
      expect(log, <String>['help']);
      expect(tester.getSize(find.byType(WinPhoneAppBar)).width, 72);

      await tester.tap(find.bySemanticsLabel('cancel'));
      await tester.pumpAndSettle();
      expect(log, <String>['help', 'cancel']);
    });

    testWidgets('the keyboard ends the visible page and the side bar keeps its width', (WidgetTester tester) async {
      await _pump(tester, _page(), physical: const Size(800, 480), keyboard: 200);
      expect(_visibleBottomRight(tester), const Offset(800 - 72, 280));
      expect(tester.getSize(find.byType(WinPhoneAppBar)).width, 72);
    });

    testWidgets('a focused box low on the page pans the page, title and all, above the keyboard', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        WinPhonePage(
          title: 'controls',
          body: const Column(
            children: <Widget>[
              Spacer(),
              WinPhoneTextBox(header: 'Name'),
            ],
          ),
          appBar: WinPhoneAppBar(
            buttons: <WinPhoneAppBarButton>[
              WinPhoneAppBarButton(glyph: WinPhoneGlyph.check, label: 'ok', onPressed: () {}),
            ],
          ),
        ),
        physical: const Size(800, 480),
      );
      final double titleTop = tester.getTopLeft(find.text('controls')).dy;
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.byType(EditableText)).dy, lessThanOrEqualTo(480 - 250));
      expect(tester.getTopLeft(find.text('controls')).dy, lessThan(titleTop));
      expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isTrue);

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('controls')).dy, titleTop);
    });

    testWidgets('portrait at the same size puts the bar back at the bottom', (WidgetTester tester) async {
      await _pump(tester, _page(), physical: const Size(480, 800));
      expect(tester.getSize(find.byType(WinPhoneAppBar)).width, 480);
      expect(tester.getBottomRight(find.byKey(_body)), const Offset(480 - 12, 800 - 72));
    });

    testWidgets('on the 920 in landscape the design space is 800 x 480 and the bar is on the side', (
      WidgetTester tester,
    ) async {
      final List<String> log = <String>[];
      await _pump(tester, _page(log: log), physical: const Size(1280, 768), ratio: 2.25);
      _expectSize(MediaQuery.sizeOf(tester.element(find.byKey(_body))), 800, 480);
      _expectSize(tester.getSize(find.byType(WinPhoneAppBar)), 72, 480);
      expect(tester.getTopLeft(find.byType(WinPhoneAppBar)).dx, moreOrLessEquals((800 - 72) * _scale920));
      final Offset bodyEnd = tester.getBottomRight(find.byKey(_body));
      expect(bodyEnd.dx, moreOrLessEquals((800 - 72 - 12) * _scale920, epsilon: 0.01));
      expect(bodyEnd.dy, moreOrLessEquals(768 / 2.25, epsilon: 0.01));
      await tester.tap(find.bySemanticsLabel('ok'));
      await tester.pumpAndSettle();
      expect(log, <String>['ok']);
    });

    testWidgets('on the 920 in portrait the bar is at the bottom', (WidgetTester tester) async {
      await _pump(tester, _page(), physical: const Size(768, 1280), ratio: 2.25);
      _expectSize(tester.getSize(find.byType(WinPhoneAppBar)), 480, 72);
      expect(tester.getBottomLeft(find.byKey(_body)).dy, moreOrLessEquals((800 - 72) * _scale920, epsilon: 0.01));
    });
  });
  testWidgets('the title panel and content follow the WP8 project template', (WidgetTester tester) async {
    await _pump(
      tester,
      const WinPhonePage(
        appTitle: 'app',
        title: 'page',
        body: SizedBox.expand(key: _body),
      ),
      physical: const Size(480, 800),
    );
    expect(tester.getTopLeft(find.text('APP')), const Offset(24, 17));
    final Offset title = tester.getTopLeft(find.text('page'));
    expect(title.dx, 21, reason: "the panel's 12 plus the title's 9");
    expect(title.dy, moreOrLessEquals(tester.getBottomLeft(find.text('APP')).dy - 7), reason: 'the -7 top margin');
    final Offset body = tester.getTopLeft(find.byKey(_body));
    expect(body.dx, 12);
    expect(body.dy, moreOrLessEquals(tester.getBottomLeft(find.text('page')).dy + 28));
  });
}
