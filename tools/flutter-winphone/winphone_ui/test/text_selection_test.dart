import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

const String _text = 'hello world wide';

/// Answers flutter/platform's clipboard calls the way the phone's runner does.
class _Clipboard {
  String? text;

  Future<Object?> handle(MethodCall call) async {
    switch (call.method) {
      case 'Clipboard.setData':
        text = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      case 'Clipboard.getData':
        return <String, Object?>{'text': text};
      case 'Clipboard.hasStrings':
        return <String, bool>{'value': text?.isNotEmpty ?? false};
    }
    return null;
  }
}

_Clipboard _mockClipboard({String? text}) {
  final _Clipboard clipboard = _Clipboard()..text = text;
  final TestDefaultBinaryMessenger messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, clipboard.handle);
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return clipboard;
}

Widget _box(TextEditingController controller) => Column(children: <Widget>[WinPhoneTextBox(controller: controller)]);

TextEditingController _controller() {
  final TextEditingController controller = TextEditingController(text: _text);
  addTearDown(controller.dispose);
  return controller;
}

/// The global position of the caret before [offset], a little inside the line.
Offset _textPosition(WidgetTester tester, int offset) {
  final editable = tester.state<EditableTextState>(find.byType(EditableText)).renderEditable;
  final List<TextSelectionPoint> points = editable.getEndpointsForSelection(TextSelection.collapsed(offset: offset));
  return editable.localToGlobal(points.first.point + Offset(0, -editable.preferredLineHeight / 2));
}

Finder get _handles => find.byWidgetPredicate(
  (Widget widget) => widget is CustomPaint && widget.painter.runtimeType.toString() == '_HandlePainter',
);

Finder get _menuBox =>
    find.descendant(of: find.byType(WinPhoneTextSelectionToolbar), matching: find.byType(DecoratedBox)).first;

/// The point a finger grabs a handle at: the middle of its visible circle.
Offset _grab(WidgetTester tester, Finder handle) =>
    tester.getTopLeft(handle) +
    const Offset(WinPhoneTextSelectionControls.handleTouchSize / 2, WinPhoneTextSelectionControls.handleDiameter / 2);

