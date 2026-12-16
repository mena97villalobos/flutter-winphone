import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

const Key _background = Key('background');

const List<WinPhonePanoramaSection> _sections = <WinPhonePanoramaSection>[
  WinPhonePanoramaSection(header: 'one', child: Text('first section')),
  WinPhonePanoramaSection(header: 'two', child: Text('second section')),
  WinPhonePanoramaSection(header: 'three', child: Text('third section')),
];

Widget _panorama({int initialIndex = 0, ValueChanged<int>? onChanged, double? backgroundWidth}) {
  return WinPhonePanorama(
    title: 'gallery',
    background: const ColoredBox(key: _background, color: Color(0xFF202020)),
    backgroundWidth: backgroundWidth,
    sections: _sections,
    initialIndex: initialIndex,
    onChanged: onChanged,
  );
}

double _x(WidgetTester tester, Finder finder) => tester.getTopLeft(finder).dx;

// The WP8 Panorama's rate for a layer of this width, with three 432 px sections on a 480 px screen.
double _rate(double layerWidth) => WinPhonePanorama.layerRate(layerWidth, 480, 432 * 3);

double _titleRate(WidgetTester tester, String title) => _rate(tester.getSize(find.text(title)).width + 0.625 * 480);

void main() {
  group('WinPhonePanorama', () {
    testWidgets('lays out the WP8 template: title, section titles and a peeking next section', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, _panorama());
      final Text title = tester.widget<Text>(find.text('gallery'));
      expect(title.style!.fontSize, 170);
      expect(title.style!.fontWeight, WinPhoneFontWeight.light);
      expect(title.style!.letterSpacing, moreOrLessEquals(-5.95));
      expect(tester.getTopLeft(find.text('gallery')), const Offset(10, -34));
      final double titleBottom = tester.getBottomLeft(find.text('gallery')).dy;

      final Text header = tester.widget<Text>(find.text('one'));
      expect(header.style!.fontSize, 66);
      expect(header.style!.letterSpacing, moreOrLessEquals(-2.31));
      expect(header.style!.fontWeight, WinPhoneFontWeight.semilight);
      expect(tester.getTopLeft(find.text('one')).dx, 24, reason: "the section's 12 plus the title's 12");
      expect(tester.getTopLeft(find.text('one')).dy, moreOrLessEquals(titleBottom - 2));

      expect(_x(tester, find.text('first section')), 12);
      expect(
        tester.getTopLeft(find.text('first section')).dy,
        moreOrLessEquals(tester.getBottomLeft(find.text('one')).dy + 38),
      );
      expect(_x(tester, find.text('second section')), WinPhonePanorama.sectionWidth + 12);
      expect(find.text('third section'), findsNothing);

      final Size background = tester.getSize(find.byKey(_background));
      expect(
        background.width,
        432 * 3,
        reason: 'with no width given, as wide as the sections, as WP8 laid out a gradient',
      );
      expect(background.height, 800);
    });

    test('the layer rate is the WP8 Panorama formula', () {
      expect(WinPhonePanorama.layerRate(1024, 480, 432 * 5), moreOrLessEquals(640 / 2160));
      expect(WinPhonePanorama.layerRate(480, 480, 432 * 5), moreOrLessEquals(96 / 2160));
      expect(
        WinPhonePanorama.layerRate(300, 480, 432),
        moreOrLessEquals(96 / 480),
        reason: 'both widths floor at the screen',
      );
    });

    testWidgets('a given background width sets the layer width and its speed', (WidgetTester tester) async {
      await pumpApp(tester, _panorama(backgroundWidth: 1024));
      expect(tester.getSize(find.byKey(_background)).width, 1024);
      final double before = _x(tester, find.byKey(_background));
      final double content = _x(tester, find.text('first section'));
      final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('first section')));
      await gesture.moveBy(const Offset(-40, 0));
      await gesture.moveBy(const Offset(-120, 0));
      await tester.pump();
      final double contentMoved = content - _x(tester, find.text('first section'));
      expect((before - _x(tester, find.byKey(_background))) / contentMoved, moreOrLessEquals(_rate(1024)));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a narrow background is widened to cover the screen at the last section', (WidgetTester tester) async {
      await pumpApp(tester, _panorama(backgroundWidth: 480, initialIndex: 2));
      expect(tester.getSize(find.byKey(_background)).width, moreOrLessEquals(480 + _rate(480) * 432 * 2));
      expect(tester.getTopRight(find.byKey(_background)).dx, moreOrLessEquals(480));
    });

    testWidgets('the background and title move at their WP8 rates, section titles with their sections', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, _panorama());
      final List<Finder> layers = <Finder>[
        find.byKey(_background),
        find.text('gallery'),
        find.text('one'),
        find.text('first section'),
      ];
      final List<double> before = <double>[for (final Finder f in layers) _x(tester, f)];
      final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('first section')));
      await gesture.moveBy(const Offset(-40, 0));
      await gesture.moveBy(const Offset(-120, 0));
      await tester.pump();
      final List<double> moved = <double>[for (int i = 0; i < layers.length; i++) before[i] - _x(tester, layers[i])];
      expect(moved[3], greaterThan(0));
      expect(moved[0] / moved[3], moreOrLessEquals(_rate(432 * 3)));
      expect(moved[1] / moved[3], moreOrLessEquals(_titleRate(tester, 'gallery')));
      expect(moved[2], moreOrLessEquals(moved[3]));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a swipe right on the first section wraps to the last', (WidgetTester tester) async {
      final List<int> changes = <int>[];
      await pumpApp(tester, _panorama(onChanged: changes.add));
      await tester.drag(find.text('first section'), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(changes, <int>[2]);
      expect(_x(tester, find.text('third section')), 12);
      expect(_x(tester, find.text('three')), 24);
    });

    testWidgets('a new screen size lays the sections out again', (WidgetTester tester) async {
      await pumpApp(tester, _panorama(initialIndex: 1));
      tester.view.physicalSize = const Size(800, 480);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_x(tester, find.text('second section')), 12);
    });

    testWidgets('a swipe left on the last section wraps to the first, and the slow layers slide back smoothly', (
      WidgetTester tester,
    ) async {
      final List<int> changes = <int>[];
      await pumpApp(tester, _panorama(initialIndex: 2, onChanged: changes.add));
      final double titleAtEnd = _x(tester, find.text('gallery'));
      expect(titleAtEnd, moreOrLessEquals(10 - _titleRate(tester, 'gallery') * 432 * 2));

      final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('third section')));
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      double title = _x(tester, find.text('gallery'));
      double background = _x(tester, find.byKey(_background));
      for (int i = 0; i < 12; i++) {
        await gesture.moveBy(const Offset(-20, 0));
        await tester.pump();
        final double nextTitle = _x(tester, find.text('gallery'));
        final double nextBackground = _x(tester, find.byKey(_background));
        expect(nextTitle - title, inInclusiveRange(0, 45), reason: 'the title slides back without a jump');
        expect(nextBackground - background, inInclusiveRange(0, 45));
        title = nextTitle;
        background = nextBackground;
      }
      expect(title, greaterThan(titleAtEnd));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(changes, <int>[0]);
      expect(_x(tester, find.text('first section')), 12);
      expect(_x(tester, find.text('gallery')), moreOrLessEquals(10));
      expect(_x(tester, find.byKey(_background)), moreOrLessEquals(0));
    });

    testWidgets('a section scrolls vertically inside the panorama', (WidgetTester tester) async {
      await pumpApp(
        tester,
        WinPhonePanorama(
          sections: <WinPhonePanoramaSection>[
            WinPhonePanoramaSection(
              header: 'list',
              child: ListView(
                children: <Widget>[for (int i = 0; i < 40; i++) SizedBox(height: 60, child: Text('row $i'))],
              ),
            ),
            const WinPhonePanoramaSection(header: 'other', child: SizedBox.expand()),
          ],
        ),
      );
      final double before = tester.getTopLeft(find.text('row 1')).dy;
      await tester.drag(find.text('row 1'), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('row 5')).dy, lessThan(before + 4 * 60));
    });

    test('more than five sections is an error', () {
      expect(
        () => WinPhonePanorama(
          sections: List<WinPhonePanoramaSection>.generate(
            6,
            (int i) => WinPhonePanoramaSection(header: '$i', child: const SizedBox()),
          ),
        ),
        throwsAssertionError,
      );
    });
  });

  group('WinPhoneHub', () {
    Widget hub({ValueChanged<int>? onChanged}) {
      return WinPhoneHub(
        header: 'hub',
        background: const ColoredBox(key: _background, color: Color(0xFF202020)),
        sections: const <WinPhonePanoramaSection>[
          WinPhonePanoramaSection(header: 'RECENT', child: Text('first section')),
          WinPhonePanoramaSection(header: 'PLACES', child: Text('second section')),
          WinPhonePanoramaSection(header: 'PEOPLE', child: Text('third section')),
        ],
        onChanged: onChanged,
      );
    }

    testWidgets('uses the WP8.1 hub header and section title metrics, times 1.25', (WidgetTester tester) async {
      await pumpApp(tester, hub());
      final Text header = tester.widget<Text>(find.text('hub'));
      expect(header.style!.fontSize, 97.5);
      expect(header.style!.fontWeight, WinPhoneFontWeight.light);
      expect(header.style!.letterSpacing, moreOrLessEquals(-2.145));
      expect(tester.getTopLeft(find.text('hub')), const Offset(18.75, 1.25));

      final Text section = tester.widget<Text>(find.text('RECENT'));
      expect(section.style!.fontSize, 23.75);
      expect(section.style!.fontWeight, WinPhoneFontWeight.semibold);
      expect(section.style!.letterSpacing, moreOrLessEquals(-0.2375));
      final double headerBottom = tester.getBottomLeft(find.text('hub')).dy;
      final Offset sectionTitle = tester.getTopLeft(find.text('RECENT'));
      expect(sectionTitle.dx, moreOrLessEquals(22.5));
      expect(sectionTitle.dy, moreOrLessEquals(headerBottom + 6.25));
      expect(tester.getTopLeft(find.text('first section')).dx, 23.75);
      expect(
        tester.getTopLeft(find.text('first section')).dy,
        moreOrLessEquals(tester.getBottomLeft(find.text('RECENT')).dy + 39.375),
      );
    });

    testWidgets('section titles move with their section and the header moves slower', (WidgetTester tester) async {
      await pumpApp(tester, hub());
      final double header = _x(tester, find.text('hub'));
      final double sectionTitle = _x(tester, find.text('RECENT'));
      final double content = _x(tester, find.text('first section'));
      final double background = _x(tester, find.byKey(_background));
      final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('first section')));
      await gesture.moveBy(const Offset(-40, 0));
      await gesture.moveBy(const Offset(-120, 0));
      await tester.pump();
      final double contentMoved = content - _x(tester, find.text('first section'));
      expect(contentMoved, greaterThan(0));
      expect(sectionTitle - _x(tester, find.text('RECENT')), moreOrLessEquals(contentMoved));
      expect(header - _x(tester, find.text('hub')), moreOrLessEquals(contentMoved * _titleRate(tester, 'hub')));
      expect(background - _x(tester, find.byKey(_background)), moreOrLessEquals(contentMoved * _rate(432 * 3)));
      await gesture.up();
    });

    testWidgets('a pan stops where it is let go, with no snap', (WidgetTester tester) async {
      await pumpApp(tester, hub());
      final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('first section')));
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump(const Duration(milliseconds: 500));
      final double held = _x(tester, find.text('first section'));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_x(tester, find.text('first section')), moreOrLessEquals(held, epsilon: 1));
      expect(held, lessThan(23.75 - 40));
    });

    testWidgets('a hub of two sections does not wrap', (WidgetTester tester) async {
      final List<int> changes = <int>[];
      await pumpApp(
        tester,
        WinPhoneHub(
          header: 'hub',
          sections: const <WinPhonePanoramaSection>[
            WinPhonePanoramaSection(header: 'RECENT', child: Text('first section')),
            WinPhonePanoramaSection(header: 'PLACES', child: Text('second section')),
          ],
          onChanged: changes.add,
        ),
      );
      await tester.drag(find.text('first section'), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(_x(tester, find.text('first section')), 23.75, reason: 'nothing before the first section');
      await tester.drag(find.text('first section'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.text('second section'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('second section'), findsOneWidget);
      expect(changes.contains(0), isFalse, reason: 'never back to the first by going forward');
    });

    testWidgets('a swipe right on the first section wraps to the last', (WidgetTester tester) async {
      final List<int> changes = <int>[];
      await pumpApp(tester, hub(onChanged: changes.add));
      await tester.drag(find.text('first section'), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(changes.first, 2);
      expect(find.text('third section'), findsOneWidget);
    });
  });
}
