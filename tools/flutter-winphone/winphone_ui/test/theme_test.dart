import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'test_app.dart';

void main() {
  test('there are 20 distinct accents and cyan is #1BA1E2', () {
    expect(WinPhoneAccent.values, hasLength(20));
    expect(WinPhoneAccent.values.map((WinPhoneAccent a) => a.color).toSet(), hasLength(20));
    expect(WinPhoneAccent.cyan.color, const Color(0xFF1BA1E2));
    expect(WinPhoneAccent.taupe.color, const Color(0xFF87794E));
  });

  test('the dark and light base themes use the WP8 colors', () {
    final WinPhoneThemeData dark = WinPhoneThemeData.dark();
    expect(dark.isDark, isTrue);
    expect(dark.accent, WinPhoneAccent.cyan.color);
    expect(dark.background, const Color(0xFF000000));
    expect(dark.foreground, const Color(0xFFFFFFFF));
    expect(dark.chrome, const Color(0xFF1F1F1F));
    expect(dark.subtle, const Color(0x99FFFFFF));
    expect(dark.pivotUnselectedOpacity, 0.4);

    final WinPhoneThemeData light = WinPhoneThemeData.light(accent: WinPhoneAccent.red.color);
    expect(light.isDark, isFalse);
    expect(light.accent, const Color(0xFFE51400));
    expect(light.background, const Color(0xFFFFFFFF));
    expect(light.foreground, const Color(0xDE000000));
    expect(light.chrome, const Color(0xFFDDDDDD));
    // A contrast decision of the package: S31 has #66000000, about 2.8:1 on white.
    expect(light.subtle, const Color(0x99000000));
    expect(light.textTheme.subtle.color, const Color(0x99000000));
    expect(light.pivotUnselectedOpacity, 0.23144);
    expect(light.textTheme.accent.color, const Color(0xFFE51400));
  });

  test('the type ramp follows the WP8 sizes and leaves the font family to the platform', () {
    final WinPhoneTextTheme text = WinPhoneThemeData.dark().textTheme;
    expect(text.normal.fontSize, 20);
    expect(text.small.fontSize, 18.667);
    expect(text.title3.fontSize, 22.667);
    expect(text.large.fontSize, 32);
    expect(text.extraLarge.fontSize, 42.667);
    expect(text.title1.fontSize, 72);
    expect(text.huge.fontSize, 186.667);
    expect(text.huge.fontWeight, WinPhoneFontWeight.light);
    expect(text.accent.fontWeight, WinPhoneFontWeight.semibold);
    expect(text.subtle.color, const Color(0x99FFFFFF));
    expect(text.normal.fontFamily, isNull);
  });

  test('the font family hook reaches every style', () {
    final WinPhoneThemeData theme = WinPhoneThemeData.dark(
      fontFamily: 'Segoe WP',
      fontFamilyFallback: const <String>['Segoe UI'],
    );
    expect(theme.textTheme.normal.fontFamily, 'Segoe WP');
    expect(theme.textTheme.pivotHeader.fontFamily, 'Segoe WP');
    expect(theme.textTheme.huge.fontFamilyFallback, const <String>['Segoe UI']);
    expect(theme.copyWith(brightness: Brightness.light).fontFamily, 'Segoe WP');
  });

  test('copyWith and equality', () {
    final WinPhoneThemeData a = WinPhoneThemeData.dark();
    expect(a, WinPhoneThemeData.dark());
    expect(a.hashCode, WinPhoneThemeData.dark().hashCode);
    final WinPhoneThemeData b = a.copyWith(accent: WinPhoneAccent.lime.color);
    expect(b, isNot(a));
    expect(b.accent, WinPhoneAccent.lime.color);
    expect(b.brightness, Brightness.dark);
  });

  testWidgets('WinPhoneTheme.of finds the nearest theme, or falls back to dark', (WidgetTester tester) async {
    late WinPhoneThemeData found;
    late WinPhoneThemeData? maybe;
    await tester.pumpWidget(
      Builder(
        builder: (BuildContext context) {
          found = WinPhoneTheme.of(context);
          maybe = WinPhoneTheme.maybeOf(context);
          return const SizedBox();
        },
      ),
    );
    expect(maybe, isNull);
    expect(found, WinPhoneThemeData.dark());

    final WinPhoneThemeData light = WinPhoneThemeData.light(accent: WinPhoneAccent.magenta.color);
    await tester.pumpWidget(
      WinPhoneTheme(
        data: light,
        child: Builder(
          builder: (BuildContext context) {
            found = WinPhoneTheme.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(found, light);
  });

  testWidgets('WinPhoneApp provides the theme, page color and body text style', (WidgetTester tester) async {
    late WinPhoneThemeData found;
    late TextStyle textStyle;
    final WinPhoneThemeData light = WinPhoneThemeData.light();
    await pumpApp(
      tester,
      Builder(
        builder: (BuildContext context) {
          found = WinPhoneTheme.of(context);
          textStyle = DefaultTextStyle.of(context).style;
          return const Text('hello');
        },
      ),
      theme: light,
    );
    expect(found, light);
    expect(textStyle.fontSize, 20);
    expect(textStyle.color, light.foreground);
    expect(find.text('hello'), findsOneWidget);
  });

  testWidgets('WinPhonePage cases its titles and leaves room for the app bar', (WidgetTester tester) async {
    await pumpApp(
      tester,
      const WinPhonePage(
        appTitle: 'My App',
        title: 'Settings',
        body: SizedBox.expand(key: Key('body')),
        appBar: WinPhoneAppBar(),
      ),
    );
    expect(find.text('MY APP'), findsOneWidget);
    expect(find.text('settings'), findsOneWidget);
    expect(tester.getRect(find.byKey(const Key('body'))).bottom, 800 - WinPhoneThemeData.appBarHeight);
  });

  test('the logarithmic curve runs from 0 to 1 and eases out', () {
    const Curve curve = WinPhoneLogarithmicCurve();
    expect(curve.transform(0), 0);
    expect(curve.transform(1), closeTo(1, 1e-9));
    expect(curve.transform(0.5), greaterThan(0.5));
  });
}
