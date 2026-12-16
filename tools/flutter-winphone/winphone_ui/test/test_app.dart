import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

/// Pumps [child] inside a [WinPhoneApp] on a 480 x 800 screen, the WP8
/// logical size.
Future<void> pumpApp(WidgetTester tester, Widget child, {WinPhoneThemeData? theme}) async {
  tester.view.physicalSize = const Size(480, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(WinPhoneApp(theme: theme, debugShowCheckedModeBanner: false, home: child));
}

/// The matrix of the first [Transform] under [of].
Matrix4 transformUnder(WidgetTester tester, Finder of) {
  return tester.widget<Transform>(find.descendant(of: of, matching: find.byType(Transform)).first).transform;
}
