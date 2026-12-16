import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/src/native_background.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

const Key _background = Key('background');
const MethodChannel _channel = MethodChannel('winphone/background', JSONMethodCodec());

Widget _panorama(String text) {
  return WinPhonePanorama(
    title: 'gallery',
    nativeBackground: 'assets/bg.jpg',
    background: const ColoredBox(key: _background, color: Color(0xFF202020)),
    sections: <WinPhonePanoramaSection>[
      WinPhonePanoramaSection(header: 'one', child: Text(text)),
      const WinPhonePanoramaSection(header: 'two', child: Text('second section')),
    ],
  );
}

/// Answers the runner's calls as the phone does, with a 1600 x 1280 image.
List<MethodCall> _fakeRunner(WidgetTester tester) {
  final List<MethodCall> calls = <MethodCall>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (MethodCall call) async {
    calls.add(call);
    return call.method == 'set' ? <int>[1600, 1280] : null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null));
  return calls;
}

Rect? _lastPlace(List<MethodCall> calls) {
  for (final MethodCall call in calls.reversed) {
    if (call.method == 'clear') {
      return null;
    }
    if (call.method == 'place') {
      final List<double> v = <double>[for (final Object? n in call.arguments as List<Object?>) (n! as num).toDouble()];
      return Rect.fromLTWH(v[0], v[1], v[2], v[3]);
    }
  }
  return null;
}

Future<void> _push(WidgetTester tester, Widget page) async {
  Navigator.of(tester.element(find.text('first section'))).push(WinPhoneTurnstilePageRoute<void>(builder: (_) => page));
  await tester.pump();
}

void main() {
  test('the cover rect fills the box and keeps the image centred', () {
    final Rect rect = winPhoneCoverRect(const Size(1600, 1280), const Rect.fromLTWH(-10, 20, 600, 800));
    expect(rect.height, 800);
    expect(rect.width, 1000);
    expect(rect.center, const Offset(290, 420));
    expect(winPhoneCoverRect(const Size(100, 100), const Rect.fromLTWH(0, 0, 400, 200)).size, const Size(400, 400));
  });

  testWidgets('without a runner the panorama draws its own background', (WidgetTester tester) async {
    await pumpApp(tester, _panorama('first section'));
    await tester.pump();
    expect(find.byKey(_background), findsOneWidget);
    expect(find.byType(WinPhoneClearBox), findsNothing);
  });

  testWidgets('once the runner has the image, the panorama places it, clears its area and pans it', (
    WidgetTester tester,
  ) async {
    final List<MethodCall> calls = _fakeRunner(tester);
    await pumpApp(tester, _panorama('first section'));
    await tester.pumpAndSettle();
    expect(calls.first.method, 'set');
    expect(calls.first.arguments, <String, Object>{'asset': 'assets/bg.jpg'});
    expect(find.byKey(_background), findsNothing);
    expect(find.byType(WinPhoneClearBox), findsOneWidget);
    final Rect start = _lastPlace(calls)!;
    expect(start.height, greaterThanOrEqualTo(tester.getSize(find.byType(WinPhoneClearBox)).height));

    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('first section')));
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.moveBy(const Offset(-160, 0));
    await tester.pump();
    expect(_lastPlace(calls)!.left, lessThan(start.left));
    expect(_lastPlace(calls)!.size, start.size);
    await gesture.up();
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(calls.last.method, 'clear');
  });

  testWidgets('a page pushed over the panorama closes the hole until it is popped', (WidgetTester tester) async {
    _fakeRunner(tester);
    await pumpApp(tester, _panorama('first section'));
    await tester.pumpAndSettle();
    expect(find.byType(WinPhoneClearBox), findsOneWidget);

    await _push(tester, const Center(child: Text('next page')));
    expect(find.byType(WinPhoneClearBox), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(WinPhoneClearBox, skipOffstage: false), findsNothing);

    Navigator.of(tester.element(find.text('next page'))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(WinPhoneClearBox), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(WinPhoneClearBox), findsOneWidget);
  });

  testWidgets('popping a second panorama leaves the first one its image', (WidgetTester tester) async {
    final List<MethodCall> calls = _fakeRunner(tester);
    await pumpApp(tester, _panorama('first section'));
    await tester.pumpAndSettle();

    await _push(tester, _panorama('other panorama'));
    await tester.pumpAndSettle();
    expect(find.byType(WinPhoneClearBox), findsOneWidget);

    Navigator.of(tester.element(find.text('other panorama'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('other panorama'), findsNothing);
    expect(find.byType(WinPhoneClearBox), findsOneWidget);
    expect(_lastPlace(calls), isNotNull);
    expect(
      calls.lastIndexWhere((MethodCall c) => c.method == 'set'),
      greaterThan(calls.lastIndexWhere((MethodCall c) => c.method == 'clear')),
    );
  });

  testWidgets('the image follows the panorama when a scroll moves it without a rebuild', (WidgetTester tester) async {
    final List<MethodCall> calls = _fakeRunner(tester);
    final ScrollController scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pumpApp(
      tester,
      SingleChildScrollView(
        controller: scroll,
        child: SizedBox(height: 1000, child: _panorama('first section')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(WinPhoneClearBox), findsOneWidget);
    final Rect before = _lastPlace(calls)!;

    scroll.jumpTo(60);
    await tester.pump();
    await tester.pump();
    final Rect after = _lastPlace(calls)!;
    expect(after.top, moreOrLessEquals(before.top - 60));
    expect(after.left, before.left);
    expect(after.size, before.size);
  });

  testWidgets('a hub with a native background clears its area once the runner has the image', (
    WidgetTester tester,
  ) async {
    final List<MethodCall> calls = _fakeRunner(tester);
    await pumpApp(
      tester,
      WinPhoneHub(
        header: 'hub',
        nativeBackground: 'assets/bg.jpg',
        background: const ColoredBox(key: _background, color: Color(0xFF202020)),
        sections: const <WinPhonePanoramaSection>[
          WinPhonePanoramaSection(header: 'one', child: Text('first section')),
          WinPhonePanoramaSection(header: 'two', child: Text('second section')),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(calls.first.method, 'set');
    expect(find.byType(WinPhoneClearBox), findsOneWidget);
    expect(_lastPlace(calls), isNotNull);
  });

  testWidgets('a new screen size places the image again', (WidgetTester tester) async {
    final List<MethodCall> calls = _fakeRunner(tester);
    await pumpApp(tester, _panorama('first section'));
    await tester.pumpAndSettle();
    final Rect portrait = _lastPlace(calls)!;

    tester.view.physicalSize = const Size(800, 480);
    await tester.pumpAndSettle();
    expect(find.byType(WinPhoneClearBox), findsOneWidget);
    final Rect landscape = _lastPlace(calls)!;
    expect(landscape, isNot(portrait));
    expect(landscape.height, greaterThanOrEqualTo(tester.getSize(find.byType(WinPhoneClearBox)).height));
  });
}
