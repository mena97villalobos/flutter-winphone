import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

class _Host extends StatefulWidget {
  const _Host({this.tristate = false});

  final bool tristate;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  bool? value = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        WinPhoneCheckBox(
          label: 'remember me',
          tristate: widget.tristate,
          value: value,
          onChanged: (bool? v) => setState(() => value = v),
        ),
        Text('value $value'),
      ],
    );
  }
}

void main() {
  testWidgets('tapping toggles the value', (WidgetTester tester) async {
    await pumpApp(tester, const _Host());
    expect(find.text('value false'), findsOneWidget);
    await tester.tap(find.text('remember me'));
    await tester.pumpAndSettle();
    expect(find.text('value true'), findsOneWidget);
    await tester.tap(find.text('remember me'));
    await tester.pumpAndSettle();
    expect(find.text('value false'), findsOneWidget);
  });

  testWidgets('tristate cycles false, true, null', (WidgetTester tester) async {
    await pumpApp(tester, const _Host(tristate: true));
    await tester.tap(find.text('remember me'));
    await tester.pumpAndSettle();
    expect(find.text('value true'), findsOneWidget);
    await tester.tap(find.text('remember me'));
    await tester.pumpAndSettle();
    expect(find.text('value null'), findsOneWidget);
    await tester.tap(find.text('remember me'));
    await tester.pumpAndSettle();
    expect(find.text('value false'), findsOneWidget);
  });

  testWidgets('the box is 32 px, and pressing it tilts', (WidgetTester tester) async {
    await pumpApp(tester, const _Host());
    final Finder box = find.descendant(
      of: find.byType(WinPhoneCheckBox),
      matching: find.byWidgetPredicate((Widget w) => w is CustomPaint && w.size == const Size.square(32)),
    );
    expect(box, findsOneWidget);
    final TestGesture gesture = await tester.startGesture(tester.getCenter(box));
    await tester.pump();
    expect(transformUnder(tester, find.byType(WinPhoneCheckBox)), isNot(Matrix4.identity()));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a null onChanged disables it', (WidgetTester tester) async {
    await pumpApp(tester, const WinPhoneCheckBox(label: 'off', value: true, onChanged: null));
    await tester.tap(find.text('off'));
    await tester.pumpAndSettle();
    expect(tester.widget<WinPhoneCheckBox>(find.byType(WinPhoneCheckBox)).value, isTrue);
  });
  testWidgets('the label sits 12 px right of the 32 px box', (WidgetTester tester) async {
    await pumpApp(tester, const _Host());
    final Rect box = tester.getRect(
      find.descendant(of: find.byType(WinPhoneCheckBox), matching: find.byType(CustomPaint)).first,
    );
    expect(box.width, 32);
    expect(tester.getTopLeft(find.text('remember me')).dx - box.right, 12);
  });
}
