import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

double _opacityOf(WidgetTester tester, String header) {
  return tester.widget<Opacity>(find.ancestor(of: find.text(header), matching: find.byType(Opacity)).first).opacity;
}

Widget _pivot({ValueChanged<int>? onChanged, int initialIndex = 0}) {
  return WinPhonePivot(
    title: 'Mail',
    onChanged: onChanged,
    initialIndex: initialIndex,
    items: const <WinPhonePivotItem>[
      WinPhonePivotItem(header: 'All', child: Text('page one')),
      WinPhonePivotItem(header: 'Unread', child: Text('page two')),
      WinPhonePivotItem(header: 'Flagged', child: Text('page three')),
    ],
  );
}

void main() {
  testWidgets('shows an uppercase title and lowercase headers, the first one selected', (WidgetTester tester) async {
    await pumpApp(tester, _pivot());
    expect(find.text('MAIL'), findsOneWidget);
    expect(find.text('all'), findsOneWidget);
    expect(find.text('unread'), findsOneWidget);
    expect(find.text('page one'), findsOneWidget);
    expect(_opacityOf(tester, 'all'), 1);
    expect(_opacityOf(tester, 'unread'), 0.4);
    expect(tester.widget<Text>(find.text('all')).style!.fontSize, 72);
    expect(tester.getTopLeft(find.text('all')).dx, WinPhonePivot.inset);
  });

  testWidgets('places the title and headers as the WP8 Pivot template does', (WidgetTester tester) async {
    await pumpApp(tester, _pivot());
    expect(tester.getTopLeft(find.text('MAIL')), const Offset(24, 17));
    expect(WinPhonePivot.inset, 21);
    expect(
      tester.getTopLeft(find.text('all')).dy,
      moreOrLessEquals(tester.getBottomLeft(find.text('MAIL')).dy - 7),
      reason: "the title's -7 bottom margin",
    );
    expect(
      tester.getTopLeft(find.text('unread')).dx - tester.getTopRight(find.text('all')).dx,
      moreOrLessEquals(22),
      reason: "one header's 1 right padding plus the next one's 21",
    );
  });

  testWidgets('tapping a header moves its page and header into place', (WidgetTester tester) async {
    final List<int> changes = <int>[];
    await pumpApp(tester, _pivot(onChanged: changes.add));
    await tester.tapAt(tester.getTopLeft(find.text('unread')) + const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(changes, <int>[1]);
    expect(find.text('page two'), findsOneWidget);
    expect(_opacityOf(tester, 'unread'), 1);
    expect(_opacityOf(tester, 'all'), 0.4);
    expect(tester.getTopLeft(find.text('unread')).dx, WinPhonePivot.inset);
    expect(
      tester.getTopLeft(find.text('all')).dx,
      greaterThan(tester.getTopLeft(find.text('flagged')).dx),
      reason: 'the old header went to the end of the row',
    );
  });

  testWidgets('headers follow the content during a swipe', (WidgetTester tester) async {
    await pumpApp(tester, _pivot());
    final double before = tester.getTopLeft(find.text('unread')).dx;
    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('page one')));
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.moveBy(const Offset(-260, 0));
    await tester.pump();
    final double during = tester.getTopLeft(find.text('unread')).dx;
    expect(during, lessThan(before));
    expect(_opacityOf(tester, 'unread'), greaterThan(0.4));
    expect(_opacityOf(tester, 'all'), lessThan(1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('page two'), findsOneWidget);
  });

  testWidgets('the light theme dims unselected headers to 0.23144', (WidgetTester tester) async {
    await pumpApp(tester, _pivot(), theme: WinPhoneThemeData.light());
    expect(_opacityOf(tester, 'flagged'), 0.23144);
  });

  testWidgets('initialIndex picks the first page and its header', (WidgetTester tester) async {
    await pumpApp(tester, _pivot(initialIndex: 2));
    expect(find.text('page three'), findsOneWidget);
    expect(tester.getTopLeft(find.text('flagged')).dx, WinPhonePivot.inset);
    expect(_opacityOf(tester, 'flagged'), 1);
    expect(tester.getTopLeft(find.text('all')).dx, greaterThan(WinPhonePivot.inset), reason: 'next in the row');
  });

  testWidgets('a swipe left on the last page goes to the first, headers sliding left', (WidgetTester tester) async {
    final List<int> changes = <int>[];
    await pumpApp(tester, _pivot(initialIndex: 2, onChanged: changes.add));
    final double allBefore = tester.getTopLeft(find.text('all')).dx;
    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('page three')));
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.moveBy(const Offset(-100, 0));
    await tester.pump();
    final double allMid = tester.getTopLeft(find.text('all')).dx;
    final double flaggedMid = tester.getTopLeft(find.text('flagged')).dx;
    await gesture.moveBy(const Offset(-140, 0));
    await tester.pump();
    expect(allMid, lessThan(allBefore));
    expect(tester.getTopLeft(find.text('all')).dx, lessThan(allMid));
    expect(flaggedMid, lessThan(WinPhonePivot.inset));
    expect(tester.getTopLeft(find.text('flagged')).dx, lessThan(flaggedMid));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(changes, <int>[0]);
    expect(find.text('page one'), findsOneWidget);
    expect(tester.getTopLeft(find.text('all')).dx, WinPhonePivot.inset);
    expect(_opacityOf(tester, 'all'), 1);
    expect(_opacityOf(tester, 'flagged'), 0.4);
  });

  testWidgets('a swipe right on the first page goes to the last, its header coming in from the left', (
    WidgetTester tester,
  ) async {
    final List<int> changes = <int>[];
    await pumpApp(tester, _pivot(onChanged: changes.add));
    final double allBefore = tester.getTopLeft(find.text('all')).dx;
    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('page one')));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(100, 0));
    await tester.pump();
    final double flaggedMid = tester.getTopLeft(find.text('flagged')).dx;
    final double allMid = tester.getTopLeft(find.text('all')).dx;
    expect(flaggedMid, lessThan(WinPhonePivot.inset), reason: 'the last header enters from the left');
    expect(allMid, greaterThan(allBefore));
    await gesture.moveBy(const Offset(140, 0));
    await tester.pump();
    expect(tester.getTopLeft(find.text('flagged')).dx, greaterThan(flaggedMid));
    expect(tester.getTopLeft(find.text('all')).dx, greaterThan(allMid));
    expect(_opacityOf(tester, 'flagged'), greaterThan(0.4));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(changes, <int>[2]);
    expect(find.text('page three'), findsOneWidget);
    expect(tester.getTopLeft(find.text('flagged')).dx, WinPhonePivot.inset);
    expect(tester.getTopLeft(find.text('all')).dx, greaterThan(WinPhonePivot.inset));
  });

  testWidgets('two pages wrap both ways', (WidgetTester tester) async {
    final List<int> changes = <int>[];
    await pumpApp(
      tester,
      WinPhonePivot(
        onChanged: changes.add,
        items: const <WinPhonePivotItem>[
          WinPhonePivotItem(header: 'one', child: Text('first page')),
          WinPhonePivotItem(header: 'two', child: Text('second page')),
        ],
      ),
    );
    await tester.drag(find.text('first page'), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('second page'), findsOneWidget);
    expect(tester.getTopLeft(find.text('two')).dx, WinPhonePivot.inset);
    await tester.drag(find.text('second page'), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('first page'), findsOneWidget);
    await tester.drag(find.text('first page'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(changes, <int>[1, 0, 1]);
    expect(tester.getTopLeft(find.text('two')).dx, WinPhonePivot.inset);
  });

  testWidgets('a single page does not swipe', (WidgetTester tester) async {
    await pumpApp(
      tester,
      // ignore: prefer_const_constructors, the items assert cannot run in a constant.
      WinPhonePivot(
        items: const <WinPhonePivotItem>[WinPhonePivotItem(header: 'only', child: Text('the page'))],
      ),
    );
    await tester.drag(find.text('the page'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('the page')).dx, 12);
    expect(tester.getTopLeft(find.text('only')).dx, WinPhonePivot.inset);
  });

  testWidgets('dropping pages keeps the selection in range', (WidgetTester tester) async {
    late StateSetter setOuter;
    int count = 3;
    const List<String> names = <String>['page one', 'page two', 'page three'];
    await pumpApp(
      tester,
      StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          setOuter = setState;
          return WinPhonePivot(
            initialIndex: count - 1,
            items: <WinPhonePivotItem>[
              for (int i = 0; i < count; i++) WinPhonePivotItem(header: 'h$i', child: Text(names[i])),
            ],
          );
        },
      ),
    );
    expect(find.text('page three'), findsOneWidget);
    setOuter(() => count = 2);
    await tester.pumpAndSettle();
    expect(find.text('page two').hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(find.text('h1')).dx, WinPhonePivot.inset);
  });

  testWidgets('with short headers, the header that wraps slides out at one end as it comes in at the other', (
    WidgetTester tester,
  ) async {
    await pumpApp(
      tester,
      WinPhonePivot(
        items: const <WinPhonePivotItem>[
          WinPhonePivotItem(header: 'a', child: Text('page one')),
          WinPhonePivotItem(header: 'b', child: Text('page two')),
          WinPhonePivotItem(header: 'c', child: Text('page three')),
        ],
      ),
    );
    final Finder copyOfA = find.byKey(const ValueKey<String>('winphone-pivot-copy-0'));
    expect(copyOfA, findsNothing, reason: 'no copy at rest');
    final double cAtRest = tester.getTopLeft(find.text('c')).dx;
    expect(cAtRest + tester.getSize(find.text('c')).width, lessThan(480), reason: 'the row fits on screen');

    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('page one')));
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.moveBy(const Offset(-200, 0));
    await tester.pump();
    final double aMid = tester.getTopLeft(find.text('a')).dx;
    expect(aMid, lessThan(WinPhonePivot.inset));
    expect(copyOfA, findsOneWidget);
    final double copyMid = tester.getTopLeft(copyOfA).dx;
    expect(copyMid, greaterThan(tester.getTopLeft(find.text('c')).dx), reason: 'after c, at the end of the row');
    final double fade = tester.widget<Opacity>(find.descendant(of: copyOfA, matching: find.byType(Opacity))).opacity;
    expect(fade, greaterThan(0));
    expect(fade, lessThan(1));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('page two'), findsOneWidget);
    expect(copyOfA, findsNothing);
    final double aAtEnd = tester.getTopLeft(find.text('a')).dx;
    expect(copyMid, greaterThan(aAtEnd), reason: 'the copy slides left to where a rests');
    expect(aAtEnd, greaterThan(tester.getTopLeft(find.text('c')).dx));
  });

  testWidgets('with short headers, a right swipe brings the last header in from the left as its copy fades out', (
    WidgetTester tester,
  ) async {
    await pumpApp(
      tester,
      WinPhonePivot(
        items: const <WinPhonePivotItem>[
          WinPhonePivotItem(header: 'a', child: Text('page one')),
          WinPhonePivotItem(header: 'b', child: Text('page two')),
          WinPhonePivotItem(header: 'c', child: Text('page three')),
        ],
      ),
    );
    final Finder copyOfC = find.byKey(const ValueKey<String>('winphone-pivot-copy-2'));
    final double cAtRest = tester.getTopLeft(find.text('c')).dx;
    double fadeOf(Finder copy) =>
        tester.widget<Opacity>(find.descendant(of: copy, matching: find.byType(Opacity))).opacity;

    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('page one')));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(100, 0));
    await tester.pump();
    expect(tester.getTopLeft(find.text('c')).dx, lessThan(WinPhonePivot.inset), reason: 'c comes in from the left');
    expect(copyOfC, findsOneWidget);
    final double copyEarly = tester.getTopLeft(copyOfC).dx;
    expect(copyEarly, greaterThan(cAtRest), reason: 'the copy leaves from where c rested');
    expect(copyEarly, greaterThan(tester.getTopLeft(find.text('b')).dx));
    final double fadeEarly = fadeOf(copyOfC);

    await gesture.moveBy(const Offset(160, 0));
    await tester.pump();
    expect(tester.getTopLeft(copyOfC).dx, greaterThan(copyEarly), reason: 'the copy moves right');
    expect(fadeOf(copyOfC), lessThan(fadeEarly), reason: 'and fades as it goes');

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('page three'), findsOneWidget);
    expect(copyOfC, findsNothing);
    expect(tester.getTopLeft(find.text('c')).dx, lessThan(tester.getTopLeft(find.text('a')).dx));
  });
}