Future<void> _longPressWord(WidgetTester tester) async {
  await tester.longPressAt(_textPosition(tester, 8));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a long press selects a word and shows two handles and the menu', (WidgetTester tester) async {
    _mockClipboard();
    final TextEditingController controller = _controller();
    await pumpApp(tester, _box(controller));

    await _longPressWord(tester);
    expect(controller.selection, const TextSelection(baseOffset: 6, extentOffset: 11));
    expect(_handles, findsNWidgets(2));
    expect(find.text('cut'), findsOneWidget);
    expect(find.text('copy'), findsOneWidget);
    expect(find.text('select all'), findsOneWidget);
    // The clipboard is empty.
    expect(find.text('paste'), findsNothing);

    expect(tester.getRect(_menuBox).isEmpty, isFalse);
  });

  testWidgets('the menu is a page-colored box with a foreground border, above the word', (WidgetTester tester) async {
    _mockClipboard();
    final WinPhoneThemeData theme = WinPhoneThemeData.light(accent: WinPhoneAccent.red.color);
    final TextEditingController controller = _controller();
    await pumpApp(
      tester,
      Column(
        children: <Widget>[
          const SizedBox(height: 300),
          WinPhoneTextBox(controller: controller),
        ],
      ),
      theme: theme,
    );

    await _longPressWord(tester);
    final DecoratedBox box = tester.widget<DecoratedBox>(_menuBox);
    final BoxDecoration decoration = box.decoration as BoxDecoration;
    expect(decoration.color, theme.background);
    expect((decoration.border! as Border).top.color, theme.foreground);
    expect((decoration.border! as Border).top.width, WinPhoneThemeData.borderThickness);
    expect(decoration.borderRadius, isNull);

    final Rect menu = tester.getRect(_menuBox);
    expect(menu.bottom, lessThanOrEqualTo(_textPosition(tester, 8).dy));
    expect(menu.width, greaterThanOrEqualTo(WinPhoneTextSelectionToolbar.minWidth));
  });

  testWidgets('a double tap selects a word', (WidgetTester tester) async {
    _mockClipboard();
    final TextEditingController controller = _controller();
    await pumpApp(tester, _box(controller));

    final Offset at = _textPosition(tester, 13);
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(controller.selection, const TextSelection(baseOffset: 12, extentOffset: 16));
    expect(_handles, findsNWidgets(2));
    expect(find.text('copy'), findsOneWidget);
  });

  testWidgets('dragging the end handle moves the end of the selection', (WidgetTester tester) async {
    _mockClipboard();
    final TextEditingController controller = _controller();
    await pumpApp(tester, _box(controller));
    await _longPressWord(tester);

    final Finder end = _handles.last;
    final Offset from = _grab(tester, end);
    final double dx = _textPosition(tester, 16).dx - _textPosition(tester, 11).dx;
    final TestGesture gesture = await tester.startGesture(from);
    await tester.pump();
    await gesture.moveBy(Offset(dx / 2, 0));
    await tester.pump();
    await gesture.moveBy(Offset(dx / 2, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.selection, const TextSelection(baseOffset: 6, extentOffset: 16));
  });

  testWidgets('dragging the start handle moves the start of the selection', (WidgetTester tester) async {
    _mockClipboard();
    final TextEditingController controller = _controller();
    await pumpApp(tester, _box(controller));
    await _longPressWord(tester);

    final Offset from = _grab(tester, _handles.first);
    final double dx = _textPosition(tester, 0).dx - _textPosition(tester, 6).dx;
    final TestGesture gesture = await tester.startGesture(from);
    await tester.pump();
    await gesture.moveBy(Offset(dx / 2, 0));
    await tester.pump();
    await gesture.moveBy(Offset(dx / 2, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.selection.start, 0);
    expect(controller.selection.end, 11);
  });

  testWidgets('a tap shows one caret handle, and dragging it moves the caret', (WidgetTester tester) async {
    _mockClipboard();
    final TextEditingController controller = _controller();
    await pumpApp(tester, _box(controller));

    await tester.tapAt(_textPosition(tester, 2));
    await tester.pumpAndSettle();
    expect(controller.selection.isCollapsed, isTrue);
    expect(_handles, findsOneWidget);

    final Offset from = _grab(tester, _handles);
    final double dx = _textPosition(tester, 14).dx - _textPosition(tester, controller.selection.baseOffset).dx;
    final TestGesture gesture = await tester.startGesture(from);
    await tester.pump();
    await gesture.moveBy(Offset(dx / 2, 0));
    await tester.pump();
    await gesture.moveBy(Offset(dx / 2, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.selection, const TextSelection.collapsed(offset: 14));
  });

  testWidgets('copy puts the word on the clipboard', (WidgetTester tester) async {
    final _Clipboard clipboard = _mockClipboard();
    final TextEditingController controller = _controller();
    await pumpApp(tester, _box(controller));
    await _longPressWord(tester);

    await tester.tap(find.text('copy'));
    await tester.pumpAndSettle();
    expect(clipboard.text, 'world');
    expect(controller.text, _text);
    expect(find.text('copy'), findsNothing);
  });

  testWidgets('cut puts the word on the clipboard and removes it', (WidgetTester tester) async {
    final _Clipboard clipboard = _mockClipboard();
    final TextEditingController controller = _controller();
    await pumpApp(tester, _box(controller));
    await _longPressWord(tester);

    await tester.tap(find.text('cut'));
    await tester.pumpAndSettle();
    expect(clipboard.text, 'world');
    expect(controller.text, 'hello  wide');
    expect(controller.selection, const TextSelection.collapsed(offset: 6));
  });

  testWidgets('paste replaces the selected word with the clipboard', (WidgetTester tester) async {
    _mockClipboard(text: 'there');
    final TextEditingController controller = _controller();
    await pumpApp(tester, _box(controller));
    await _longPressWord(tester);

    await tester.tap(find.text('paste'));
    await tester.pumpAndSettle();
    expect(controller.text, 'hello there wide');
    expect(controller.selection, const TextSelection.collapsed(offset: 11));
  });

  testWidgets('tapping the caret handle opens a menu with paste and select all', (WidgetTester tester) async {
    _mockClipboard(text: 'big ');
    final TextEditingController controller = _controller();
    await pumpApp(tester, _box(controller));
    await tester.tapAt(_textPosition(tester, 12));
    await tester.pumpAndSettle();
    expect(controller.selection, const TextSelection.collapsed(offset: 12));
    expect(find.text('paste'), findsNothing);

    await tester.tapAt(_grab(tester, _handles));
    await tester.pumpAndSettle();
    expect(find.text('cut'), findsNothing);
    expect(find.text('copy'), findsNothing);
    expect(find.text('select all'), findsOneWidget);

    await tester.tap(find.text('paste'));
    await tester.pumpAndSettle();
    expect(controller.text, 'hello world big wide');
    expect(controller.selection, const TextSelection.collapsed(offset: 16));
  });

  testWidgets('select all selects the whole text and leaves cut and copy', (WidgetTester tester) async {
    _mockClipboard();
    final TextEditingController controller = _controller();
    await pumpApp(tester, _box(controller));
    await _longPressWord(tester);

    await tester.tap(find.text('select all'));
    await tester.pumpAndSettle();
    expect(controller.selection, const TextSelection(baseOffset: 0, extentOffset: _text.length));
    expect(find.text('select all'), findsNothing);
    expect(find.text('copy'), findsOneWidget);
    expect(_handles, findsNWidgets(2));
  });

  testWidgets('a pressed menu item fills with the accent', (WidgetTester tester) async {
    _mockClipboard();
    final WinPhoneThemeData theme = WinPhoneThemeData.dark(accent: WinPhoneAccent.lime.color);
    final TextEditingController controller = _controller();
    await pumpApp(tester, _box(controller), theme: theme);
    await _longPressWord(tester);

    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('copy')));
    await tester.pump();
    final ColoredBox fill = tester.widget<ColoredBox>(
      find.ancestor(of: find.text('copy'), matching: find.byType(ColoredBox)).first,
    );
    expect(fill.color, theme.accent);
    expect(tester.widget<Text>(find.text('copy')).style!.color, theme.pressedForeground);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a null contextMenuBuilder keeps the handles but shows no menu', (WidgetTester tester) async {
    _mockClipboard();
    final TextEditingController controller = _controller();
    await pumpApp(
      tester,
      Column(children: <Widget>[WinPhoneTextBox(controller: controller, contextMenuBuilder: null)]),
    );
    await _longPressWord(tester);
    expect(controller.selection, const TextSelection(baseOffset: 6, extentOffset: 11));
    expect(_handles, findsNWidgets(2));
    expect(find.byType(WinPhoneTextSelectionToolbar), findsNothing);
  });

  testWidgets('a disabled box shows no handles or menu', (WidgetTester tester) async {
    _mockClipboard();
    final TextEditingController controller = _controller();
    await pumpApp(tester, Column(children: <Widget>[WinPhoneTextBox(controller: controller, enabled: false)]));
    await _longPressWord(tester);
    expect(controller.selection.isCollapsed || !controller.selection.isValid, isTrue);
    expect(_handles, findsNothing);
    expect(find.byType(WinPhoneTextSelectionToolbar), findsNothing);
  });

  group('on a Lumia 920, scaled to the 480-wide space', () {
    Future<void> pumpOn920(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(768, 1280);
      tester.view.devicePixelRatio = 2.25;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(WinPhoneApp(debugShowCheckedModeBanner: false, home: home));
    }

    for (final (String name, double move) in <(String, double)>[('in place', 0), ('1 px away', 1)]) {
      testWidgets('a long press released $name keeps the word selected', (WidgetTester tester) async {
        _mockClipboard();
        final TextEditingController controller = _controller();
        await pumpOn920(
          tester,
          Column(
            children: <Widget>[
              const SizedBox(height: 300),
              WinPhoneTextBox(controller: controller),
            ],
          ),
        );
        final TestGesture finger = await tester.startGesture(_textPosition(tester, 8));
        await tester.pump(const Duration(milliseconds: 900));
        expect(controller.selection, const TextSelection(baseOffset: 6, extentOffset: 11));
        if (move > 0) {
          await finger.moveBy(Offset(move, 0));
          await tester.pump();
        }
        await finger.up();
        await tester.pumpAndSettle();
        expect(controller.selection, const TextSelection(baseOffset: 6, extentOffset: 11));
      });
    }

    testWidgets('the menu sits just above the word, on screen', (WidgetTester tester) async {
      _mockClipboard();
      final TextEditingController controller = _controller();
      await pumpOn920(
        tester,
        Column(
          children: <Widget>[
            const SizedBox(height: 300),
            WinPhoneTextBox(controller: controller),
          ],
        ),
      );
      await _longPressWord(tester);
      expect(controller.selection, const TextSelection(baseOffset: 6, extentOffset: 11));

      final Rect menu = tester.getRect(_menuBox);
      final Size screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final Offset word = _textPosition(tester, 8);
      expect(menu.left, greaterThanOrEqualTo(0));
      expect(menu.right, lessThanOrEqualTo(screen.width));
      expect(menu.bottom, lessThan(word.dy));
      // Close above the word: the gap and half a line, in screen pixels.
      expect(word.dy - menu.bottom, lessThan(40));
      expect((menu.center.dx - word.dx).abs(), lessThan(20));
    });

    testWidgets('menu items and handles answer touches', (WidgetTester tester) async {
      final _Clipboard clipboard = _mockClipboard();
      final TextEditingController controller = _controller();
      await pumpOn920(tester, _box(controller));
      await _longPressWord(tester);

      final Offset from = _grab(tester, _handles.last);
      final double dx = _textPosition(tester, 16).dx - _textPosition(tester, 11).dx;
      final TestGesture gesture = await tester.startGesture(from);
      await tester.pump();
      await gesture.moveBy(Offset(dx / 2, 0));
      await tester.pump();
      await gesture.moveBy(Offset(dx / 2, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.selection, const TextSelection(baseOffset: 6, extentOffset: 16));

      await tester.tap(find.text('copy'));
      await tester.pumpAndSettle();
      expect(clipboard.text, 'world wide');
    });
  });
}
