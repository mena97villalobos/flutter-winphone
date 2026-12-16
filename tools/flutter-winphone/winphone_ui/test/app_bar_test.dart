import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

const Key _ellipsis = ValueKey<String>('winphone-app-bar-ellipsis');

void main() {
  late List<String> log;

  Widget page() {
    return WinPhonePage(
      title: 'inbox',
      body: const SizedBox.expand(),
      appBar: WinPhoneAppBar(
        buttons: <WinPhoneAppBarButton>[
          WinPhoneAppBarButton(glyph: WinPhoneGlyph.add, label: 'New', onPressed: () => log.add('new')),
          WinPhoneAppBarButton(glyph: WinPhoneGlyph.refresh, label: 'Sync', onPressed: () => log.add('sync')),
          const WinPhoneAppBarButton(glyph: WinPhoneGlyph.search, label: 'Search', onPressed: null),
        ],
        menuItems: <WinPhoneAppBarMenuItem>[
          WinPhoneAppBarMenuItem(text: 'Settings', onPressed: () => log.add('settings')),
        ],
      ),
    );
  }

  setUp(() => log = <String>[]);

  testWidgets('the collapsed bar is 72 px tall in the chrome color, with lowercase labels', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, page());
    expect(tester.getSize(find.byType(WinPhoneAppBar)).height, 72);
    expect(find.text('new'), findsOneWidget);
    expect(find.text('settings'), findsOneWidget);
    final ColoredBox bar = tester.widget<ColoredBox>(
      find.descendant(of: find.byType(WinPhoneAppBar), matching: find.byType(ColoredBox)).first,
    );
    expect(bar.color, WinPhoneThemeData.dark().chrome);
  });

  testWidgets('tapping a button calls it; a disabled one does nothing', (WidgetTester tester) async {
    await pumpApp(tester, page());
    await tester.tap(find.bySemanticsLabel('Sync'));
    await tester.tap(find.bySemanticsLabel('Search'));
    await tester.pumpAndSettle();
    expect(log, <String>['sync']);
  });

  testWidgets('the ellipsis expands the bar to show labels and the menu', (WidgetTester tester) async {
    await pumpApp(tester, page());
    await tester.tap(find.byKey(_ellipsis));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(WinPhoneAppBar)).height, greaterThan(72 + 40));

    await tester.tap(find.text('settings'));
    await tester.pumpAndSettle();
    expect(log, <String>['settings']);
    expect(tester.getSize(find.byType(WinPhoneAppBar)).height, 72);
  });

  testWidgets('a tap outside or the ellipsis again collapses it', (WidgetTester tester) async {
    await pumpApp(tester, page());
    await tester.tap(find.byKey(_ellipsis));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(240, 100));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(WinPhoneAppBar)).height, 72);

    await tester.tap(find.byKey(_ellipsis));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_ellipsis));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(WinPhoneAppBar)).height, 72);
  });

  testWidgets('the back button collapses an expanded bar and keeps the page', (WidgetTester tester) async {
    await pumpApp(tester, page());
    await tester.tap(find.byKey(_ellipsis));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(WinPhoneAppBar)).height, greaterThan(72));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(WinPhoneAppBar)).height, 72);
    expect(find.text('inbox'), findsOneWidget);
  });

  testWidgets('pressing a button changes how its circle paints; there is no tilt', (WidgetTester tester) async {
    await pumpApp(tester, page());
    final Finder circle = find.descendant(
      of: find.bySemanticsLabel('New'),
      matching: find.byWidgetPredicate((Widget w) => w is CustomPaint && w.size == const Size.square(48)),
    );
    final CustomPainter idle = tester.widget<CustomPaint>(circle).painter!;
    final TestGesture gesture = await tester.startGesture(tester.getCenter(circle));
    await tester.pump();
    expect(tester.widget<CustomPaint>(circle).painter!.shouldRepaint(idle), isTrue);
    expect(find.descendant(of: find.byType(WinPhoneAppBar), matching: find.byType(WinPhoneTilt)), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(log, <String>['new']);
  });

  testWidgets('more than four buttons is an error', (WidgetTester tester) async {
    await pumpApp(
      tester,
      WinPhoneAppBar(
        buttons: List<WinPhoneAppBarButton>.generate(
          5,
          (int i) => WinPhoneAppBarButton(glyph: WinPhoneGlyph.add, label: '$i', onPressed: () {}),
        ),
      ),
    );
    expect(tester.takeException(), isAssertionError);
  });

  Widget minimizedPage() {
    return WinPhonePage(
      body: const SizedBox.expand(),
      appBar: WinPhoneAppBar(
        mode: WinPhoneAppBarMode.minimized,
        buttons: <WinPhoneAppBarButton>[
          WinPhoneAppBarButton(glyph: WinPhoneGlyph.add, label: 'New', onPressed: () => log.add('new')),
        ],
        menuItems: <WinPhoneAppBarMenuItem>[
          WinPhoneAppBarMenuItem(text: 'Settings', onPressed: () => log.add('settings')),
        ],
      ),
    );
  }

  testWidgets('the minimized bar is a 30 px strip with only the ellipsis', (WidgetTester tester) async {
    await pumpApp(tester, minimizedPage());
    expect(tester.getSize(find.byType(WinPhoneAppBar)).height, WinPhoneAppBar.minimizedHeight);
    expect(find.bySemanticsLabel('New'), findsNothing);
    expect(find.byKey(_ellipsis), findsOneWidget);
    await tester.tapAt(const Offset(200, 800 - 15));
    await tester.pumpAndSettle();
    expect(log, isEmpty, reason: 'the hidden button does not take taps');
  });

  testWidgets('tapping the minimized strip expands the full bar, and an action collapses it', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, minimizedPage());
    await tester.tapAt(const Offset(100, 800 - 15));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(WinPhoneAppBar)).height, greaterThan(72 + 40));
    expect(find.bySemanticsLabel('New'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('New'));
    await tester.pumpAndSettle();
    expect(log, <String>['new']);
    expect(tester.getSize(find.byType(WinPhoneAppBar)).height, WinPhoneAppBar.minimizedHeight);

    await tester.tap(find.byKey(_ellipsis));
    await tester.pumpAndSettle();
    await tester.tap(find.text('settings'));
    await tester.pumpAndSettle();
    expect(log, <String>['new', 'settings']);
    expect(tester.getSize(find.byType(WinPhoneAppBar)).height, WinPhoneAppBar.minimizedHeight);
  });
}
